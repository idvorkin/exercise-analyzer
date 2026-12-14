# Exercise Analyzer build helpers.

# This repo's own simulators (ea-0gr): the Mac's are shared with the other apps by BugKit's rule, and "iPhone 17" is
# Context Grabber's. scripts/own-sim.sh makes them once and holds them for a check.
sim := env("SIM", "exercise-analyzer-iphone")
watch_sim := env("WATCH_SIM", "exercise-analyzer-watch")
# The phone's hardware UDID is DEVICE=<udid>, else the untracked scripts/phone-udid.local (the repo is public, so it is
# never committed; `just lint` fails a branch that commits one). scripts/phone-udid.sh reads it for the recipes and the
# scripts; a phone recipe without it stops at `_phone` with how to name the phone.
device := `scripts/phone-udid.sh 2>/dev/null || true`
bundle := "com.idvorkin.exerciseanalyzer"
sim_app := "Build/Build/Products/Debug-iphonesimulator/ExerciseAnalyzer.app"
device_app := "Build/Build/Products/Debug-iphoneos/ExerciseAnalyzer.app"

# Shared entry points across Igor's native repos: just build, test, install, run. The rest of the shared vocabulary
# (fmt, lint, test-full, test-sim, device, ota, pull-logs, bugs-check) is chop-conventions' skills/ios-codev/recipes.md.
alias build := build-sim
alias run := run-sim

default:
    @just --list

# The print-only reports (TuningReports, DetectionReport, SwingThresholdSweep, ZoomPreviewReport) assert nothing
# and were 38 of the run's 49 s; `just reports` runs them. (`just --list` shows a recipe's last comment line.)
# Test ladder, cheapest first. Rung 1: analyzers and detector replayed over stored pose tracks on the Mac.
test:
    #!/usr/bin/env bash
    # pipefail: a failing suite must fail the recipe instead of hiding behind tail's exit 0 (#51).
    # The skipped suites only print. ZoomPreviewReport is a by-hand tool: it runs, and checks the picture it draws,
    # only given ZOOM_PREVIEW_IMAGE, ZOOM_PREVIEW_CROP and ZOOM_PREVIEW_OUT (docs/TESTING.md, #98).
    set -uo pipefail
    # The release scripts (ota, the App Store Connect key, the build-number stamp and check) are BugKit's since 0.3.22
    # (bug-kit #160, story 089); their tests run in bug-kit's CI.
    cd ExerciseCore && swift test --skip TuningReports --skip DetectionReport --skip SwingThresholdSweep --skip ZoomPreviewReport 2>&1 \
      | grep -E "Test Suite|passed|failed|error" | tail -20

# Rung 1 on a Linux box, no Xcode (scripts/test-linux.sh says what it needs): ExerciseCore's tests under Linux Swift,
# then the package and its tests cross-built for macOS, iOS and the simulator with a Darwin Swift SDK.
test-linux:
    bash scripts/test-linux.sh

# Rung 0: the smell check and the formatter's lint (docs/TESTING.md "Lint"). SwiftLint runs over the whole tree
# (errors fail, warnings print: the tree has none, so any is new); swift-format lints only the
# Swift files this branch touched against main, until the one-time reformat lands. Both tools run in the gate.
lint:
    #!/usr/bin/env bash
    set -uo pipefail
    swiftlint lint --quiet; rc=$?
    scripts/check-no-udids.sh || rc=1
    base=$(git merge-base HEAD origin/main 2>/dev/null || git rev-parse HEAD)
    changed=$(git diff --name-only --diff-filter=ACMR "$base" -- '*.swift'; git ls-files --others --exclude-standard -- '*.swift')
    if [ -n "$changed" ]; then echo "$changed" | xargs xcrun swift-format lint --strict || rc=1; fi
    exit $rc

# Rung 0 and 1 over the whole tree, no selection: lint, then the host tests.
test-full: lint test

# Format the Swift files this branch touched (swift-format from the Xcode toolchain, config in .swift-format).
fmt:
    #!/usr/bin/env bash
    set -uo pipefail
    base=$(git merge-base HEAD origin/main 2>/dev/null || git rev-parse HEAD)
    { git diff --name-only --diff-filter=ACMR "$base" -- '*.swift'; git ls-files --others --exclude-standard -- '*.swift'; } \
      | sort -u | xargs -r xcrun swift-format format -i

