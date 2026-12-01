#!/bin/bash
# Checks scripts/asc-key.sh (story 089, "On a locked Mac") under macOS's own /bin/bash 3.2, where `. <(...)` silently
# loads nothing: the three values load from a local file, the environment wins over the file, a worktree falls back to
# the main checkout's file, and the xcodebuild flags appear only with all three values and a readable key outside the
# repo. The values here are made up; the script never prints real ones. Part of `just test`.
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd) || exit 1
tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if [ "$2" = "$3" ]; then :; else echo "FAIL $1: got '$2', want '$3'"; fail=1; fi; }

key="$tmp/secrets/AuthKey_TESTKEY000.p8"
mkdir -p "$tmp/secrets" "$tmp/repo/scripts"
echo "-----BEGIN PRIVATE KEY-----" >"$key"
printf 'ASC_KEY_ID=TESTKEY000\nASC_ISSUER_ID="00000000-0000-0000-0000-000000000000"\r\nASC_KEY_PATH=%s\n' "$key" >"$tmp/local"

# shellcheck source=asc-key.sh
run() { (cd "$tmp/repo" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH && "$@" && . "$here/asc-key.sh" &&
  asc_key_load "$tmp/local" && asc_key_flags &&
  printf '%s|%s|%s|%s\n' "${ASC_KEY_ID:-}" "${ASC_ISSUER_ID:-}" "${ASC_KEY_PATH:-}" "${#ASC_AUTH[@]}"); }

check "loads all three from the file (quotes and CR stripped)" "$(ASC_KEY_LOCAL=x run true)" \
  "TESTKEY000|00000000-0000-0000-0000-000000000000|$key|6"
check "the environment wins over the file" "$(ASC_KEY_LOCAL=x run export ASC_KEY_ID=FROMENV)" \
  "FROMENV|00000000-0000-0000-0000-000000000000|$key|6"
printf 'ASC_KEY_ID=ONLYID\n' >"$tmp/partial"
check "a partial key gives no flags" "$( (cd "$tmp/repo" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH &&
  . "$here/asc-key.sh" && ASC_KEY_LOCAL=x asc_key_load "$tmp/partial" && asc_key_flags && echo "${#ASC_AUTH[@]}"))" "0"
chmod 000 "$key"
check "an unreadable key gives no flags" "$(ASC_KEY_LOCAL=x run true | cut -d'|' -f4)" "0"
chmod 600 "$key"
cp "$key" "$tmp/repo/inside.p8"
printf 'ASC_KEY_ID=A\nASC_ISSUER_ID=B\nASC_KEY_PATH=%s\n' "$tmp/repo/inside.p8" >"$tmp/inrepo"
check "a key inside the repository gives no flags" "$( (cd "$tmp/repo" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH &&
  . "$here/asc-key.sh" && ASC_KEY_LOCAL=x asc_key_load "$tmp/inrepo" && asc_key_flags && echo "${#ASC_AUTH[@]}"))" "0"

# A worktree with no file of its own reads the main checkout's scripts/asc-key.local.
(cd "$tmp" && git init -q main && cd main && git commit -q --allow-empty -m x && git worktree add -q ../wt) || exit 1
mkdir -p "$tmp/main/scripts" && cp "$tmp/local" "$tmp/main/scripts/asc-key.local"
check "a worktree falls back to the main checkout's file" "$( (cd "$tmp/wt" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH ASC_KEY_LOCAL &&
  . "$here/asc-key.sh" && asc_key_load && echo "${ASC_KEY_ID:-}"))" "TESTKEY000"

# The flags never carry anything but the three -authenticationKey* options.
check "the flag names" "$( (cd "$tmp/repo" && unset ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_PATH && . "$here/asc-key.sh" &&
  ASC_KEY_LOCAL=x asc_key_load "$tmp/local" && asc_key_flags && printf '%s ' "${ASC_AUTH[0]}" "${ASC_AUTH[2]}" "${ASC_AUTH[4]}"))" \
  "-authenticationKeyPath -authenticationKeyID -authenticationKeyIssuerID "

# ota.sh's dry run names the credential and never prints the values.
plan=$(cd "$here/.." && ASC_KEY_LOCAL="$tmp/local" ASC_KEY_ID= bash scripts/ota.sh --dry-run 2>&1 || true)
case "$plan" in *TESTKEY000* | *00000000-0000* | *"$key"*) echo "FAIL the dry run printed a key value"; fail=1 ;; esac

[ "$fail" = 0 ] && echo "asc-key: all checks passed under $BASH_VERSION"
exit "$fail"
