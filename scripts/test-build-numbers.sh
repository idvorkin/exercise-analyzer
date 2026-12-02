#!/bin/bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
stamp=$repo/scripts/stamp-build-number.sh
check=$repo/scripts/check-build-numbers.sh
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset CURRENT_PROJECT_VERSION

expect_status() {
  local expected=$1 actual=0
  shift
  "$@" || actual=$?
  if [ "$actual" -ne "$expected" ]; then
    echo "FAIL: $* exited $actual, expected $expected" >&2
    exit 1
  fi
}

expect_version() {
  local actual
  actual=$(plutil -extract CFBundleVersion raw -expect string "$1")
  if [ "$actual" != "$2" ]; then
    echo "FAIL: $1 has version $actual, expected $2" >&2
    exit 1
  fi
}

git init -q "$tmp/repo"
for i in 1 2 3; do
  git -C "$tmp/repo" -c user.name=t -c user.email=t@t commit -q --allow-empty -m "c$i"
done
for source in Info.plist WatchInfo.plist WatchComplicationInfo.plist ControlsInfo.plist; do
  "$stamp" "$tmp/repo" "$repo/$source" "$tmp/$source"
  expect_version "$tmp/$source" 3
done

for override in 1 777; do
  CURRENT_PROJECT_VERSION=$override "$stamp" "$tmp/repo" "$repo/Info.plist" "$tmp/Info.plist"
  expect_version "$tmp/Info.plist" "$override"
done

git clone -q --depth 2 "file://$tmp/repo" "$tmp/shallow"
[ "$(git -C "$tmp/shallow" rev-list --count HEAD)" = 2 ]
"$stamp" "$tmp/shallow" "$repo/Info.plist" "$tmp/Info.plist"
expect_version "$tmp/Info.plist" 1
expect_status 1 "$stamp" "$tmp/repo" "$tmp/missing.plist" "$tmp/Info.plist"
expect_status 1 "$stamp" "$tmp/repo" "$repo/Info.plist" "$tmp/missing/Info.plist"
git init -q "$tmp/empty"
expect_status 128 "$stamp" "$tmp/empty" "$repo/Info.plist" "$tmp/Info.plist"

pack_and_check() {
  local archive=$tmp/$1.ipa
  (cd "$tmp" && zip -qr "$archive" Payload)
  expect_status "$2" "$check" "$archive"
}

app=Payload/ExerciseAnalyzer.app
watch=$app/Watch/ExerciseAnalyzerWatch.app
face=$watch/PlugIns/ExerciseAnalyzerWatchComplication.appex
controls=$app/PlugIns/ExerciseAnalyzerControls.appex
bundles=("$app" "$watch" "$face" "$controls")
for bundle in "${bundles[@]}"; do
  mkdir -p "$tmp/$bundle"
  plutil -create binary1 "$tmp/$bundle/Info.plist"
  plutil -insert CFBundleVersion -string 42 "$tmp/$bundle/Info.plist"
done

plutil -replace CFBundleVersion -string 42.0 "$tmp/$watch/Info.plist"
plutil -replace CFBundleVersion -string 042.0.0 "$tmp/$face/Info.plist"
plutil -replace CFBundleVersion -string 42.0.0.9 "$tmp/$controls/Info.plist"
pack_and_check equivalent 0

for index in "${!bundles[@]}"; do
  plist=$tmp/${bundles[$index]}/Info.plist
  mv "$plist" "$tmp/omitted.plist"
  pack_and_check "missing-$index" 2
  mv "$tmp/omitted.plist" "$plist"
done

face_plist=$tmp/$face/Info.plist
plutil -replace CFBundleVersion -string 41 "$face_plist"
pack_and_check mismatch 1
plutil -replace CFBundleVersion -integer 42 "$face_plist"
pack_and_check integer 2
plutil -replace CFBundleVersion -string '' "$face_plist"
pack_and_check empty 2
plutil -remove CFBundleVersion "$face_plist"
pack_and_check missing-version 2
printf 'invalid plist\n' >"$face_plist"
pack_and_check malformed 2

rm "$face_plist"
plutil -create binary1 "$face_plist"
plutil -insert CFBundleVersion -string 42 "$face_plist"
for placeholder in 1 1.0 01.0.0 1.0.0.5; do
  for bundle in "${bundles[@]}"; do
    plutil -replace CFBundleVersion -string "$placeholder" "$tmp/$bundle/Info.plist"
  done
  pack_and_check "placeholder-$placeholder" 1
done
echo "build-numbers: all checks passed"