# Renamed to `fmt` (2026-12-14, ea-t03); this name goes on or after 2027-01-14.
[private]
format *args:
    @echo "just format: renamed to just fmt" >&2
    @just fmt {{args}}

# The tuning reports: every trace, sweep and signal table, printed (docs/TESTING.md "Tuning reports").
reports filter="TuningReports|DetectionReport|SwingThresholdSweep":
    cd ExerciseCore && swift test --filter "{{filter}}" 2>&1 | grep -vE "^\[|^Build|^Compiling|^Linking|^Test Case|^Executed|^Test Suite"

# Rung 2: simulator smoke run of every sample clip; checks detection and rep counts from the session log.
test-sim: build-sim
    bash scripts/own-sim.sh "{{sim}}" iPhone-17 -- bash scripts/sim-smoke.sh "{{sim}}" {{bundle}} {{sim_app}}

# Rung 2c: the UI tests (ExerciseAnalyzerUITests), real taps on the simulator. Built first, then run with the
# simulator held through own-sim.sh; `just test-ui ExerciseMenuTapUITests 5` runs one class five times.
test-ui only="" iterations="1":
    #!/usr/bin/env bash
    set -uo pipefail
    # A count that is not a positive whole number is refused before anything builds: "five" once ran one pass and
    # reported success (ea-b5h).
    [[ "{{iterations}}" =~ ^[1-9][0-9]*$ ]] ||
      { echo "test-ui: iterations must be a positive whole number, not '{{iterations}}'" >&2; exit 2; }
    mkdir -p Build
    rm -f Build/test-ui.log  # never judge this run by the last one's log
    bash scripts/own-sim.sh "{{sim}}" iPhone-17 || exit 1
    xcodebuild -project ExerciseAnalyzer.xcodeproj -scheme ExerciseAnalyzer -derivedDataPath Build/ \
      -destination "platform=iOS Simulator,name={{sim}}" CODE_SIGNING_ALLOWED=NO build-for-testing 2>&1 \
      | tee Build/build-ui.log | {{beautify}}
    grep -q "TEST BUILD SUCCEEDED" Build/build-ui.log || exit 1
    filter=""; [ -n "{{only}}" ] && filter="-only-testing:ExerciseAnalyzerUITests/{{only}}"
    repeat=""; [ "{{iterations}}" -gt 1 ] && repeat="-test-iterations {{iterations}}"  # xcodebuild refuses 1
    bash scripts/own-sim.sh "{{sim}}" iPhone-17 -- bash -c "xcodebuild -project ExerciseAnalyzer.xcodeproj \
      -scheme ExerciseAnalyzer -derivedDataPath Build/ -destination \"platform=iOS Simulator,id=\$SIM_UDID\" \
      CODE_SIGNING_ALLOWED=NO $repeat $filter test-without-building 2>&1 \
      | tee Build/test-ui.log | {{beautify}}; grep -q 'TEST EXECUTE SUCCEEDED' Build/test-ui.log" || exit $?
    # Xcode's banner alone is not a pass: a class name that matches nothing runs zero tests and still "succeeds".
    grep -Eq 'Executed [1-9][0-9]* tests?, with 0 failures' Build/test-ui.log ||
      { echo "test-ui: no test ran; is '{{only}}' a class in ExerciseAnalyzerUITests?" >&2; exit 1; }

# Rung 2b: every watch state on the watch simulator, screenshotted from a fixed status (no phone).
watch-screens watch=watch_sim: build-sim
    bash scripts/own-sim.sh "{{watch}}" Apple-Watch-Ultra-4-49mm -- bash scripts/watch-screens.sh "{{watch}}"

# Rung 3 is the phone: just device, then use the app and just pull-logs.

# Download the bundled pose model (yolo26n-pose) from the Ultralytics release into the app folder.
model:
    bash scripts/download-model.sh

