# From the wrist

Running a session from the Apple Watch with the phone on a tripod.

Part of the [user stories](README.md); persona, format and the Status vocabulary are described there.

## Control inventory by state

What each watch screen must show and offer. `just watch-screens` renders every row on the watch simulator from
a fixed status (`WATCH_STATE`) and the pictures are compared against this table before any watch build reaches
the wrist. A story edit that changes a screen edits its row. The face complication (043) is not a watch-app
state and is not in the table.

| State | Must show | Must offer | Stories |
|---|---|---|---|
| disconnected | no-phone art, "Not connected…" with the reconnect note, "Last heard Ns ago"; "Last seen recording: N reps" when the last status had the recorder rolling; in a workout, the workout head in place of the art | Start workout (green), Retry; in a workout, "+ Set by hand" under Retry and End workout and Discard at the bottom in place of Start workout | 018, 048, 059 |
| background | phone-in-background art, the unlock-and-open instruction; in a workout, the workout head in place of the art | Start workout (green), "Send a reminder to the phone" (no Record: it would die silently); in a workout, "+ Set by hand" under the reminder and End workout and Discard at the bottom in place of Start workout | 018, 048, 059 |
| idle | "Phone ready", exercise picker, rest length picker, the rest count while resting, the last-set line (or "Analyzing…" while the pass runs) | Start workout (green), Other… and beside it Live (a pink heart), Record (red), Preview (below it) | 017, 041, 045, 046, 047, 048, 090 |
| workoutStart | a workout before its first set: WORKOUT in green over the session clock (counting up by itself), "♥ 96 BPM", no sets line yet; no figure art, no Start workout | Record (red), Preview, "+ Set by hand" under Preview, the pickers; End workout and Discard below the pickers | 048, 059 |
| workout | between sets the head is the rest: "REST · 1:30" in orange over the rest count, large, white until the rest length and orange after; then "♥ 128 BPM · 42:13" with the session clock small and green, the sets by exercise with their drawings ("[swing] 6"), the last-set line and the pickers as idle; no second rest line | Record (red), Preview, "+ Set by hand" under Preview (a Crown turn below the first screen), the pickers; End workout and Discard below the pickers (the workoutEnd shot) | 048, 050, 059 |
| liveCall | a light call session (090): CALL in green over the session clock and "♥ 72 BPM", then "Live to Larry · nothing saved to Health"; no Record, Preview, Set by hand, pickers or machine rows | End (green); no Discard | 090 |
| liveWalk | an outdoor walk (090, 091): WALK in green over the session clock and "♥ 104 BPM", then "End saves the walk to Health"; no Record, Preview, Set by hand, pickers or machine rows | End (green), Discard (red, asks first) | 090, 091 |
| liveRun | an outdoor run (093): RUN in green over the session clock and "♥ 152 BPM", then "End saves the run to Health"; no Record, Preview, Set by hand, pickers or machine rows | End (green), Discard (red, asks first) | 093 |
| liveWalkNoRoute | an outdoor walk with location off (094): liveWalk's page with "No route: location is off for Exercise Analyzer" in grey under "End saves the walk to Health" | End (green), Discard (red, asks first) | 094 |
| kindPicker | Other…'s tiles over the idle page, two across, 52 pt each: Elliptical, Run (the runner, the treadmill run), Outdoor run (the runner in a circle), Walk (the walker), Treadmill (the walker on a treadmill), Hike (the hiker), Bike, Row, Stairs, HIIT, Yoga | a tile (starts that workout and closes) | 081, 091, 093 |
| workoutMachine | an elliptical workout: ELLIPTICAL in green over the session clock and "♥ 128 BPM", with the session clock still large after a set, then the machine rows, full width and at least 44 pt: "Incline 6" outlined green with the Crown and "Intensity 8", − and + either side of each, and under them (a Crown turn down) "Elliptical" with a chevron | Incline and Intensity (a tap gives the row the Crown; − and + step it), the machine row (opens the machine tiles), then the workout page's buttons as workout but no "+ Set by hand" (ea-6zv) | 050, 059, 085 |
| setByHand | the count page over the workout page, three full-width rows of at least 44 pt on a 40 mm face unscrolled: the exercise (its drawing and name), the reps outlined green starting at the last set's count (9) with − and + either side (44 pt), the weight ("kg 24"); the sheet's close button and the green checkmark at top right | the exercise row (opens the drawings), the weight row (a first tap gives it the Crown, a second opens the bell tiles and "Bar" under them; on plates, "lb 155" and a tap opens the plates page), Save (the checkmark); no Cancel: the close button cancels; the Crown steps the green row, the count by one, 1…200 | 059, 066 |
| setByHandBarbell | the plates page over the count page, opened on the last split squat's 155 lb: "155 lb" large over "45/side", the bars as three tiles (45, 58, 65, the 65 green), the plates one per row, each a tile of at least 44 pt with a 44 pt "−" beside it, the first row ("45 ×1" with its "−" solid) on a 40 mm face unscrolled, the rest a Crown turn down with their "−" faded, the sheet's close button and the green checkmark at top right | a bar, a plate (a tap puts one on each side, a press and hold takes one off), "−" (one of that plate off each side), Save (the checkmark) | 086 |
| setByHandBarbellEnd | the same page on 45, 45 and 10 a side on the 65 lb bar (265 lb), scrolled to its bottom: the 10 row "×1" with its "−" solid, then "Empty bar" and "Bells instead" | "−", "Empty bar" (every plate off), "Bells instead" (back to the bell tiles) | 086 (ea-71t) |
| setByHandExercise | the count page's drawings over it: every exercise as a 52 pt tile, three across, the current one outlined in white, the sheet's close button | an exercise (sets it and closes the grid) | 059 (#154) |
| workoutEnd | the bottom of the workout page: the exercise picker's tail, then "End writes one workout to Health" under the buttons | End workout (green), Discard (red, asks first) | 048 |
| workoutRecording | as recording, with a "♥ 141" chip between the count and the time | as recording | 048 |
| viewfinder (Preview) | the picture filling the face, a PREVIEW chip, beside it a "REST 1:45" chip while a rest is counting (orange past the rest length), both whole inside the face, the in-frame capsule | Record (red) · Camera · Cancel; no Pause, no Done | 047, 050 |
| workoutViewfinder | as viewfinder, with a "♥ 128" chip on a line of its own under PREVIEW, and the REST chip only during a strength workout's rest | as viewfinder | 047, 048, 050 |
| live | the picture filling the face, small rep and time chips right under the clock line, the green "IN FRAME" capsule above the row; chips, capsule and buttons whole inside the face and covering as little of the picture as 40 pt targets allow | Pause · Camera · Done · Cancel along the bottom edge, translucent glass except Done (green); second page: Cancel, the watch-mode toggle | 016, 017, 042 |
| recording | as live, with the count (6) and the time (0:42) and a red "FEET CUT OFF" capsule when cut off | as live | 016, 017, 042 |
| answersLost | as recording, with an orange "PHONE NOT ANSWERING · TAPS STILL REACH IT" capsule in place of the framing hint (the phone reads reachable but has not answered past the wake grace, #137) | as recording: Pause · Camera · Done · Cancel still send | 018 |
| paused | "PAUSED · FEET CUT OFF" capsule, the count and the time frozen, the picture still refreshing | orange Resume · Camera · Done · Cancel; second page: Cancel, the watch-mode toggle | 040 |
| done | "Phone ready", a "Last set" caption over "9 reps · Kettlebell Swing · 0:48", the rest counting up ("Rest 0:35", orange past the length) | Start workout (green), Record (clears the rest), Preview, the rest and exercise pickers | 045, 046 |
| noVideos | video-slash art, "No videos for a while: workout only"; nothing about the phone (no phone art, no "Not connected", no "Last heard"); the last set typed by hand when newer than the phone's; in a workout, the workout head in place of the art | Start workout (green), "+ Set by hand" in a workout (its count page picks the exercise), the rest picker, "Videos again" (orange); no Record, no Preview, no Retry, no reminder, no exercise picker, no phone error; End workout and Discard in a workout | 071 |

The rule behind the table (Igor, 2026-09-13, after the picture page lost its controls in #74): the framing loop
needs the picture, the in-frame hint, Camera, Done and Cancel on the camera-live page, inside the safe area,
from the camera's first frame. Preview (047) is the framing state; the phone's own Live still records from
the first frame (story 001). Which of the pages shows is `WatchPage.of` in ExerciseCore (the link, the camera
being up, the phone app's state, no videos), held as a table in `WatchPageTests` on the host (Linux, on
`humble-ladder-6-watch-page`); this table and the screenshots stay the check of what each page holds.

---

### User Story 016:

- **Summary:** Know from the wrist whether the camera can see me
- **Status:** implemented in [96e6e19](https://github.com/idvorkin/exercise-analyzer/commit/96e6e19), [af22b11](https://github.com/idvorkin/exercise-analyzer/commit/af22b11), [fead72e](https://github.com/idvorkin/exercise-analyzer/commit/fead72e); verified on phone + watch; the preview gate (#76) in [db90d52](https://github.com/idvorkin/exercise-analyzer/commit/db90d52), [ae93fb3](https://github.com/idvorkin/exercise-analyzer/commit/ae93fb3), [2c9cc58](https://github.com/idvorkin/exercise-analyzer/commit/2c9cc58), on the phone since 2026-09-14; the side edge (#135) in [2f8a9dd](https://github.com/idvorkin/exercise-analyzer/commit/2f8a9dd), verified on the host, on the phone since 2026-09-22

#### Use Case:
- **As a** lifter standing across the room from the tripod
- **I want to** see on my watch whether I am in frame and which edge cuts me off
- **so that** I fix the framing before the set instead of discovering it afterwards

#### Acceptance Criteria:
- **Scenario:** Feet out of the picture
- **Given:** the phone app is open and the camera is live
- **and Given:** the watch app is open and connected
- **When:** I stand where my feet are below the bottom edge of the frame
- **Then:** the watch shows "FEET CUT OFF" within a second and taps my wrist, over the camera picture, which refreshes about once a second

- **Scenario:** A foot off the side of the picture
- **Given:** the camera is live
- **When:** a foot is off the left or right edge, like a Bulgarian's rear foot and bench with the phone too close
- **Then:** the phone and the watch say "CUT OFF ON THE LEFT" (or right), even though the rest of me stays just
  inside the edge ([#135](https://github.com/idvorkin/exercise-analyzer/issues/135): 79271425's recording only
  flickered "FEET CUT OFF")

- **Scenario:** The picture streams only to a watch that is in front
- **Given:** the camera is live on the phone
- **When:** the watch app is in front and reachable
- **Then:** the phone sends a preview about once a second; when the watch app is not in front, none; any command from the wrist counts as "in front", because the watch's own scene message can arrive before the phone sees the watch as reachable and be lost

- **Issues:** [#21](https://github.com/idvorkin/exercise-analyzer/issues/21) tuned the in-frame rule; [#38](https://github.com/idvorkin/exercise-analyzer/issues/38) the preview never started (gated on a scene message the watch did not send at launch); [#76](https://github.com/idvorkin/exercise-analyzer/issues/76) reachability flaps 54–126 times a session, the previews were streaming to a suspended app; [#135](https://github.com/idvorkin/exercise-analyzer/issues/135) a rear foot off the side only flickered "FEET CUT OFF"

---

### User Story 017:

- **Summary:** Start, switch camera and finish a set from the wrist
- **Status:** implemented in [af22b11](https://github.com/idvorkin/exercise-analyzer/commit/af22b11), [b829ebe](https://github.com/idvorkin/exercise-analyzer/commit/b829ebe); verified on phone + watch, the camera cycle from the log; the button never told "1×" on the way to 0.5× (#188) in [745a3cd](https://github.com/idvorkin/exercise-analyzer/commit/745a3cd), verified by build only (the simulator has no camera); the cause of Igor's missed 0.5× is not proven, the next log's `shown_zoom` will say; every wrist camera command in every camera stage is the `CameraCommands` table, and a switch or zoom with the camera off starts nothing (the 2026-11-07 audit, finding 3), on `humble-ladder-7-camera`, `CameraCommandsTests` on the host (Linux), the app build and a stale wrist tap on the phone to verify

#### Use Case:
- **As a** lifter who set the phone down across the room
- **I want to** record, cycle the camera through Front, 0.5× and 1×, and tap Done from the watch
- **so that** I never walk back to the tripod mid-session

#### Acceptance Criteria:
- **Scenario:** Switching to the ultra-wide from the wrist
- **Given:** the phone app is open in front and recording on the back camera at 1×
- **and Given:** the watch shows the live status
- **When:** I tap the camera button on the watch
- **Then:** the phone switches to Front, the watch shows "Front", and the recording and rep count continue

- **Scenario:** The button says the camera the phone is on (#188)
- **Given:** the phone is recording on the front camera
- **When:** I tap the camera button on the watch
- **Then:** the phone goes to the back camera at 0.5× and the first thing the watch hears is "0.5×": it is never
  told "1×" on the way, so the button cannot read "1×" while the picture is the wide one

- **Scenario:** A camera tap from a wrist behind the phone starts nothing
- **Given:** the phone has ended the set (Done or Cancel on the phone) and the wrist still shows its recording page
- **When:** I tap the camera button or zoom on the watch
- **Then:** nothing starts: no camera, no recording (`watch_command_ignored` in the log); Record and Preview are
  the only wrist buttons that open the camera

- **Notes:** The idle page has two buttons: Record, which records from the camera's first frame, and Preview
  (story 047), which opens the camera without recording.

- **Issues:** [#86](https://github.com/idvorkin/exercise-analyzer/issues/86) a Cancel from the wrist crashed the phone twice (the camera's teardown raced its own stop; fixed in [d4afadd](https://github.com/idvorkin/exercise-analyzer/commit/d4afadd), on the phone since 2026-09-16, Igor's check pending: Record or Preview from the watch, then Cancel)

---

### User Story 018:

- **Summary:** The watch never lies about the phone
- **Status:** implemented in [c5c2d13](https://github.com/idvorkin/exercise-analyzer/commit/c5c2d13), [6199d9d](https://github.com/idvorkin/exercise-analyzer/commit/6199d9d), [b6c5d43](https://github.com/idvorkin/exercise-analyzer/commit/b6c5d43); verified on phone + watch; the heartbeat (#122) in [0fed44b](https://github.com/idvorkin/exercise-analyzer/commit/0fed44b), verified on the host, the watch simulator and phone + watch (the gym log of 2026-09-22); the wake grace (#76) in [bcf3b59](https://github.com/idvorkin/exercise-analyzer/commit/bcf3b59) and the wrist-up edge (#76) in [66167c8](https://github.com/idvorkin/exercise-analyzer/commit/66167c8), built for the device; the one-way link (#137) in [1474aae](https://github.com/idvorkin/exercise-analyzer/commit/1474aae), verified by `just watch-screens` (answersLost); on the phone and the watch since 2026-09-26, Igor's check pending (a raised wrist, a real one-way outage); the status's second road through the workout session and newest-wins ordering (#189) in [9739d23](https://github.com/idvorkin/exercise-analyzer/commit/9739d23), verified on the host (`FrameStatusTests`) and by build; whether the road delivers shows in the first workout's `status_workout` tally, whether it survives an outage only in the next outage; Retry by every road (#189) in [59946af](https://github.com/idvorkin/exercise-analyzer/commit/59946af), verified on the host (`WorkoutTests`) and by build, not yet run against a lost phone; the rule behind live, the wake grace, "Waiting for the phone…", "Not connected" and "PHONE NOT ANSWERING" as one value, `WatchLink` (the 2026-11-07 audit, finding 5), on `humble-ladder-link`, `WatchLinkTests` on the host (Linux), the watch sources typechecked against the iOS SDK only (no watchOS SDK there), the watch build and `just watch-screens` to verify on the Mac

#### Use Case:
- **As a** lifter glancing at the watch
- **I want to** see "phone not reachable" or "phone app in the background" when that is the case
- **so that** I know why a tap did nothing and what to do about it

#### Acceptance Criteria:
- **Scenario:** Phone app closed while the watch app is open
- **Given:** the watch app is open
- **When:** the phone reads as unreachable, or has not reported for 8 s
- **Then:** once the 2 s wake grace after a raised wrist has run out (next scenario), the watch shows the
  not-reachable screen with how long since it last heard (and the last rep count when the phone was recording),
  and retries every 2 s until the phone reports again; a phone that still reads as reachable with its camera live
  keeps the camera pages instead (the one-way link below)

- **Scenario:** A raised wrist does not flash "Not connected"
- **Given:** a workout at the gym, the wrist down long enough that the last status is older than 8 s
- **When:** the wrist comes up
- **Then:** for the first 2 s the watch shows the screen of the last status it heard (the link returns ~0.5 s after
  a raise, fresh status one round trip later), and only a phone still silent after that gets the not-reachable
  screen (Igor, 2026-09-22: "go", [#76](https://github.com/idvorkin/exercise-analyzer/issues/76))

- **Scenario:** The link is measured, so a drop has a time and a pattern
- **Given:** the watch app in front, or a workout keeping it running wrist-down
- **When:** the gym hour goes by
- **Then:** the watch sends the phone one small message a second and the phone logs each with the gap since the last and the beats that never came (`watch_heartbeat`: seq, gap_ms, missed, front, workout, reachable); once a minute the watch adds its own tally (`watch_heartbeat_minute`: sent, replied, failed, skipped, the round trip's average and worst); a beat to a phone the watch reads as unreachable is counted and skipped, not sent, and a beat that fails is logged once per spell. Nothing on either screen changes (Igor, 2026-09-21: "log the communication channel from the watch to the phone … see if we have a drop so we can see if there's some kind of pattern, because losing the watch is terrible", [#122](https://github.com/idvorkin/exercise-analyzer/issues/122))

- **Scenario:** A raised wrist is current within a round trip
- **Given:** a workout on the wrist at the gym, the wrist down long enough for the link to drop
- **When:** the wrist comes up and the link returns (about half a second later)
- **Then:** the watch tells the phone it is in front on that edge (not on the screen's wake, when the message
  cannot arrive) and asks for status; the phone pushes its status on the same edge without waiting to be asked; a
  wrist-down scene change is not sent into a link that is already gone, so it is no longer logged as a failure. The
  phone's `watch_reachable` carries its own `app_state` and `protected_data` (false while locked), to tell whether
  the phone's side decides when the link survives a lowered wrist (Igor, 2026-09-22: "do A and C", [#76](https://github.com/idvorkin/exercise-analyzer/issues/76))

- **Scenario:** A link that dies one way keeps Done and Cancel
- **Given:** a set recording from the watch
- **When:** the phone stops answering while the watch still reads it as reachable (2026-09-25: phone sends failed
  with WatchConnectivity 7001 for five minutes while every tap from the wrist still arrived)
- **Then:** after the 2 s wake grace the watch keeps the recording pages and their buttons, with an orange "PHONE NOT
  ANSWERING · TAPS STILL REACH IT" in place of the framing hint, instead of dropping to "Waiting for the phone…"
  with only Retry; the first status after the silence is logged with the channel that brought it
  (`watch_status_back`), and a failed application-context update on the phone is logged
  (`watch_context_failed`) (Igor, 2026-09-25: "when the app failed, I couldn't get out of that broken state",
  [#137](https://github.com/idvorkin/exercise-analyzer/issues/137))

- **Scenario:** In a workout the phone's status has a second road (#189)
- **Given:** a workout is running on the wrist, and the phone's messages stop reaching the watch while the watch's
  still reach the phone (2026-10-03: seven minutes of WatchConnectivity 7001 / IDS 47, through two restarts of
  the phone app and a new workout)
- **When:** the phone has something to say: the 3 s tick while the camera is up, or the answer to a tap or a ping
- **Then:** the same status also goes through the workout's mirrored Health session, the watch takes whichever
  copy comes and keeps the newest by the phone's send time, so a late copy never undoes a newer one; the
  wrist's minute tally says how many statuses came by each road (`status_message`, `status_context`,
  `status_workout`), and the phone logs a failing workout road once per spell (`workout_status_failed`).
  Whether the workout road survives such an outage is not known until the next one: the tally will say

- **Scenario:** Retry asks by every road (#189)
- **Given:** the watch shows "Not connected to the phone" or "Waiting for the phone…"
- **When:** I tap Retry
- **Then:** the button reads "Trying…" and the watch asks the phone for its status three ways at once: a queued
  note that gets through when a message cannot and wakes the phone app, the workout's Health session when a
  workout runs, and a message a second for five seconds whether or not the phone reads as reachable; the phone
  answers each by every road it has, and the first answer ends the trying. Before, Retry sent one message, and
  nothing at all while the phone read as unreachable (Igor, 2026-10-04: "can we make that more aggressive, I
  think phone was there but the retries failed")

- **Notes:** Restarting the app cannot mend the one-way outage: on 2026-10-03 the phone app was started fresh
  twice inside it and its first send failed the same way each time, so the fault is under the app, in the
  system's link. Outside a workout, with the wrist down the watch app is suspended and the status stops
  ([#32](https://github.com/idvorkin/exercise-analyzer/issues/32), see the end of this file). Inside a workout (048)
  the app keeps running wrist-down, but the link still drops most of the time
  ([#76](https://github.com/idvorkin/exercise-analyzer/issues/76)). The state arrives through the application
  context on wake, and the face complication (043) is the screen that
  stays right meanwhile. The heartbeat's rate is `PhoneLink.heartbeatInterval` (1 s): WatchConnectivity
  publishes no rate limit for `sendMessage`, the floor is the round trip (~100–300 ms over Bluetooth), the cost
  is both radios and both apps awake per message; faster is a one-line change once the 1 s pattern asks for it.
  How to read a session: [DEBUGGING.md](../DEBUGGING.md#the-session-log), `docs/analysis/lab/2026-09-22-watch-heartbeat.md`.

- **Issues:** [#32](https://github.com/idvorkin/exercise-analyzer/issues/32); [#122](https://github.com/idvorkin/exercise-analyzer/issues/122) the heartbeat, after [#76](https://github.com/idvorkin/exercise-analyzer/issues/76)'s reachability edges alone could not say what the link did between them; [#137](https://github.com/idvorkin/exercise-analyzer/issues/137) the phone→watch direction died for five minutes mid-set and the wrist lost its Stop; [#189](https://github.com/idvorkin/exercise-analyzer/issues/189) Igor: "Watch can't reconnect." (the same outage again, seven minutes, not mended by restarting the app)

---

### User Story 019:

- **Summary:** The phone stays awake while the watch is in charge
- **Status:** implemented in [73d41d5](https://github.com/idvorkin/exercise-analyzer/commit/73d41d5); on the phone, Igor's check pending; the workout and ten-minute rule (#142) in [cb20f99](https://github.com/idvorkin/exercise-analyzer/commit/cb20f99), verified on the host (`KeepAwakeTests`), on the phone since 2026-09-26, Igor's check pending (a long rest wrist-down); the dim (#160) in [a2ea685](https://github.com/idvorkin/exercise-analyzer/commit/a2ea685), verified on the host and the simulator (`SWING_LIVE_WORKOUT`), on the phone since 2026-09-27, the touch restore pending; the level put back after a kill while dimmed in [d80c7ed](https://github.com/idvorkin/exercise-analyzer/commit/d80c7ed), verified by build, the force-quit pending the phone; the waking touch presses nothing (#370) in [bd66c77](https://github.com/idvorkin/exercise-analyzer/commit/bd66c77) and its review fix [37bf892](https://github.com/idvorkin/exercise-analyzer/commit/37bf892), typechecked on the host against the iOS simulator SDK only; the simulator build and a seeded-live-workout launch pending, and the tap pending the phone (the simulator gives no taps)
- **Why:** Igor (2026-09-26, #142): keep the phone awake while a workout runs on the watch, and outside one for 10 minutes after the last contact. Reachability could not decide it: with the wrist down the watch reads as unreachable most of the time (#76).

#### Use Case:
- **As a** lifter controlling sets from the watch
- **I want to** have the phone stay unlocked while the app is open and the watch is in use
- **so that** Record from the wrist starts the camera instead of waking a locked phone

#### Acceptance Criteria:
- **Scenario:** Two minutes between sets
- **Given:** the phone app is open in front and the watch is connected
- **When:** I rest for longer than the phone's auto-lock interval
- **Then:** the phone has not locked and a Record tap on the watch starts the camera immediately

- **Scenario:** A long rest in a wrist workout, wrist down
- **Given:** the phone app is open in front and a workout is running on the watch
- **When:** I rest with my wrist down and the watch reads as unreachable for longer than the auto-lock interval
- **Then:** the phone has not locked until the workout ends

- **Scenario:** No workout, the watch goes quiet
- **Given:** the phone app is open in front and no workout is running on the watch
- **When:** ten minutes pass without a command, status, heartbeat or scene message from the watch
- **Then:** the phone locks on its own auto-lock again; any message from the watch restarts the ten minutes

- **Scenario:** Held awake, dimmed (#160)
- **Given:** the phone is held awake for a wrist workout or the ten minutes after the watch's last message, and nothing is recording, analyzing or in watch mode
- **When:** 30 seconds pass without a touch on the screen
- **Then:** the screen dims to 5 % and stays on; a touch anywhere, Record from the wrist, a pass starting, the app leaving the front or the hold ending puts my own brightness back at once; if the app is killed while dimmed, the next launch puts my brightness back (a level set this way outlives the app), unless I changed the brightness myself since

- **Scenario:** The waking touch presses nothing (#370)
- **Given:** the screen is dimmed
- **When:** I touch it, a drag or a pinch included
- **Then:** my brightness comes back and nothing under my finger is pressed (Igor: "When screen dimmed do not have click action … then can press something else"); the next touch does what it touches

- **Scenario:** A sheet that opened while dimmed (#370)
- **Given:** the screen is dimmed and a sheet has opened over it, a bug report from a shake say
- **When:** I touch the sheet
- **Then:** my brightness comes back and the sheet takes that touch as usual

#### Notes:
- The rule is `KeepAwake.decide` in ExerciseCore (host tests in `KeepAwakeTests`); recording, an offline pass and watch mode keep the phone awake too, and a backgrounded app never does. The phone re-checks it on every watch message, on the workout starting or ending, and on its 3 s tick. `keep_awake` logs `reason` (recording, analyzing, watch_mode, workout, watch_contact, idle, background) and `contact_s`.
- The dim: `KeepAwake.dims` (workout, watch_contact), `dimAfter` 30 s, `dimBrightness` 0.05; `ScreenDimmer` in the app checks on each decision and the 3 s tick (so it dims 30–33 s after the last touch) and sees touches through a window recognizer that never claims them; while dimmed a clear cover (`WakeCover`) lies over the window and keeps the waking touch to itself (#370); the level it dimmed from is also kept in the defaults, so a run killed while dimmed is put right at the next launch (`screen_dim` off, reason `relaunch`). Log: `screen_dim` (on, reason, brightness: the lifter's level it restores; woke_only: the touch landed on the cover).

- **Issues:** [#142](https://github.com/idvorkin/exercise-analyzer/issues/142) the phone locked during a rest in a wrist workout; [#160](https://github.com/idvorkin/exercise-analyzer/issues/160) dim while held awake; [#370](https://github.com/idvorkin/exercise-analyzer/issues/370) the waking tap on a dimmed screen opened "Add a set" on the chart

---

### User Story 023:

- **Summary:** Get to the watch app with one tap on the face
- **Status:** implemented in [c8762f7](https://github.com/idvorkin/exercise-analyzer/commit/c8762f7); on the watch, Igor's check pending; the complication now also shows the set (story 043)

#### Use Case:
- **As a** lifter between sets
- **I want to** open the watch app from a complication on my watch face
- **so that** starting the next set is one tap, not a scroll through the app list

#### Acceptance Criteria:
- **Scenario:** Launch from the face
- **Given:** the Exercise Analyzer complication is on my watch face
- **When:** I tap it
- **Then:** the watch app opens showing the live status or the Record button

- **Issues:** none

---

### User Story 027:

- **Summary:** Watch mode: the phone becomes a scoreboard while the wrist drives
- **Status:** implemented in [78517b6](https://github.com/idvorkin/exercise-analyzer/commit/78517b6), [4eb5026](https://github.com/idvorkin/exercise-analyzer/commit/4eb5026), [934ccef](https://github.com/idvorkin/exercise-analyzer/commit/934ccef); on phone + watch, Igor's check pending

#### Use Case:
- **As a** lifter who set the phone down and controls sets from the watch
- **I want to** put the phone into watch mode, where its screen shows only what I can read from across the room
- **so that** I see my rep count and whether I am in frame at a glance, without the full app in the way

#### Acceptance Criteria:
- **Scenario:** A set in watch mode
- **Given:** a set is being recorded
- **and Given:** I turned watch mode on from the phone's recording HUD or the watch's recording screen (neither offers it in playback or when idle, and the phone refuses it then)
- **When:** I glance at the phone from across the room
- **Then:** it shows the rep count in digits that fill the screen, a red "feet cut off" style banner when I am out of frame, the elapsed time and the exercise; only the "Leave watch mode" button, a long press (half a second), a double tap, the watch's toggle or the end of the set leaves the mode

- **Issues:** [#29](https://github.com/idvorkin/exercise-analyzer/issues/29), [#36](https://github.com/idvorkin/exercise-analyzer/issues/36) watch mode is a camera-only screen (recording or Preview, 047)

---

### User Story 040:

- **Summary:** Pause and resume a set from the wrist
- **Status:** implemented in [cf4b0ce](https://github.com/idvorkin/exercise-analyzer/commit/cf4b0ce); on phone + watch since 2026-09-13, Igor's check pending
- **Why:** Igor, 2026-09-13: "Give me the ability to pause and resume on my watch." A set gets interrupted (chalk, someone crossing the frame, a tripod to move) and the choices were to record the interruption or cancel the set.

#### Use Case:
- **As a** lifter who has to stop in the middle of a set
- **I want to** pause the set from the watch and resume it when I am back
- **so that** the interruption is not in the clip and the count carries on where it stopped

#### Acceptance Criteria:
- **Scenario:** A pause to move the tripod
- **Given:** a set is being recorded and the watch shows the live status
- **When:** I tap Pause on the watch, move the tripod, and tap Resume 40 s later
- **Then:** the watch and the phone show PAUSED with the count and the elapsed time frozen for those 40 s, the picture and the in-frame hint keep refreshing so I can check the new framing, no rep is counted while paused, and Done gives a clip and a count without the 40 s: the two recorded segments are joined without re-encoding, the trim and the offline pass run on the joined clip, and the rep gallery shows the halves back to back

- **Notes:** Pause is also a button on the phone's recording HUD and PAUSED shows on the watch-mode screen. Done
  and Cancel work while paused. A pause is a segment boundary, the same mechanism as rotating the phone mid-set
  (story 020): a plain pause takes a passthrough join, a rotation across a pause takes the re-encoding stitch. A
  rep in progress at the pause is lost: the analyzer sees the frame before and the frame after as neighbours,
  which is what the offline pass sees in the joined clip, so the live and final counts agree. Done right after
  Pause waits for the paused segment's file to finish before joining, so a quick Pause–Done never loses the
  set. Wire: `WatchStatus.paused`, `WatchCommand.pause` / `.resume`; an old watch app ignores the field and
  never sends the commands.

- **Issues:** [#67](https://github.com/idvorkin/exercise-analyzer/issues/67)

---

### User Story 041:

- **Summary:** The phone follows the wrist into watch mode
- **Status:** implemented in [d6b2963](https://github.com/idvorkin/exercise-analyzer/commit/d6b2963); on phone + watch since 2026-09-13, Igor's check pending
- **Why:** Igor, 2026-09-13: "If I start my watch, switch the iPhone to watch mode." Once the watch is in use the phone's full screen is never wanted.

#### Use Case:
- **As a** lifter who picked up the watch to run the set
- **I want to** have the phone switch itself to watch mode when I use the watch
- **so that** I never tap the phone's watch icon after walking away from the tripod

#### Acceptance Criteria:
- **Scenario:** Record from the wrist
- **Given:** the phone app is open in front and idle, and the watch app is open
- **When:** I tap Record (or Preview) on the watch
- **Then:** the phone starts the camera and shows the watch-mode screen at once, the watch shows "Phone: watch mode on", a set started on the phone switches the same way the moment the watch app comes to the front, and leaving watch mode on the phone (button, double tap or hold) or from the watch's own toggle keeps it off for the rest of that set even if the watch app comes to the front again, while the watch's toggle can turn it back on

- **Notes:** WatchConnectivity delivers a watch message to the phone app even in the background (iOS launches it
  briefly for that), but it can neither bring the app to the front nor start the camera from there, and watch
  mode is a camera-only screen (#36). So: phone app in front, it switches immediately; phone app in the
  background or the phone locked, nothing changes until the "Ready to record" notification is tapped, and a set
  started from that tap goes straight to watch mode because the request came from the watch.

- **Issues:** [#68](https://github.com/idvorkin/exercise-analyzer/issues/68)

---

### User Story 042:

- **Summary:** The picture fills the watch and the controls sit on it
- **Status:** implemented in [8d1e945](https://github.com/idvorkin/exercise-analyzer/commit/8d1e945); the layout redone for the Ultra's 205 pt face in [5622ee1](https://github.com/idvorkin/exercise-analyzer/commit/5622ee1) and lightened in [83751cf](https://github.com/idvorkin/exercise-analyzer/commit/83751cf); verified with `just watch-screens` on the Apple Watch Ultra 3 (49mm) simulator; on phone + watch since 2026-09-14, Igor's check of the bottom corners pending
- **Why:** Igor, 2026-09-13: "make the preview larger and overlay the buttons a lot"; 2026-09-14: "avoid covering the screen, get those buttons in the bottom, make sure my tap targets are usable, use more transparency."

#### Use Case:
- **As a** lifter checking the framing from across the room
- **I want to** see the camera picture fill the watch with the count, the time and the buttons over it
- **so that** one glance says whether I am in frame, without scrolling past a thumbnail

#### Acceptance Criteria:
- **Scenario:** The recording screen
- **Given:** a set is being recorded and the watch app is in front
- **When:** I raise my wrist
- **Then:** the picture fills the screen edge to edge; the rep count and the elapsed time sit on small translucent chips right under the clock line; the in-frame hint is a capsule as wide as its words just above the buttons (green in frame, red when cut off); four round 40 pt buttons sit along the bottom edge, Pause/Resume, Camera, Done and a smaller Cancel last, translucent glass except Done (green) so the picture shows through, all whole inside the face's rounded corners; the watch-mode toggle, the exercise and a second Cancel are on the page below; the picture refreshes about once a second at a long side of 320 px (about 15–25 KB a frame, under WatchConnectivity's 65 KB message limit)

- **Scenario:** Record without a Preview
- **Given:** the phone is ready and the watch app is in front
- **When:** I tap Record on the wrist (or Live on the phone)
- **Then:** from the camera's first frame the wrist shows the recording screen above, with the four buttons, and the recorder rolls from that frame (Trim cuts the walk-in, story 009); to frame the shot before anything is recorded, tap Preview instead (story 047)

- **Issues:** [#67](https://github.com/idvorkin/exercise-analyzer/issues/67); [#74](https://github.com/idvorkin/exercise-analyzer/issues/74) the picture page was gated on the phone app being active and lost its controls; [#73](https://github.com/idvorkin/exercise-analyzer/issues/73) the picture before Record, closed by story 047

---

### User Story 043:

- **Summary:** The watch face shows the set
- **Status:** implemented in [35fdc67](https://github.com/idvorkin/exercise-analyzer/commit/35fdc67), [0bde654](https://github.com/idvorkin/exercise-analyzer/commit/0bde654), [3255a38](https://github.com/idvorkin/exercise-analyzer/commit/3255a38); verified on the host (`FaceStateTests`); on the watch since 2026-09-14, Igor's check pending (add the complication to a face; its bundle id changed); the kettlebell (#88) in [54761a6](https://github.com/idvorkin/exercise-analyzer/commit/54761a6), [4d51684](https://github.com/idvorkin/exercise-analyzer/commit/4d51684), verified by the simulator build, on the watch since 2026-09-16, Igor's check pending; the previous final kept across a Cancel (#143) in [ddfd0e1](https://github.com/idvorkin/exercise-analyzer/commit/ddfd0e1), verified on the host (`FaceStateTests`), on the phone and the watch since 2026-09-26
- **Why:** with the wrist down the watch app is suspended (#32); the face is the one screen that stays right, and the complication was only a launcher.

#### Use Case:
- **As a** lifter between reps with the wrist down
- **I want to** see on the watch face that a set is recording, how long it has run and the count
- **so that** a glance at the face, not the app, tells me where I am

#### Acceptance Criteria:
- **Scenario:** The face during a set
- **Given:** the Exercise Analyzer complication is on my face and a set is recording
- **When:** I lower my wrist and raise it 20 s later without opening the app
- **Then:** the face shows "● REC", a timer counting up from the set's start that ticks by itself, and the rep count as of the last time the watch app heard from the phone; tapping it opens the app for the exact count, and after Done the face shows the final count and the exercise until the next set

- **Scenario:** A pause mid-set
- **Given:** a set is recording with the face complication showing
- **When:** I pause from the wrist, wait 40 s, and resume
- **Then:** the face timer rejoins the wrist's elapsed (the 40 s never appear) and the count is unchanged

- **Scenario:** Done beats the live count
- **Given:** the live count at Done is below what the offline pass settles
- **When:** the pass completes a few seconds later
- **Then:** the face shows the pass's final count within seconds

- **Scenario:** A cancelled set
- **Given:** the face shows the previous set's final
- **When:** I record and cancel a set
- **Then:** the face still shows the previous final, and starting the next set clears it

- **Scenario:** The kettlebell on the face and in the app list
- **Given:** the complication is on my face and the watch app is in the recents list
- **When:** I look at either
- **Then:** both show a kettlebell (a handle arc over a round body): the complication draws it in the face's tint in every family, and the app's icon is the same kettlebell in iron on chalk white, so it stands out on a dark watch, not the system's bullseye placeholder ([#88](https://github.com/idvorkin/exercise-analyzer/issues/88), Igor: "maybe make it a kettlebell"; the first cut on the phone icon's teal was "too subtle")

- **Notes:** The complication cannot talk to the phone: it reads a shared App Group container that the watch app
  writes on each status and reloads through WidgetKit. WidgetKit throttles reloads, so the count on the face is
  refreshed on transitions (record, finish, cancel, the final count arriving) and every 10 s while a set rolls,
  not per rep; the timer is a date, so it ticks without any update. A Preview writes nothing to the face. The
  complication's bundle id is `…watchkitapp.face` (the `.complication` id could not be registered to the team).
  The face needs no workout: outside one, wrist-down still suspends the app (018). The phone drops its last set when a set starts,
  so the face holds the previous final in face.json across the set and puts it back when the set lands none;
  Done and Cancel look alike at the stop, so it also shows for the instant before the phone says "analyzing".

- **Issues:** [#70](https://github.com/idvorkin/exercise-analyzer/issues/70) read as "on the wrist"; [#75](https://github.com/idvorkin/exercise-analyzer/issues/75) the App Group registration; [#88](https://github.com/idvorkin/exercise-analyzer/issues/88) a kettlebell, not the system bullseye; [#143](https://github.com/idvorkin/exercise-analyzer/issues/143) a Cancel wiped the previous final

---

### User Story 045:

- **Summary:** The final count reaches the wrist
- **Status:** implemented in [0ea930c](https://github.com/idvorkin/exercise-analyzer/commit/0ea930c); on phone + watch since 2026-09-13, Igor's check pending; "Analyzing…" is `OfflinePass.awaitingLastSet` in [d0b4333](https://github.com/idvorkin/exercise-analyzer/commit/d0b4333), so a missing pose model takes it down too (the 2026-11-07 audit, finding 4), `OfflinePassTests` on the host (Linux), the app build and the phone to verify
- **Why:** the watch dropped to "Phone ready" the moment the camera stopped, and the live count it showed is not the one the offline pass settles a few seconds later; Igor walked to the phone to learn the set.

#### Use Case:
- **As a** lifter who tapped Done on the watch
- **I want to** see the set's final count on the watch once the phone has finished analyzing
- **so that** I never walk to the phone to learn what the set was

#### Acceptance Criteria:
- **Scenario:** Done from the wrist
- **Given:** a set was recorded and finished from the watch
- **When:** the phone's offline pass completes, a few seconds after Done
- **Then:** the watch shows "Analyzing…" while the pass runs and then a "Last set" caption over "12 reps · Kettlebell Swing · 1:02" above the Record button until the next set starts; a pass that cannot land a count (interrupted, cancelled, nothing recorded, its trim failed, another set opened, no pose model) takes "Analyzing…" down with it, and the phone's progress bar too

- **Notes:** Wire: `WatchStatus.lastSet` (reps, exercise, seconds, when), optional, ignored by an old watch app.

- **Issues:** [#67](https://github.com/idvorkin/exercise-analyzer/issues/67)

---

### User Story 046:

- **Summary:** Rest timer on the wrist
- **Status:** implemented in [da516fd](https://github.com/idvorkin/exercise-analyzer/commit/da516fd); on phone + watch since 2026-09-13, Igor's check pending; the late permission reply (#52) in [88768f5](https://github.com/idvorkin/exercise-analyzer/commit/88768f5), verified on the host and the watch simulator; the log names (#145) in [6a17b25](https://github.com/idvorkin/exercise-analyzer/commit/6a17b25), verified by build; on the watch since 2026-09-26, Igor's check pending (the tap at the rest length, the names in the next pulled log); no late double tap on a raise after the rest ended (#171) in [535b964](https://github.com/idvorkin/exercise-analyzer/commit/535b964), verified by the watch simulator build, the wrist pending; the rest cleared when a workout starts (#273) in [972b563](https://github.com/idvorkin/exercise-analyzer/commit/972b563), verified by the simulator build (the watch target compiled), the wrist pending
- **Why:** rest length is the one number between sets, and the watch is the only screen on the lifter; it showed nothing between Done and the next Record.

#### Use Case:
- **As a** lifter resting between sets
- **I want to** see on the watch how long I have rested since Done and be tapped at my rest length
- **so that** rest is a number I read, not a guess

#### Acceptance Criteria:
- **Scenario:** A 90 s rest
- **Given:** a set just ended from the watch and the rest length is set to 90 s
- **When:** 90 s pass
- **Then:** the watch has been counting the rest up under the Record button since Done (inside a workout the page's head carries it, 050), taps twice at 90 s (once, no repeat), and Record clears the count; a Preview and its Cancel leave the count alone (story 047)

- **Scenario:** A new set before the tap is scheduled
- **Given:** a set ended and the watch is still waiting for notification settings or the permission answer
- **When:** I start the next set before that reply arrives
- **Then:** the old reply schedules no notification or tap, including if another rest has already started

- **Scenario:** Permission arrives during the rest
- **Given:** the rest length was 90 s when the set ended
- **When:** the notification permission answer arrives 25 s after Done
- **Then:** the tap is scheduled for the remaining 65 s, at 90 s after Done alongside the displayed count

- **Scenario:** Permission arrives after the rest deadline
- **Given:** the rest length was 90 s when the set ended
- **When:** the notification settings or permission answer arrives at or after 90 s
- **Then:** no late tap is scheduled and the rest count keeps counting until Record

- **Scenario:** The wrist comes up long after the rest ended
- **Given:** a 90 s rest outside a workout, the wrist down so the watch app is suspended
- **When:** I raise the wrist three minutes after Done
- **Then:** the notification tapped at 90 s, and the raise brings no second, late double tap (the 2026-09-28 review, #171)

- **Scenario:** A new workout starts with no rest (#273)
- **Given:** yesterday's workout ended with a set, so the wrist still counts a rest from it
- **When:** I start a workout on the watch
- **Then:** the rest count is gone and no tap is pending; the first rest of this workout starts at its first Done or saved set (Igor, 2026-10-15: "the rest needs to reset when I started a workout")

- **Notes:** Watch only, no phone change; the rest length is a watch setting (60, 90, 120, 180 s). With the wrist
  down the app is suspended, so the tap at 90 s is a scheduled local notification on the watch (one permission
  prompt, on the watch, the first time; the notification is scheduled once the answer is known, so the first
  rest taps too if the answer precedes its deadline); without that permission the count still shows, the tap does not come, and the log says so.

- **Issues:** [#67](https://github.com/idvorkin/exercise-analyzer/issues/67); [#52](https://github.com/idvorkin/exercise-analyzer/issues/52) a late permission reply must not schedule a tap for another rest; [#145](https://github.com/idvorkin/exercise-analyzer/issues/145) the rest events were double-prefixed in the phone log; [#272](https://github.com/idvorkin/exercise-analyzer/issues/272), [#273](https://github.com/idvorkin/exercise-analyzer/issues/273) a new workout showed the last workout's rest

---

### User Story 047:

- **Summary:** Preview the shot from the wrist before recording
- **Status:** implemented in [4bf497b](https://github.com/idvorkin/exercise-analyzer/commit/4bf497b), [b3defc0](https://github.com/idvorkin/exercise-analyzer/commit/b3defc0) and the review fixes of [2c9cc58](https://github.com/idvorkin/exercise-analyzer/commit/2c9cc58); verified on the host, the simulator (the eight watch states, the six checks) and by two code reviews; on the phone since 2026-09-14 and the watch since 2026-09-16, Igor's check pending; the heart-rate chip (#106) in [d272cbd](https://github.com/idvorkin/exercise-analyzer/commit/d272cbd), verified on the watch simulator (workoutViewfinder), on the watch since 2026-09-22; VIEWFINDER in watch mode (#144) in [9120516](https://github.com/idvorkin/exercise-analyzer/commit/9120516), verified on the host, on the phone since 2026-09-26
- **Why:** Igor, 2026-09-14: "Can I start with two different buttons for Record? Start Recording, Start Viewfinder. Normally, when I start on my watch, I don't know if I'm in frame or not. I walk away from my phone, set my phone up, and think I'm in frame. Then I walk to my watch, make sure I'm good, maybe adjust the camera a bit, and then I hit Start."

#### Use Case:
- **As a** lifter who set the phone on the rack and walked to the bar
- **I want to** open the camera from the wrist without recording, check the framing, and start the set from the picture
- **so that** the set starts with me in frame instead of finding out afterwards I was not

#### Acceptance Criteria:
- **Scenario:** Framing from the wrist
- **Given:** the phone is ready on the tripod and the watch app is open
- **When:** I tap Preview on the wrist
- **Then:** the picture fills the face with the in-frame capsule and Record · Camera · Cancel, and nothing is recorded: no rep is counted or buzzed, the exercise detector sees none of the framing, the phone's count reads VIEWFINDER, and the phone follows into watch mode as for Record

- **Scenario:** Record from the preview
- **Given:** the preview is up on the wrist
- **When:** I tap Record
- **Then:** the set records from that moment, with the count and the time from zero and the four recording buttons in place of the three

- **Scenario:** Cancel from the preview
- **Given:** the preview is up on the wrist
- **When:** I tap Cancel
- **Then:** the camera stops and nothing is left behind; the rest count and the last-set line on the idle page are exactly as before the Preview

- **Scenario:** Preview as the phone app goes to the background
- **Given:** the watch shows the phone ready, and I tap Preview
- **When:** the phone app goes to the background before the command reaches it
- **Then:** the phone posts its notification and the tap opens the camera without recording; once the watch knows
  the phone is in the background it offers only "Send a reminder to the phone", which starts a set, not a Preview

- **Scenario:** Record while the phone locked itself in the preview
- **Given:** the preview is up and the phone has locked (iOS stops the camera)
- **When:** I tap Record on the wrist
- **Then:** no recorder is armed on a stopped camera; the phone posts its notification and the tap starts the set the moment the app is in front

- **Scenario:** My heart rate while I frame the next set
- **Given:** a workout is running on the wrist (048) and the sensor reads 128
- **When:** I tap Preview
- **Then:** a "♥ 128" chip sits under PREVIEW, the same chip the recording page carries. If a strength workout is resting, REST sits beside PREVIEW (050). Outside a workout there is no heart-rate chip.

- **Notes:** Wire: `WatchStatus.viewfinder` (`recording` stays "the camera is live"; `rolling` is
  `recording && !viewfinder`, the recorder is writing) and `WatchCommand.viewfinder`. On the phone,
  `beginRecording` creates the recorder without touching the camera; `camera_start` carries `viewfinder` and
  `record_start` carries the seconds spent framing. The Record notification carries the flag, so the tap
  route opens into the preview too. The phone's own Live still records from the first frame (story 001).

- **Issues:** [#73](https://github.com/idvorkin/exercise-analyzer/issues/73); [#106](https://github.com/idvorkin/exercise-analyzer/issues/106) Igor: "Heart rate on watch preview"; [#144](https://github.com/idvorkin/exercise-analyzer/issues/144) the phone in watch mode read "0 reps" instead of VIEWFINDER

---

### User Story 048:

- **Summary:** The whole gym session is one workout on the wrist, with heart rate and a clock, across every set
- **Status:** implemented in [b2df153](https://github.com/idvorkin/exercise-analyzer/commit/b2df153); verified on the host (`WorkoutTests`), the watch simulator (`just watch-screens`: workout, workoutEnd, workoutRecording) and the phone simulator; on the phone and the watch since 2026-09-16, Igor's check pending (the Health permission, heart rate, the mirrored session, the workout in Health); the shortened workout line on Workouts (#185) in [6d7b5db](https://github.com/idvorkin/exercise-analyzer/commit/6d7b5db), verified on the simulator (`SWING_WORKOUTS_FOLDED=1` screenshot), on the phone since 2026-10-01; the workout picked up again after the watch app restarts (#190) in [403f58e](https://github.com/idvorkin/exercise-analyzer/commit/403f58e), built and launched on the watch simulator, the recovery itself not yet run (it needs the wrist); a set counted while the app was down in [a457ca6](https://github.com/idvorkin/exercise-analyzer/commit/a457ca6), by build only; the sets by exercise on the wrist (#206) in [a857c51](https://github.com/idvorkin/exercise-analyzer/commit/a857c51) and [2e3236d](https://github.com/idvorkin/exercise-analyzer/commit/2e3236d) (in the order they first appeared), by build only, not seen on a screen; "N sets · M reps" dropped for the drawings (#206) in [abe909f](https://github.com/idvorkin/exercise-analyzer/commit/abe909f), and back in their place only when no set has a drawing in [323c0cb](https://github.com/idvorkin/exercise-analyzer/commit/323c0cb), both by build only, not seen on a screen; Start's ask to continue the workout that just ended (#238, Igor picked A with ten minutes on the 2026-10-17 decisions page) built on `feat/2026-10-17-heart-now-194-195`: `WorkoutCarry` on the wrist (`WorkoutCarryTests`) and the phone's join of the running workout to the session it continues (`WorkoutIndex.joining`, `WorkoutJoinTests`), both on the host; lint only, the watch simulator and the wrist pending; the joined average weighs a merged session by its parts' time, not its span (ea-4md), on the host (`WorkoutJoinTests`); a wrist message landing after End no longer brings the saved workout back as running (#344: on Nov 1 one arrived 100 ms after `workout_saved` and "Since 12:05 PM · on the watch" stayed until the next workout) on `fix/2026-11-05-bug-pull`, by build only, to verify on the phone at the next End; the wrist ends the session after its ending message is through, or 3 s on, and the phone amends the just-saved row from a late ending message (ea-iwi), in [91919f1](https://github.com/idvorkin/exercise-analyzer/commit/91919f1), [538692c](https://github.com/idvorkin/exercise-analyzer/commit/538692c), [36ebaae](https://github.com/idvorkin/exercise-analyzer/commit/36ebaae) and [710ad23](https://github.com/idvorkin/exercise-analyzer/commit/710ad23), lint, the host tests and an unsigned `just build-sim` (phone and watch) only, to verify on the wrist and phone (`watch_workout_session_end`, `workout_late_ending`) at the next End or Discard
- **Why:** Igor, 2026-09-16, from the gym: "Let's figure out how to do this with the workout mode and this will be the workout. We need to think through keeping the workout alive across many analysis sessions. I'm doing multiple exercises and warming up and stuff but let's figure out how to make this workout and record the whole workout. Need to think about what my workout UI looks like on the watch. Should probably have heart rate on there and a timer. Those are probably the big ones before the control."

#### Use Case:
- **As a** lifter training for an hour with warm-ups, several exercises and rests between sets
- **I want to** start one workout on the watch when I walk in, see my heart rate and the session clock on the wrist the whole time, and record and analyze as many sets as I like inside it
- **so that** the watch records the workout the way it records a run, and the sets I film are the sets of that workout rather than loose clips

#### Acceptance Criteria:
- **Scenario:** A workout outlives its sets
- **Given:** I started a workout on the watch before the first set
- **When:** I record a set, review it on the phone, rest, record another, and pause the camera between them
- **Then:** the watch shows the same workout throughout, with heart rate and the elapsed time above the recording controls, and it ends only when I end it, not when a set ends, a pass finishes or the phone app leaves the front

- **Scenario:** Starting the workout
- **Given:** the watch app open, on any of its idle pages (phone ready, phone in the background, or not connected)
- **When:** I tap Start workout (the first time: Health asks once to share workouts and read heart rate)
- **Then:** the page heads with WORKOUT, the clock counting from now, the heart rate as soon as the sensor reports it, and no sets line until the first set; Start workout is gone and Record and Preview sit below the head

- **Scenario:** Health access turned off (#351, #352)
- **Given:** Health's permission for the app was turned off, or reset by a reinstall (2026-11-08: every start got "Not authorized" and no heart rate showed on the wrist or the phone)
- **When:** I tap Start workout
- **Then:** Health's sheet shows when anything was never answered; when it was answered no, Health will not ask again, so the workout still starts and counts sets, and red text under the buttons reads "No heart rate: Health access is off. On the iPhone: Health › your picture › Apps › Exercise Analyzer › Turn On All" (`watch_workout_health_off`; `watch_workout_auth` carries sharing)
- **Status:** built on `fix/2026-11-09-hr-access` (ea-690), installed on the phone and watch 2026-11-09; heart rate came back once Health access was turned on again; the Health-off line itself to verify on the wrist

- **Scenario:** The phone shows the workout too
- **Given:** a workout running on the wrist and the phone app open
- **When:** I look at the phone
- **Then:** a green strip under the count reads "Workout 42:10 · ♥ 128 · 6 sets" (the sets recorded since Start), and Workouts' Today header carries "Since 9:02 AM · ♥ 128 · on the watch" by the lifter sign (#185)

- **Scenario:** The sets by exercise on the wrist (#206)
- **Given:** a workout running on the wrist, three swing sets filmed and two get-up sets typed
- **When:** I read the workout page
- **Then:** under the heart rate a line reads "[swing] 3 [get-up] 2", each exercise's drawing then its sets, and no "5 sets · 34 reps" line (Igor, 2026-10-06: "drop n sets reps, the icons are enough"), in the order they first appeared, as the phone's Today header does mid-workout (#192); no reps per exercise, and the line is absent before the first set; when sets are counted but none has a drawing (an exercise name the watch does not know, a tally saved before #206) "5 sets · 34 reps" stands in its place; it survives a restart with the rest of the tally (#190) (Igor, 2026-10-06, by voice: "show sets and exercises completed like I see it on the workouts view"; "just those coarse details are fine")

- **Scenario:** Ending the workout
- **Given:** a workout with sets in it
- **When:** I scroll to the bottom of the workout page and tap End workout
- **Then:** the workout is written to Health once (functional strength training, its duration and heart rate, one activity per recorded set), the wrist returns to the idle page, and Workouts' day header carries "9:02 AM · 58 min · ♥ 128" by the lifter sign (#185), with no "Since … on the watch" line left behind, even when the wrist's last message reaches the phone after the end (#344); Discard asks first and writes nothing anywhere, and the sets recorded inside it stay in Workouts either way; the wrist ends the session only once its ending message (Discard, or the earlier end of "Looks like you're done") is through to the phone, or 3 s on, and a phone that still hears it after the end corrects the workout it just saved (removed on Discard, cut to the earlier end), so the phone's list never keeps a discarded workout or the longer end (ea-iwi)

- **Scenario:** The watch app comes back mid-workout (#190)
- **Given:** a workout is running and the watch app is closed, crashes, or the watch restarts it
- **When:** the watch app opens again
- **Then:** it picks the running workout back up from Health: the workout page with its clock from the real
  start, its sets and reps so far (kept on the watch per workout), the heart rate again, the phone mirrored
  again, and End workout where it was (`watch_workout_recovered` in the log); a set whose count the phone
  finished while the app was down is counted once the workout is back, once; with no workout running it
  opens idle as before

- **Scenario:** Start again right after End continues that workout (#238)
- **Given:** I ended a 24-minute workout of 11 sets a minute ago (End, not Discard)
- **When:** I tap Start workout and pick Continue on "Continue the workout that ended 1 min ago?"
- **Then:** the workout page's clock reads from the first part's start and its drawings carry those 11 sets with
  the new ones; Health gets a second workout (an ended session cannot resume), and the phone shows one
  workout from the first start while it runs, as it already does once both end (#169); New workout starts a
  fresh clock and sets on the wrist, the phone still joins the two (#169); with the last End ten minutes or
  more ago, after a Discard, or with no workout yet, Start asks nothing

- **Notes:** The four decisions, taken 2026-09-16 (design canvas "Workout on the Wrist"): the workout starts by hand on the watch, not with the first Record, so the warm-up counts; the workout page is what the wrist shows whenever the camera is not live, including while the phone reviews a set, and Done returns to it; Pause (040) freezes the camera only, the workout clock runs through rests like a run's; the watch carries the session on its own (that is what `HKWorkoutSession` buys), so a killed or unreachable phone ends nothing and the phone picks the mirrored session up again when it returns. The build: `WorkoutController` on the watch owns the `HKWorkoutSession` + `HKLiveWorkoutBuilder`, mirrors it to the phone (`startMirroringToCompanionDevice`) and sends `WorkoutWire` through the mirrored session; `WorkoutMirror` on the phone adopts the session (`workoutSessionMirroringStartHandler`, installed at launch so a background launch gets it too) and keeps ended workouts in `Documents/workouts.json` (`WorkoutIndex`). The wrist counts sets from the pass's final counts (045) that arrive after Start; the phone counts the sets recorded since Start from its own store, so the two can differ by a set still analyzing. The 2026-09-13 research on the cost of a workout session (permission prompt, a workout in Health per session, battery, chrome, the lifecycle) still holds and is below.

- **Issues:** [#82](https://github.com/idvorkin/exercise-analyzer/issues/82); [#81](https://github.com/idvorkin/exercise-analyzer/issues/81) (reviewing a paused set on the phone without ending it) was Igor's first ask the same morning and is folded into this; [#238](https://github.com/idvorkin/exercise-analyzer/issues/238) Igor: "On quick restart workout ask if want to continue" (Oct 8: End, then Start 64 s later; [#237](https://github.com/idvorkin/exercise-analyzer/issues/237), its duplicate, read as a crash); [#344](https://github.com/idvorkin/exercise-analyzer/issues/344) Igor: "Workout never ended"

---

### User Story 050:

- **Summary:** Rest time stays on the wrist in Preview and beside the workout clock
- **Status:** implemented in [bda4c00](https://github.com/idvorkin/exercise-analyzer/commit/bda4c00); verified on the watch simulator (`just watch-screens`: viewfinder, workout, workoutStart); on the watch since 2026-09-18, Igor's check pending; the drop from the last set's peak (#195) built on `feat/2026-10-17-heart-now-194-195` (Igor picked build on the 2026-10-17 decisions page): the peak is `SetHeartPeak` in ExerciseCore (`SetHeartPeakTests`, host), fed by `WorkoutController`, with the resting screenshot states seeded at a 157 peak; the line made one text after the 49 mm face wrapped the drop and the 40 mm truncated it, verified on the watch simulator (`just watch-screens`, the workout state on the 49 mm and the 40 mm: "128 · −29 BPM · 42:13" on one line); the cardio rest rule (ea-6zv) on `cardio-live-surfaces-6zv`, verified on the host (`LiveWorkoutFaceTests`), watch check pending
- **Why:** Igor, 2026-09-18, from the gym: "When in watch preview keep time since last rep on small. On watch. Include time since last rep not just total work out time."

#### Use Case:
- **As a** lifter framing the next set from the wrist, inside a workout
- **I want to** keep seeing how long I have rested while the Preview is up, and see the rest next to the workout clock
- **so that** I start the next set on my rest length instead of on the session total, which tells me nothing between sets

#### Acceptance Criteria:
- **Scenario:** Rest rides along in Preview
- **Given:** a set ended 1:42 ago outside a workout or during a strength workout, and the rest length is 90 s
- **When:** I tap Preview on the wrist
- **Then:** a small "REST 1:42" chip sits beside PREVIEW, counting, orange because it is past 90 s, and whole inside the face; Record clears it as it clears the rest count today (046)

- **Scenario:** Rest on the workout page
- **Given:** a strength workout is running and a set ended 1:42 ago
- **When:** I look at the workout page
- **Then:** the head reads "REST · 1:30" over "1:42", large, orange because it is past the rest length (white before it), and under it "♥ 128 BPM · 42:13" with the workout clock small and green; there is no second rest line further down

- **Scenario:** How far the heart has come down from the set (#195)
- **Given:** a strength workout is running, the last recorded set peaked at 157 and ended 1:42 ago, and the wrist reads 128 now
- **When:** I look at the workout page's rest head
- **Then:** its heart line reads "♥ 128 · −29 BPM · 42:13": the rate now and its drop from that set's peak, so the wrist tells me how recovered I am the way the phone's row says "♥ 157 · −8" afterwards (053); before the first recorded set, while a set records, and when the heart is not below the peak (it has risen since, or sits on it), the line is the plain "♥ 128 BPM" of 048; a set typed by hand changes no peak (Igor, 2026-10-05: "Heart rate in watch shown delta from last set peak")

- **Scenario:** No rest, no flip
- **Given:** a strength workout is running and no set has ended yet, or a set is recording, or the workout is ending
- **When:** I look at the workout page
- **Then:** the head is WORKOUT over the session clock, as in story 048, and ENDING… while the workout is ending

- **Scenario:** The session clock stays large on cardio (ea-6zv)
- **Given:** an elliptical or another cardio workout is running, and I have just finished recording a set
- **When:** I look at the workout page and open Preview
- **Then:** the head keeps the workout name, session clock and heart rate. Preview keeps the heart-rate chip and its camera controls. The wrist shows no set-rest clock or REST chip and schedules no rest alert for that set.

- **Notes:** The rest is the timer of story 046, which starts at Done, a few seconds after the last rep; no second clock, and watch only. Igor picked 91B on the board of 2026-09-18 ("agreed"): between sets the rest is the number acted on, so it is the large one; 91A kept it small on the heart-rate line. Outside a workout the idle page keeps its "Rest 1:42" line under the buttons (046). The set's peak for the drop (#195) would be the wrist's own: the highest reading from Record to 30 s after Done (the phone's rule for a set's peak, 053), kept until the next Record; the watch already keeps the workout's max for Health.

- **Issues:** [#91](https://github.com/idvorkin/exercise-analyzer/issues/91); [#195](https://github.com/idvorkin/exercise-analyzer/issues/195) the drop from the last set's peak on the rest head (host `SetHeartPeakTests`)

---

### User Story 059:

- **Summary:** Add a set I forgot to record to the workout, with its count typed on the wrist
- **Status:** implemented in [0c07704](https://github.com/idvorkin/exercise-analyzer/commit/0c07704), [7a86049](https://github.com/idvorkin/exercise-analyzer/commit/7a86049) (#154, the exercise on the count page); verified on the host (`HandSetTests`), by build (the signed phone and watch apps) and on the watch simulator (`just watch-screens`: setByHand, setByHandExercise); on the phone and the watch since 2026-09-28, Igor's check pending; the page reopens on the last set typed by hand (#183) in [fdc4d11](https://github.com/idvorkin/exercise-analyzer/commit/fdc4d11), verified on the host (`HandSetTests`) and by the watch build, not yet on the watch; a tap on a typed set opens the sheet (#203) in [29b4899](https://github.com/idvorkin/exercise-analyzer/commit/29b4899) and Remove from Workouts on its sheet (#204) in [b1422e2](https://github.com/idvorkin/exercise-analyzer/commit/b1422e2), by build; the count page opens on the exercise's usual count (#196) in [b65936b](https://github.com/idvorkin/exercise-analyzer/commit/b65936b), verified on the host (`HandSetTests`) and by build, get-ups on 2 since 2026-10-10 (#235), verified on the host; the lost-set log events (#197) in [0b07c08](https://github.com/idvorkin/exercise-analyzer/commit/0b07c08), by build; the saved set shown in the drawings line, not "N sets · M reps" (#206), in [abe909f](https://github.com/idvorkin/exercise-analyzer/commit/abe909f) and [323c0cb](https://github.com/idvorkin/exercise-analyzer/commit/323c0cb), by build only; none seen on a screen; a typed set the phone never got, by the wrist's application context and out of the stuck transfer (#197), in [6a2eb46](https://github.com/idvorkin/exercise-analyzer/commit/6a2eb46) and the review fix after it (the taken ids kept across launches), verified on the host (`HandSetTests`) and by the simulator build, the recovery itself pending the phone; the page as three big rows with drawing and bell tiles (ea-xrf, Igor picked A on the 2026-10-17 Lavish page) in [1989efe](https://github.com/idvorkin/exercise-analyzer/commit/1989efe) and the review fix after it (Save the green checkmark at top right, − and + give the reps row the Crown), verified on the host (`just test`, lint) and the simulator (the build, `just watch-screens` setByHand and setByHandExercise on the Apple Watch SE 3 40mm), the watch install pending; 36 kg on the Crown and as a tile, the tiles scrolling ([#334](https://github.com/idvorkin/exercise-analyzer/issues/334), Igor: "Add 36 as a kb weight"), on `fix/2026-10-31-kb-36`, host `just test`, the watch build and screenshots pending; 8 kg dropped so the tiles are two rows ([#343](https://github.com/idvorkin/exercise-analyzer/issues/343)) on `fix/2026-11-01-rest-and-kg`, host `HandSetTests`, compiled for the simulator, the watch screenshots pending; no "+ Set by hand" on a cardio workout (ea-6zv) on `cardio-live-surfaces-6zv`, verified on the host (`LiveWorkoutFaceTests`)
- **Why:** Igor, 2026-09-25, from the phone: "Let's add a watch button. Rep happened if I forgot to record." Decided 2026-09-26: a watch button adds one unrecorded set to the running workout, its count typed on the wrist, no video, no score, marked "by hand" in Workouts.

#### Use Case:
- **As a** lifter in a workout who did a set without tapping Record
- **I want to** add that set from the watch with the number of reps I did
- **so that** the workout's sets and reps are the ones I did, not only the ones the camera saw

#### Acceptance Criteria:
- **Scenario:** Adding a forgotten set
- **Given:** a workout is running on the wrist (048), the camera is not live, and I just did 8 swings without recording them
- **When:** I turn the Crown past Preview and tap "+ Set by hand", a full-width button under Preview and above
  the pickers (Record and Preview stay where they are; Igor's pick, 2026-09-26)
- **Then:** a count page opens with the exercise on top (the last set I typed on the wrist; with none typed, the exercise picker's choice, or the last set's exercise when the picker is on Auto, Kettlebell Swing with no set yet), one large number in the middle starting at the exercise's usual count when it has one (get-ups 2; swings, Bulgarian and split squats 10; #196, Igor: "tgu 5 swing 10, Bulgarian and split squats 10, everything else whatever last", then #235 on 2026-10-08: "Tgu manual default to 2"), else that set's count (10 when there is none), a − and a + either side of it, and the weight under them, as rows (next scenario), with Save the green checkmark at top right; picking an exercise with a usual count in the list sets the number to it

- **Scenario:** Every value a big target, and the Crown's one shown (ea-xrf)
- **Given:** the count page is open (Igor, 2026-10-17: "the tap targets really are hard to use for setting weights.
  They need more room and obvious clicking to switch between exercises, reps, and sets"; he picked A of the Lavish
  page)
- **When:** I look at it and tap a row
- **Then:** it is three full-width rows of at least 44 pt, the exercise (its drawing and name), the reps with − and +,
  and the weight, all on a 40 mm face without scrolling, with Save the green checkmark at top right beside the
  close button; the reps row opens green, the row the Crown turns; a tap on another row, or on − or +, moves the
  green and the Crown to it; the exercise row opens the drawings, three across and 52 pt each, and a second tap on the
  green weight row opens every bell, None and 12 … 36 kg (36 for #334; no 8, #343, Igor: "Drop 8 kg, fit on 2
  lines"), as 44 pt tiles in two rows of four; one tap on a drawing or a tile picks it and closes; the page's close button cancels, so there is no Cancel button

- **Scenario:** Typed sets between filmed ones (#183)
- **Given:** I typed 9 pull-ups by hand, then filmed a set of split squats, or the watch app relaunched since
- **When:** I open the count page again
- **Then:** it opens on Pull-Up and 9, not on the filmed exercise (Igor: "Watch remembers a last exercises by hand")

- **Scenario:** Choosing the exercise on the count page (#154)
- **Given:** the count page reads "Kettlebell Swing ⌄" over 8, and the set I did was split squats
- **When:** I tap the exercise row and tap the split-squat drawing in the grid that opens (the current one is
  outlined in white; ea-xrf replaced the word list)
- **Then:** the grid closes, the row reads the split-squat drawing and "Split Squat" over the same 8, the Crown steps
  the count again, and Save adds 8 split squats; the exercise picker on the workout page keeps its own choice

- **Scenario:** Setting the count
- **Given:** the count page reads 10
- **When:** I turn the Digital Crown down two clicks, or tap − twice
- **Then:** it reads 8, one rep per click or tap with a tick of haptic each; it stops at 1 and at 200, and the − and + are 44 pt targets

- **Scenario:** Saving the set
- **Given:** the count page reads 8 swings, in a workout of 6 sets and 47 reps
- **When:** I tap Save, the green checkmark at top right
- **Then:** the wrist is back on the workout page with "[swing] 7" in its sets line at once, the last-set line reads "8 reps · Kettlebell Swing · by hand", and the rest count starts from the save as Done starts it (046)

- **Scenario:** A typed set the phone never got (#197)
- **Given:** I saved a set on the wrist and the phone's WatchConnectivity took the transfer but never handed it to the app (two of 05 Oct's sets, found lying in the phone's Inbox two days later with ten log lines back to 14 Sep)
- **When:** the phone app is next open with the watch in reach, or merely opens
- **Then:** the set is in Workouts anyway, once: the wrist's application context carries its last eight typed sets and the phone takes each new id from it (`set_by_hand` where: watch_context as it arrives, stored_context from the one stored at launch), and at launch and on coming back the phone reads the sets out of the stuck transfers themselves (where: watch_inbox, `watch_inbox` counts them); the phone keeps the ids it took by any road across launches, so a set deleted since is not brought back

- **Scenario:** Cancelling
- **Given:** the count page is open
- **When:** I tap the page's close button (×)
- **Then:** nothing is added: the workout's sets and reps, the last-set line and the rest count are as they were before the button

- **Scenario:** The set on the phone's workout page
- **Given:** the set was saved on the wrist and the phone app is open on the running workout's page (053)
- **When:** I read the page
- **Then:** the set's row sits at the time of the save with "8 [swing]" and a "by hand" tag in place of the picture and the score capsule, and a thin mark at that time on the heart-rate chart; the heart numbers come from Health as for any set; the row ends in a pencil, not a chevron, and a tap on it opens "Set exercise and reps" (there is no video; #203, Igor: "how do I edit what I did and count on the screen when there's manual workouts"), as does a tap on its mark (#178, story 053) and its long press (062), which also offers "Remove from Workouts…" (056); the sheet of a typed set has "Remove from Workouts…" under Save, which asks "Delete?" as the long press does and then closes the sheet (#204, Igor: "the set exercise and rep scheme probably needs a delete button"); the green strip and the day header count it among the sets and reps (the header only the sets while the workout runs, #192, story 012)

- **Scenario:** The set in the day list
- **Given:** the same set
- **When:** I open Workouts' day list
- **Then:** the set's card is the exercise's drawing with "8 reps · by hand", no score, and it counts in the exercise row's sets and reps and in the folded day's chips (012)

- **Scenario:** No workout running
- **Given:** no workout is running on the wrist
- **When:** I look at the idle page
- **Then:** there is no add-a-set button: a set typed on the wrist belongs to a workout, so Start workout comes first and the button appears with the workout page

- **Scenario:** No set by hand on a cardio workout (ea-6zv)
- **Given:** an elliptical or another indoor cardio workout from Other… is running on the wrist
- **When:** I turn the Crown down the ready, not-connected, phone-in-background or workout-only page
- **Then:** I see the controls for that page, End and Discard, and machine rows only for a workout with a machine (085). Yoga has no machine rows. A strength workout alone offers "+ Set by hand" (Igor, on the elliptical: "When I'm elliptical do not set reps").

- **Scenario:** An outdoor workout uses the light-session page (ea-6zv)
- **Given:** an outdoor run, walk or hike is running on the wrist
- **When:** I look at the workout page
- **Then:** the light-session page shows the clock, heart rate, End and Discard. It offers no "+ Set by hand" or machine rows.

- **Scenario:** The phone out of reach
- **Given:** a workout is running and the phone does not answer (in the background, locked or out of range)
- **When:** I save a set by hand, from "+ Set by hand" under Retry on the not-connected page or under "Send a
  reminder to the phone" on the background page (those pages have no Preview)
- **Then:** the wrist counts it at once as above, and the set reaches the phone's Workouts as soon as the phone hears from the watch again, once, with the time it was saved

- **Notes:** A set with no clip: its entry carries the exercise, the count, the time and a "by hand" source, no
  thumbnail, no score, no analysis, and the re-analysis of a new `AnalysisVersion` (story 015) skips it. It goes
  to the phone as queued user info (the path `logEvent` already takes), not a command, so an unreachable phone
  loses nothing; the set's id is made on the wrist so a repeat delivery is one set. The wrist counts it in
  `WorkoutController.sets`/`reps` beside the pass's final counts (045). Health gets no activity for it (an
  activity needs a start and an end, and the set has only an end); the workout's duration and heart rate cover
  it anyway. The button is not on the recording or Preview pages: while the camera is live the set is being
  recorded. The count page is a sheet (the watch app has no navigation stack to swipe back through), so its
  close button stands in for the swipe back. The rules are `HandSet` in ExerciseCore (the start count and
  exercise, the 1…200 clamp, the user-info wire, the entry, one per id; host tests in `HandSetTests`); the entry's
  source is `RecentEntry.Source.byHand`, which an index from before it never carries. Log: `watch_set_by_hand` on
  Save, `set_by_hand` (with `duplicate`) on the phone ([DEBUGGING.md](../DEBUGGING.md)).

- **Issues:** [#136](https://github.com/idvorkin/exercise-analyzer/issues/136),
  [#154](https://github.com/idvorkin/exercise-analyzer/issues/154) (choose the exercise on the count page),
  [#196](https://github.com/idvorkin/exercise-analyzer/issues/196) (the usual counts), [#235](https://github.com/idvorkin/exercise-analyzer/issues/235) (get-ups open on 2), [#203](https://github.com/idvorkin/exercise-analyzer/issues/203) (tap to edit on the phone), [#204](https://github.com/idvorkin/exercise-analyzer/issues/204) (Remove on the sheet), [#197](https://github.com/idvorkin/exercise-analyzer/issues/197) (two typed sets never reached the phone, 2026-10-05: `watch_set_by_hand` carries the queue's length, `watch_set_by_hand_sent` the transfer's end, and the phone logs a set it cannot read; cause open), [#343](https://github.com/idvorkin/exercise-analyzer/issues/343) (8 kg off the wrist's bells)

---

### User Story 061:

- **Summary:** Log sit-ups and half-kneeling rotations by hand, though the camera cannot count them
- **Status:** implemented in [674216e](https://github.com/idvorkin/exercise-analyzer/commit/674216e); verified on the host (`HandSetTests`) and by build; on the phone and the watch since 2026-09-28, Igor's check pending
- **Why:** Igor, 2026-09-27, from the phone: "An exercise to teach you sit-ups, even if I don't support videos. Also add half-kneeling rotations."

#### Use Case:
- **As a** lifter whose workout includes moves the camera does not analyze
- **I want to** type a set of them on the wrist like any forgotten set
- **so that** the workout's sets and reps include everything I did

#### Acceptance Criteria:
- **Scenario:** Typing a set of sit-ups
- **Given:** a workout is running and I open "+ Set by hand" (059)
- **When:** I tap the exercise, pick the sit-up (or half-kneeling rotation) drawing, set 20 and tap Save
- **Then:** the set counts on the wrist as "20 reps · Sit-Up · by hand", and the phone's workout page and day list
  show it with its own drawing and colour (mint for sit-ups, indigo for rotations) and "20 sit-ups"

- **Scenario:** The camera never tries to count them
- **Given:** the exercise menus that choose what the camera analyzes, on the phone and the wrist's picker
- **When:** I open either
- **Then:** Sit-Up and Half-Kneeling Rotation are not offered there; they appear only in the count page's drawings

- **Notes:** `ExerciseKind.sitUp` / `.halfKneelingRotation` with `countOnly`; the analysis pickers list
  `ExerciseKind.analyzable`, `ExerciseMode` refuses a count-only value (a stored mode falls back to Auto), and
  the detector never returns one. `CountOnlyAnalyzer` stands in for `makeAnalyzer()` and counts nothing. The two
  drawings match the glyph family; Igor approved both in Lavish on 2026-09-28 ("Both approved").

- **Issues:** [#158](https://github.com/idvorkin/exercise-analyzer/issues/158)

---

### User Story 064:

- **Summary:** The running wrist workout sits on the phone's lock screen and in the Dynamic Island, one tap back to the app
- **Status:** implemented in [50388e1](https://github.com/idvorkin/exercise-analyzer/commit/50388e1); verified on the host (`WorkoutTests`) and the simulator (`SWING_LIVE_WORKOUT=30`: `live_activity` start, and chronod rendered the activity from the Controls extension); on the phone since 2026-09-28, Igor's check pending (the look of the activity in a real workout); rest first, the reps by exercise and the last set (#181, #182) in [f68618b](https://github.com/idvorkin/exercise-analyzer/commit/f68618b), verified on the host (`WorkoutTests`) and by build, on the phone since 2026-10-01, Igor's check pending (the look on the lock screen); rest from Done for a trimmed or paused recording in [34fb243](https://github.com/idvorkin/exercise-analyzer/commit/34fb243), [27b63c0](https://github.com/idvorkin/exercise-analyzer/commit/27b63c0) (the stop stamped at the tap), verified on the host (`WorkoutTests`) and by build; two lines for many exercises and the VoiceOver names in [cf13f60](https://github.com/idvorkin/exercise-analyzer/commit/cf13f60), by build only, the two-line layout not yet seen on a screen; a cardio workout's name, figure and clock, no REST and no "0 sets · 0 reps" (ea-6zv), on `cardio-live-surfaces-6zv`, verified on the host (`LiveWorkoutFaceTests`, `WorkoutTests`)
- **Why:** Igor, 2026-09-27, from the phone: "Can we leave an icon at the top so I can get back to the workout app if I switch out or want to come back?" Picked the same day: a Live Activity. Story 044's rejection of one stands for the recording phone only; between sets the phone does sit locked or in another app.

#### Use Case:
- **As a** lifter in a wrist workout who switched to music or messages between sets
- **I want to** see the workout at the top of the phone and tap it to get back
- **so that** returning to the app is one tap, not a hunt through the app switcher

#### Acceptance Criteria:
- **Scenario:** In another app mid-workout
- **Given:** a workout runs on the wrist, 6 sets and 47 reps in, and I opened Spotify on the phone
- **When:** I look at the top of the screen
- **Then:** the Dynamic Island shows the green figure and the workout's clock counting up; pressed, it shows WORKOUT, the clock, ♥ 128 and "6 sets · 47 reps"; a tap opens the app

- **Scenario:** On the lock screen
- **Given:** the same workout and the phone locked
- **When:** I wake it
- **Then:** the lock screen carries WORKOUT with the clock large, ♥ and sets · reps; a new set shows at once, heart rate refreshes at most every 30 s

- **Scenario:** Between sets, the rest first (#181, #182)
- **Given:** the workout is 24 minutes in, with 45 swings, 4 get-ups and 8 pull-ups, the last set 15 swings whose recording stopped a minute ago
- **When:** I wake the phone, or look at the Dynamic Island
- **Then:** the lock screen carries REST with the rest clock large, counting up from the end of that recording (the moment Done stopped it, whatever the trim kept or a pause dropped), and ♥ 142 with the workout clock "24:10" small beside it; under them "[swing] 45 [get-up] 4 [pull-up] 8" by each exercise's drawing, and "last 15 [swing]"; a set typed by hand ends at its save; before the first set it shows WORKOUT and the workout clock as above. The Dynamic Island shows the last exercise's drawing and the rest clock, and pressed, the same lines; a workout of more exercises than one line holds takes two lines, no count cut, and VoiceOver reads each as "45 swings" and "last set, 15 swings" (Igor, 2026-09-30: "the current sets and reps I've done, like I have in the workout summary with a little [icons], and … my last thing"; "restoration to work out times in smaller"; he picked B, rest first, and "the end of the recording" on the 2026-10-01 decisions page)

- **Scenario:** A cardio workout is cardio, not sets (ea-6zv)
- **Given:** an elliptical (or any type but strength: a run, a bike, a row, an outdoor walk) runs on the wrist, 20 minutes in, with no set recorded
- **When:** I wake the phone, or look at the Dynamic Island
- **Then:** the lock screen carries ELLIPTICAL (the type's name) in green with the workout clock large and ♥ 131 beside it, and no "0 sets · 0 reps"; the Dynamic Island shows the elliptical's figure, not the lifter, with the workout clock, and pressed, "Elliptical", ♥ and the clock; it never shows REST, so its large clock is always the workout's; a set recorded during it still shows its drawing and reps, and its sets · reps, as on any workout (080, #356). The type is the one the wrist is recording: an elliptical started under 30 minutes after a strength hour reads ELLIPTICAL here, though its page, joined to the hour (#238), reads strength (080) (Igor, on the elliptical: "When I'm elliptical do not set reps")

- **Scenario:** A recorded cardio set is corrected or deleted (ea-6zv)
- **Given:** my running elliptical workout's Live Activity shows one recorded set with 8 reps
- **When:** I correct that set to 5 reps on the phone or delete it
- **Then:** the lock screen and expanded Dynamic Island show 5 reps in both the total and the exercise breakdown after the correction, and both lines disappear after deletion

- **Scenario:** A future-dated import does not count in the running session (ea-6zv)
- **Given:** an elliptical workout is running on the wrist
- **When:** I save the analysis for a Photos clip dated tomorrow
- **Then:** its set stays out of the Live Activity's headline, exercise breakdown and last set. The bounds are the wrist session's start through now.

- **Scenario:** The workout ends
- **Given:** the activity is up
- **When:** I end or discard the workout on the wrist
- **Then:** the activity goes at once

- **Scenario:** A workout that started while the app was away
- **Given:** I started the workout on the wrist with the phone app in the background
- **When:** I next open the app
- **Then:** the activity starts then (iOS lets an app start one only from the front), and stays up when I leave again

- **Notes:** `WorkoutLiveActivity` in the app follows `WorkoutMirror.live`: start (from the front only; `deferred` logged
  once otherwise), update per `WorkoutGlance.shouldShow` (ExerciseCore, host tests: sets or reps at once, heart rate
  every 30 s), end on `ending` or nil. The clock is `Text(timerInterval:)` from the start, so it needs no update.
  `WorkoutActivityAttributes` is declared in the app and in the Controls extension with the same name and shape
  (ActivityKit matches by name; the extension cannot link the app). Since #181 the extension links ExerciseCore and
  compiles `Shared/` (the exercise drawings and colours) with the app. The reps by exercise, last set and cardio
  headline come from the phone's sets that started within the wrist session (`WorkoutGlance.with(sets:in:)`). The
  watch uses the same cardio rest rule for its workout clock and Preview (050). The view is
  `WorkoutActivityWidget` in `ControlsBundle`. `NSSupportsLiveActivities` in Info.plist. Launch leaves an
  activity from a previous run alone until the mirror hears of the workout (its first nil is not an end). Log:
  `live_activity` (action: start, end with reason ended / discarded / replaced, deferred, disabled, failed).

- **Issues:** [#161](https://github.com/idvorkin/exercise-analyzer/issues/161), [#153](https://github.com/idvorkin/exercise-analyzer/issues/153) (the report it was split from), [#181](https://github.com/idvorkin/exercise-analyzer/issues/181) and [#182](https://github.com/idvorkin/exercise-analyzer/issues/182) the rest-first layout

---

### User Story 071:

- **Summary:** Tell the watch I am not recording videos for a while, and it runs the workout without them
- **Status:** built 2026-10-10 (#236); verified by the phone and watch simulator builds and `just watch-screens` (noVideos); not on the wrist yet
- **Why:** Igor, 2026-10-08, from the phone (#236, dictated: "Add no phone button to say for a while no phone use palmed"), explained 2026-10-10: "a mode for 'not recording videos for a while': workout tracking only, without videos (on the watch and phone), that he can turn back on when he wants". Some sessions the phone stays in the bag: the wrist should not keep waiting for it or offering Record.

#### Use Case:
- **As a** lifter who is training without the camera today
- **I want to** tell the watch once that there are no videos for a while
- **so that** the wrist is a workout tracker (the workout, sets by hand, rest, heart rate) and stops talking about the phone, until I turn videos back on

#### Acceptance Criteria:
- **Scenario:** No videos for a while
- **Given:** the watch app is on any idle page (phone ready, phone in the background, or not connected)
- **When:** I turn the Crown to the bottom and tap "No videos for a while"
- **Then:** the page shows the video-slash art and "No videos for a while: workout only", with Start workout, the rest picker and, in a workout, "+ Set by hand" (its count page picks the exercise); nothing about the phone (no "Not connected", no "Last heard", no Retry or reminder, no phone error), no Record, no Preview; the button reads "Videos again" in orange; the phone's log carries `watch_no_videos on true` and, when the phone hears of it, `no_videos_mode on true`

- **Scenario:** It stays until I say otherwise
- **Given:** the mode is on and the watch app relaunched, or the phone came within reach
- **When:** I look at the watch
- **Then:** it is still in the no-videos page; sets typed by hand reach the phone as they always do (the queued user info and the context), and the phone's Workouts shows an orange dot on the round Live button (VoiceOver: "No videos for a while, from the watch: workout only"; the line over the old bar until #280), and Live still records if I tap it there

- **Scenario:** Videos again
- **Given:** the mode is on
- **When:** I tap "Videos again"
- **Then:** the idle page comes back as the phone's state has it (Record, Preview and the phone's status), `watch_no_videos on false` is logged, and the orange dot on the phone's Live button goes

- **Notes:** The mode is the watch's (`PhoneLink.noVideos`, kept in its defaults), told to the phone in the application context beside the typed sets (a context is whole each time, so both keys go together); the phone (`VideoPoseSession.noVideos`) only shows and logs it. The watch keeps pinging the phone in the mode (cheap, and the sets ride the usual roads), it just says nothing about the answers: the error line shows only the workout's errors. No exercise picker: it is the phone's choice and talks to the phone, so with the phone in the bag a pick would fail; the exercise is picked on the count page (#154), which opens on the last set typed. Screenshot state `noVideos`.

- **Issues:** [#236](https://github.com/idvorkin/exercise-analyzer/issues/236)

---

### User Story 076:

- **Summary:** The watch records my wrist's motion during every filmed set and keeps it with the set's count, so a watch-only counter can be built from my own sets
- **Status:** implemented, step 1 of #260 (record and label; the counter is step 2, not built), in [aacd43b](https://github.com/idvorkin/exercise-analyzer/commit/aacd43b), the sensor stopped at the track's cap in [1c95203](https://github.com/idvorkin/exercise-analyzer/commit/1c95203), the label held until the link is up and the track written off the main actor in [0488eac](https://github.com/idvorkin/exercise-analyzer/commit/0488eac): `MotionTrack`, `MotionTrackBuilder`, `MotionLabel`, `MotionPending`, `MotionFolder` in ExerciseCore, `MotionCapture` on the watch, the receiving side in `WatchBridge`; verified on the host (`MotionTrackTests`, 8 tests, on a Linux toolchain); watch build and a wrist session pending
- **Why:** Igor, 2026-10-11 (#260): "Maybe let's start recording the data … Record the data, get the user's input, and then see if we can build the model." Every filmed set already has a count, so every set recorded from now on is a free label.

#### Use Case:
- **As a** lifter whose sets are counted by the camera today
- **I want to** have the watch quietly record its motion during each set, labelled with the set's count
- **so that** a rep counter for the wrist alone can be tried and judged on my own sets, as the camera's analyzers are on fixtures

#### Acceptance Criteria:
- **Scenario:** A filmed set inside a workout is recorded
- **Given:** a workout runs on the watch
- **and Given:** the phone is recording a set
- **When:** I press Done
- **Then:** the watch has recorded its device motion (user acceleration, gravity, rotation rate, 50 Hz) from the recorder rolling to its stopping, the phone has it as `Documents/motion/motion-<start ms>.json`, and the log has `watch_motion` with its samples, seconds, bytes and bytes per minute

- **Scenario:** The set's count labels its track
- **Given:** a set's track reached the phone
- **When:** the pass's final count reaches the wrist (story 045's last set)
- **Then:** the phone writes `motion-<start ms>.label.json` beside it with the reps and exercise; a count whose clip length is not the track's (a cancelled set's track) or that came more than 15 minutes after the set, or the same last set told again, labels nothing

- **Scenario:** Outside a workout nothing is recorded
- **Given:** no workout runs on the watch
- **When:** the phone records a set
- **Then:** the wrist records no motion: without the workout session the app is not kept alive wrist-down, and the cost stays at the minutes a set is on

- **Scenario:** The phone is away
- **Given:** the phone was out of reach when the set ended, or the watch app relaunched before the file left
- **When:** the link comes back (the watch's session activates)
- **Then:** the track goes when it can, and any still on the watch is queued again (`watch_motion_resent`); the phone keeps one copy per id

- **Notes:** Always on inside a workout rather than behind a switch: the workout session already keeps the app awake and the heart rate on, device motion for the length of a set costs little next to that, and a switch would be one more thing to remember for data that is only useful if it piles up; `watch_motion`'s bytes per minute and rate are there to revisit that. Rows are integers (milliseconds; thousandths of a g; thousandths of a rad/s), about 150 KB per minute of set, capped at 10 minutes. The label is the camera's count; a count kept by hand on the phone later lives on the set and wins when tracks become fixtures (typed beats measured). Sets typed by hand on the wrist have no start, so no track. The motion folder is not mirrored to iCloud: it stays on the phone until step 2 pulls it. No permission prompt: raw device motion asks none (`CMMotionActivityManager` and the pedometer would).

- **Issues:** [#260](https://github.com/idvorkin/exercise-analyzer/issues/260)

---

### User Story 077:

- **Summary:** The watch notices I've stopped and offers to end the workout when my heart came down
- **Status:** built on `feat/2026-10-29-workout-end` ([#330](https://github.com/idvorkin/exercise-analyzer/issues/330)): the rule is `WorkoutQuiet` in ExerciseCore (`WorkoutQuietTests`, 7 host tests), the ask and the earlier end in `WorkoutController`, `WorkoutWire.endedAt` to the phone; the watch build and a wrist session pending, including whether Health takes an end earlier than the session's (`workout_ended` with `saved`)
- **Why:** Igor, 2026-10-27 (#330): "If leave gym then end workout and let me trim end time." His 9:05 AM workout ran to 1:34 PM with his heart back at resting from about 10:20, and was discarded. On 2026-10-29 he picked this ask, the phone's trim (078) and leaving the gym as an option (079).

#### Use Case:
- **As a** lifter who sometimes walks out of the gym without ending the workout on the watch
- **I want to** be asked, once my heart has been resting a while with no set, whether I'm done, with the end set to when I stopped
- **so that** Health gets the hour I trained, not the afternoon after it

#### Acceptance Criteria:
- **Scenario:** A quarter hour at rest after the last set
- **Given:** a workout runs on the watch, with at least one set or the heart up a minute or more (a slow warm-up never asks)
- **and Given:** my heart has stayed within 30 BPM of my resting rate (Health's newest, 65 when it has none) for 15 minutes with no set; a rise above that line for under a minute does not restart the 15 minutes
- **When:** the next heart reading arrives
- **Then:** the wrist taps and asks "Looks like you're done" with End at 10:20 (the time my heart came down) and Keep going; End at 10:20 writes the workout to Health ending at 10:20 and the phone's row ends there too, its average and peak heart rate from the readings up to 10:20 (`watch_workout_quiet_ask`, then `watch_workout_end` with `end_s_ago`), never before the last set; if Health refuses the earlier end, the workout ends at the tap instead of being lost (`watch_workout_failed` with retry) and Trim end (078) takes it back; Keep going asks again after another 15 minutes at rest, offering the same time; a set at any point cancels the ask and starts the 15 minutes over

- **Issues:** [#330](https://github.com/idvorkin/exercise-analyzer/issues/330)

---

### User Story 079:

- **Summary:** With End when I leave on, walking out of the gym ends the workout at the moment I left
- **Status:** built on `feat/2026-10-29-workout-end` ([#332](https://github.com/idvorkin/exercise-analyzer/issues/332)): the rule is `LeavingPlace` in ExerciseCore (`LeavingPlaceTests`, 5 host tests), the watch's location in `LeaveWatcher`, the toggle under Start; the watch build, the location prompt and a real walk out of the gym pending (whether fixes keep coming wrist-down, `watch_leave_left`)
- **Why:** Igor, 2026-10-27 (#330): "If leave gym then end workout and let me trim end time." On 2026-10-29: "3 as well as an option. Gym can be where we start the workout."

#### Use Case:
- **As a** lifter who forgets the watch when the workout is over
- **I want to** have the workout end itself once I've left the place I started it, if I turn that on
- **so that** a forgotten workout stops at the gym door, not hours later, with no gym to set up first

#### Acceptance Criteria:
- **Scenario:** Leaving the gym with the option on
- **Given:** End when I leave is on (under Start on the watch; turning it on asks once for the watch's location)
- **and Given:** I started a workout, and the watch's first fix within 100 m is taken as the gym
- **When:** two fixes in a row within 100 m are each more than 300 m (plus their own doubt) from it
- **Then:** the wrist taps and the workout ends as End does, two minutes before the first fix away (never before the last fix still near the gym, the first minute after Start, or the last set) (`watch_leave_left`, then `watch_workout_end` with `end_s_ago`); a single stray fix, a vague fix, the car park, or the watch's remembered place from before Start end nothing; with the option off the watch never reads location for leaving (an outdoor walk, run or hike's route is 094's, and the two share the one location permission), and the phone's Trim end (078) corrects whatever the door time got wrong

- **Issues:** [#332](https://github.com/idvorkin/exercise-analyzer/issues/332)

---

### User Story 080:

- **Summary:** An elliptical session is started from the watch and lands in Health as an elliptical workout
- **Status:** implemented in [32b2665](https://github.com/idvorkin/exercise-analyzer/commit/32b2665), built on `feat/2026-10-29-workout-end` ([#333](https://github.com/idvorkin/exercise-analyzer/issues/333)): `WorkoutKind` on `WorkoutWire` and `StoredWorkout` in ExerciseCore (`WorkoutTests`, host), Elliptical under Start on the watch, the workout line's word and sign on the phone; the watch and phone builds and a wrist session pending. An elliptical's page has no sets to add (#356) in [e554136](https://github.com/idvorkin/exercise-analyzer/commit/e554136), on `fix/2026-11-10-elliptical-ipad-zoom` (ea-aq0), by build only; the iPad was on d1e9136 (2026-10-17), before this story and 082's sign. Changed for #371 in [940988d](https://github.com/idvorkin/exercise-analyzer/commit/940988d): the running workout's page takes the wrist's type (`WorkoutIdentity.resolve`), so while it runs the chart adds no set either (on the phone on Nov 12 the page read strength and a tap opened "Add a set at 9:04 AM"); a running workout joined to the session before it (#238) keeps the type only when that session shares it, as an ended line does, so Workouts' running line for a strength hour then an elliptical now reads as strength, without the elliptical sign. Verified: host `swift test` (`WorkoutTimelineTests`: a running elliptical's page is an elliptical; `WorkoutJoinTests`: strength then elliptical is strength, elliptical then strength is strength, two ellipticals an elliptical). The running workout's other surfaces (the Live Activity, the Now bar, the wrist's Set by hand) follow its type too (ea-6zv) on `cardio-live-surfaces-6zv`, verified on the host (`LiveWorkoutFaceTests`)
- **Why:** Igor, 2026-10-29: "Add another type of workout where it's an elliptical workout"

#### Use Case:
- **As a** lifter who also does cardio on the elliptical at the gym
- **I want to** start an elliptical workout from the same watch app
- **so that** Health and my Workouts list show it as elliptical, not as another hour of strength training

#### Acceptance Criteria:
- **Scenario:** Starting an elliptical workout
- **Given:** no workout runs on the watch
- **When:** I tap Elliptical under Other… below Start workout (a button of its own until #339, story 081)
- **Then:** the workout page heads with ELLIPTICAL and the clock and heart rate as a workout does (048); End writes an elliptical (indoor) workout to Health; Workouts' line reads "Elliptical · 7:02 AM · 30 min · ♥ 131" with the elliptical sign; it never asks to continue the last workout (#238), and a line that merges it with a strength workout under 30 minutes apart (#169) is the strength line

- **Scenario:** An elliptical's page has no sets to add (#356)
- **Given:** an elliptical workout (or any type but strength) with no sets recorded inside it, on the phone or the iPad, still running on the wrist or saved (#371; Igor, on the elliptical: "When I'm elliptical do not set reps")
- **When:** I open its page and tap the heart-rate chart
- **Then:** the page shows its times, heart rate and chart, with its type's sign at top right once it is saved (Change type, 082; while it runs the page has no sign, ea-elliptical-sign, Igor's call); no "0 sets · 0 reps · work 0:00 · rest 0:00" line, no "No sets were recorded inside this workout." and no kg; a tap on the chart opens no "Add a set" sheet, so no weight is asked; a set that was recorded during it still shows as on any workout (Igor, 2026-11-10: "If it's an elliptical workout don't let me set weights and put the little icon in the corner for elliptical"). While it runs, the lock screen and Dynamic Island (064) show the wrist session's type, and the Now bar follows the joined page's type (058). The wrist keeps the session clock after a set, omits the Preview REST chip (050), and offers no "+ Set by hand" (059) (ea-6zv).

- **Issues:** [#333](https://github.com/idvorkin/exercise-analyzer/issues/333), [#356](https://github.com/idvorkin/exercise-analyzer/issues/356), [#371](https://github.com/idvorkin/exercise-analyzer/issues/371)

---

### User Story 081:

- **Summary:** Any cardio session, a run, a walk, a ride, a row, stairs, HIIT or yoga, starts from the watch and lands in Health as that workout
- **Status:** built on `feat/2026-11-01-workout-types` ([#339](https://github.com/idvorkin/exercise-analyzer/issues/339)): `WorkoutKind` grows seven kinds with their Health activity types in ExerciseCore (`WorkoutTests`, host), Other… and its tiles under Start on the watch; the watch build and a wrist session pending
- **Why:** Igor, 2026-11-01: "Let me select other exrcises like jogging or somethign too"; "I guess run is indoor for now"

#### Use Case:
- **As a** lifter who warms up or finishes with cardio at the gym
- **I want to** pick that cardio from a short list on the watch when I start
- **so that** Health and my Workouts list record a run as a run and a row as a row, not as strength training

#### Acceptance Criteria:
- **Scenario:** Starting a run
- **Given:** no workout runs on the watch
- **and Given:** Start workout still starts the gym hour in one tap, and Other… sits under it
- **When:** I tap Other… and then Run among the tiles Elliptical, Run, Outdoor run, Walk, Treadmill, Hike, Bike, Row, Stairs, HIIT and Yoga (Walk is the outdoor walk and Treadmill the gym's indoor one, 091; Outdoor run and Hike are 093)
- **Then:** the workout page heads with RUN; End writes an indoor run (no GPS route) to Health; Workouts' line reads "Run · 7:02 AM · 30 min · ♥ 151" with the runner sign; a later Start workout never asks to continue the run (#238), though a gym hour that ended before the run still is offered; two runs under 30 minutes apart are one Run line, and a run beside a row or a strength workout is a plain line

- **Issues:** [#339](https://github.com/idvorkin/exercise-analyzer/issues/339); [#409](https://github.com/idvorkin/exercise-analyzer/issues/409) (Walk was the indoor treadmill walk, so an outdoor walk reached Larry as a treadmill; 091)

---

### User Story 085:

- **Summary:** On a cardio machine, the machine, its incline and its intensity are set from the wrist in a few taps, and each change reaches Larry with the time it was made
- **Status:** implemented in [2164c87](https://github.com/idvorkin/exercise-analyzer/commit/2164c87), [7240397](https://github.com/idvorkin/exercise-analyzer/commit/7240397) (ea-jap, #382), verified on the host (`WorkoutEventsTests`: the machine on the first message rides `started` with no `level`, a change is one `level` at the wrist's time and a repeat none, a message without a machine never clears it, an older watch's message decodes, each kind's machine and the steps' range) and the watch simulator (`just watch-screens`, workoutMachine: ELLIPTICAL over the clock and "♥ 128 BPM", then "Incline 6" outlined green and "Intensity 8", − and + either side; the strength shots unchanged); the Crown, the two-second settle, the tap and a real `level` reaching the Cockpit from a wrist session, pending (the simulator has no mirrored workout); `started` waiting for the wrist's first message (ea-o4q) on `fix/ea-o4q-started-machine`, verified on the host (`WorkoutEventsTests`: the stand-in then the machine is one `started` with it and no `level`, the stand-in alone sends nothing until a set, a tick or `ended` is due and then `started` first, a stream saved before it decodes) and the simulator (`SWING_LIVE_WORKOUT` against a stand-in Cockpit, `started` still sent); the mirrored session's order on the phone, pending
- **Why:** Larry, 2026-11-24 (igor2-88g.1620), on Igor's ask from the elliptical that morning: a machine object on `started` and every tick, "plus a 'level' event type the moment he changes incline or intensity … so heart rate can be read per level"

#### Use Case:
- **As a** lifter on the elliptical (or a treadmill, a bike, a rower, the stairs) with the watch on my wrist
- **I want to** tell the watch the machine's incline and intensity as I change them on the machine
- **so that** Larry can read my heart rate against each level, without me stopping to type anything on the phone

#### Acceptance Criteria:
- **Scenario:** The machine rows on a cardio workout
- **Given:** a workout started as Elliptical, Run, Treadmill, Bike, Row or Stairs under Other… (080, 081, 091)
- **When:** I look at the workout page
- **Then:** under the head sit three full-width rows of at least 44 pt: "Incline" and "Intensity", each "—" until I set it, then the machine's name (Elliptical for an elliptical, Treadmill for a run or a treadmill walk, Bike, Rower, Stairs); a strength, HIIT or yoga workout and an outdoor walk (091) have no machine rows

- **Scenario:** Turning the intensity up
- **Given:** the machine rows of a running elliptical workout
- **When:** I tap Intensity (it turns green and takes the Crown) and turn the Crown, or tap its − and + (44 pt), from "—" to 8
- **Then:** the first step starts from the last intensity I set on that machine (else 1 for intensity and 0 for incline), each step is one whole number with a tick, 0 to 30; two seconds after the last step the setting is taken, the wrist taps once, and the phone's next `level` event to the Cockpit carries the machine, incline and intensity at the time of that last step, once, however many steps it took (`watch_machine_set`); every tick from then carries it

- **Scenario:** A different machine
- **Given:** a running cardio workout
- **When:** I tap the machine's name and pick Treadmill among the tiles Elliptical, Treadmill, Bike, Rower and Stairs
- **Then:** the name changes, incline and intensity go back to "—", and a `level` event says the new machine

- **Scenario:** The setting survives a restart
- **Given:** a set machine in a running workout
- **When:** the watch app restarts and takes the workout up again (#190)
- **Then:** the rows show the machine and its setting as before, and no `level` event is sent for it again; a workout started with only the machine's name sends it on `started` and no `level` until I set a number

- **Scenario:** The machine picked at Start, heard after the session (ea-o4q)
- **Given:** a walk started on the wrist, so its machine is Treadmill from the first moment
- **When:** the phone is handed the workout's session a second before the wrist's first message reaches it
- **Then:** the Cockpit's `started` carries Treadmill, at the wrist's start, and no `level` follows it; `started` waits for the wrist's first message, and goes without one only when a set is saved or the workout ends before any message came, so a workout whose messages never arrive still says `started` and `ended`

- **Notes:** the watch is the one place the setting is made; the phone, which sends the events (084), takes it from the workout's messages from the wrist and keeps the last one it heard, so a message without a machine (an older watch build, a restart's first message) never clears it. The phone holds a stand-in for the workout from the moment Health hands it the session (the session's start and type), and that stand-in is not the wrist's word on the machine: on DDE051BE (2026-11-26) it sent `started` with no machine at 18:15:18 and a `level` with Treadmill at 18:15:19. Incline and intensity are the numbers the machine shows, with no unit.

- **Issues:** ea-jap; [#376](https://github.com/idvorkin/exercise-analyzer/issues/376) (the events); ea-o4q (`started` without the machine, then a `level` a second later)

---

### User Story 086:

- **Summary:** A set typed on the wrist takes its weight as plates on a bar, the 65 lb bar among them, as the phone's does
- **Status:** implemented on `feat/2026-11-24-watch-barbell-375` (ea-3xw), verified on the host (`WatchBarbellTests`: 155 lb on the 65 lb bar and how it is spoken, a wrist-typed set crossing with its plates, a stuck transfer read past the plates' nested object, the wrist opening on the last plates or bell, the phone's status carrying the last plates and an older status decoding) and the watch simulator (`just watch-screens`, setByHandBarbell: "155 lb" over "45/side", the bars 45, 58 and 65 with 65 green, the 45 plate "×1"; setByHand unchanged at "kg 24"); the phone's three-bar sheet by build only (no launch hook opens it); the plate taps and press and hold on the wrist, and a typed set reaching the phone and the Cockpit, pending on the watch and phone; the "−" beside each plate and "Empty bar" (ea-71t) on `fix/ea-71t-watch-plates`, verified on the host (`BarbellTests`, the core's take-off and empty unchanged) and the watch simulator (Apple Watch SE 3 40 mm, setByHandBarbell before and after, setByHandBarbellEnd after), the taps on the wrist pending
- **Why:** Igor, 2026-11-15 (#375), from the gym: "Reveras lungea shod be weights on a side 10 25 35 45 and manual. Them show full weight x2 + 65"; the phone got plates on 2026-11-24 (083, #377), the wrist kept its bells

#### Use Case:
- **As a** lifter doing barbell lunges with the phone out of reach
- **I want to** tap the plates I loaded on the watch's Set by hand
- **so that** the set is logged at its real weight without walking to the phone

#### Acceptance Criteria:
- **Scenario:** Plates on the 65 lb bar from the wrist
- **Given:** Set by hand's count page in a workout, its weight row's tiles open (a second tap on the weight row)
- **When:** I tap "Bar" under the bells, then the 65 tile among the bars (45, 58 and 65 lb) and the 45 plate once
- **Then:** the plates page reads "155 lb" and "45/side"; a tap on a plate (45, 35, 25, 10) puts one on each side, with its count per side on the tile; a side holds at most 8 plates, as on the phone (083, #387), so a ninth tap does nothing; the checkmark closes it and the weight row reads "lb 155"; Save sends the set with its plates, and the phone's row says "155 lb" as one typed there would (083), reaching Larry's Cockpit with the bar and the plates (084)

- **Scenario:** Taking plates off on the wrist (ea-71t)
- **Given:** the plates page with 45, 45 and 10 a side
- **When:** I take one off, or want the bar bare
- **Then:** the plates are one per row, each with its own "−" of at least 44 pt beside it (a target of its own, never inside the plate's tap area), so the first plate's "−" shows on a 40 mm face without scrolling; a tap on "−" takes one of that plate off each side with a click; a "−" whose plate is not on the bar is there but faded and does nothing, so the rows never jump; "Empty bar", under the plates while any plate is on, takes them all off; a press and hold on a plate still takes one off too; the Digital Crown keeps scrolling the page (it cannot say which plate) (as the phone's "−" and "Empty bar", 083, #387, where Igor's holds slid 11–13 pt, were logged as drags and took nothing off)

- **Scenario:** The wrist opens on the last plates
- **Given:** the newest weight of split squats, on the phone or typed on the wrist, is 45 a side on the 65 lb bar
- **When:** I open Set by hand on a split squat
- **Then:** the weight row reads "lb 155" and a tap opens the plates page on that load; "Bells instead" at its bottom goes back to the bell tiles, and a bell picked there replaces the plates

- **Scenario:** The 65 lb bar on the phone
- **Given:** the phone's plate sheet (083)
- **When:** I look at its bars
- **Then:** they read "Barbell 45", "SSB 58" and "Bar 65", and VoiceOver says "155 pounds, 65 lb bar, 45 per side" for 45 a side on the 65

- **Notes:** a set typed on the wrist with plates reaches the phone by the queued transfer and the watch's context, as a bell's does (059, #197); the phone tells the wrist each exercise's last plates beside its last bells. A phone or iPad on a build before this one cannot read a set on the 65 lb bar and drops it, so the phone and the iPad get this build before the watch does. #375's reverse lunge as an exercise of its own and a typed (manual) weight are not part of this story (ea-3xw's follow-up).

- **Issues:** [#375](https://github.com/idvorkin/exercise-analyzer/issues/375); ea-3xw; ea-71t (the wrist took a plate off only by press and hold, as #387 was on the phone)

---

### User Story 090:

- **Summary:** One tap on the watch streams my heart rate to Larry live during a call or a walk, without a fake workout in Health
- **Status:** implemented on `feat/ea-w6po-live-hr` (ea-1np), verified on the host (`LiveSessionTests`: walk or call from Motion's readings, a call is never a workout nor a tile under Other… or in Change type, Health's "other" type read back after a restart, a call's `started` / 10 s `tick` / `ended` not discarded with `kind` `call`, a walk's 30 s ticks, no `set` event during a call) and the watch simulator (`just watch-screens`, Ultra 4 49 mm and SE 3 40 mm: liveCall reads CALL over 12:37 and "♥ 72 BPM", "Live to Larry · nothing saved to Health" and End; idle and noVideos show Other… and Live side by side in the row Other… had alone, the rows below it unmoved; disconnected, background, done, workout, workoutStart and workoutMachine unchanged); the Motion ask, a real mirrored call or walk reaching the Cockpit, and no Health record after a call, pending on the watch and phone
- **Why:** Igor on a call with Larry, 2026-11-25 (context-grabber-w6po, Larry 6a5172041920): "continuous data upload… if I'm on a call, can iOS be pulling it in?"; Larry, 91b07d266c95: ride the /workout events as kind `walk`, or `call` if he isn't walking, "no fake workouts in his rings", save one only for a real walk; acb69297ff22: a call's heart rate is real data (not discarded), ticks every 10 s on a call

#### Use Case:
- **As** Igor on a call with Larry (or Tony), or out on a walk, with the watch on my wrist
- **I want to** start a live heart-rate stream from the watch in one tap
- **so that** Larry can read my heart rate mid-call, every few seconds, not in Health's late batches, while my rings and my Workouts list hold only real workouts

#### Acceptance Criteria:
- **Scenario:** Starting it in one tap
- **Given:** no workout runs on the watch
- **When:** I tap "Live" (a heart, pink, beside Other… under Start workout, so Record stays where it was; VoiceOver says "Live heart rate")
- **Then:** the wrist taps once and starts a light session: WALK if the watch saw me walking in the last two minutes, else CALL (no motion reading, a refused Motion permission or no answer within 2 s is CALL; the first tap asks for Motion and waits up to 20 s for that answer); the head reads that word in green over the session clock and "♥ 72 BPM", the heart rate updating every few seconds

- **Scenario:** The light session's page
- **Given:** a light session runs (CALL or WALK started from Live heart rate)
- **When:** I look at the workout page
- **Then:** under the head it says "Live to Larry · nothing saved to Health" for a call or "End saves the walk to Health" for a walk, then End (green), and Discard (red) for a walk only; no Record, Preview, Set by hand, pickers, machine rows or "No videos for a while"; it never asks "Looks like you're done" (077), End when I leave (079) does not watch it, and a later Start workout never offers to continue it (#238)

- **Scenario:** Heart rate reaches Larry
- **Given:** "Send workouts to Larry" is on (088) and a light session runs
- **When:** the session starts, runs and ends
- **Then:** the phone sends the same /workout events as any workout (084): `started`, a `tick` carrying `hr_bpm`, `hr_avg_bpm` and `hr_max_bpm` every 10 s on a call (Larry and Tony read it mid-call) and every 30 s on a walk, and `ended`, with `kind` `call` or `walk` (the Cockpit takes any kind); a call's `ended` is not `discarded`, so the heart rate Larry took stands; a set recorded during a call sends no `set` event

- **Scenario:** A call saves nothing
- **Given:** a CALL session
- **When:** I tap End
- **Then:** no workout is written to Health (no ring, no Fitness entry) and no line is added to the phone's Workouts; while it runs the phone shows no running workout line, no workout Live Activity, and a set recorded meanwhile is not counted as a workout's

- **Scenario:** A walk is a walk
- **Given:** a WALK session
- **When:** I tap End
- **Then:** Health gets an outdoor walking workout and Workouts gets a Walk line, as a walk started under Other… does (081); Discard writes neither

- **Scenario:** The session survives a restart
- **Given:** a light session runs
- **When:** the watch app restarts and takes the session up again (#190)
- **Then:** it is still a light CALL or WALK with the same page, and a call still saves nothing at End

- **Notes:** A light walk is recorded outdoors and a gym walk (081, the Treadmill tile since 091) indoors; Other…'s Walk tile starts this same light walk (091), which is how a restarted app tells them apart. `call` is Health's "other" activity type, only ever used for a session that is never saved. A phone on a build before this one cannot read a call's messages: the phone gets this build before the watch. Starting the session from Grabber when a call begins (Larry: a Settings switch "Live heart rate on calls", off by default) is not part of this story: Exercise Analyzer's side, the link and the Shortcuts actions Grabber reaches, is story 092 (context-grabber-at59).

- **Issues:** ea-1np; context-grabber-w6po; context-grabber-at59 (starting it from a Grabber call)

---

### User Story 091:

- **Summary:** An outdoor walk is a walk, not a treadmill: Other… offers Walk (outdoors) and Treadmill (the gym's indoor walk) as two tiles
- **Status:** implemented on `feat/409-outdoor-walk` (ea-5qg), verified on the host (`LiveSessionTests`: Other…'s tiles with Walk outdoors and no machine, Treadmill indoors with the treadmill, every other tile its kind; an outdoor walk's `started`, `tick` and `ended` carry `kind` `walk` and no `machine`, with no `level`), an unsigned `just build-sim` (phone and watch) and the watch simulator (`just watch-screens`, Ultra 4 49 mm and SE 3 40 mm: kindPicker shows Elliptical, Run, then Walk (the walker) beside Treadmill (the walker on a treadmill), then Bike and Row, the rest a scroll below; liveWalk reads WALK over 25:13 and "♥ 104 BPM", "End saves the walk to Health" and End, no machine rows); the tap on the wrist, an outdoor walk in Health and its events reaching the Cockpit, and the outdoor flag kept by Trim end and Change type, pending on the watch and phone
- **Why:** Igor on a call, 2026-11-26 10:16 (#409), while his walk reached Larry as "Machine: Treadmill": "that's an outdoor walk. Can you update the app to support outdoor walks as well?" He had tapped Other… → Walk, which was the gym's indoor walk with the treadmill's machine rows (081, 085); the Cockpit's events for that walk (DDE051BE) were `kind` `walk` with `machine` Treadmill

#### Use Case:
- **As** Igor heading out for a walk with the watch on my wrist
- **I want to** start an outdoor walk from Other… as easily as a treadmill walk at the gym
- **so that** Health records an outdoor walk and Larry and Tony hear a walk, not a treadmill

#### Acceptance Criteria:
- **Scenario:** Two walks under Other…
- **Given:** no workout runs on the watch
- **When:** I tap Other…
- **Then:** the tiles read Elliptical, Run, Walk, Treadmill, Bike, Row, Stairs, HIIT and Yoga: Walk wears the walker and Treadmill the walker on a treadmill (093 adds Outdoor run after Run and Hike after Treadmill)

- **Scenario:** An outdoor walk
- **Given:** the tiles under Other…
- **When:** I tap Walk
- **Then:** the wrist starts the same walk as Live heart rate's WALK (090): WALK in green over the session clock and the heart rate, "End saves the walk to Health", End and Discard, with no machine rows, Record, Set by hand or pickers; End when I leave (079) does not watch it, and "Looks like you're done" (077) never asks; End writes an outdoor walking workout to Health with its route (094) and Workouts gets a Walk line with the walker sign

- **Scenario:** The walk reaches Larry as a walk
- **Given:** "Send workouts to Larry" is on (088) and an outdoor walk runs
- **When:** the session starts, runs and ends
- **Then:** the phone sends `started`, a `tick` every 30 s with the heart rate, and `ended`, each with `kind` `walk` and no `machine`, and no `level` event, so the Cockpit never reads a machine for it

- **Scenario:** A treadmill walk stays a treadmill walk
- **Given:** the tiles under Other…
- **When:** I tap Treadmill
- **Then:** the wrist starts the gym's walk as before (081, 085): WALK over the clock, the machine rows with Treadmill, Health gets an indoor walking workout, and the events carry `machine` Treadmill with its incline and intensity

- **Scenario:** Trim end or Change type keeps the walk outdoors
- **Given:** an ended outdoor walk on the phone
- **When:** I trim its end or change its type (078, 082)
- **Then:** the record Health keeps is still outdoors; a gym workout stays indoors

- **Notes:** the wire to the Cockpit does not change shape: both walks are `kind` `walk`, told apart by the treadmill's `machine` (never on an outdoor walk), and no location goes on any event (the Cockpit refuses one). The phone's Workouts line reads Walk for both. The GPS route in Health is 094 (ea-kay); outdoor runs and hikes are 093.

- **Issues:** [#409](https://github.com/idvorkin/exercise-analyzer/issues/409); ea-5qg

---

### User Story 092:

- **Summary:** Another app on the phone (Grabber, as a call starts and ends) starts and ends Live heart rate on the watch without a tap on the wrist
- **Status:** implemented on `feat/at59-live-hr-intent` (context-grabber-at59), verified on the host (`LiveLaunchTests`: the link's start with its kind or none and its end, any other link not ours, the way back by `x-success` / `x-error` with `errorMessage`, the configuration read back both ways and an unknown one left to Motion, the end a message no status is mistaken for, ending only the light session it names) and the simulator (iPhone 17, `SWING_OPEN_URL`: the start link logs `live_hr_launch` with kind call and `ok: false`, the unsigned build having no HealthKit entitlement, then opens `x-error` with the reason; the end link with no session logs "No live heart rate is running" and opens `x-error`); the watch side by build only; the watch opening and starting CALL, the held start after a cold launch, End from the phone, and the Shortcuts actions with the app in the background, pending on the phone and watch
- **Why:** Larry, 2026-11-26 (91b07d266c95, context-grabber-at59): Grabber should start the watch's Live heart rate (090) when a call starts, behind a switch, and end it when the call ends; Health lets only Exercise Analyzer's own phone app open its watch app, so Exercise Analyzer needs a door Grabber can reach

#### Use Case:
- **As** Igor starting a call with Larry in Grabber, the watch on my wrist
- **I want** the call to start and end the watch's live heart rate by itself
- **so that** Larry reads my heart rate on every call without me remembering to tap Live on the wrist

#### Acceptance Criteria:
- **Scenario:** Started by a link
- **Given:** no workout runs on the watch, and the watch is on my wrist and unlocked
- **When:** an app opens `exerciseanalyzer://live-heart-rate/start?kind=call` (or `kind=walk`)
- **Then:** Exercise Analyzer comes to the front, the watch app opens and starts Live heart rate's light session of that kind (090: CALL over the clock and "♥ 72 BPM", "Live to Larry · nothing saved to Health"), with no Motion ask; without `kind`, or with any other, the watch chooses as a tap on Live does (walking in the last two minutes is WALK, else CALL); the phone's log says `live_hr_launch` with the kind and whether the watch answered

- **Scenario:** Back to the app that asked
- **Given:** the link carries `x-success=<url>` (and `x-error=<url>`)
- **When:** the watch has been asked
- **Then:** the phone opens `x-success` once the watch app answered, or `x-error` with `errorMessage` saying why it did not, so the call app is back in front in about a second

- **Scenario:** Started from Shortcuts or Siri
- **Given:** the actions "Start live heart rate" (Kind: Call, Walk, or empty) and "End live heart rate" in Shortcuts
- **When:** a shortcut runs "Start live heart rate"
- **Then:** the watch starts the session as from the link, without Exercise Analyzer coming to the front, and the action fails with the reason when the watch did not answer

- **Scenario:** Ended by the call's end
- **Given:** a light CALL or WALK session started by Live heart rate, on the wrist or from the phone
- **When:** an app opens `exerciseanalyzer://live-heart-rate/end`, or a shortcut runs "End live heart rate"
- **Then:** the watch ends it as its own End would (090: a call saves nothing, a walk is saved), with the wrist's tap; the phone's log says `live_hr_end` with whether the watch was told

- **Scenario:** A real workout is never ended from outside
- **Given:** a gym hour or a workout from Other… other than the outdoor walk, run or hike (091, 093) runs on the wrist
- **When:** "End live heart rate" comes, or "Start live heart rate"
- **Then:** nothing changes on the wrist and the phone refuses, so the link goes back by `x-error` and the action fails: Start while any session runs, End when the running session is not a light one (a treadmill walk carries its machine); with no session running, End says there is nothing to end; success means the watch was told, and the watch still checks for itself

- **Scenario:** The watch app was not running
- **Given:** the watch app is closed, or a light session is being taken up again after a restart (#190)
- **When:** the start comes
- **Then:** the watch app opens and starts the session once it has looked for one still running, so a session still running is taken up and no second one starts

- **Notes:** Health opens a watch app only for its own phone app, so the link and the Shortcuts actions are Exercise Analyzer's; no app can run another app's action itself, so Grabber reaches the link (and comes back by `x-success`), and Shortcuts or Siri reach the actions. The end goes to the watch through the running session's own channel, once, never through the status the phone keeps resending, so an old status cannot end a later session; it names the session by its start, and a watch build before this story ignores it. Whether the watch opens while the phone app is in the background (a shortcut run with the phone locked) is the phone's to show.

- **Issues:** context-grabber-at59 (Grabber's switch, a later Grabber PR)

---

### User Story 093:

- **Summary:** An outdoor run and a hike start from Other… as tiles of their own, outdoor workouts in Health that stream to Larry as `run` and `hike`
- **Status:** implemented on `feat/ea-qmy-run-hike` (ea-qmy), verified on the host (`LiveSessionTests`: the tiles in order with Run indoors, Outdoor run and Hike outdoors and no indoor hike; an outdoor run and a hike are light, a treadmill run and an outdoor ride are not; a hike is Health's hiking type (24) with no machine and is in Change type; an outdoor run's and a hike's `started`, `tick` and `ended`, after the phone's stand-in, carry `kind` `run` or `hike` and no `machine`, with no `level`), an unsigned `just build-sim` (phone and watch) and the watch simulator (`just watch-screens`, Ultra 4 49 mm and SE 3 40 mm: kindPicker shows Elliptical and Run, Outdoor run (the runner in a circle) and Walk, Treadmill and Hike (the hiker) unscrolled on the 49 mm, the third row's signs at the 40 mm's bottom edge; liveRun reads RUN over 30:38 and "♥ 152 BPM", "End saves the run to Health" and End, no machine rows; liveWalk still "End saves the walk to Health"); the tap on the wrist, an outdoor run and a hike in Health, their events reaching the Cockpit, and a restart keeping the outdoor page, pending on the watch and phone
- **Why:** [#409](https://github.com/idvorkin/exercise-analyzer/issues/409) asked for an outdoor walk "and likely outdoor run/hike"; 091 did the walk, and Other…'s Run is still the gym's indoor treadmill run (081)

#### Use Case:
- **As** Igor heading out for a run or a hike with the watch on my wrist
- **I want to** start it from Other… in one tap, as I start an outdoor walk
- **so that** Health records an outdoor run or a hike, and Larry hears a run or a hike, not a treadmill

#### Acceptance Criteria:
- **Scenario:** The tiles under Other…
- **Given:** no workout runs on the watch
- **When:** I tap Other…
- **Then:** the tiles read Elliptical, Run, Outdoor run, Walk, Treadmill, Hike, Bike, Row, Stairs, HIIT and Yoga: Run keeps the runner (the treadmill run, unchanged), Outdoor run wears the runner in a circle, Hike the hiker; on a 49 mm face the first six show without scrolling, on a 40 mm the first four, with Treadmill and Hike's signs at the bottom edge

- **Scenario:** An outdoor run
- **Given:** the tiles under Other…
- **When:** I tap Outdoor run
- **Then:** the wrist starts a session like the outdoor walk's (091): RUN in green over the session clock and the heart rate, "End saves the run to Health", End and Discard ("Discard this run?" asks first), with no machine rows, Record, Preview, Set by hand or pickers; End when I leave (079) does not watch it, "Looks like you're done" (077) never asks and a later Start workout never offers to continue it (#238); End writes an outdoor running workout to Health with its route (094) and Workouts gets a Run line with the runner sign

- **Scenario:** A hike
- **Given:** the tiles under Other…
- **When:** I tap Hike
- **Then:** the same session with HIKE over the clock, "End saves the hike to Health" and "Discard this hike?"; End writes an outdoor hiking workout to Health with its route (094) and Workouts gets a Hike line with the hiker sign

- **Scenario:** They reach Larry as a run and a hike
- **Given:** "Send workouts to Larry" is on (088) and an outdoor run or a hike runs
- **When:** the session starts, runs and ends
- **Then:** the phone sends `started`, a `tick` every 30 s with the heart rate, and `ended`, each with `kind` `run` or `hike` and no `machine`, and no `level` event

- **Scenario:** The treadmill stays the treadmill
- **Given:** the tiles under Other…
- **When:** I tap Run or Treadmill
- **Then:** the wrist starts the gym's indoor run or walk as before (081, 085, 091): the machine rows with Treadmill, an indoor workout in Health, and events carrying `machine` Treadmill

- **Scenario:** The session survives a restart
- **Given:** an outdoor run or a hike runs
- **When:** the watch app restarts and takes the session up again (#190)
- **Then:** it is still that outdoor session with the same page, never the gym's page with machine rows

- **Scenario:** Change type knows a hike
- **Given:** an ended workout on the phone
- **When:** I change its type (082)
- **Then:** Hike is among the types, and an outdoor run or hike changed or trimmed (078) stays outdoors in Health (091)

- **Notes:** the tile names are the call Igor can flip: Run stays the treadmill run it has been since 081, so the new tile is "Outdoor run" (unlike Walk, which became the outdoor one in 091). Both runs are `kind` `run` on the wire, told apart by the treadmill's `machine`; `hike` is a new kind (the Cockpit stores any kind as sent) and Health's hiking type. No location goes on any event. A phone or iPad on a build before this one cannot read a hike: the watch's messages for it fail to decode and a synced Hike row is dropped from its Workouts (kept aside, as any unreadable row), so the phone and iPad get this build before the watch. Being light sessions like the outdoor walk, an outdoor run and a hike can be ended by "End live heart rate" (092) as the walk can. The GPS route is 094 (ea-kay).

- **Issues:** ea-qmy; [#409](https://github.com/idvorkin/exercise-analyzer/issues/409)

---

### User Story 094:

- **Summary:** An outdoor walk, run or hike saved from the watch carries its GPS route in Health, and nothing indoors ever reads my location for it
- **Status:** implemented on `feat/ea-kay-gps-route` (ea-kay), verified on the host (`WorkoutRouteTests`: only an outdoor walk, run or hike records, never a call, the gym, the treadmill or an indoor tile, and of Other…'s tiles only Outdoor run, Walk and Hike; never asked is ask, allowed records, denied or restricted is off with the notice; fixes within 50 m from the start on, a vague, invalid or earlier cached fix dropped; End saves the route only for a saved workout with fixes, never on Discard), an unsigned `just build-sim` (phone and watch) and the watch simulator (Ultra 4 49 mm, `WATCH_STATE`: liveWalkNoRoute reads WALK over 25:14, "♥ 104 BPM", "End saves the walk to Health", then "No route: location is off for Exercise Analyzer" in grey, then End; liveWalk unchanged); the asks, a route in Fitness, Discard, location off and a restart, pending on the watch (the unsigned simulator build has no HealthKit, so no session opens there); the route kept by Trim end, Undo trim and Change type (ea-err) on `fix/ea-err-route-kept`, verified on the host (`WorkoutRouteTests`: the fixes kept for a trimmed, retyped or untrimmed record) and by an unsigned `just build-sim`; the route ask on the page, a trimmed and a retyped walk's map in Fitness and the old route's fate, pending on the phone
- **Why:** 091 and 093 saved outdoor workouts with no route (ea-kay): a walk, run or hike in Fitness should show where it went, as Apple's own Workout app does

#### Use Case:
- **As** Igor out on a walk, run or hike with the watch on my wrist
- **I want** the workout Health keeps to carry the route I took
- **so that** Fitness shows its map, while my gym hours, treadmill sessions and calls never read where I am

#### Acceptance Criteria:
- **Scenario:** Which sessions record a route
- **Given:** the watch starts a session
- **When:** it is an outdoor walk, Outdoor run or Hike (Other…'s tiles, 091, 093), or Live heart rate's WALK (090, 092)
- **Then:** the watch records its route; a gym hour, Run (the treadmill run), Treadmill, every other tile under Other… and a CALL never read location for a route

- **Scenario:** The first outdoor session asks
- **Given:** the watch has never asked for location (neither here nor by End when I leave, 079)
- **When:** the first outdoor walk, run or hike starts
- **Then:** Health asks once to save routes along with workouts, and the watch asks for location while the app is in use, saying why ("records the route of an outdoor walk, run or hike to Health"); the session runs meanwhile, its clock and heart rate unchanged; a gym hour never brings either ask

- **Scenario:** End saves the route with the workout
- **Given:** location is allowed and an outdoor session has run with the watch outdoors
- **When:** I tap End, or "End live heart rate" (092) ends it
- **Then:** the location stops at once, Health gets the outdoor workout as before and then its route (fixes within 50 m from the session's start on, at the watch's fitness accuracy), and Fitness shows the map; the watch's log says `watch_route_saved` with the number of fixes

- **Scenario:** Discard keeps no route
- **Given:** an outdoor session records a route
- **When:** I tap Discard and confirm
- **Then:** the location stops at once and nothing goes to Health, route included

- **Scenario:** Location is off
- **Given:** I declined the location ask, or turned it off for Exercise Analyzer
- **When:** an outdoor session starts (or I decline the ask during one)
- **Then:** the session runs and End saves the workout as before, without a route; the page says once, under "End saves the walk to Health", "No route: location is off for Exercise Analyzer", in grey, not as an error; the watch never asks again (Core Location's rule), and the log says `watch_route_off`

- **Scenario:** Nothing to save
- **Given:** an outdoor session where no fix within 50 m came (indoors, a short session, Health refused routes)
- **When:** I tap End
- **Then:** the workout is saved as before, with no route and no word on the wrist; the log says `watch_route_skipped` or `watch_route_failed` with why

- **Scenario:** The route survives a restart
- **Given:** an outdoor session records a route
- **When:** the watch app restarts and takes the session up again (#190)
- **Then:** the route goes on recording from then; End saves what Health kept

- **Scenario:** Trim end, Undo trim and Change type carry a route (ea-err, ea-91u)
- **Given:** an outdoor walk, run or hike with its route in Health, recorded on this phone's watch
- **When:** I trim its end (078), undo the trim, or change its type (082) on the phone
- **Then:** the phone tries to copy the route once Health says the page's edit permission request has been answered. If Health lets the phone read and save the route, Fitness shows the map on the new workout. Change type keeps the whole route. Trim end keeps the fixes up to the new end. Undo trim keeps the fixes retained by the last save. The phone tries to delete the old route after saving the new route and deleting the old workout. The log says `workout_route_carried` with the routes found, the fixes read and kept and whether the save succeeded.
- **And:** the edited workout can still be saved without a route if the request still needs an answer, access is denied, there are no fixes in the kept time, or Health cannot read or save the route. The phone logs the reason in `workout_route_carried` without showing a route error alert.

- **Notes:** the route stays in Health: no location goes to the phone's events or to the Cockpit (which refuses one), and the record's shape on the wire does not change. Live heart rate's WALK records a route because it is the same outdoor walk in Health as Other…'s Walk (the call Igor can flip: a walk on a call around the house then maps the house). "Says once" is once per session, a line on the page, never a tap or an alert; the call Igor can flip is once ever. Battery: location runs only while an outdoor session runs, at Core Location's fitness setting (standard best accuracy, not navigation), and stops on End, Discard or a failed session. Trim end and Change type (078, 082) save the workout again; until ea-err the new record had no route, and the map was gone.

- **Issues:** ea-kay; ea-err (Trim end and Change type lost the route); [#409](https://github.com/idvorkin/exercise-analyzer/issues/409)

---

### User Story 098:

- **Summary:** The watch records all my wrist's motion for the whole workout
- **Status:** not on the wrist yet (ea-w8o): the file format `2c90ff9`, its writer `32a0fb1`, and damaged files kept and gaps marked per sensor `78e28a0` verified on the host; damage in a record's contents `9a31dc4` or the header `cff717a` also starts a second file, verified on the host; the recorder `e6c247a`, in debug builds only and off until switched on, now records every workout in the normal app too, with its off switch in the phone's Settings (100; ea-bgl, host tests `MotionRecordingSettingTests`, the watch's wiring device-checked on ea-emk); stable ids, kept through a restart, `c5fd0a5`; the overlap check's pass rule `7d7f755` verified on the host; not run on a watch
- **Why:** Igor, 2026-12-03 (via Larry): "Yeah, let's record all the motion sensors on the watch."

#### Use Case:
- **As a** lifter who wants the wrist to count reps one day
- **I want to** keep every bit of wrist motion from each workout
- **so that** counting can be tried later on workouts I have already done

#### Acceptance Criteria:
- **Scenario:** Every workout records by itself
- **Given:** recording is on, as it is at first, in the phone's Settings (100)
- **When:** I start a workout on the watch
- **Then:** its motion records with nothing to turn on first; a call or a Live walk still records none

- **Scenario:** A watch with the fast sensors
- **Given:** a workout runs on a watch that says it supports Apple's batched sensors
- **When:** the workout ends
- **Then:** the watch has one compressed motion file for it, with acceleration and device motion at the rates the watch reported (Apple says 800 and 200 a second)

- **Scenario:** A watch without them
- **Given:** a workout runs on a watch that does not support the batched sensors
- **When:** the workout ends
- **Then:** its motion file has device motion at 100 a second, and says so

- **Scenario:** Motion never holds up the workout
- **Given:** the motion sensors or the file fail
- **When:** I start, pause or end a workout
- **Then:** the workout runs and saves as if motion were off, and the log says what failed

- **Scenario:** The app stops mid-workout
- **Given:** the watch app stops while recording
- **When:** it takes the same workout up again
- **Then:** what was written is kept, recording goes on under the same workout's id, and the time between is marked as a gap

- **Scenario:** The file was damaged
- **Given:** the watch app stopped and the motion file is damaged anywhere (its header, a record's contents or a record's length), not just a half-written last record
- **When:** it takes the same workout up again
- **Then:** that file is left exactly as it is, and the rest of the workout goes in a second file beside it (then a third, if that one is damaged too)

- **Scenario:** The app or the watch stops while writing
- **Given:** motion is being recorded
- **When:** the app stops, or the whole watch stops suddenly
- **Then:** an app stop loses at most the last record, and a sudden watch stop at most about the last 5 seconds

- **Scenario:** One sensor stops
- **Given:** motion is being recorded
- **When:** one sensor gives no samples for a while and the other goes on
- **Then:** a gap says which sensor stopped

- **Scenario:** Storage is low
- **Given:** the watch is short of space
- **When:** the limit is reached
- **Then:** motion recording stops, a gap says why, and the workout goes on

- **Scenario:** Nothing personal goes in the log
- **When:** motion is recorded, sent or deleted
- **Then:** the log has [diagnostic metadata only](../DEBUGGING.md#event-catalogue), including identifiers, sizes, times, rates and errors

- **Scenario:** What a workout costs the battery
- **When:** a workout ends
- **Then:** the log has the watch's battery at its start and end, its length, the watch model, whether it has the fast sensors, whether any motion was recorded, and whether it was still recording at the end

- **Scenario:** The workout ends
- **Given:** motion is being recorded
- **When:** I tap End or Discard
- **Then:** recording stops at the tap, while Health is still finishing the workout

- **Scenario:** The overlap check (debug builds only; built, not run on a watch)
- **Given:** a workout runs, motion recording is switched off in the phone's Settings, and no set is being recorded
- **When:** I start the check
- **Then:** for 10 s each it runs the normal motion sensor alone, the fast ones alone, both, then the normal one alone again, keeps no samples, and logs the rate each delivered; a set that starts stops the check first, and only then starts its own recording

- **Scenario:** The overlap check says how it went
- **Given:** the overlap check is running and the watch shows "Checking…"
- **When:** all four turns are done
- **Then:** the watch taps my wrist and shows "Done: pass" when every sensor kept at least 85% of its rate without an error, or "Done: fail" and why, as it does on a watch without the fast sensors

- **Scenario:** The overlap check is cut short
- **Given:** the overlap check is running
- **When:** a set starts, or the workout ends
- **Then:** the watch shows "Stopped before it finished", never a pass

- **Notes:** Batched sensors need a running workout session, which this app already has; Apple named Series 8 and Ultra (WWDC23) and the app asks the watch instead of keeping a list. Which watch Igor wears is not known from the logs. Story 076's per-set files stay until this replaces them. Size, from invented motion only: about 18 MB an hour; real wrist noise decides. Measuring plan, on Igor's watch: two 60-minute workouts as alike as possible, one with motion on and one off, noting battery at start and end, file size, gaps and time to reach the phone. Calls and walks started from Live heart rate record no motion; a damaged file is left untouched and a second one started, and each gap names its sensor (Larry, 2026-12-03; Igor may change these). A workout's motion goes by an id made at Start, not by its start time, which can move. Each workout's log has the watch's battery at start and end, its length, and whether motion was on. Igor, 2026-12-04 (via Larry): "Let's do auto record assuming it gets to my phone. And the watch doesn't run out of space." So every workout records by itself, with those two as its guards: files reliably reach the phone (099, ea-8ct) and the watch never fills (the 500 MB limit and its resend, 099). Igor, 2026-12-04 (via Larry, 06:10): "No the normal app and let's get deployed on my phone." So it records in the normal app too, not only in debug builds; the device checks (ea-emk) are still to do, and he accepts them open. Only the overlap check stays in debug builds. The watch without the fast sensors is not built: it has to share the one motion service 076 uses. Saving to disk every 5 seconds: Larry (2026-12-03).

- **Issues:** ea-w8o

---

### User Story 099:

- **Summary:** A workout's motion file reaches the phone by itself and stays with its workout
- **Status:** sending, receipts and deleting with the workout are written (ea-w8o): the phone's store verified on the host, the rest only builds; a discarded workout's motion goes after the wrist's own confirm, and a late file of a deleted workout is dropped and confirmed (Larry, 2026-12-03), in `d1c9e6b`; damaged files kept and confirmed, `c5fd0a5`; whole-part trim in `09ffda2`, `2ec8c70` and review fixes, with host checks for motion ownership, storage totals, batched End selection and sync; motion link recovery, receipt eligibility and the recording cap (ea-8ct) in `b18f25b`, `79fb637`, `b696390` and `5eb339f`, with host tests and Debug and Release builds of phone and watch; a file with no message binds itself by its header's start, and unlinked motion shows in Settings with Discard (ea-zib) in `7d5a36a` and `6547830`, with host tests (`MotionBindingTests`) and Debug and Release builds of phone and watch; the cap's gaps (ea-s4c: a kept id with no file obeys the cap, the adjustable cap is Debug-only, and only a workout that recorded or that the cap stopped sends at its end) in `81bdf1d` and its review fix, with host tests (`WorkoutMotionStoreTests`, the end action as `WorkoutMotionEnd`) and Debug and Release builds of phone and watch; the controller's wiring of the end action is device-checked, not host-tested, because the watch app has no test target: it is on bead ea-emk (a capped workout actually stops and sends held files at its end, and a call and a workout with motion off send nothing); the receipt path's follow-ups (ea-nm6: a late End whose save fails keeps its link apart unless disk names an owner, the receipt check only reads the workout list, the store's take needs both checks, and the log says `queued` beside `confirmed`) in `a87f66f`, with host tests (`MotionReceiptPathTests`, the two damaged-list tests shown to fail without the fix) and Debug and Release builds of phone and watch; the save path's call site and the `queued` and `workout_motion_receipt` log fields only build and are device-checked on bead ea-emk; launch recovery counts each kept link once as restored, already owned, waiting or unsaved, writes each file only when it changed, and Settings names both unsaved and waiting links (ea-ozd) in `c91f718` and its review fix, with host tests (`MotionLinkLaunchTests`, two shown to fail without the fix) and Debug and Release builds of phone and watch; the launch log wording and Settings are app-only and device-checked on bead ea-emk; the deletion record decides (ea-d1m: launch drops a kept link to a deleted motion and removes the files a failed delete left, and deleting removes the files before the link and logs each failure) in `9694971` and its review fix, with host tests (`MotionDeleteLinkTests`, three shown to fail without the fix) and Debug and Release builds of phone and watch; the phone app's delete order and its error logs are device-checked on bead ea-emk; never run on a watch and phone

#### Use Case:
- **As a** lifter who forgets about files
- **I want to** have each workout's motion move to the phone by itself
- **so that** the watch does not fill up and nothing is lost

#### Acceptance Criteria:
- **Scenario:** The phone has it
- **Given:** a workout with a motion file ended
- **When:** the phone says it has stored and checked the whole file
- **Then:** the watch deletes its copy, and not before

- **Scenario:** The phone is away
- **Given:** the phone cannot be reached, or a transfer failed
- **When:** the link comes back
- **Then:** the file is sent again

- **Scenario:** The same file comes twice
- **Given:** the phone already has a workout's motion file, and a saved workout or saved link owns it
- **When:** the same file arrives again
- **Then:** the phone keeps one copy and confirms it again

- **Scenario:** The same file comes twice with no saved owner
- **Given:** the phone already has a workout's motion file, and no saved workout or saved link owns it
- **When:** the same file arrives again
- **Then:** the phone keeps the one copy and confirms nothing

- **Scenario:** I discard the workout
- **Given:** motion was recorded
- **When:** I tap Discard
- **Then:** its motion file is deleted on the watch, and on the phone if it got there

- **Scenario:** I delete a workout on the phone
- **Given:** its motion file is on the phone
- **When:** I delete the workout
- **Then:** its motion files and their waiting links are removed, and other workouts' motion stays

- **Scenario:** I delete one line made of two workouts
- **Given:** two workouts close together show as one line, each with its own motion
- **When:** I delete the line
- **Then:** both workouts' motion files are deleted, and no other workout's

- **Scenario:** I delete it on another device
- **Given:** this phone recorded the workout and has its motion
- **When:** I delete the workout on the iPad and it syncs
- **Then:** its motion files are deleted on this phone

- **Scenario:** I trim a workout
- **Given:** a workout has motion
- **When:** I trim its end, or undo the trim
- **Then:** it keeps its motion

- **Scenario:** A trim drops a whole later part
- **Given:** a line made of two workouts, each with its own motion, even if the second workout's End message is still on its way
- **When:** I trim the second workout away
- **Then:** the remaining workout owns both parts' motion, including motion identified by a late End. The trimmed part's motion files and IDs stay on the recording phone. The files count toward the total there until the remaining workout is deleted, including when that deletion syncs from another device. On relaunch, the phone can clear a waiting link for motion already owned by the remaining workout.

- **Scenario:** The phone cannot save a new motion link
- **Given:** End identifies motion for a saved workout or a part that was trimmed away
- **When:** the phone cannot write its workout list
- **Then:** Settings shows the error with a Copy error button; the copy has the source workout, owner, motion ID and build, and the phone logs the failure

- **Scenario:** The link was only ever in memory
- **Given:** an earlier save failed, so the workout owns its motion only in memory
- **When:** a later End for it cannot write the workout list either
- **Then:** the phone still keeps the link apart, since nothing on disk names it yet

- **Scenario:** Checking a receipt changes nothing on disk
- **Given:** the workout list on disk is damaged
- **When:** a motion file arrives and the phone checks whether a saved workout owns it
- **Then:** the check only reads; the damaged list is set aside once, at launch, never by a receipt

- **Scenario:** The app restarts before the link reaches the workout list
- **Given:** the phone saved the link separately after an index write failed, and its owner is a saved local workout
- **When:** the app starts again
- **Then:** the phone puts the link back on its workout and tries to save the list. After saving the list, the phone tries to clear the separate link. Deleting the workout then deletes the motion. The [recovery log](../DEBUGGING.md#event-catalogue) records the outcome.

- **Scenario:** The link has no local owner after restart
- **Given:** the phone saved a link separately, its workout is missing or belongs to another device, and no local workout already owns the motion
- **When:** the app starts again
- **Then:** the link waits and the motion stays on the phone. Any files already there still count in Settings' Watch motion total (100), and Settings shows a copyable problem with the waiting motion and workout IDs.

- **Scenario:** A kept link whose motion a workout already owns
- **Given:** a link was kept apart, and a saved workout of this phone's already owns its motion (a trim moved it)
- **When:** the app starts again
- **Then:** the link is dropped without rewriting the workout list, and the log counts it as already owned, not restored

- **Scenario:** The list cannot be saved at launch
- **Given:** a kept link's workout is in the list
- **When:** the app starts again and cannot save the list
- **Then:** the link stays kept apart, the log says it was not saved (not that it waits for a workout), and Settings says the link found its workout but could not be saved

- **Scenario:** The launch log says what happened
- **When:** the app starts with kept links
- **Then:** the log lists the links put back, those already owned, those waiting for a missing workout and those not saved, and for each file whether it was written, failed, or did not need writing

- **Scenario:** A deleted motion's link never comes back
- **Given:** I deleted a workout whose motion link was kept apart, and the phone could not rewrite the kept links (the disk was full)
- **When:** the app starts again
- **Then:** the link is dropped because that motion was deleted, it is not reported as waiting, and the log counts it as deleted

- **Scenario:** A deleted motion's file could not be removed
- **Given:** I deleted a workout, and its motion file could not be removed at the time
- **When:** the app starts again
- **Then:** the phone removes that file then, and keeps no link to it

- **Scenario:** Deleting a motion whose link is waiting
- **Given:** a workout's motion link is kept apart
- **When:** I delete the workout
- **Then:** its motion file goes first, then its link; if either cannot be written, the log says so and the next launch finishes the job

- **Scenario:** The phone has not saved the link
- **Given:** neither a saved local workout nor the separately saved links name that motion
- **When:** that motion's file arrives
- **Then:** the phone keeps the file and withholds the receipt, so the watch keeps its copy and retries. Once the phone saves the link, a later arrival is eligible for a receipt.

- **Scenario:** The file names its own workout
- **Given:** no message gave the phone a workout's motion ID, so no saved workout owns the file that arrives
- **When:** exactly one of this phone's own workouts with no motion started within a second of the start the file records
- **Then:** the phone links the motion to that workout once, saves the list, confirms the file, and logs the link with both IDs; from then on the motion goes by its ID, never by time

- **Scenario:** The file matches no workout, or more than one
- **Given:** a file arrives that no saved workout owns
- **When:** none of this phone's workouts with no motion started within a second of the file's start, or more than one did, or the only one is another device's or already has other motion, or the file's header names another motion ID than its file name
- **Then:** nothing is linked, the phone keeps the file without confirming it, and the log says which, with the motion ID and any workout IDs it considered

- **Scenario:** Unlinked motion after a few days
- **Given:** a motion file on the phone has had no workout for 3 days
- **When:** I open Settings
- **Then:** it lists the file as unlinked motion, with its size, its start and a Copy error button, and a Discard button

- **Scenario:** I discard unlinked motion
- **Given:** Settings lists unlinked motion
- **When:** I tap Discard and confirm
- **Then:** the phone deletes its copy and tells the watch, which deletes its own, so the watch's held motion drops below its limit

- **Scenario:** The watch reaches the unconfirmed motion limit
- **Given:** motion recording is enabled and the watch holds at least 500 MB of motion files awaiting confirmation
- **When:** a new workout starts, or a workout recovers without a recording already on the watch (a saved motion ID whose file was never written counts as none)
- **Then:** it records no motion and the watch logs the limit. Files already held stay, and the watch retries eligible files when that workout ends. Once receipts bring storage below the limit, the next workout can record.

- **Scenario:** A workout the limit did not stop ends
- **Given:** a call, or a workout with motion recording switched off
- **When:** it ends
- **Then:** it sends no held motion files of its own accord; only a workout that recorded motion, or one the limit stopped, does

- **Scenario:** A Release build checks the limit
- **When:** a Release build decides whether a workout may record
- **Then:** it always uses 500 MB; only tests can try another limit

- **Scenario:** A damaged file reaches the phone
- **Given:** the watch has a damaged motion file, and a saved workout or saved link owns its motion
- **When:** the phone gets exactly the bytes the watch has
- **Then:** the phone keeps it as it is and confirms it, so the watch stops sending it

- **Scenario:** A damaged file with no saved owner reaches the phone
- **Given:** the watch has a damaged motion file, and no saved workout or saved link owns its motion
- **When:** the phone gets exactly the bytes the watch has
- **Then:** the phone keeps it as it is and confirms nothing

- **Scenario:** The log says what was sent
- **When:** a motion file arrives
- **Then:** the log says whether it may be confirmed and, separately, whether a receipt was actually sent (none is while the link to the watch is not active)

- **Scenario:** A file arrives late for a deleted workout
- **Given:** I deleted or discarded the workout
- **When:** its motion file arrives
- **Then:** the phone drops it and tells the watch, which deletes its copy; a workout that has only not synced yet is not treated as deleted

- **Notes:** The file stays on Igor's devices: nothing uploads it, and it leaves only when he exports it or it is pulled over a cable with the app's other files. Apple's file transfer requires a paired watch and phone for testing. Trim end keeps motion because trimming can be undone (Larry, 2026-12-03). All files created after damage (098) follow the same ownership, receipt and deletion rules. If no mirrored message carrying the motion ID arrives, the file itself names its workout: its header records the motion ID and the workout's start, which the phone matches once, narrowly, to bind the ID (ea-zib; Larry, 2026-12-04: a one-time match, not identity by time). What still matches nothing shows in Settings after 3 days with Discard, so it cannot sit in the watch's 500 MB limit forever (Larry, 2026-12-04).

  ea-d1m (deleting a motion and its waiting link could disagree on a full disk) and ea-ozd (the launch log and Settings conflated a link put back, one cleaned up and one whose save failed) are resolved; what still blocks motion in Release is device bead ea-emk. The deletion record keeps the newest 500 deleted motion ids, so it decides for a link or file whose id is among them.

- **Issues:** ea-w8o, ea-zib, ea-8ct, ea-d1m, ea-ozd

---

### User Story 100:

- **Summary:** I can turn motion recording off
- **Status:** the off switch is in the phone's Settings, on at first, and reaches the watch (ea-bgl); the watch's own switches are gone; the total size and unlinked motion in Settings (ea-w8o, ea-zib); in the normal app as well as debug builds, by Igor's call (098); not yet run on a device (ea-emk)

#### Use Case:
- **As a** lifter watching the battery
- **I want to** turn motion recording off
- **so that** a long day's battery is mine to spend

#### Acceptance Criteria:
- **Scenario:** On at first
- **Given:** I never touched the switch, or the watch has not heard from the phone
- **When:** I start a workout
- **Then:** it records motion (098)

- **Scenario:** Off
- **Given:** recording is on
- **When:** I turn "Record watch motion" off in the phone's Settings
- **Then:** the watch hears it, the next workout records no motion, and files already kept stay

- **Scenario:** Changed during a workout
- **Given:** a workout is running
- **When:** I turn the switch off or on in the phone's Settings
- **Then:** the watch applies it at the next workout start; the running workout goes on as it started, subject to the [storage limit in story 099](#user-story-099)

- **Scenario:** No switch on the watch
- **When:** I start or run a workout on the watch
- **Then:** there is no motion switch to set on the wrist; the phone's Settings is the only off switch

- **Scenario:** How much space motion takes
- **Given:** the phone has motion files
- **When:** I open Settings on the phone
- **Then:** it shows their total size

- **Notes:** Phase 2, counting reps from these files, is story 101. Igor, 2026-12-04 (via Larry): recording is on by itself, with an off switch kept in Settings; a switch on the wrist is a possible follow-up if he wants one. Turning recording off is also how the overlap check (098) is run, since it needs no motion recording.

- **Issues:** ea-w8o, ea-bgl

---

### User Story 101:

- **Summary:** The wrist's recorded motion says how many reps I did in each set
- **Status:** built and host-tested on synthetic motion only (ea-wmh): the counter and the `motionreps` replay tool; untuned, no real recording read yet, nothing on the watch or phone ([method](../analysis/wrist-reps.md))
- **Why:** Igor (2026-12-04, via Larry): "Can we detect reps"; Larry approved phase 2 the same day

#### Use Case:
- **As a** lifter whose wrist recorded a whole workout
- **I want to** see how many reps the wrist counted in each set
- **so that** the count can be checked against the camera's and the sets I confirmed, before it is trusted anywhere

#### Acceptance Criteria:
- **Scenario:** Steady reps
- **Given:** a recorded set of steady reps
- **When:** I replay its motion file
- **Then:** it shows that set with its start, end, rep count, the time one rep takes, and how sure the count is

- **Scenario:** A swing pushes twice
- **Given:** a set where each rep has two pushes, as a kettlebell swing does
- **When:** I replay it
- **Then:** each rep counts once, not twice

- **Scenario:** Rests split sets
- **Given:** a workout file with several sets and rests between them, and no set times
- **When:** I replay it
- **Then:** each burst of steady reps between quiet rests shows as its own set

- **Scenario:** The phone's set times are given
- **Given:** the start and end of each set I recorded
- **When:** I replay the file with them
- **Then:** reps are counted inside each of those sets, and motion outside them is not counted

- **Scenario:** A short set
- **Given:** a set of only one or two reps
- **When:** I replay it
- **Then:** those reps are still counted, and the count says it is less sure

- **Scenario:** A slow movement
- **Given:** a set of slow reps, such as Turkish get-ups at 30 to 60 seconds a rep
- **When:** I replay it
- **Then:** the set shows no count and low confidence, never a made-up number

- **Scenario:** The hand without the watch
- **Given:** a set done with the other hand, so the watch's wrist barely moves
- **When:** I replay it
- **Then:** its reps are counted when they can be, with low confidence, and it never reads as zero reps

- **Scenario:** A gap in the recording
- **Given:** a set whose motion has a gap the file marks
- **When:** I replay it
- **Then:** the gap is not counted as reps, and the set says it had a gap

- **Scenario:** However the wrist is turned
- **Given:** the same reps, with the watch turned so they run along another of its axes, across several, or upside down
- **When:** I replay them
- **Then:** the count is the same as with the watch upright

- **Scenario:** A watch without device motion
- **Given:** a file with acceleration only
- **When:** I replay it
- **Then:** reps are counted from the acceleration's strength, and the output says so

- **Scenario:** A damaged file
- **Given:** a motion file with damaged parts
- **When:** I replay it
- **Then:** the readable parts are counted and the output says how much was damaged; an unreadable file says why and counts nothing

- **Scenario:** Looking at the signal
- **Given:** a set whose count looks wrong
- **When:** I replay the file asking for the signal
- **Then:** I get the filtered signal the count was made from, time by time, to compare against the video

- **Scenario:** Nothing reaches the watch
- **When:** the counter exists
- **Then:** it runs only in the replay tool on a computer; the watch app shows nothing new and no build records or counts anything new

- **Notes:** Slow movements and the hand without the watch report low confidence rather than a wrong number (Larry, 2026-12-04: Igor swaps hands between sets, and the watch is on one wrist). Built and tested on synthetic motion only (Larry, 2026-12-04): no threshold is tuned and nothing goes to Igor's watch until real recordings exist; Igor's morning motion check and first recorded workouts come first. Every number the counter uses can be changed in one place, so tuning from real files later changes no logic. Each set is counted along the direction the wrist moved most, not a vertical taken from the recorded attitude, since Apple's documentation does not define which way the attitude turns (Larry, 2026-12-04). Judged then against the camera's counts and the sets Igor confirmed (076's labels), fixture first, as generic-reps.md does for the camera's counter.

- **Issues:** ea-wmh

---

### What a workout session costs

Heart rate during a set, surviving wrist-down (#32) and launching the watch app from the phone all need an
`HKWorkoutSession`: it is the only door Apple gives a phone to open a watch app, and the only way a watch app
keeps running with the wrist down. Igor declined it in #32 and asked for it on 2026-09-16 (story 048, #82).
What it costs, from the 2026-09-13 research:
a HealthKit permission prompt in front of a camera remote that today needs none, a workout written to Health
for every session unless discarded, workout-app battery drain while the session runs, the "workout running" chrome,
and a session lifecycle to get right across start, finish, cancel, disconnect and crash. What it buys:
no drops while recording, a watch app that opens itself when the phone records, and heart rate.
