#!/usr/bin/env bash
set -euo pipefail
[ "$#" -eq 1 ] || { echo "usage: check-build-numbers.sh <ipa>" >&2; exit 64; }

shopt -s extglob
app=Payload/ExerciseAnalyzer.app
watch=$app/Watch/ExerciseAnalyzerWatch.app
first=
for bundle in "$app" "$watch" "$watch/PlugIns/ExerciseAnalyzerWatchComplication.appex" \
  "$app/PlugIns/ExerciseAnalyzerControls.appex"; do
  plist=$bundle/Info.plist
  if ! version=$(unzip -p "$1" "$plist" | plutil -extract CFBundleVersion raw -expect string -n - && printf '/'); then
    echo "check-build-numbers: cannot read CFBundleVersion from $plist" >&2
    exit 2
  fi
  version=${version%/}
  if ! [[ $version =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "check-build-numbers: invalid CFBundleVersion in $plist" >&2
    exit 2
  fi
  IFS=. read -r major minor patch _ <<<"$version"
  major=${major##+(0)}
  minor=${minor##+(0)}
  patch=${patch##+(0)}
  normalized=${major:-0}.${minor:-0}.${patch:-0}
  printf '%s %s\n' "$bundle" "$version"
  first=${first:-$normalized}
  [ "$normalized" = "$first" ] || { echo "check-build-numbers: bundles disagree ($first vs $normalized)" >&2; exit 1; }
done
[ "$first" != 1.0.0 ] || { echo "check-build-numbers: still the placeholder build number 1" >&2; exit 1; }