# Build output goes through xcbeautify (chop-conventions ios-app/libraries.md): the first real error with its file
# and line, warnings, and a one-line summary, instead of a grep over everything. The raw output is kept whole at
# Build/<recipe>.log (per checkout, next to the derived data, so concurrent worktrees never share a log), and the
# explicit BUILD SUCCEEDED check on that file stays, because a formatter's exit code is not the build's (#43: a grep
# alone let a stale bundle install). No xcbeautify: the old grep.
beautify := if `command -v xcbeautify >/dev/null 2>&1 && echo yes || echo no` == "yes" { "xcbeautify --quiet --disable-colored-output" } else { "grep -E 'error:|BUILD'" }

build-sim:
    #!/usr/bin/env bash
    set -uo pipefail
    mkdir -p Build
    bash scripts/own-sim.sh "{{sim}}" iPhone-17 || exit 1  # the build's destination names it
    xcodebuild -project ExerciseAnalyzer.xcodeproj -scheme ExerciseAnalyzer \
      -derivedDataPath Build/ -destination "platform=iOS Simulator,name={{sim}}" \
      CODE_SIGNING_ALLOWED=NO BUGKIT_COMMIT="$(git describe --always --dirty --exclude='*')" build 2>&1 \
      | tee Build/build-sim.log | {{beautify}}
    grep -q "BUILD SUCCEEDED" Build/build-sim.log

# Build, install, and launch on the simulator; pass a video path to auto-load it. The simulator stays held (its lock)
# until Enter, then shuts down.
run-sim video="": build-sim
    bash scripts/own-sim.sh "{{sim}}" iPhone-17 -- bash -c 'open -a Simulator && \
      xcrun simctl install "$SIM_UDID" {{sim_app}} && \
      { xcrun simctl terminate "$SIM_UDID" {{bundle}} 2>/dev/null; \
        SIMCTL_CHILD_SWING_VIDEO="{{video}}" xcrun simctl launch "$SIM_UDID" {{bundle}}; } && \
      read -rp "Press Enter to shut the simulator down. "'

# Stops a phone recipe with how to name the phone when it has no id.
_phone:
    @scripts/phone-udid.sh >/dev/null

build-device: _phone
    #!/usr/bin/env bash
    # The check on the raw log is what stops device from installing the previous bundle on a failed build (#43).
    # The build runs through bug-kit's signing guard (bug-kit #53, docs/ops/signing.md): a provisioning build while
    # the Mac's screen is locked makes Xcode discard the Apple ID, so the guard waits for the unlock and holds the
    # display awake; it exits 78 on "No Accounts" even when xcodebuild reports success, and then nothing installs:
    # stop, tell the driver, never retry. The caller holds build.lock and xcode-signing.lock around the whole recipe.
    set -uo pipefail
    mkdir -p Build
    kit=$(scripts/bugkit-path.sh) || exit 2
    "$kit/scripts/signing-guard.sh" xcodebuild -project ExerciseAnalyzer.xcodeproj -scheme ExerciseAnalyzer \
      -derivedDataPath Build/ -destination "platform=iOS,id={{device}}" \
      -allowProvisioningUpdates -allowProvisioningDeviceRegistration BUGKIT_COMMIT="$(git describe --always --dirty --exclude='*')" build 2>&1 \
      | tee Build/build-device.log | {{beautify}}
    rc=${PIPESTATUS[0]}
    [ "$rc" -eq 0 ] || { echo "build-device: guarded build exit $rc (78: Xcode account access failed; stop, do not retry)" >&2; exit "$rc"; }
    grep -q "BUILD SUCCEEDED" Build/build-device.log

# The installed bundle also goes to the Cockpit's /builds page in the background (story 089, BugKit's ota-upload.sh;
# skipped when that checkout has none), so the page is never behind the phone; a failed copy never fails the install,
# its line is in ~/tmp/agent/notes/ota-uploads.log. It packages a copy of the bundle taken before the recipe returns,
# so the next build-device cannot rewrite it mid-upload.
# The phone is the default (its id from scripts/phone-udid.sh: DEVICE, else scripts/phone-udid.local); `just device <udid>` names another device. No
# iPad id is kept here. The caller holds build.lock and xcode-signing.lock around it, as for build-device.
# Build, install, and launch on one device (the iPhone by default), and put the same build on /builds.
device target="phone":
    #!/usr/bin/env bash
    set -uo pipefail
    case "{{target}}" in
      phone) exec just _device ;;
      ipad) echo "just device ipad: this repo keeps no iPad id; run just device <udid> (xcrun devicectl list devices)" >&2; exit 64 ;;
      *) DEVICE="{{target}}" exec just _device ;;
    esac

