#!/usr/bin/env bash
# Prints the BugKit checkout whose scripts this repo's recipes run (ota, pull-logs, bugs-check, bugs-monitor,
# symbolicate, the signing guard): the SwiftPM checkout a build leaves under Build/ (the pinned revision), else
# ~/gits/bug-kit; BUG_KIT overrides both. A checkout counts only when it has the scripts the recipes call
# (ota-build.sh and inbox-monitor.sh arrived in v0.3.22, signing-guard.sh in v0.3.3, inbox-follow.py in v0.4.1), so
# one left by an older pin is skipped. Exit 2 with a hint when there is none.
set -uo pipefail
HERE=$(cd "$(dirname "$0")/.." && pwd)
KIT=${BUG_KIT:-}
for candidate in "$HERE/Build/SourcePackages/checkouts/bug-kit" "$HOME/gits/bug-kit"; do
  [ -n "$KIT" ] && break
  [ -x "$candidate/scripts/pull-reports.sh" ] && [ -x "$candidate/scripts/inbox-monitor.sh" ] \
    && [ -x "$candidate/scripts/ota-build.sh" ] && [ -x "$candidate/scripts/symbolicate.sh" ] \
    && [ -x "$candidate/scripts/signing-guard.sh" ] && [ -f "$candidate/scripts/inbox-follow.py" ] && KIT=$candidate
done
[ -n "$KIT" ] || { echo "no BugKit checkout at the pinned revision or newer (build once, or git -C ~/gits/bug-kit pull; clone https://github.com/idvorkin/bug-kit there if missing)" >&2; exit 2; }
echo "$KIT"
