# Reporting problems

Getting a wrong count in front of the developer with the evidence attached.

Part of the [user stories](README.md); persona, format and the Status vocabulary are described there.

---

### User Story 022:

- **Summary:** Report a problem in five seconds with the evidence attached
- **Status:** implemented in [adc537a](https://github.com/idvorkin/exercise-analyzer/commit/adc537a), [d92c62f](https://github.com/idvorkin/exercise-analyzer/commit/d92c62f); verified on the phone (every issue from #25 on came through it); "Log it and another" (#212) in [8a40d31](https://github.com/idvorkin/exercise-analyzer/commit/8a40d31) (PR #213), verified on the simulator (`bug_again` smoke check: two reports from one capture, both with screenshot and frame; the sheet screenshotted on the iPhone 17 and iPad mini simulators), not on the phone yet; the shake, the sheet and the report's files come from [BugKit](https://github.com/idvorkin/bug-kit) since [a87acbb](https://github.com/idvorkin/exercise-analyzer/commit/a87acbb) (this app keeps its hooks: the screen, the context with numbers as numbers, the frame; a locked append and a folder per report, an `id` and the build's commit on every line), verified by build and the `bug_again` smoke check, and by the phone's first two reports on 2026-10-10 (#249, #250: screen, build, commit, device and context on both lines); dictation on (#250) in [ff2cbbf](https://github.com/idvorkin/exercise-analyzer/commit/ff2cbbf), verified on the phone 2026-10-11 (#259's note was spoken: `dictation_start` on-device, `dictation_stop` by tap, the words in the report; #250 closed); filed by the always-on bug-kit listener since 2026-10-11 (this repo: docs and scripts/bugs-monitor.sh in [725d54c](https://github.com/idvorkin/exercise-analyzer/commit/725d54c); the listener is bug-kit's code; a re-arm replays what was filed while no monitor ran in [d769a61](https://github.com/idvorkin/exercise-analyzer/commit/d769a61), tested by hand on a scratch inbox; since BugKit 0.4.1, in [6ddd98e](https://github.com/idvorkin/exercise-analyzer/commit/6ddd98e), an inbox that was shortened, replaced or rewritten misses nothing, verified on a scratch inbox: an old count-only checkpoint replayed nothing, a new filing printed once, and after a rewrite only the new line printed); private CloudKit delivery (the report uploads itself to the shared container, the Mac's listener downloads it) in [c0509ee](https://github.com/idvorkin/exercise-analyzer/commit/c0509ee), BugKit pinned to v0.3.2 in [b6e1efe](https://github.com/idvorkin/exercise-analyzer/commit/b6e1efe), verified by build (the signed build took the container `iCloud.com.idvorkin.BugKitReports` into the team profile), on the phone since 2026-10-13 (main d04ae24); proven end to end on 2026-10-15: five reports from the phone and the iPad away from the Mac (#269–#273) arrived through CloudKit and the listener filed them (`device: cloudkit`); BugKit 0.3.4 (bug-kit #61: a report leaves the outbox only on a valid CloudKit save acknowledgment, and is retried otherwise) pinned in [8825df8](https://github.com/idvorkin/exercise-analyzer/commit/8825df8), built on the simulator with BugKit resolved to 0.3.4, the phone (and a shake on it) pending; BugKit 0.3.5 (bug-kit #62: a shake opens the report over a sheet or alert that is up, in the shaken window; bug-kit #48: no empty report saved while dictation records) pinned in [fe10d3b](https://github.com/idvorkin/exercise-analyzer/commit/fe10d3b), built on the simulator with BugKit resolved to 0.3.5, a shake over a sheet on the phone pending; BugKit 0.3.11 pinned 2026-10-29 (the "BugKit 0.3.11" commit), which also brings 0.3.7 (no idle CloudKit calls), 0.3.9 (`richDiagnostics` on by default: every report carries interactions.jsonl and accessibility.json; the first report after the bump is the check), 0.3.10 (a stale sheet reopened, bug-kit #96) and 0.3.11 itself (bug-kit #99, #100, #102: the mic level meter on the report sheet, no crash writing the log on a full disk, CloudKit no longer retrying a report it can never send); the build pending, the meter and the first report's diagnostics on the phone to see. The "BugKit 0.3.22" commit (bead ea-fe6) adds the missing-microphone fallback (#429), with `just test` passing on the host and `just build-sim` passing. The unplugged receiver scenario still needs a phone check. The "BugKit 0.4.9" commit (bead ea-vju) pins 0.4.9, which brings dictation that never takes the microphone the app holds, on a rebuild or a stop (bug-kit bug-gpw, bug-tk1), an optional `acquireMicrophone` hook this app does not set (bug-0pg), and a Ctrl-C fix for `just bugs-monitor` when it runs the BugKit 0.4.9 script (bug-1tr); no app code changes, verified by `just test` on the host and `just build-sim`, dictation on the phone to see. The "BugKit 0.4.13" commit pins 0.4.13, which brings an optional `releaseMicrophone` hook paired with `acquireMicrophone` that this app does not set (bug-9s9), the default trace collector no longer taking a trailing-dot `.invalid` placeholder host for a Cockpit and keeping an IPv6 Cockpit's brackets (bug-rpa, story 102), bounded `ps` calls in `just bugs-monitor`'s hang report (bug-8gp), and the automatic update check this app turns on in story 103; verified by the simulator build (generic iOS Simulator, BUILD SUCCEEDED), a report from the phone to see. The "BugKit 0.4.19" commit pins 0.4.19, which brings dictation that no longer leaves the microphone open when a report is resumed as the last dictation ends (bug-kit bug-7pv) and a report index locked across processes for append and rewrite (bug-3zg); no app code changes, verified by `just test` on the host and the simulator build (generic iOS Simulator, BUILD SUCCEEDED), dictation after a resume on the phone to see.

#### Use Case:
- **As a** lifter who just saw a wrong count
- **I want to** shake the phone, type one line, and move on
- **so that** the developer gets the clip name, the playhead and the session log without me explaining

#### Acceptance Criteria:
- **Scenario:** Reporting a miscount
- **Given:** a clip is open at the rep that was counted wrong
- **When:** I shake the phone, type "rep 3 isn't a rep" and send
- **Then:** the report is stored with the clip name, the playhead time and the session log's name, and shows up as a GitHub issue within about five minutes, filed by the always-on bug-kit listener with nobody pulling anything

- **Scenario:** Several problems from one shake
- **Given:** the report sheet is up and I have typed the first problem
- **When:** I tap "Log it and another", next to "Log it"
- **Then:** the report is saved as "Log it" saves it, with the shake's screenshot and frame, and the sheet is empty again for the next problem, which I type and send without shaking again (#212)

- **Scenario:** Reporting away from the Mac
- **Given:** I shake and send a report at the gym, on cellular, with the Mac at home
- **When:** the report is saved
- **Then:** it is saved on the phone first as ever, then uploaded to the shared private CloudKit container (the log has `bug_delivery_uploaded`; a dead network shows `bug_delivery_retry` and the upload finishes when the app next runs online), and the Mac's listener files the issue from the container on its next poll, without the phone being near it

- **Scenario:** Speaking the note (#250)
- **Given:** the report sheet is up, with chalk on my hands
- **When:** I tap the microphone next to the note, say "rep 3 isn't a rep" and tap stop (or Log it)
- **Then:** what I said is the note, after anything I had typed; the first tap asks for the microphone and speech recognition once; music keeps playing, mixed with the microphone, and the app lets the session go when I stop; the log has `dictation_start` and `dictation_stop`

- **Scenario:** The microphone I picked is unplugged (#429)
- **Given:** I once picked a USB receiver as the dictation microphone, and it isn't plugged in now
- **When:** I tap the microphone next to the note
- **Then:** dictation starts on the automatic microphone and forgets the missing one, instead of "Voice input could not start"; a start that still fails says why (which step, the audio route, the microphones on offer) rather than a bare error 0

- **Issues:** [#429](https://github.com/idvorkin/exercise-analyzer/issues/429) "Voice input could not start" (error 0) with the saved USB receiver unplugged: fixed by BugKit 0.3.22 (bug-kit #164); [#41](https://github.com/idvorkin/exercise-analyzer/issues/41) a shake from the Workouts sheet replaced that sheet with the report; the report now opens over it; [#212](https://github.com/idvorkin/exercise-analyzer/issues/212) "Log it and another"; [#250](https://github.com/idvorkin/exercise-analyzer/issues/250) no voice input on the sheet (BugKit's dictation was off: the usage strings were missing)

---

### User Story 026:

- **Summary:** Attach what I was looking at to a bug report
- **Status:** implemented in [523765b](https://github.com/idvorkin/exercise-analyzer/commit/523765b); verified on the simulator (`SWING_BUG` hook: screen.png and frame.jpg written and embedded by `file-bugs`); through BugKit since [a87acbb](https://github.com/idvorkin/exercise-analyzer/commit/a87acbb): the window snapshot is BugKit's, taken before the sheet appears, and `frame.jpg` is this app's extra file, listed under the report's `files`; since 2026-10-11 the bug-kit listener copies the pictures to the Mac and files the issue naming their paths; the ✕ to send a report without its screenshot (#249) is BugKit's, here since the v0.3.0 pin in [6ea186b](https://github.com/idvorkin/exercise-analyzer/commit/6ea186b) (scenario in [4c2b738](https://github.com/idvorkin/exercise-analyzer/commit/4c2b738)), verified by build, on the phone since 2026-10-13 (main d04ae24), Igor's check pending (#249 closed on the merge)

#### Use Case:
- **As a** lifter reporting a wrong count or a display glitch
- **I want to** have a screenshot of the screen attached to my shake report
- **so that** the developer sees what I saw, not just the clip name and playhead

#### Acceptance Criteria:
- **Scenario:** Reporting a glitch on screen
- **Given:** a clip is open and something looks wrong on screen
- **When:** I shake the phone and send a report
- **Then:** the report carries a screenshot taken at the moment of the shake and, in playback, the clip's frame at the playhead; both travel to the Mac only through the private CloudKit container `iCloud.com.idvorkin.BugKitReports` (my own iCloud, Development environment) or the device pull when the phone meets the Mac; the bug-kit listener keeps them under `~/tmp/agent/bugs/exercise-analyzer/<device>/` and the issue filed from the report names their paths there under the note (never posted to GitHub: the repo is public, and a screenshot can show anything)

- **Scenario:** Sending a report without its picture (#249)
- **Given:** the report sheet is up and the screenshot under "Attached automatically" shows something I would rather not send
- **When:** I tap the ✕ on the screenshot and send
- **Then:** the report goes without the picture, with the note, the context and the frame still attached, and its line carries `screenshot_dropped: true`; "Log it and another" keeps the choice for the next report from the same shake

- **Issues:** [#24](https://github.com/idvorkin/exercise-analyzer/issues/24); [#249](https://github.com/idvorkin/exercise-analyzer/issues/249) an ✕ on "Attached automatically" to send a report without its screenshot: the dialog is BugKit's, filed there as [bug-kit#14](https://github.com/idvorkin/bug-kit/issues/14), fixed by bug-kit PR #21 and here by the v0.3.0 pin in the 2026-10-11 train (the sheet's code is BugKit's; this app changes nothing)

---

### User Story 036:

- **Summary:** A crash comes back with the logs (technical)
- **Status:** implemented in [42b50ff](https://github.com/idvorkin/exercise-analyzer/commit/42b50ff), from [BugKit](https://github.com/idvorkin/bug-kit)'s `CrashReports` and `BugStore.pruneLogs` since [60bd42b](https://github.com/idvorkin/exercise-analyzer/commit/60bd42b) (same files, same events; installed by the session once its log is open), verified by build; verified by build and by the first crash it caught (the Float16 tensor read, fixed in the same commit); the pruning (#72) in [a0a11ba](https://github.com/idvorkin/exercise-analyzer/commit/a0a11ba), on the phone since 2026-09-13; the exception file and the once-only announcement in [183db20](https://github.com/idvorkin/exercise-analyzer/commit/183db20), on the phone since 2026-09-16, verified by the next exception

#### Use Case:
- **As a** developer reading a session log that stops mid-work
- **I want to** get the crash's stack and reason from the phone with the same pull as the logs, and resolve the app's frames against the build
- **so that** a crash is diagnosed from evidence like any other report instead of from the last log line

#### Acceptance Criteria:
- **Scenario:** The app crashes during an offline pass
- **Given:** the app crashed on the phone
- **When:** it is launched again and I run `just pull-logs`
- **Then:** the new session's log has a `crash_report` event naming a JSON file under `crashes/` with the exception, signal and reason, the file is pulled with the logs, and `just symbolicate <file>` prints the app's frames as symbols

- **Scenario:** The crash is an Objective-C exception and MetricKit has not delivered yet
- **Given:** the app aborted on an exception (an AVFoundation call that threw)
- **When:** it is launched again
- **Then:** `crashes/` holds `exception-<epoch>.txt` with the exception's name, reason and stack beside the signal handler's `signal-<epoch>.txt`, the new session's log announces each once as `crash_report` (kind exception or signal, the file's first lines as `top`), and a later launch announces neither again

- **Scenario:** Old session logs are pruned at launch
- **Given:** session logs older than 30 days, one of them named by a report in bugs.jsonl
- **When:** the app launches
- **Then:** the new session's log carries `logs_pruned` (count, bytes: the bytes freed, kept_for_reports) and the old logs are gone except the reported one

- **Issues:** [#72](https://github.com/idvorkin/exercise-analyzer/issues/72) prune session logs older than 30 days; [#87](https://github.com/idvorkin/exercise-analyzer/issues/87) the same signal file announced at every launch, no exception reason

---

### User Story 037:

- **Summary:** An instrumented run of my stored sets, on the phone, with the numbers in the log (technical)
- **Status:** implemented in [8fde7b7](https://github.com/idvorkin/exercise-analyzer/commit/8fde7b7); verified on the simulator (`scripts/sim-debug-run.sh`) and the phone (eight sets under `SWING_DEBUG_RUN=1`; the numbers are in [docs/analysis/performance.md](../analysis/performance.md)); the banner and the "…" menu item are Igor's check

#### Use Case:
- **As a** developer measuring the bell detector and the tracker on the phone
- **I want to** start one run that takes every stored set through the models with the detector on, shows me it is running, ignores my shaking the phone meanwhile, and writes the same numbers the Mac lab prints
- **so that** a phone measurement is one tap and one log pull, not a set opened by hand at a time with bug reports going off in my pocket

#### Acceptance Criteria:
- **Scenario:** An instrumented run from the "…" menu
- **Given:** sets in Workouts with their clips reachable, the detector on or off
- **When:** I choose "Instrumented run" from the log's "…" menu (058), or the app launches with `SWING_DEBUG_RUN=1`
- **Then:** a banner reads "Instrumented run · n of N · <set>" with the frames, fps and per-model milliseconds of the pass under way, a shake shows no report sheet, each set goes through the pose model and the detector from its clip and replaces its own entry, the log carries `debug_run` (start and end, with the mean fps) and per set `offline_pass` (`where: debug`, the detector's floor and cap, thermal state, low power, battery and memory) and `bell_held`; Cancel on the banner stops after the set in progress

- **Issues:** [#18](https://github.com/idvorkin/exercise-analyzer/issues/18)

---

### User Story 072:

- **Summary:** What's new in this build, written by the build itself
- **Status:** implemented through [BugKit](https://github.com/idvorkin/bug-kit)'s `WhatsNew` (its stories 030–033); the build phase, the row and the list in [265c2e9](https://github.com/idvorkin/exercise-analyzer/commit/265c2e9); verified by `just build-sim` (the bundle's `whats-new.json` lists this month's stories) and on the simulator; the row on the phone is Igor's check; BugKit 0.3.5: a bigger, high-contrast ✕ with a 44 pt target (bug-kit #35) and subjects like `(#12; story 007)` matched (bug-kit #31), in [fe10d3b](https://github.com/idvorkin/exercise-analyzer/commit/fe10d3b), built on the simulator, the ✕ on the phone pending; BugKit 0.3.11: "Fixed in this build" (bug-kit #104), the build phase run with `--fixed-reports` and the row and list given this device's own reports, in the same commit; it names a report only when a commit in the last month closes its issue in GitHub's words ("Fixes #331", subject or body) and the issue carries the report's bug-id marker, and only in a build with network (a sandboxed simulator build has none); the build pending, a fixed report on the phone to see

#### Use Case:
- **As a** lifter who installs a new build most days
- **I want to** see on the Workouts screen one line about the newest change, and a list of this month's changes by day, each opening its story
- **so that** I know what to try at the gym without anyone keeping a list up to date

#### Acceptance Criteria:
- **Scenario:** The home line
- **Given:** this build's git history holds story commits from the last thirty days (a subject ending "(refs #N)" whose issue a story's Issues line lists, or naming "story NNN")
- **When:** I open the app
- **Then:** the top of Workouts reads "What's new · <day> — <the newest change>" with a ✕; tapping the line opens the list, one section per day, newest first, each change once per story per day with its story's summary, and a change opens its story on GitHub; the log has `ui` open_whats_new and open_story

- **Scenario:** Dismissed until something newer
- **Given:** the line is up
- **When:** I tap its ✕
- **Then:** the line goes (`ui` dismiss_whats_new) and stays gone through relaunches, until a build with a newer change; the list stays reachable from the ⋯ menu

- **Scenario:** Nothing to show
- **Given:** a build made without git history (the pipeline's clone, an archive)
- **When:** I open the app
- **Then:** the feed is empty, there is no line, the list says there is nothing new, and the build did not fail

---

### User Story 074:

- **Summary:** See which build and which models the phone is running
- **Status:** implemented through [BugKit](https://github.com/idvorkin/bug-kit) 0.3.3's About / version screen (bug-kit #45, #49), the row, the sheet and the Info.plist keys in [0d6e33f](https://github.com/idvorkin/exercise-analyzer/commit/0d6e33f) (PR #274, main ea99e61); verified by the simulator build, on the phone and the iPad since 2026-10-15, Igor's check pending (the two links open, the commit reads ea99e61)
- **Why:** Igor, 2026-10-13 (every app, through the helper pane): a shared About / version row so a report or a question can name the build.

#### Use Case:
- **As a** lifter asking why the phone and the Mac disagree
- **I want to** open About / version from the ⋯ menu and read the version, the commit and the models this build runs
- **so that** I can say which build I am on, and tap through to its commit on GitHub

#### Acceptance Criteria:
- **Scenario:** The build on the phone
- **Given:** a build installed by `just run-device` from commit d04ae24
- **When:** I open ⋯ › About / version
- **Then:** a sheet lists Exercise Analyzer, "1.0 (1)", the commit "d04ae24" as a link to that commit on GitHub, "Repository on GitHub", and under them the models this build runs on a clip: "Pose model yolo26n-pose" and a "Detector" row per bundled detector with its name and settings (the names `ModelSet.names` stores with every analysis); Done closes it

- **Scenario:** A build Xcode made by hand
- **Given:** a build run from Xcode, where nothing passed `BUGKIT_COMMIT`
- **When:** I open About / version
- **Then:** the commit reads "unknown" with no link, and the repository link still opens; a `-dirty` build links its base commit and says so

- **Notes:** BugKit's `BugKitAboutView` in a sheet from the ⋯ menu (this app has no Settings screen; the menu is its settings, story 058), with `extraRows` from `ModelSet.names`. The values come from the built app's Info.plist: `BugKitCommit` (`$(BUGKIT_COMMIT)`, set by `just build-*`) and `BugKitRepositoryURL`; BugKit reads no git at runtime.

- **Issues:** bug-kit [#45](https://github.com/idvorkin/bug-kit/issues/45), [#49](https://github.com/idvorkin/bug-kit/issues/49)

---

### User Story 089:

- **Summary:** The newest build is on the Cockpit's /builds page, ready to install over the air
- **Status:** implemented in this branch (feat/ota-builds); `just ota` verified by publishing ea-a2d2befe.ipa (main a2d2bef) to /builds on 2026-11-25, the pose model and the kettlebell detector inside it, the profile listing the iPhone and the iPad, the Cockpit listing it; the install from the page is Igor's check; the copy after `just run-device` waits on BugKit's ota-upload.sh (bug-kit bug-a5y) and was not run (no install was made); the model check no longer refuses a package that holds the model (ea-cvy: `unzip -l | grep -q` under pipefail died of SIGPIPE on ea-ed5548c3, exit 66) on `fix/ota-model-check`, verified on the host (`scripts/test-ipa-has-model.sh` in `just test`: a 300 KB listing with the model early, which the old check refused); that check of the finished package was replaced by #435: `just ota` now checks the model is in the checkout before the build; build 1092 (`ea-d7aa03d6.ipa`), inspected by hand on 2026-12-02, contains `yolo26n-pose.mlmodelc`; "On a locked Mac" implemented in 8e83f82 (`ota-asc-key`), verified on the host (`scripts/test-asc-key.sh` under /bin/bash 3.2 in `just test`: the key loads from the file, the environment and a worktree's main checkout, and `--dry-run` names the credential without its values); locked-Mac signing with the key proved on this Mac 2026-12-01 in Context Grabber (4259, 4273), the first locked-Mac `just ota` here still waiting (whether the Mac was locked for build 1092 was not recorded); "Every build says which build it is" implemented in 6761fb3, whose simulator build recorded build 1061 in all four bundles; its post-build stamp restored in a570562 after #423 had moved it to a pre-build plist that left a Release archive with no CFBundleVersion, verified on the Mac by an unsigned Release archive with all four bundles at the commit count and on the host (`scripts/test-build-numbers.sh` in `just test`); since the "Release scripts: BugKit's" commit (bead ea-mn5) `just ota`, the key, the stamp and the bundle check are BugKit 0.3.22's shared scripts (bug-kit #160; their self-tests run in bug-kit's CI), verified by `just test` and `just build-sim` (the stamp from the package checkout), and, after the merge, by a real `just ota` from main d7aa03d on 2026-12-02: `ea-d7aa03d6.ipa`, build 1092 in all four bundles, copied to /builds; installing it from the page is Igor's check; the model check in every device build (ea-bsi) implemented in this branch (fix/model-check-bsi): without the model, unsigned Release builds and archives for a device failed on 2026-12-03 with the message, where before the check the same build succeeded; with a copy of the model the build passed; not run through a real install or upload; `run-device` renamed `device` in the shared recipe vocabulary (bead ea-t03, the "Recipes: the shared vocabulary" commit), the same recipe under the new name, verified on the host by `just --dry-run device` and `DEVICE=<id> just --dry-run _device` naming the same build, install, upload and launch; "The cable and network build signs with the key too" (Igor, 2026-12-14: every signed build uses the key, since the Apple ID in Xcode keeps getting wiped on this Mac) comes with BugKit 0.4.14 (bug-kit #191, its story 029: the signing guard adds the key to any provisioning build that names none), pinned by the "BugKit 0.4.14" commit (bead ea-w40) with no recipe change; verified by `just test` on the host and `just build-sim` (BugKit resolved to 9331b78); a keyed `just device` on the phone not run yet. Until the device build resolves packages before it picks the guard (ea-d72), the first `just device` after the bump needs `xcodebuild -resolvePackageDependencies -derivedDataPath Build/` first, or it runs the previous checkout's guard.
- **Why:** Igor, 2026-11-25 (via Larry): "Why new builds not uploaded", /builds had no Exercise Analyzer build ever while newer builds went straight to his devices; he wants /builds never behind the devices.

#### Use Case:
- **As a** lifter whose phone or iPad is away from the Mac
- **I want to** open the Cockpit's /builds page and find the build the devices last got, or a newer one
- **so that** I can install it anywhere, without waiting for the Mac to reach the device

#### Acceptance Criteria:
- **Scenario:** A build made for the page
- **Given:** a clean checkout with the pose model fetched (`just model`)
- **When:** I run `just ota`
- **Then:** `just ota` checks the pose model is in the checkout (the app target builds it in), then archives the commit in Release and exports a development-signed IPA. Before copying it, the command verifies the package identifies the commit.
  The command also requires a build number (CFBundleVersion) in every bundle plist. All of them must be the same string, and it must not be the placeholder `1`.
  Once the checks pass, `just ota` copies the IPA to /builds as `ea-<first 8 of the commit>.ipa` within a time limit (a pending Tailscale SSH check fails it instead of hanging), and the page offers it with Install. If the checkout has uncommitted changes or lacks the model, `just ota` reports why and publishes nothing.

- **Scenario:** A build without the pose model stops
- **Given:** a checkout with no pose model
- **When:** a device build is made, by `just ota`, `just device`, BugKit's deploy-all or Xcode
- **Then:** the build fails, says the pose model is not in it and to run `just model`, and nothing is installed or uploaded

- **Scenario:** Every build says which build it is
- **Given:** any build: `just ota`, `just device`, BugKit's deploy-all, Xcode or a simulator run
- **When:** it is built
- **Then:** the app, the watch app, the watch face and the controls extension each carry the commit count as their build number (CFBundleVersion), the same in every bundle, so the version reads like "1.0 (1065)" rather than "1.0 (1)" and a later commit has a bigger number; About shows the installed build's number and the build check prints and validates the packaged numbers, so a person can compare them; `just ota` refuses to copy a package whose bundles disagree, lack a build number or still read 1; a build number passed to xcodebuild (other than the placeholder 1) wins; without one, a build that can't count its commits (a shallow clone, or no git checkout) fails and says why, unless `STAMP_BUILD_NUMBER_OPTIONAL=1` turns that into a warning. Whether a bigger number alone lets an over-the-air install from /builds replace the installed build is not established: the one over-the-air install that applied on 2026-12-01 (Context Grabber, 1 to 4245) ran under a Cockpit manifest whose bundle-version was the short version.

- **Scenario:** Every install also lands on the page
- **Given:** BugKit's `ota-upload.sh` is in the BugKit checkout
- **When:** `just device` installs a build on the phone
- **Then:** the same bundle is copied to /builds in the background as `ea-<commit>.ipa` (`-dirty` when built from uncommitted changes), the install and launch go on without waiting, and a failed copy never fails the run; its line is in `~/tmp/agent/notes/ota-uploads.log`

- **Scenario:** On a locked Mac
- **Given:** the App Store Connect team key is set (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_PATH` in the environment, or in the gitignored `scripts/asc-key.local`, which a worktree reads from the main checkout) and the Mac's screen is locked
- **When:** I run `just ota`
- **Then:** the archive and the export authenticate with the key instead of Xcode's Apple ID, BugKit's signing guard lets them start at once, and the build reaches /builds; without a usable key `just ota` stops before it archives and says the key is missing (exit 78), never printing the key's values

- **Scenario:** The cable and network build signs with the key too
- **Given:** the App Store Connect team key is on the Mac where BugKit's signing guard looks for it (the `ASC_KEY_*` environment, else the Mac's BugKit key file; bug-kit's docs/ops/signing.md, "Every signing build uses the key")
- **When:** I run `just device` (or `just build-device`)
- **Then:** the build authenticates with the key, not with the Apple ID signed into Xcode, so it still signs after Xcode loses that account; the key's values never appear in the build's output or log; `BUGKIT_ASC_KEY=0` turns the key off for one build; a compile error on a locked Mac is reported as a build failure, not as a lost account (exit 78)

- **Notes:** The Cockpit writes the install manifest from the ipa's own Info.plist; only the ipa goes. `just ota`'s build is Release, the copy after `device` is the Debug bundle the phone got. Archiving needed the What's new build phase to find BugKit's script from an archive's deeper build folder.

---

### User Story 095:

- **Summary:** Settings says whether a newer build is on the Cockpit, and installs it
- **Status:** implemented through [BugKit](https://github.com/idvorkin/bug-kit) 0.3.20's shared Updates screen (bug-kit #151, its story 035) in Settings, in [d8f8183](https://github.com/idvorkin/exercise-analyzer/commit/d8f8183) (bead ea-9tw); verified by `just build-sim` and the host `just test`; the screen on the phone against the live Cockpit is Igor's check after the next install; the Cockpit read from the Info.plist (`BugKitCockpitURL`, BugKit 0.3.22's settings-only form, bug-kit #156) in the "BugKit 0.3.22" commit (bead ea-fe6), verified by `just build-sim` and the host `just test`; the `SWING_COCKPIT_URL` rule shared with the workout sender in [1a40894](https://github.com/idvorkin/exercise-analyzer/commit/1a40894); the same check runs by itself on launch and foreground since the "Story 103" commit with BugKit 0.4.13 (story 103), the screen unchanged, verified by the simulator build; changed in the "BugKit 0.4.15" commit: the screen lists only main's builds, ordered by build number, a lane's branch build never (bug-kit bug-e2b; scenarios "Behind the Cockpit" and "A branch build is not listed"), here a version bump whose simulator build and phone check are pending; changed in the "BugKit 0.4.19" commit: with only branch builds on the Cockpit the screen says so, and a branch build says it is one (bug-kit bug-0fb; scenarios "A branch build is not listed" and "Running a branch build"), verified by the simulator build (generic iOS Simulator, BUILD SUCCEEDED), the screen on the phone pending
- **Why:** Igor, 2026-11-30 (via Larry, bug-kit #151): a shared Updates screen in every app that compares the running build with the Cockpit's /builds, offers Install for the newest, and lists what each newer build changed; "Merge it" (Inbox ask igor2-88g.1931) to roll it into the apps.

#### Use Case:
- **As a** lifter whose phone may be a few builds behind
- **I want to** open Settings › Updates and see whether the Cockpit has a newer build of this app, what it changed, and an Install button
- **so that** I can update from the phone without waiting for the Mac to reach it

#### Acceptance Criteria:
- **Scenario:** Behind the Cockpit
- **Given:** the Cockpit's /builds keeps a build of this app from main, newer than the one installed
- **When:** I open Settings › Updates
- **Then:** it says how many newer builds are on the Cockpit (kept builds, one a day for a week, not commits), offers Install for the newest and for each newer build, and lists under each the stories it added

- **Scenario:** A branch build is not listed
- **Given:** the Cockpit keeps a lane's branch build of this app (uploaded from a commit not on main, named `-branch`) with a higher build number than the one installed
- **When:** I open Settings › Updates
- **Then:** that build is neither counted nor listed, and has no Install; when the Cockpit has only branch builds of this app, the screen says so and that Updates offers main's builds only, rather than "no builds"

- **Scenario:** Running a branch build
- **Given:** the installed build is a lane's branch build
- **When:** I open Settings › Updates
- **Then:** it says this is a branch build and that Updates offers main's builds only, rather than that the build isn't on the Cockpit

- **Scenario:** Up to date
- **Given:** the newest main build on the Cockpit is this build's commit
- **When:** I open Settings › Updates
- **Then:** it says "Up to date"

- **Scenario:** No Cockpit
- **Given:** the phone can't reach the Cockpit
- **When:** I open Settings › Updates
- **Then:** "Can't reach the Cockpit" as a copyable error with Retry; nothing is filed

- **Notes:** BugKit's `BugKitUpdatesLink` reads `GET <Cockpit>/builds/index.json?bundle=com.idvorkin.exerciseanalyzer` from the Cockpit the Info.plist names (`BugKitCockpitURL`, the same one the workout sender uses; `SWING_COCKPIT_URL` names a stand-in for a test). It matches this build by `BugKitCommit` (`git describe --always --dirty`, a short hex commit) and reads each build's changes from its bundled `whats-new.json`.

---

### User Story 102:

- **Summary:** Slow camera frames show up in the trace viewer, on by default
- **Status:** implemented in [f20ac71](https://github.com/idvorkin/exercise-analyzer/commit/f20ac71) with BugKit 0.4.2 (bead ea-aup); verified by the host `just test` (`TraceSettingTests`: the Cockpit's host on port 8318, no Cockpit is off, a saved address wins and a cleared one stays off; bug-kit's `FrameSamplerTests` for the window) and `just build-sim` plus a Release simulator build; camera windows reaching the collector from the phone are to verify on device; the default address (the Cockpit's host on port 8318, a saved address winning) moved into BugKit 0.4.3's `TraceCollector` with its tests (bead context-grabber-jh9z), no behaviour change; since the "BugKit 0.4.13" commit a trailing-dot `.invalid` placeholder Cockpit means no collector and an IPv6 Cockpit keeps its brackets (bug-kit bug-rpa, tested in bug-kit), verified by the simulator build
- **Why:** Igor, 2026-12-04 (via Larry, context-grabber bead context-grabber-9q7x): time every camera frame in memory, from capture to processed and the pose step, and per window send only the frames above P90 plus a few at P50 and P10, as BugKit already does for screen frames. On by default to the Cockpit's own host on port 8318; overridable in Settings; off with no Cockpit; a collector out of reach is fine.

#### Use Case:
- **As someone** who wants a slow live analysis found and fixed
- **I want to** have the slow camera frames, and the pose step's, sent to the trace collector on my Cockpit's machine without setting anything
- **so that** a stutter in the live count can be traced to the step that caused it

#### Acceptance Criteria:
- **Scenario:** Camera frames go to my Cockpit's collector by default
- **Given:** no tracing address is saved, the app has a Cockpit, and the camera is analysing live
- **When:** five seconds of frames have been analysed
- **Then:** one camera window (capture to processed) and one pose window go to the Cockpit's host on port 8318, each with P50, P90 and P99 of all its frames, the frames slower than P90 (the slowest 20 at most), and two frames each near P50 and P10

- **Scenario:** An address I set or clear wins
- **Given:** I typed another collector address in Settings › Tracing, or cleared it
- **When:** the app next opens and analyses camera frames
- **Then:** the windows go only to the address I typed, or, cleared, to no collector

- **Scenario:** No Cockpit, no tracing
- **Given:** no tracing address is saved and the app has no Cockpit (a simulator not given one)
- **When:** the camera analyses frames
- **Then:** nothing goes to a collector, and a launch that names a collector for a test sends only there

- **Scenario:** A collector out of reach changes nothing
- **Given:** the collector doesn't answer
- **When:** I record a set
- **Then:** the count, the recording and the screen behave as without tracing; no error shows and nothing is filed

- **Notes:** The windows are BugKitTracing's `FrameSampler` with a window of their own and no 16.7 ms budget (bug-kit story 075). Nothing about the lifter, the clip or the count goes out: only times, counts and the stage name. The setting's label and its off rule match Grabber's Settings › Tracing.

### User Story 103:

- **Summary:** A newer build on the Cockpit offers itself, without opening Settings
- **Status:** implemented in the "Story 103" commit (the `.bugKitUpdates` banner on the root view) with BugKit's automatic check (bug-kit stories 036, 037), pinned by the "BugKit 0.4.13" commit; verified by the simulator build (generic iOS Simulator, BUILD SUCCEEDED); the banner on the phone a device check, pending; the simulator checks only a `SWING_COCKPIT_URL` stand-in (scenario "No live banner in a simulator run"), added in review, its build pending; changed in the "BugKit 0.4.15" commit: the banner offers only main's builds, ordered by build number, so a lane's branch build on the Cockpit is never offered (bug-kit bug-e2b; scenarios "A newer build is offered" and "A branch build is not offered"), here a version bump whose simulator build and phone check are pending; changed in the "BugKit 0.4.19" commit: an offer remembered from an earlier check is shown only if it is one of main's builds (bug-kit bug-0fb; scenario "A branch build is not offered"), verified by the simulator build (generic iOS Simulator, BUILD SUCCEEDED), the phone pending; changed in the "BugKit 0.4.20" commit: BugKit logs the Install tap's outcome and falls back to Safari's /builds page, verified by the simulator build (generic iOS Simulator, BUILD SUCCEEDED), device check pending
- **Why:** Igor, 2026-12-14: "every app should check the Cockpit for a newer build and offer to install it … that one, I can install over the web". Updates (story 095) only ran when Settings › Updates was opened.

#### Use Case:
- **As someone** who installs Exercise Analyzer over the air from the Cockpit
- **I want** the app to tell me a newer build is there and install it in one tap
- **so that** I train on the newest build without remembering to look

#### Acceptance Criteria:
- **Scenario:** A newer build is offered
- **Given:** the Cockpit lists an Exercise Analyzer build from main with a higher build number than the running one
- **When:** the app launches or comes back to the foreground (at most every 30 minutes)
- **Then:** a small banner says "Build N is ready" with What's new, Install (iOS asks, then installs over the web) and a close button

- **Scenario:** A branch build is not offered
- **Given:** the Cockpit's only build with a higher build number than the running one is a lane's branch build (uploaded from a commit not on main, named `-branch`)
- **When:** the app launches or comes back to the foreground
- **Then:** no banner shows for it, even if an earlier check remembered it as an offer

- **Scenario:** Closed for that build only
- **Given:** I closed the banner for build N
- **When:** the app checks again or relaunches
- **Then:** no banner for build N; a later build shows it again

- **Scenario:** Offline
- **Given:** the Cockpit can't be reached
- **When:** the app launches or comes back to the foreground
- **Then:** nothing shows; the session log has the check's failure with the reason and the address

- **Scenario:** No live banner in a simulator run
- **Given:** the app runs on the simulator without a `SWING_COCKPIT_URL` stand-in
- **When:** it launches or comes back to the foreground
- **Then:** it checks no Cockpit and no banner covers a UI test or a screenshot; with a stand-in it checks the stand-in
