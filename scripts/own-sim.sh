#!/usr/bin/env bash
# This repo's own simulators (ea-0gr, bug-kit bug-9b5): the Mac's simulators are shared with Context Grabber and Magic
# Monitor by BugKit's rule, so each app uses only simulators named for it. "iPhone 17", this repo's old default, is
# Context Grabber's lane-1 simulator.
#   own-sim.sh <name> <device type>              makes the simulator once (the newest runtime), if it is missing
#   own-sim.sh <name> <device type> -- <cmd…>   then runs the command with it held, through BugKit's
#                                                with-simulator.sh: its lock held, booted when there is room under the
#                                                Mac's cap, shut down after, pass or fail; SIM_UDID is set
# <device type> is a simctl device type id's last part, e.g. iPhone-17. BUG_KIT overrides the BugKit checkout (the
# pinned one a build leaves under Build/SourcePackages). Exits as with-simulator.sh does (75: no room, or the name
# held, for the whole wait; SIM_WAIT seconds, 1200).
set -uo pipefail
name=${1:?simulator name}; type=${2:?device type, e.g. iPhone-17}; shift 2
if ! xcrun simctl list devices available | grep -qF -- "    $name ("; then
  xcrun simctl create "$name" "com.apple.CoreSimulator.SimDeviceType.$type" >/dev/null ||
    { echo "FAIL  could not make the simulator '$name' ($type)" >&2; exit 1; }
  echo "made the simulator '$name' ($type)" >&2
fi
[ $# -gt 0 ] || exit 0
[ "$1" = -- ] || { echo "usage: own-sim.sh <name> <device type> [-- <command…>]" >&2; exit 2; }
shift
here=$(cd "$(dirname "$0")/.." && pwd)
kit=${BUG_KIT:-$here/Build/SourcePackages/checkouts/bug-kit}
guard=$kit/scripts/with-simulator.sh
[ -f "$guard" ] || { echo "FAIL  no BugKit checkout with with-simulator.sh at $kit (run just build-sim first)" >&2; exit 2; }
exec bash "$guard" "$name" --wait "${SIM_WAIT:-1200}" -- "$@"