# `just device` once the device id is resolved; not run by itself.
[private]
_device: build-device
    xcrun devicectl device install app --device {{device}} {{device_app}}
    @up="${BUG_KIT:-$HOME/gits/bug-kit}/scripts/ota-upload.sh"; mkdir -p "$HOME/tmp/agent/notes"; \
      if [ -x "$up" ] && snap=$(mktemp -d) && ditto "{{device_app}}" "$snap/ExerciseAnalyzer.app"; then \
      { "$up" "$snap/ExerciseAnalyzer.app" --name ea --repo "$PWD" </dev/null >/dev/null 2>>"$HOME/tmp/agent/notes/ota-uploads.log"; rm -rf "$snap"; } & \
      echo "over the air: publishing the build to /builds in the background"; fi
    xcrun devicectl device process launch --device {{device}} {{bundle}}

# Renamed to `device` (2026-12-14, ea-t03); this name goes on or after 2027-01-14.
[private]
run-device:
    @echo "just run-device: renamed to just device" >&2
    @just device

# Story 089: for the iPhone and the iPad to install over the air. This checkout's commit, Release and
# development-signed with the App Store Connect key (scripts/asc-key.local), on the Cockpit's /builds page as
# ea-<sha8>.ipa, through BugKit's shared ota-build.sh (bug-kit #160): it resolves the packages, archives, exports,
# checks every bundle's build number and the package's commit, and copies within a time limit (75: the Cockpit or the
# lane was unavailable; 78: a signing credential needs a person). It takes build.lock and xcode-signing.lock itself:
# never wrap it in them (lockf would wait forever). The pose model is gitignored, so it is checked first (66).
ota:
    #!/usr/bin/env bash
    set -uo pipefail
    test -d ExerciseAnalyzer/yolo26n-pose.mlpackage || { echo "ota: no ExerciseAnalyzer/yolo26n-pose.mlpackage: run just model first (it is gitignored, and a slot has none)" >&2; exit 66; }
    kit=$(scripts/bugkit-path.sh) || exit 2
    "$kit/scripts/ota-build.sh" --project ExerciseAnalyzer.xcodeproj --scheme ExerciseAnalyzer --name ea \
      --key-file scripts/asc-key.local --derived Build/ota

# Session logs, bug reports and crashes from every reachable iPhone and iPad, through BugKit's pull-reports.sh
# (bug-kit #159): ~/tmp/agent/swing-logs/phone/{logs,bugs.jsonl,bugs,crashes} (ipad/ for the iPad), plus the watch
# files waiting in the phone's inbox.
pull-logs:
    #!/usr/bin/env bash
    set -uo pipefail
    kit=$(scripts/bugkit-path.sh) || exit 2
    "$kit/scripts/pull-reports.sh" --roles --dest ~/tmp/agent/swing-logs exercise-analyzer || exit $?
    d=~/tmp/agent/swing-logs/phone
    ls -t "$d/logs" 2>/dev/null | head -5
    ls -t "$d/crashes" 2>/dev/null | head -3 | sed 's/^/crash report: /' || true
    echo "--- bug reports (newest last); each names its log file:"
    tail -5 "$d/bugs.jsonl" 2>/dev/null | jq -c '{reported_at, screen, note, log, clip: (.context.clip // .clip), exercise: (.context.exercise // .exercise), playhead: (.context.playhead // .playhead)}' || true

# MetricKit reports (Documents/crashes, pulled by pull-logs) do not need this.
# The phone's own crash reports (.ips) via libimobiledevice; needs the phone on USB and paired (`idevicepair pair`).
pull-crashes:
    mkdir -p ~/tmp/agent/swing-logs/ips
    cd ~/tmp/agent/swing-logs/ips && idevicecrashreport -k . && ls -t | grep -i exercise | head -5

