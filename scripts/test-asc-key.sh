#!/bin/bash
# Checks scripts/asc-key.sh (story 089, "On a locked Mac") under macOS's own /bin/bash 3.2, where `. <(...)` silently
# loads nothing: the three values load from scripts/asc-key.local, the environment wins over the file, a worktree falls
# back to the main checkout's file, the xcodebuild flags appear only with all three values and a readable key, and
# ota.sh's dry run names the credential without printing it. The values here are made up. Part of `just test`.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd) || exit 1
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then :; else echo "FAIL $1: got '$2', want '$3'"; fail=1; fi; }

key="$tmp/secrets/AuthKey_TESTKEY000.p8"
mkdir -p "$tmp/secrets"
echo "-----BEGIN PRIVATE KEY-----" >"$key"
full=$(printf 'ASC_KEY_ID=TESTKEY000\nASC_ISSUER_ID="00000000-0000-0000-0000-000000000000"\r\nASC_KEY_PATH=%s\n' "$key")

# A plain directory (no repository) holding scripts/asc-key.local with the given content.
dir() { mkdir -p "$tmp/$1/scripts" && printf '%s\n' "$2" >"$tmp/$1/scripts/asc-key.local"; }
dir full "$full"
dir partial 'ASC_KEY_ID=ONLYID'

# shellcheck source=asc-key.sh
run() { (cd "$tmp/$1" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH && shift && "$@" && . "$here/asc-key.sh" &&
  asc_key_load && asc_key_flags &&
  printf '%s|%s|%s|%s\n' "${ASC_KEY_ID:-}" "${ASC_ISSUER_ID:-}" "${ASC_KEY_PATH:-}" "${#ASC_AUTH[@]}"); }

check "loads all three from the file (quotes and CR stripped)" "$(run full true)" \
  "TESTKEY000|00000000-0000-0000-0000-000000000000|$key|6"
check "the environment wins over the file" "$(run full export ASC_KEY_ID=FROMENV)" \
  "FROMENV|00000000-0000-0000-0000-000000000000|$key|6"
check "a partial key gives no flags" "$(run partial true | cut -d'|' -f4)" "0"
chmod 000 "$key"
check "an unreadable key gives no flags" "$(run full true | cut -d'|' -f4)" "0"
chmod 600 "$key"

# The flags never carry anything but the three -authenticationKey* options.
check "the flag names" "$( (cd "$tmp/full" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH && . "$here/asc-key.sh" &&
  asc_key_load && asc_key_flags && printf '%s ' "${ASC_AUTH[0]}" "${ASC_AUTH[2]}" "${ASC_AUTH[4]}"))" \
  "-authenticationKeyPath -authenticationKeyID -authenticationKeyIssuerID "

# A checkout of ota.sh with a stand-in pose model, and a worktree of it with no key file of its own.
main="$tmp/main"
mkdir -p "$main/scripts" "$main/ExerciseAnalyzer/yolo26n-pose.mlpackage"
cp "$here/ota.sh" "$here/asc-key.sh" "$main/scripts/" || exit 1
(cd "$main" && git init -q && git add scripts && git -c user.name=t -c user.email=t@t commit -q -m x &&
  git worktree add -q ../wt) || exit 1

check "a worktree with no file anywhere gives no flags" "$(run wt true | cut -d'|' -f4)" "0"
printf '%s\n' "$full" >"$main/scripts/asc-key.local"
check "a worktree falls back to the main checkout's file" "$(run wt true | cut -d'|' -f1,4)" "TESTKEY000|6"

# ota.sh's dry run names the credential and never prints the values.
plan() { (unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH && bash "$main/scripts/ota.sh" --dry-run 2>&1); }
out=$(plan)
check "the dry run with a key" "$(printf '%s\n' "$out" | grep '^  signing:')" \
  "  signing: the App Store Connect key (not Xcode's Apple ID; goes ahead on a locked Mac)"
case "$out" in *TESTKEY000* | *00000000-0000* | *"$key"*) echo "FAIL the dry run printed a key value"; fail=1 ;; esac
rm "$main/scripts/asc-key.local"
check "the dry run without a key" "$(plan | grep '^  signing:')" "  signing: Xcode's Apple ID (waits for an unlock)"

[ "$fail" = 0 ] && echo "asc-key: all checks passed under $BASH_VERSION"
exit "$fail"
