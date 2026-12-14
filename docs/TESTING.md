# Test architecture

The rule: every question is answered on the cheapest rung that can answer it, and a fix is not "done" until the
rung that can see it has seen it. The rungs are ordered by cost, and the split follows the code: the platform-free
analysis lives in the `ExerciseCore` package so it can run on the Mac; only what genuinely needs AVFoundation, a
camera, a display, or a wrist goes higher.

| Rung | What runs | Command | Time | Answers |
|---|---|---|---|---|
| 0 Lint | SwiftLint over the tree (`.swiftlint.yml`: smells, `force_unwrapping` on; layout and size rules off), swift-format's lint over the Swift files the branch touched (`.swift-format`: 2 spaces, 120 columns), `scripts/check-no-udids.sh` over the tracked files ([phone ids](#rung-3-phone)) | `just lint`, `just format` to fix layout | ~10 s | a new `!`, a `try!`, a duplicate import, an unattached doc comment, a committed device UDID; the gate's lint step runs it on every PR. SwiftLint prints no warnings since 2026-10-17 (the baseline was fixed), so any warning is new; the whole-tree reformat is its own future commit |
| 1 Host | Shell self-tests and `ExerciseCore` XCTest against stored pose tracks | `just test` | ~1 s | release scripts, detection, rep counts, phases, checkpoints, quality, crops, frame status, message types |
| 1.5 Mac model | `posetrack`: the pose model plus the analyzers on a clip; `scripts/model-trials/` for candidate models | `just analyze clip.mov`, `scripts/model-trials/*.py` | ~clip length ÷ 4 | what the phone would count for any clip on the Mac (AirDropped or sample); makes fixtures without the phone; whether a new model (a bell detector) works at all |
| 2 Simulator | the app, driven by env hooks, judged from its log | `just test-sim` | 5–8 min | loading, offline pose pass, analysis in the app, trim (`AVAssetExportSession`), player start, Recents |
| 2b Watch simulator | the watch app, one fixed status per state, judged by eye | `just watch-screens` | ~1 min | what every watch page and button looks like without a phone; which page shows is a host test (`WatchPageTests`, the #74 class) |
| [2c UI tests](#rung-2c-ui-tests) | the app on the simulator, driven by XCUITest | `just test-ui [class] [iterations]` | a few minutes | whether a control responds to a press while the HUD updates |
| 3 Phone | the app on the iPhone, a human at the gym | `just run-device` then `just pull-logs` | minutes + a person | Neural Engine speed, camera and recorder, HDR playback, Photos, the watch, everything visual |

## What kind of test goes where

| Change | Where it must be verified | How |
|---|---|---|
| Analyzer thresholds, phase logic, rep rules | Host | fixture count pinned in [`PoseTrackFixtures.swift`](../ExerciseCore/Tests/ExerciseCoreTests/PoseTrackFixtures.swift); trace via `TuningReports` |
| Exercise detector | Host | `DetectionTests`: every fixture must detect as its own exercise with confidence ≥ 75 |
| Skeleton geometry (angles, sides, uprightness) | Host | `SkeletonTests` with synthetic poses |
| Crop / me-view, rep span for trimming | Host | `RepCountTests.testRepSpanAndStableCropCoverTheSet` |
| Where the zoomed lifter sits in the picture (#98) | Host, then the simulator for the HUD around it | `ZoomTransformTests`; to see it, `ZoomPreviewReport` draws the zoomed picture at both gallery heights from a still, with the HUD's bands, in under a second: `cd ExerciseCore && ZOOM_PREVIEW_IMAGE=<set>/rep-1-top.jpg ZOOM_PREVIEW_CROP=0.43,0.21,0.50,0.60 ZOOM_PREVIEW_FRAME=1080x1920 ZOOM_PREVIEW_OUT=/tmp/zoom.png swift test --filter ZoomPreviewReport` (a stored set's rep stills are cut to its crop, so `ZOOM_PREVIEW_FRAME` places one in an empty frame; leave it out for a full-frame still) |
| How an offline pass ends (done, cancelled, interrupted, superseded, no model) and what it leaves: Cancel, retry, mode switch, the wrist's "Analyzing…" | Host | [`OfflinePassTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/OfflinePassTests.swift) |
| Which clips go to Photos by themselves (recordings yes, imports no, the backlog once approved), and the row each save writes | Host | [`PhotosExportPlanTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/PhotosExportPlanTests.swift) over `RecentSave.recording`, the camera's own row; the simulator's `photos_export` saves one clip through Photos |
| Which rows a device writes to the iCloud container and what the other device makes of them (owner, ledger, tombstones, the later change wins) | Host | [`SyncPlanTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/SyncPlanTests.swift), [`SyncMergeTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/SyncMergeTests.swift); `scripts/sync-smoke.sh` keeps the container read with real files on two simulators |
| In-frame status, watch messages | Host | [`FrameStatusTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/FrameStatusTests.swift) |
| Anything in `AnalysisPipeline` (re-analysis, shifting after a trim, runs of reps and their join, #83) | Host | `PoseTrackTests`, `RepCountTests`, `TrimRunsTests` |
| Offline pose pass, import, analysis wiring in the app | Simulator | `check <clip> <exercise> <reps>` in [`sim-smoke.sh`](../scripts/sim-smoke.sh) |
| Trim (export session, keyframe alignment, player start) | Simulator, then one phone trim on an HDR clip | `check_trim` in `sim-smoke.sh`; phone: tap Done after a recording, read `trim`/`display_frame` events |
| A HUD control that must take a tap while the HUD re-renders with every frame (the exercise menu, #394) | [Simulator UI test](#rung-2c-ui-tests) | [`ExerciseMenuTapUITests`](../ExerciseAnalyzerUITests/ExerciseMenuTapUITests.swift). Use the phone's `exercise_menu` log to check taps under camera frames |
| Player, overlay, HUD, gallery layout | Simulator screenshots, then phone | [`screenshots.sh`](../scripts/screenshots.sh) for the eye; the phone for HDR and real frames |
| What each camera command (Record, Preview, switch, zoom, Pause, Resume, Done, Cancel) does in each camera stage | Host | [`CameraCommandsTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/CameraCommandsTests.swift), every cell of `CameraCommands`; the phone only shows the actions happen |
| How many camera frames wait for the main thread, which are skipped, and the once-a-second skip count (#94) | Host | [`FrameBacklogTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/FrameBacklogTests.swift); the simulator has no camera, so that a stall no longer reaches the recording is phone-only: `live_frames_skipped` lines and no `capture_gap` with `OutOfBuffers` |
| Camera, recorder, camera switch, idle timer | Phone only | record a set, `just pull-logs`, check `camera_*`, `recording_partial`, `error` events |
| HDR washout, EDR, layer transforms | Phone only | `video_track` (`hdr`, `edr_headroom`) and `player_layer` events; the eye |
| Apple Watch companion | Phone + watch | `watch_session`, `watch_reachable`, `ui` events with `from: watch` |
| The watch's link to the phone: live, the 8 s stale limit, the 2 s wake grace, "Waiting for the phone…", "Not connected", "PHONE NOT ANSWERING" | Host | [`WatchLinkTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/WatchLinkTests.swift); the screenshot states fix a `WatchLink` too |
| Which watch page shows (picture, not connected, phone in the background, ready, no videos) | Host | [`WatchPageTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/WatchPageTests.swift): the #74 class (the picture gated on the phone app's state) fails here |
| Watch pages, buttons, readouts | Watch simulator | `just watch-screens`, compare each shot with the control inventory at the top of [`05-watch.md`](stories/05-watch.md) |
| Lock-screen / Control Center button | Phone only (the simulator has no lock-screen controls to press; the extension must at least build) | add the Exercise control, press it, `just pull-logs`, check `launch_control` (`action: live`) and the camera running |
| Audio never interrupted | Phone only | play music, record, listen |

Bugs in analysis are reproduced on the host first, never tuned on the phone: export the set as a fixture (below),
make the failing count fail in `swift test`, fix, then ship.

## Rung 1: host tests

Package: [`ExerciseCore`](../ExerciseCore). `cd ExerciseCore && swift test` runs the package tests. `just test`
runs the same. The release scripts (`just ota`, the App Store Connect key, the build-number stamp and the package's
bundle check) are BugKit's since 0.3.22 (bug-kit #160), and their self-tests run in bug-kit's CI.

**Fixtures** are compact pose tracks in
[`ExerciseCore/Tests/ExerciseCoreTests/Fixtures/`](../ExerciseCore/Tests/ExerciseCoreTests/Fixtures/):
`{version: 1, frames: [{time, imageSize: [w, h], box, pose: {xyn, conf}, bells}]}`, COCO-17 keypoints normalized to
the image; `bells` (optional) is every kettlebell the detector saw in the frame, `{box, conf, color: [r, g, b]}`,
from which the pipeline's tracker picks the one in play (#18). `just analyze <clip> --poses-from old.json
--fixture old.json` adds bells to an existing fixture without touching its verified poses. Each is registered in `Fixture.all` with the exercise, the expected rep count, and `humanVerified`
(Igor confirmed the count) versus a regression baseline (the count the analyzer produced when the fixture was cut).

**Archived tracks** (`just pull-tracks`, every set on the phone, under `Fixtures/tracks/`) are pinned, not verified:
`ArchivedTracks` detects each one's exercise and counts it, and `Fixtures/archived-counts.json` holds what the
analyzers said when pinned. A change that moves any of them fails the suite. When the move is intended, rerun with
`ARCHIVED_PIN_WRITE=1 swift test --filter ArchivedTracks` and name the moved tracks in the analysis note; a fresh
`just pull-tracks` needs the same rerun to pin the new sets.

To make a fixture from a set on the phone:

```bash
just pull-logs                      # find the Recents id in the log's recents_saved event
xcrun devicectl device copy from --device <udid> --domain-type appDataContainer \
  --domain-identifier com.idvorkin.exerciseanalyzer \
  --source Documents/recents/<id> --destination ~/tmp/agent/swing-logs/phone/Documents/recents/<id>
```

then convert `analysis.json` (AnalysisSnapshot v2: `frames[].pose.xyn/conf`, `frames[].box`) to the compact form
and drop it in `Fixtures/`. The snapshot holds every frame the offline pass produced, so the fixture is exactly what
the phone analyzed.

**Test classes** ([`ExerciseCoreTests.swift`](../ExerciseCore/Tests/ExerciseCoreTests/ExerciseCoreTests.swift)):

- `DetectionTests`: every fixture detects as its exercise; swing detection survives mirroring.
- `RepCountTests`: every fixture counts its reps, every rep has every phase position and a 0–100 score; swing
  counts and lockout angles match when mirrored; rep span and stable crop cover the 9-rep clip.
- `SkeletonTests`: spine/arm/knee angle math on synthetic poses.
- `PoseTrackTests`: nearest-frame lookup and shifting after a trim.
- `FrameStatusTests`: in frame / clipped edges / coverage and the watch message round trip.

**Tuning reports** ([`TuningReports.swift`](../ExerciseCore/Tests/ExerciseCoreTests/TuningReports.swift)) are not
assertions, and `just test` skips them (they were 38 of the run's 49 s); `just reports` runs them all, or
`swift test --filter TuningReports/<name>` one. They print, per fixture, every phase transition an analyzer took (its
`trace` hook), each rep's checkpoint times and quality, raw per-second signals, and the count under alternative
thresholds. This is how an analyzer gets tuned against a bad set, and how a "why did it count that" question gets
answered with numbers instead of theories.

**SwiftPM caps a test's stdout**: a long report is cut off silently, mid-line. Keep a report to a summary table (a
few dozen lines), `fflush(stdout)` after it, and write long traces to a file under `~/tmp/agent/`.

### Off the Mac: `just test-linux`

On a Linux box, with no Xcode, `just test-linux` runs `just test`'s suites under Linux Swift, then cross-builds the
package and its tests for arm64 macOS, iOS and the iOS simulator with a Darwin Swift SDK (xtool's): compiled, never
run. It is not a rung of its own: it lets an agent off the Mac catch an analyzer, detector or type slip in
`ExerciseCore`, and the Mac's `just test` still decides. All of the Mac's tests run on Linux except the 5 bell-detector parse tests. It needs a Swift 6 Linux
toolchain; without a `darwin` Swift SDK the cross-build says it was skipped. The script's header lists the settings
for a toolchain that is not on `PATH`.

What needs an Apple framework is under `#if canImport`, and so are its tests. Left out on Linux: the bell detector
and its 5 parse tests (Core ML, Vision), the bell colour sampler (CoreVideo pixel buffers), and the Mac tool
`posetrack`, which the manifest drops on a Linux host. Linux gets a stand-in for the two Apple types the portable code
names (`Platform/LinuxStandIns.swift`): an empty `CGImage` (the analyzers only carry a rep's still along) and
ModelLease's lock over `NSLock`.

## Rung 1.5: the model on the Mac

[`ExerciseCore/Sources/posetrack/main.swift`](../ExerciseCore/Sources/posetrack/main.swift) is a macOS executable
in the package: `just analyze <clip> [--exercise kind] [--fixture out.json]` (`ExerciseCore/.build/release/posetrack
--help` lists every flag; the flags are swift-argument-parser's, so a mistyped one is an error, not a silent
default). It reads the clip through the same
rotation-applying video composition as the app, letterboxes with Vision's `scaleFit` like the SDK, maps the
end2end output back with the SDK's letterbox math, and runs the detector and analyzers from `ExerciseCore`. On an
M4 it runs at 130 fps or more (the simulator does 20). Poses match the phone's to a few pixels (3 px mean on the 4-rep sample), so `--fixture`
writes a host-test fixture from any clip: this is how a clip that only exists on the Mac (AirDrop, a sample) gets
into rung 1. The model comes from `just model` (`ExerciseAnalyzer/yolo26n-pose.mlpackage`, gitignored) and is
compiled once into `~/tmp/agent/skill/posetrack/`.

### Model trials (rung 1.5 too)

Any question about a *different* model (a detector for the bell, a bigger pose model, a new export) is answered on
the Mac with Core ML before anything touches the app: export the candidate to `.mlpackage` the way the phone
would run it, run it over the sample clips, and measure against the pose fixtures for the same clips. Scripts live
in [`scripts/model-trials/`](../scripts/model-trials/) as uv scripts (inline dependencies, no shebang: run them
with `uv run`, never `python3`, which skips the dependency resolution):

```bash
uv run scripts/model-trials/export_bell_detector.py world      # YOLO-World with the class "kettlebell" → Core ML
uv run scripts/model-trials/bell_trial.py yolov8s-worldv2.mlpackage \
  ~/tmp/agent/swing-samples/swing-sample-4reps.mp4:ExerciseCore/Tests/ExerciseCoreTests/Fixtures/swing-4reps.json ...
```

A trial reports detection rate, confidence, inference time on the Mac, and, with a fixture, how far the box sits
from the nearest wrist; the numbers and the verdict go into `docs/analysis/` (the detector's file) before any app
work starts. The phone's Neural Engine timing is a separate measurement (the `offline_pass` event's
`avg_infer_ms`): the Mac says whether a model works, the phone says what it costs.

**Tracker questions run on fixtures, not video.** `swift test --filter TuningReports/testBellTrackerHeldPerFixture`
replays the stored sightings through the real tracker in a second and prints, per fixture, how often the detector
saw a bell at the hands, how often the tracker held one there, the same inside detected reps, and how the lost
frames class. A fixture for a new detector package comes from `posetrack <clip> --bell-model <pkg> --bell-conf 0.05
--fixture <out.json>` (a low floor so the replay can sweep floors), with `--poses-from <old fixture>` to keep the
poses and the rep counts; `BELL_LAB_FIXTURES=<dir>` points the report at a directory of such files.

**The proxy lies; look at frames.** "A bell within 0.2 of a wrist" also scores a rack bell behind the hands and a
ski-erg wheel, which is how a rule once showed +15 % that was all wheel (docs/analysis/kettlebell-detector.md,
2026-09-13). Before trusting any tracker gain, cut sampled frames with the tracker's bell drawn in and grade them:

```bash
cd ExerciseCore && BELL_LAB_DOTS=1 swift test --filter TuningReports/testBellTrackerHeldPerFixture | grep ^DOT > /tmp/dots.txt
scripts/model-trials/cut-dot-frames.sh /tmp/dots.txt swing-1h-10reps ~/tmp/agent/swing-samples/igor-1h-swing.mp4 25 /tmp/gt
scripts/model-trials/grade-dots.sh /tmp/gt          # Muse grades every frame headless, six at a time → labels-muse.csv
```

The grader is Igor's Muse Code contributor model (`muse exec --image`): it can look at images, it is cheap, and it
grades a frame in about fifteen seconds; the rubric is `grade-dots-rubric.txt`. It prints per clip the frames with a
bell in the hands, how many had the circle on it (recall) and how many circles sat on something else (false holds).
A human spot-check of a few frames stays worthwhile; Muse's notes column says what it saw.

## Rung 2: simulator smoke

[`scripts/sim-smoke.sh`](../scripts/sim-smoke.sh), run by `just test-sim` after `just build-sim`.

**The simulators are shared with the other apps by lock** (ea-0gr; bug-kit's rule, its `docs/ops/simulators.md`).
It replaced "one simulator on this Mac at a time" (Igor, 2026-10-11), which waited for a Mac with nothing booted:
Context Grabber keeps one simulator booted per build lane by design, so that wait never ended and the checks never
ran. Now this repo uses only its own simulators, `exercise-analyzer-iphone` and `exercise-analyzer-watch`, made on
first use by `scripts/own-sim.sh` (the old default, "iPhone 17", is Context Grabber's lane-1 simulator; `SIM=` and
`WATCH_SIM=` still pick another). `just test-sim`, `just watch-screens` and `just screenshots` run their check through
it, which runs BugKit's `with-simulator.sh`: the simulator's lock is held for the whole check, it boots only when the
Mac's booted count is under its cap (one per 12 GB, at most four, or `BUILD_LANES`), shutting down an idle simulator
of another run to make room but never one another run holds, and it is shut down after, failed runs included; exit 75
means no room for 20 minutes (`SIM_WAIT`). The Retry check's paired watch and phone are two simulators. The
no-mistakes test agent boots nothing (`test.instructions` in `.no-mistakes.yaml` keeps it on the host rung and has it
list what only a simulator or the phone can show): those live checks are run once by the driving session in its
build turn and recorded in the PR body, so the pipeline never competes for the simulator.

Each check waits for its event in a new launch log, so a slow startup cannot reuse the preceding clip's result.
The trim check reads the trimmed file itself with ffprobe (below), not the player's frame events.

A fresh checkout or worktree needs `just model` before any app build: the `.mlpackage` binaries are gitignored
downloads. Without the pose model a device build fails (story 089, `scripts/check-pose-model.sh`). A simulator build
still succeeds, but the app launches with no predictor: one `model_missing` event, then silence until every check
times out (2026-09-13).

`just run-sim [clip]` builds, installs and launches the app on the simulator for a look by hand (the clip, if
given, loads through `SWING_VIDEO`); it holds the simulator through `own-sim.sh` until Enter, then shuts it down.
Smoke scripts drive the app through **launch hooks**. `simctl` passes them as `SIMCTL_CHILD_<name>`.

| Hook | Effect |
|---|---|
| `SWING_VIDEO=/path.mp4` | load the clip on launch (waits for the model) |
| `SWING_AUTO_TRIM=1` | trim to the rep span right after the first analysis |
| `SWING_UNDO_TRIM=1` | undo that trim 3 s later (with `SWING_AUTO_TRIM`) |
| `SWING_CANCEL_ANALYSIS=1` | cancel the offline pass one second in |
| `SWING_CANCEL_ANALYSIS=reopen` | cancel one second in and reopen the clip at once, while the cancelled worker holds the models half a second past the cancel (a slow last frame); `ONLY=cancel just test-sim` asserts the new pass logged `model_wait` (who pass) after the cancel and was the only pass to finish (#147) |
| `SWING_CLIP_SWITCH=render\|mode\|photos\|trim` | simulator-only: suspend A at its render, mode replay, Photos-save or trim completion; open stored B (zero reps), then release A. The Photos case returns a fake identifier without library access. `ONLY=clip_switch just test-sim` asserts B's analysis, local video and entry survive and A neither saves nor starts playback; `clip_switch_begin`, `clip_switch_release`, `clip_switch_checked` mark the boundaries |
| `SWING_INTERRUPT_READER=<frame>` | fail the first pass at that frame with `readerFailed("Operation Interrupted")`, like a backgrounded decoder (#57). By hand only since the rule moved to `OfflinePassTests` |
| `SWING_MODE=<exercise\|auto>` | switch exercise 2 s after an interrupted pass, so a mode switch re-runs the clip (#57); launch-only, persists no default, and every smoke check resets the mode default first. By hand only, with the hook above |
| `SWING_OPEN_RECENT=1` | reopen the newest Recents entry |
| `SWING_OPEN_RECENT=<A>,<B>` | `1,2` for the two newest: open A as a tap does, play 4 s, leave by "‹", open B as a tap does, in one launch (`hook_second_open` marks the second). `ONLY=second_open just test-sim` asks that the player's `hud_reps` showed B's set and count: on iOS 27 a pushed player that did not observe the session kept A's HUD over B's video (2026-10-18) |
| `SWING_CLIP_MISSING=<id>` | opens that set as if its clip were gone after the player was pushed (a Photos clip no longer there). With `SWING_OPEN_RECENT=1,2`, `ONLY=clip_missing just test-sim` asks that `clip_not_here` says the player left: it kept the previous set on screen (#303) |
| `SWING_BUG=text` | BugKit's launch hook: save a bug report 2 s after launch; `first\|second` saves two from the one picture, as "Log it and another" does (#212), and the `bug_again` smoke check reads both lines of bugs.jsonl for the id, the screenshot, `frame.jpg` among `files`, the typed context and two distinct folders |
| `SWING_SHAKE_AFTER=8` | BugKit's launch hook: open the report sheet 8 s after launch, for a screenshot of its buttons (#212) |
| `SWING_FRAME_TICK=30` | With a positive rate in a simulator build, launch opens the empty player's HUD. While the session has no source and no active clip operation, it publishes synthetic frames at the requested rate and increments the count by one per frame. A clip operation or camera source ends the feed and clears the last synthetic frame at once, so a set opened afterwards (a Photos set still downloading, a clip waiting for the model) never shows the made-up count or an empty pose (ea-xvk). See [rung 2c](#rung-2c-ui-tests) |
| `SWING_SHOW_GALLERY=1` | open the rep gallery sheet on launch (gallery screenshots, #61) |
| `SWING_SETTINGS=1` | open Settings (the gear on Workouts) on launch, for a screenshot of its switches and the Larry status line (story 088) |
| `SWING_PLATES=safety-squat:45,45,10` | open the plates sheet on that bar and those plates per side at launch, no set needed (its Use saves nothing), for a screenshot of the "−" buttons, "Empty bar" and a full side (083, #387) |
| `SWING_HAND_SET=split-squat` | open "Add a set" on that exercise at launch, its weight row on the exercise's last weight, no workout needed (its Save adds nothing), for a screenshot of the weight picker under the reps: the plates inline for an exercise whose last weight (else starting weight) is plates, the bells otherwise, with the "Bells instead" / "Plates instead" link (083, #388, #380) |
| (default `photosExportApproved`) | not an env hook: the `photos_export` smoke check grants the simulator's Photos access (`simctl privacy grant photos`) and, with the app terminated, sets this key with `plutil` in the app's own plist (`$(simctl get_app_container <sim> <bundle> data)/Library/Preferences/<bundle>.plist`, created if missing; a `simctl spawn defaults write` never changes a key the app already persisted), then restarts the simulator's cfprefsd, which otherwise keeps serving the cached domain without the edit, and, the app still terminated, sets `recordedHere` on the newest in-app set in `recents/index.json` (the sample clips were opened, so they are imports, which stay in the app since #229; the simulator has no camera to make a recording), so the launch saves that one clip into the simulator's Photos, in the "Exercise Analyzer" album, leaves every import in the app (story 070, step 3), and the next launch reopens the newest set from there; the key is removed from that plist after, cfprefsd restarted again. Which sets are due is decided on the host: `PhotosExportPlanTests` over the row the camera saves (`RecentSave.recording`) |
| `SWING_LANDSCAPE=1` | turn the screen to landscape on launch (the iPad split, #53; there is no Simulator.app to rotate it). iPadOS's windowed mode refuses it (`ui landscape_failed`): build with `INFOPLIST_KEY_UIRequiresFullScreen=YES` on the `xcodebuild` line for the check, never in the project. The screenshot comes out sideways |
| `SWING_SYNC_DIR=<path>` | a plain folder stands in for the app's iCloud container (story 070; the simulator has no iCloud account): the app mirrors every set and workout into `<path>/Documents/sets/<id>/` and `workouts/`, logging `sync_container` then `sync_mirrored`; a second simulator (an iPad) launched with the same path reads it every 5 s and logs `sync_read` with the sets added and the files copied (step 2); each simulator has its own `syncDeviceID`, so neither rewrites the other's rows. `scripts/sync-smoke.sh "iPhone 17 sync" "iPad mini (A17 Pro)" <bundle> <app>` runs the whole exchange on a fresh folder (the phone simulator is a dedicated one, `xcrun simctl create "iPhone 17 sync" "iPhone 17"` once, never `exercise-analyzer-iphone`, which a `just test-sim` may be holding at the same time; a phone with no sets analyzes one sample clip first; the iPad app is reinstalled empty): the phone mirrors and the iPad reads (`sync_read`) with the files (steps 1 and 2; clips need real devices). Edits and deletes both ways (step 4: a bell weight set on the iPad reaches the phone and the set becomes the iPad's, a set deleted on the iPad goes from the phone by its tombstone) are host tests, `SyncPlanTests` trading rows between two devices through `SyncPlan` and `SyncMerge` |
| `SWING_SHOW_SEEK_CONTROLS=1` | raise the frame-step stacks 4 s after launch, as a middle hold would, for a screenshot (030) |
| `SWING_BELLS=1` | run the bell detector in the offline pass (off by default since 2026-09-12; the `bellDetector` default does the same) |
| `SWING_LIVE_BELLS=1` | with `SWING_BELLS=1`: bells while recording too (#69; the `liveBells` default does the same) |
| `SWING_DEBUG_RUN=1` | start an instrumented run once the launch refresh is done: every stored set through the models with the detector on, `debug_run` start/end in the log (`scripts/sim-debug-run.sh` drives it) |
| `SWING_WORKOUTS_FOLDED=1` | every day without a workout starts folded (a workout day never folds, #163), so the folded headers' "8×8 [swing]" chips (#129) and the workout days' lines are on the first screen |
| `SWING_WORKOUTS_FILTER_OPEN=1` | the drawings row under the From Photos line starts open, as after a tap on the filter button (#282) |
| `SWING_HEART_RATE=1` | give the loaded clip a made-up heart rate (118 → 150 over 30 s, a reading every 5 s) so the HUD's ♥ chip shows; the simulator has no Health data (051) |
| `SWING_OPEN_WORKOUT=1` | push the newest stored workout's page over the log at launch (053); `=set` goes on to open the workout's first set 2 s later, as a tap on its row would, which puts "‹ Workout" on the playback screen. The simulator has no Health: seed `Documents/workouts.json` with a workout that covers some stored sets and `Documents/workouts/<id>/heartrate.json` (`{"samples":[{"at": <seconds since 1970>, "bpm": 120}, …]}`) in the app's data container; index dates are seconds since 2001 |
| `SWING_TRIM_SHEET=1` | with `SWING_OPEN_WORKOUT=1` on a seeded workout of this device two minutes or longer: open Trim end 2 s after the page opens, for a screenshot of its scrubber and time-from-start readout (#431, story 078); `=48` opens the scrubber at minute 48, as a drag there would. Nothing is saved |
| `SWING_WORKOUT_EVOLVE=1` | simulator-only, with `SWING_LIVE_WORKOUT=2`: the open page receives one in-memory 8-rep set immediately and a second 1 s later, then ends the workout 2 s after that through the mirror's save path. `ONLY=live_workout just test-sim` checks the hand-over only: `workout_page` goes from 1 to 2 sets / 16 reps live, Health is asked again for the saved workout, and the saved page retains both sets. Counts are host tests (`WorkoutTimelineTests`, `WorkoutJoinTests`); the live clock and window growing is no longer asserted anywhere (it took 25 s of wall clock). No video or analysis is seeded. The same check then relaunches with `SWING_DELETE_WORKOUT=confirm` and checks the saved row is deleted (`delete_workout`) |
| `SWING_DELETE_WORKOUT=confirm` | delete the newest ended workout at launch, as a confirmed "Delete workout…" long-press would (065). `workout_deleted` logs the rows gone; the simulator skips Health (no watch records, and its permission sheet would wait for a tap) |
| `SWING_BACK_TO_WORKOUT=1` | with `SWING_OPEN_RECENT=<id of a set inside a seeded workout>`: 4 s after the set opens, do what a tap on "‹ Workout" does (#99). The log then has `ui back_to_workout` with `from_page: false` and a `workout_page`; `ui back_to_workout_missing` means the set has no workout and the button is not there |
| `SWING_WORKOUT_BAR_TAP=0.58` | with `SWING_OPEN_WORKOUT=1`: 3 s after the workout's page opens, tap its chart that share of the way across the window on screen (#101). The log then has `ui workout_bar_tap` with `hit` and `window_s` and, on a hit, `recents_open` with the set's id (the seeded workout's sets sit at 0.32, 0.56 and 0.81); a tap near a typed set's mark logs `editing: true` and opens its "Set exercise and reps" sheet; a tap that hits nothing logs `adding: true` and opens "Add a set at …" (#178), unless it lands past the workout's end (`adding: false`, nothing opens) |
| `SWING_WORKOUT_ADD_SAVE=1` | with `SWING_WORKOUT_BAR_TAP` on empty chart: 1.5 s after the tap, Save on the add sheet it opened, as drafted; the log then has `set_by_hand` with `where: workout_chart`. `just test-sim` runs it as `add_from_chart` over the live check's saved workout, and checks `workout_page` then counts one set more |
| `SWING_WORKOUT_ZOOM=3` | with `SWING_OPEN_WORKOUT=1`: 2 s after the page opens, narrow the chart to a third of the workout around the moment 80 % through it, as a pinch would (#125); `ui workout_zoom` logs `window_s`, `whole_s`, `start_s` and what the chart's proxy reads at the plot's edges (`plot_start_s`, `plot_end_s`, `plot_w`), which must equal the window. With `SWING_WORKOUT_BAR_TAP=0.12` the tap then lands 12 % into that window: the middle seeded set opens, where unzoomed 0.12 hits nothing |
| `SWING_WORKOUT_PAN=100` | after `SWING_WORKOUT_ZOOM`: drag the zoomed window 100 pt to the right (earlier) as a swipe would (#128); `ui workout_pan` logs `window_s` and `start_s`. `SWING_WORKOUT_ZOOM=3 SWING_WORKOUT_PAN=100 SWING_WORKOUT_BAR_TAP=0.35` opens the middle seeded set (the window 271–477 s of 620), where the same tap without the pan hits nothing. The hooks run in the chart overlay's `onChange`, never in its `.task`: a closure the task keeps holds the proxy of the render it started in, and that proxy's scale is the whole workout however far the window has moved (it once read a 330–536 s window as 0–620 s) |
| `SWING_LIVE_WORKOUT=30` | pretend a workout on the wrist began 30 minutes ago (the simulator has no watch, #123): the app opens on its page (`ui open_live_workout`, then `workout_page` with `live: true`); with `SWING_OPEN_RECENT=<id> SWING_BACK_TO_WORKOUT=1` and enough minutes to cover the set, the set's "‹" opens that page |
| `SWING_LIVE_LEVELS=40:5,300:8` | with `SWING_LIVE_WORKOUT`: the seeded workout is an elliptical whose intensity the wrist set to 5 at 40 s in and 8 at 300 s (097, #420); the chart shows a labelled mark at each. With `SWING_WORKOUT_EVOLVE=1` the workout ends and is saved with them (`workout_saved` `levels`), and a change within 5 s of that end is no mark |
| `SWING_SHARE=1` | with `SWING_VIDEO`: once the clip is analyzed, do what the share button does, so the share sheet is up for a screenshot (#162); the log has `share` with bytes and copy_ms |
| `SWING_SET_BELL_KG=24` | with `SWING_OPEN_RECENT=<id>`: 4 s after the set opens, save that weight on it as a tap in "The bell's weight" would (066); the log has `set_bell_kg`. `=sheet` opens the picker instead, for a screenshot; `=bar:safety-squat:45` (a bar and its plates per side, comma-separated) saves plates and then opens the sheet on them (083). Then `SWING_OPEN_RECENT=<a later set of the same exercise and workout> SWING_BACK_TO_WORKOUT=1` shows the page carrying it, dimmer, and the load |
| `SWING_DELETE_SET=prompt` | with `SWING_OPEN_RECENT=1`: 4 s after the set opens, do what "Delete set…" under "⋯" does, so the "delete?" dialog is up for a screenshot (#111); `=confirm` does what its red button does instead: the log has `set_deleted`, and the set's folder and index row are gone |
| `SWING_COCKPIT_URL=http://127.0.0.1:8778` | where "Send workouts to Larry" posts its `workout_event`s (story 084) instead of Larry's Cockpit, for a local test server; a simulator without it sends nothing at all, even with the switch on (ea-d8k). Settings › Updates reads its builds from it too (story 095); without it, Updates reads the Info.plist's `BugKitCockpitURL`, in a simulator as well. The automatic new-build banner (story 103) checks it too; a simulator without it checks no Cockpit and shows no banner |
| `SWING_TRACE_URL=http://127.0.0.1:4318/v1/traces` | where the live camera's frame-time windows go (story 102), for a local OTLP collector; a simulator without it traces nothing, whatever Settings › Tracing says. On a phone it overrides the saved address and the Cockpit's default (port 8318) for that launch |
| `SWING_OPEN_URL=exerciseanalyzer://live-heart-rate/start?kind=call` | takes a link at launch as if another app opened it (story 092), logged as `open_url` with `hook: true`. `simctl openurl` waits for confirmation at iOS's *Open in "Exercise Analyzer"?* alert. The simulator has no watch, so a start logs `live_hr_launch` with `ok: false` and goes back by `x-error`, and an end with no light session logs `live_hr_end` with "No live heart rate is running" |
| `SWING_PHOTOS_ACCESS=1` | ask for Photos access when the gallery opens (the simulator cannot be granted Photos access from the command line on iOS 26, so this dialog needs a hand) |

Results are read from the **session log** (`Documents/logs/*.jsonl` in the app container), not the screen. The
simulator runs the pose model on the CPU at roughly 20 fps, a tenth of the phone, so the script waits for the
`analyzed` or `trim` event (`wait_for`) instead of sleeping a fixed time. `ONLY=trim just test-sim` runs one check.

Checks today: one clip must detect and count (4 swings), which proves the app wires the model, the detector and the
analyzer together; every exercise's detection and count, pistols and Bulgarian among them, are pinned on the host
(`DetectionTests`, `RepCountTests` over `Fixture.all`), and the model's own output on the Mac (rung 1.5). The trim check auto-trims the
one-hand swing clip (10 reps since the first swing counts, #148) and asserts a lossless passthrough cut that starts on a keyframe within 1.5 s of the requested start and
a trimmed file whose first keyframe at or after time zero is within 0.2 s of it (ffprobe packets; ea-7sx: the
player's first tick lands late under load). That keyframe is where AVPlayer starts. The first *decodable* frame is
no oracle: AVFoundation's passthrough export keeps the earlier keyframe as discarded edit-list pre-roll and ffmpeg
decodes through it, so it reads 0 even on a bad cut. Measured 2026-10-25 on AVAssetExportSession passthrough cuts
of `igor-1h-swing` (the oracle against AVPlayer's first frame): mid-GOP from 3 s, the #13 bug, 5.333 vs 5.333 s
(FAIL); from the keyframe's decode time 0.067 vs 0.067 s; from 0, 0 vs 0. What Cancel and a failed pass leave behind (paused or playing, Cancel shown,
retry offered, a mode switch re-reading or re-running, the wrist's "Analyzing…" ended) is ExerciseCore's
`OfflinePass`, asserted on the host by `OfflinePassTests`, one test per exit; the simulator keeps only
`cancel_reopen`, where a real worker holds the models past the cancel (#147). Four `clip_switch` checks force late foreground completions after another
stored set opens, including a simulated Photos response; real Photos permission/replacement/undo remains a
phone check.

Sample clips live outside the repo in `~/tmp/agent/swing-samples/` (`$SAMPLES`); sources are listed in the README.

**Screenshots** for the README come from the same machinery:
[`scripts/screenshots.sh`](../scripts/screenshots.sh) presets view modes through user defaults (`overlayMode`,
`meView`, `galleryHeight`; the workout page's grouping is `workoutPageGrouped`), launches each clip, waits for
`analyzed`, and captures with `simctl io screenshot`.

Simulator names are not unique: every Xcode update leaves the previous runtime's "iPhone 17" behind, and
`simctl` by name can boot one device and launch on another. The scripts (`sim-smoke.sh`, `screenshots.sh`,
`sim-debug-run.sh`, `watch-screens.sh`) resolve the name through `scripts/sim-udid.sh` (the newest available
runtime) before touching the device; pass a UDID to skip it. The justfile's own `pull-logs-sim` hands the name
straight to `simctl`, so give it a UDID (`SIM=<udid> just pull-logs-sim`) when two runtimes share it.
`sim-debug-run.sh` never boots: run it under `scripts/own-sim.sh <name> iPhone-17 -- …` like the recipes.

## Rung 2b: the watch simulator

Every watch change runs [`scripts/watch-screens.sh`](../scripts/watch-screens.sh) (`just watch-screens`,
after `just build-sim`): it finds the watch app inside the phone build, installs it on the watch simulator
once the simulator has finished booting (`simctl bootstatus -b`; on a cold boot the first states used to be
shot on the Apple-logo boot screen and pass, ea-cj5), and relaunches it once per state with `WATCH_STATE`
naming a fixed status (`SIMCTL_CHILD_WATCH_STATE`, the same launch-hook pattern as rung 2) — no phone, no pairing, no taps. Each state sleeps 3 s for first render,
then screenshots to `~/tmp/agent/sim/watch-<state>.png`. The twenty-one shots are compared by eye against the
control inventory at the top of [`05-watch.md`](stories/05-watch.md); a missing button is a failed rung. This
was the rung that would have caught #74 (the picture page gated on the phone being active): three watch changes
shipped on green builds and nobody saw a watch screen. Which page shows is now `WatchPage.of` in ExerciseCore,
and `WatchPageTests` fails on that class of bug in a second; the screenshots keep the layout, the buttons and
the words.

The watch checks drive the Retry button (#189) with a launch hook. `WATCH_RETRY=<seconds>`
(`SIMCTL_CHILD_WATCH_RETRY=3 xcrun simctl launch <watch> com.idvorkin.exerciseanalyzer.watchkitapp`, without
`WATCH_STATE`) calls `PhoneLink.retry()` that many seconds after launch, as a tap on Retry would. This one
needs the paired simulators, with both apps installed: WatchConnectivity carries messages between them, so the
phone simulator's session log shows the retry's `watch_scene` and `ui action:status from:watch` lines about a
second apart, and a watch screenshot shows the button reading "Trying…", then "Retry" again and the watch live.
A lost phone is staged only with `simctl shutdown` on the phone simulator: `simctl terminate` on the phone app
does not lose it, because the watch's messages relaunch the app in the background (`app_state: 2`), it
answers, and the watch shows the backgrounded page. With the phone simulator down, the watch's own system log
(`xcrun simctl spawn <watch> log show`, the app's `com.apple.wcd` lines) shows the queued `transferUserInfo`
and the once-a-second sends failing as not reachable.

The queued road is phone-only: no `transferUserInfo` payload from the watch reaches the phone app between the
simulators (no `watch_retry`, no `watch_retry_answered`, no `watch_<log>` line of any kind, measured 2026-10-04
with the phone app in front, terminated, and brought back). `watch_retry` and `watch_retry_answered` via
`queued` need the real phone and watch (`just run-device`, Retry on the wrist with the phone out of range, then
`just pull-logs`). The workout road is not reachable either (the simulator has no watch workout).

## Rung 2c: UI tests

`ExerciseAnalyzerUITests` is listed only in the app scheme's Testables. Regular simulator and device builds
skip the target. `just test-ui [class] [iterations]` prepares `exercise-analyzer-iphone` by default, runs
`build-for-testing`, then runs `test-without-building` under the simulator lock through `own-sim.sh`. The build
log is `Build/build-ui.log` and the test log is `Build/test-ui.log`. Omit both arguments to run the suite once.
It refuses an iteration count that is not a positive whole number before building anything (`five` once ran a
single pass and reported success), and it fails when no test ran, so a misspelled class can never pass by
selecting nothing (ea-b5h).

The exercise menu regression test (#394, ea-uwf) launches with `SWING_FRAME_TICK=30` and `-exerciseMode auto`.
It checks that `hud_count` changes before and after a 0.3 s press on the Pistol Squat row and checks that the
menu label becomes `Exercise: Pistol Squat`. The test registers teardown before the press so cleanup runs even
if a later assertion fails. Teardown picks Auto through the menu to restore the saved mode and checks the
menu's accessibility value. An external `defaults delete` does not reach the app's cached defaults.

On 2026-12-10, the original regression test passed 5 of 5 runs with the #395 menu (16–21 s each) on
`exercise-analyzer-iphone` (iOS 27.2). With the pre-#395 menu restored inline in the HUD, the selection
assertion failed in all 4 completed runs and a fifth ended in a test-runner restart. The open menu kept the
app from going idle, so each step waited out its 60 s limit (140–200 s per run), and the row had no hit point.
A bare `tap()` landed once in three runs on the inline menu. These runs preceded the frame hook and teardown revisions.

## Rung 3: phone

`just run-device` builds with automatic signing (the sandbox must be off for provisioning), installs with
`devicectl`, and launches (fails harmlessly if the phone is locked). Then a person uses the app, and
`just pull-logs` brings back the logs and bug reports.

The phone recipes (`build-device`, `run-device`, `trace-device`, `pull-tracks`) find the phone by its hardware UDID:
`DEVICE=<udid>`, else the untracked `scripts/phone-udid.local` (this checkout's, else the main checkout's, so a
treehouse slot needs no copy). `xcrun devicectl list devices` shows the id. Without either, a recipe stops before
building and says how to name the phone. The repo is public, so the id is never committed (Igor, 2026-12-14): `just
lint` fails a branch that commits a device UDID (8 hex digits, a dash, 16 hex digits). The id was in the committed
`scripts/phone-udid` until then. Old commits keep it, because the history is not rewritten.

For publishing and installing over the air, see [story 089](stories/06-feedback.md#user-story-089).

What only the phone can show: the Neural Engine (offline pass at 100–190 fps), the camera path
(`CameraSource`, `FrameRecorder`, camera switch, idle timer), HDR playback (`video_track.hdr`,
`edr_headroom`; never transform or clip an `AVPlayerLayer` ancestor), Photos in-place import, audio mixing, and the
watch.

The watch face complication is verified only by looking at it: no simulator, no log line can show what the
face renders. Record from the watch, lower the wrist, raise it: REC, a ticking timer and the count; Done: the
final count within seconds. `watch_face` in the log proves the mirror writes behind it, not the pixels.

**Log before theorizing.** When a phone symptom is unexplained, the first change is a log event, not a fix. The
log carries per-frame metrics, every phase transition, reps, detection reasons, seeks (which control asked, player
time before and after), trims (requested and aligned start, passthrough or re-encode), camera events, watch
session state, and bug reports. `just log-summary <file>` prints everything except per-frame events.

## Bug flow

Shake the phone → `bug_report` event + `Documents/bugs.jsonl` → the bug-kit listener (always on, every five
minutes) files each new report as a GitHub issue once (marker `<!-- bug:<reported_at> -->`) and appends a line to
`~/tmp/agent/bugs/inbox.jsonl`, which `just bugs-monitor` tails → analysis and evidence go on the issue as a
comment → one commit per issue, verified on the right rung → the issue closes when the fix merges to main, with a
comment naming the merge commit and any device check still pending as "to verify on device".