# Resolve a MetricKit crash JSON's app frames against the last device build's dSYMs (BugKit's symbolicate.sh, by
# UUID: Debug builds make dSYMs for the stub and the debug dylib); system frames print as offsets, another build's
# frames say "(no dSYM)". PRODUCTS=<folder> for another build's dSYMs.
symbolicate file:
    kit=$(scripts/bugkit-path.sh) && "$kit/scripts/symbolicate.sh" {{file}} "${PRODUCTS:-Build/Build/Products/Debug-iphoneos}"

# Templates: Allocations, Leaks, Time Profiler, Core ML, Activity Monitor. Launch the app first; do the action
# (reopen the set) inside the window. Open the .trace in Instruments, or `xcrun xctrace export --input <trace>
# --toc` to list its tables.
# Instruments from the command line: attach to the running app on the phone for `seconds`, .trace under ~/tmp/agent/traces/.
trace-device template="Allocations" seconds="90": _phone
    mkdir -p ~/tmp/agent/traces
    xcrun xctrace record --template "{{template}}" --device {{device}} --attach ExerciseAnalyzer \
      --time-limit {{seconds}}s --output ~/tmp/agent/traces/$(date +%Y%m%d-%H%M%S)-{{template}}.trace
    ls -t ~/tmp/agent/traces | head -1

# Copy session logs from the simulator instead.
pull-logs-sim:
    mkdir -p ~/tmp/agent/swing-logs/sim
    cp -R "$(xcrun simctl get_app_container "{{sim}}" {{bundle}} data)/Documents/logs/." ~/tmp/agent/swing-logs/sim/
    ls -t ~/tmp/agent/swing-logs/sim | head -5

# Summarize a log: reps, phases, offline pass, errors.
log-summary file:
    @jq -c 'select(.type != "frame")' {{file}}
    @echo "frames: $(grep -c '"type":"frame"' {{file}})"

# Fallback for a bug-kit listener that is down: file each report from the pulled bugs.jsonl as a GitHub issue (skips
# ones already filed). The listener files them itself (docs/DEBUGGING.md); next to a live one this files them twice.
file-bugs:
    scripts/file-bugs.sh

# Capture README screenshots from the simulator build (docs/screenshots/), see docs/TESTING.md.
screenshots: build-sim
    bash scripts/own-sim.sh "{{sim}}" iPhone-17 -- bash scripts/screenshots.sh "{{sim}}" {{bundle}} {{sim_app}}

# Rung 1.5: run the pose model on a clip on the Mac and analyze it like the phone (no simulator).
# Usage: just analyze path/to/clip.mov [--exercise kettlebell-swing] [--fixture ExerciseCore/Tests/ExerciseCoreTests/Fixtures/name.json]
analyze clip *args:
    #!/usr/bin/env bash
    # A failed build must fail the recipe instead of running a stale posetrack (#51);
    # same capture-and-require pattern as build-device (ab4f1a5).
    set -uo pipefail
    out=$(cd ExerciseCore && swift build -c release --product posetrack 2>&1)
    echo "$out" | grep -E "error:|Build complete" || true
    echo "$out" | grep -q "Build complete" || exit 1
    ExerciseCore/.build/release/posetrack "{{clip}}" --model ExerciseAnalyzer/yolo26n-pose.mlpackage {{args}}

# Archive every pose track on the phone as a compact fixture (Fixtures/tracks/), see docs/TESTING.md.
pull-tracks: _phone
    scripts/pull-tracks.sh {{device}}

# Cross-check that the bug-kit listener is keeping up: reports on any paired iPhone or iPad with no issue yet, through
# BugKit's pull-reports.sh --check (exit 1 when there are any, 2 when the issue lookup failed). Not the trigger to
# file: the listener files, and `just bugs-monitor` tails its inbox while Igor tests.
bugs-check:
    scripts/bugs-check.sh

# The issues the bug-kit listener files for this app, one line each as they land, for a persistent Monitor (BugKit's
# inbox-monitor.sh, bug-kit #159): `filed …` per issue, `listener_stale` / `listener_missing` / `listener_error` when
# the listener isn't keeping up (a phone that is just away is not an error), and a re-arm replays what it missed.
bugs-monitor:
    @kit=$(scripts/bugkit-path.sh) && exec "$kit/scripts/inbox-monitor.sh" exercise-analyzer
