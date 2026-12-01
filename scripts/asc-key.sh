#!/usr/bin/env bash
# Sourced by ota.sh: the App Store Connect API key, and the xcodebuild flags that use it (story 089, "On a locked Mac";
# the same approach as Context Grabber's scripts/native/asc-key.sh, #1587). A build with the flags authenticates to the
# developer portal with the key instead of Xcode's Apple ID, so it never reads the Apple ID from the data-protection
# keychain, the read a locked screen denies (bug-kit #53); BugKit's signing guard (0.3.21, bug-kit story 028) lets such
# a build start on a locked Mac. Proved on the Mac 2026-12-01 (Context Grabber 4259 and 4273, screen locked).
# The key: ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH (the AuthKey_<id>.p8 file, kept out of the repository) from
# the environment, else KEY=value lines in the gitignored scripts/asc-key.local. In a worktree, the main checkout's
# scripts/asc-key.local fills what is still missing, so one file serves every worktree.
# None of the three is ever printed or committed.

# asc_key_load: fills ASC_KEY_ID, ASC_ISSUER_ID and ASC_KEY_PATH (~ expanded) from the environment, else the current
# directory's scripts/asc-key.local, then the main checkout's.
# Values only, read line by line, never evaluated: macOS's /bin/bash 3.2 can't source a process substitution.
asc_key_load() {
  local files=(scripts/asc-key.local) f k v main
  main=$(git worktree list --porcelain 2>/dev/null | sed -n '1s/^worktree //p')
  [ -z "$main" ] || files+=("$main/scripts/asc-key.local")
  for f in "${files[@]}"; do
    [ -f "$f" ] || continue
    while IFS='=' read -r k v || [ -n "$k" ]; do
      v=${v%$'\r'}
      v=${v#\"} v=${v%\"}
      case "$k" in
        ASC_KEY_ID | ASC_ISSUER_ID | ASC_KEY_PATH) [ -n "${!k:-}" ] || printf -v "$k" '%s' "$v" ;;
      esac
    done <"$f"
  done
  ASC_KEY_PATH=${ASC_KEY_PATH:-}
  ASC_KEY_PATH=${ASC_KEY_PATH/#\~/$HOME}
}

# asc_key_flags: ASC_AUTH, the three -authenticationKey* flags when all three values are set and the file is readable;
# otherwise empty, and the build uses Xcode's Apple ID as before.
asc_key_flags() {
  ASC_AUTH=()
  [ -n "${ASC_KEY_ID:-}" ] && [ -n "${ASC_ISSUER_ID:-}" ] && [ -n "${ASC_KEY_PATH:-}" ] && [ -r "$ASC_KEY_PATH" ] ||
    return 0
  ASC_AUTH=(-authenticationKeyPath "$ASC_KEY_PATH" -authenticationKeyID "$ASC_KEY_ID"
    -authenticationKeyIssuerID "$ASC_ISSUER_ID")
}

# asc_key_mode: one line for a plan, naming which credential provisioning uses (never the key's values).
asc_key_mode() {
  if [ ${#ASC_AUTH[@]} -gt 0 ]; then
    echo "the App Store Connect key (not Xcode's Apple ID; goes ahead on a locked Mac)"
  else
    echo "Xcode's Apple ID (waits for an unlock)"
  fi
}
