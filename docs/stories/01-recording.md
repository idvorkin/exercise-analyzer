# Recording and counting

Getting a trusted count out of a set recorded at the gym.

Part of the [user stories](README.md); persona, format and the Status vocabulary are described there.

---

### User Story 001:

- **Summary:** Record a set and get a trusted rep count without touching the phone afterwards
- **Status:** implemented in [0517562](https://github.com/idvorkin/exercise-analyzer/commit/0517562), [49c6529](https://github.com/idvorkin/exercise-analyzer/commit/49c6529); verified on the phone (daily use); the camera memory (#66) in [8e9f076](https://github.com/idvorkin/exercise-analyzer/commit/8e9f076), on the phone since 2026-09-13; the first swing (#148) in [09779df](https://github.com/idvorkin/exercise-analyzer/commit/09779df), verified on the host (swing-pickup-10reps, Igor's count), on the phone since 2026-09-26; the set kept before its pass (#200) in [22cb50f](https://github.com/idvorkin/exercise-analyzer/commit/22cb50f), written on Linux, not yet built or run on any rung

#### Use Case:
- **As a** solo lifter with the phone on a tripod
- **I want to** record a set and have the app count my reps and score each one
- **so that** I know how many good reps I did without replaying the video myself

#### Acceptance Criteria:
- **Scenario:** A set of swings is recorded and counted
- **Given:** the app is open in front with the camera running
- **and Given:** I am fully in the picture
- **When:** I perform ten kettlebell swings and tap Done
- **Then:** the clip shows exactly ten reps, each with a 0–100 score and a one-line reason for any lost points

- **Scenario:** Live opens on the camera I used last time
- **Given:** my last set was recorded on the front camera (or the back camera at 0.5×)
- **When:** I open Live for the next set
- **Then:** the preview is already on that camera and zoom, and `camera_start` logs the restored choice

- **Scenario:** Starting the next set before the last one is analyzed
- **Given:** I tapped Done and the set is still finishing, trimming or analyzing
- **When:** I start the next set from the watch, open another set, or cancel the analysis
- **Then:** the finished set is already in Workouts with its live count (`recording_kept`), and the next time it is opened, or at the next launch, it is analyzed from its video; a set whose pass does finish is updated in place to the trimmed clip and the final count

- **Notes:** Live is the set: the recorder rolls from the camera's first frame and Trim cuts the walk-in
  (story 009). Framing before the recorder rolls is the watch's Preview (story 047); the phone has no
  camera-only state of its own. What counts as a Bulgarian split squat rep is story 060.

- **Issues:** [#66](https://github.com/idvorkin/exercise-analyzer/issues/66); [#148](https://github.com/idvorkin/exercise-analyzer/issues/148) the first swing off the floor was not counted, so ten swings read nine; [#200](https://github.com/idvorkin/exercise-analyzer/issues/200) a set was dropped when anything started before its offline pass ended

---

### User Story 060:

- **Summary:** Count the Bulgarian split squats that are reps, not the setup, a wobble or a bad camera angle
- **Status:** implemented in [681f98d](https://github.com/idvorkin/exercise-analyzer/commit/681f98d), [77c6731](https://github.com/idvorkin/exercise-analyzer/commit/77c6731) (#132), [7f809a5](https://github.com/idvorkin/exercise-analyzer/commit/7f809a5) (#134), [7e114b3](https://github.com/idvorkin/exercise-analyzer/commit/7e114b3) (#135); verified on the host (the five Bulgarian fixtures; 4CF19A9A and 7424BEDD by Igor's count); on the phone since 2026-09-22, Igor's count of 79271425 and 599F988A pending; the put-down after the last rep (#172) in [45c56aa](https://github.com/idvorkin/exercise-analyzer/commit/45c56aa), verified on the host (bulgarian-79271425-phone), pending the phone; the drawn legs latch (#131) in [f8d4839](https://github.com/idvorkin/exercise-analyzer/commit/f8d4839), verified on the host (`LegLatchTests`, `testLegLatch`) and the simulator (8 reps), the look pending the phone
- **Why:** Igor, 2026-09-22, on a set counted 10: "Rep 1 was just me setting up. I think rep 2 was garbage too."

#### Use Case:
- **As a** lifter doing Bulgarian split squats with my rear foot on a bench, filmed from wherever the tripod fits
- **I want to** have only the real reps counted
- **so that** the count matches what I would count by eye

#### Acceptance Criteria:
- **Scenario:** The reps are read from my head, not my front knee
- **Given:** the phone films me from a diagonal, where my front knee seems to bend only a little, and my rear foot is up on the bench
- **When:** the set is analyzed as a Bulgarian split squat
- **Then:** each time my head drops at least a fifth of my standing height (front ankle to ear) and comes back
  near the standing height, that is one rep; the front knee only scores it (bulgarian-phone: 8)

- **Scenario:** The setup and a wobble are not reps
- **Given:** I crouch while putting my rear foot up on the bench, sway once while standing, then do eight reps
- **When:** the set is analyzed as a Bulgarian split squat
- **Then:** it counts eight: a dip before the rear foot has been up for 2.5 s is setup, a dip while the rear foot
  does not read up is not a rep, and a head drop under a fifth of my standing height is not a rep
  ([#132](https://github.com/idvorkin/exercise-analyzer/issues/132), 4CF19A9A, Igor's count)

- **Scenario:** The bench nearer the camera than me
- **Given:** the phone stands in front of me and to one side, so the bench sits between it and me and my rear foot
  looks no higher than my front one on screen
- **When:** the set is analyzed as a Bulgarian split squat
- **Then:** it counts my reps, because my rear foot resting on the top of the bench the app sees counts as up
  (7424BEDD: six, Igor's count, [#134](https://github.com/idvorkin/exercise-analyzer/issues/134))

- **Scenario:** I walk up close to the camera after standing tall further away
- **Given:** I stand tall further from the phone first, then set up near it, where my head sits lower on screen
- **When:** the set is analyzed as a Bulgarian split squat
- **Then:** it counts my reps: a rep whose head turns back down far short of the standing height is not a rep and
  resets the standing height there, and one that turns just short (under 0.15 of my height) is a rep that didn't
  quite stand tall (79271425, 599F988A: [#135](https://github.com/idvorkin/exercise-analyzer/issues/135))

- **Scenario:** Putting the dumbbells down after the last rep
- **Given:** I finish a set, bring my feet together and bend to put the dumbbells on the floor
- **When:** the set is analyzed as a Bulgarian split squat
- **Then:** the put-down is not a rep, however deep my head drops for it: a dip with my knees together for most
  of it is a hinge, not a split squat (79271425: eight, not nine,
  [#172](https://github.com/idvorkin/exercise-analyzer/issues/172))

- **Scenario:** The skeleton's legs stay on my feet
- **Given:** the pose model trades my legs' names for under a second at the bottom of a rep
- **When:** I watch the set, live or played back
- **Then:** the drawn legs keep the names they had while I stood, and each ankle stays drawn on its own foot
  (the feet do not move in a split squat), so the skeleton does not scissor; the count is untouched (#131;
  Igor: "we know the legs from when we're standing ... You can latch a leg instead")

- **Notes:** Rules and thresholds: [docs/analysis/bulgarian-split-squat.md](../analysis/bulgarian-split-squat.md).
  The front leg is the foot lower on screen (or the one not on the bench), chosen in the first frames and kept
  for the set. The bench detector runs only in the offline pass, so a live count can differ from the stored one.
  The latched legs are drawing only: the analyzers and the stored track keep the model's poses, the knees are
  not latched (they move), and the rep-gallery stills draw the model's pose. The Standing picture is story 006's.

- **Issues:** [#131](https://github.com/idvorkin/exercise-analyzer/issues/131) standing didn't look like standing, dumbbells, the legs trading names; [#132](https://github.com/idvorkin/exercise-analyzer/issues/132) a Bulgarian counted its setup and a wobble; [#134](https://github.com/idvorkin/exercise-analyzer/issues/134) a Bulgarian with the bench nearer the camera counted none; [#135](https://github.com/idvorkin/exercise-analyzer/issues/135) two Bulgarians set up near the camera, the dumbbell put-down still counted

---

### User Story 002:

- **Summary:** Auto-detect the exercise so a mixed session needs no menu taps
- **Status:** implemented in [1fb9b0a](https://github.com/idvorkin/exercise-analyzer/commit/1fb9b0a), [adc537a](https://github.com/idvorkin/exercise-analyzer/commit/adc537a), [8bc27b5](https://github.com/idvorkin/exercise-analyzer/commit/8bc27b5); verified on the host (fixtures for all four exercises) and the phone; pull-ups and split squats are detected as in 054 and 055; the long split-squat setup (#119) in [9b31923](https://github.com/idvorkin/exercise-analyzer/commit/9b31923), verified as in 055

#### Use Case:
- **As a** lifter who moves between swings, pistols, split squats (bench or floor), get-ups and pull-ups in one session
- **I want to** leave the exercise on Auto and have the app work out what I am doing
- **so that** every set is analyzed with the right rules without me choosing each time

#### Acceptance Criteria:
- **Scenario:** A get-up set is opened with the exercise on Auto
- **Given:** the exercise menu is set to Auto
- **and Given:** a clip contains two Turkish get-ups, one per side
- **When:** I open the clip
- **Then:** the HUD shows the get-up's drawing with 2 reps, one labelled left arm and one right arm

- **Scenario:** A split-squat clip includes a long setup
- **Given:** I spend time setting the camera down and unracking before alternating lunges
- **When:** I analyze it on Auto
- **Then:** the actual lunge poses identify Split Squat despite the surrounding standing footage
- **Issues:** [#119](https://github.com/idvorkin/exercise-analyzer/issues/119)

---

### User Story 003:

- **Summary:** Override the detector when it guesses wrong, without re-running the video
- **Status:** implemented in [1fb9b0a](https://github.com/idvorkin/exercise-analyzer/commit/1fb9b0a), [1336a6f](https://github.com/idvorkin/exercise-analyzer/commit/1336a6f), [4543828](https://github.com/idvorkin/exercise-analyzer/commit/4543828); verified on the phone and the simulator (the `interrupt` check of `just test-sim`); clip-operation isolation in [920e803](https://github.com/idvorkin/exercise-analyzer/commit/920e803), verified by host identity tests and simulator mode-replay→B check; the exercise shown as its drawing and picked from a menu of drawings (ea-599) in [bba46d2](https://github.com/idvorkin/exercise-analyzer/commit/bba46d2), verified by a simulator screenshot of the top line, the open menu to verify on the phone; the interrupted pass's rule (re-run, not re-read) moved to the host as `OfflinePass` in [d0b4333](https://github.com/idvorkin/exercise-analyzer/commit/d0b4333) (`OfflinePassTests`, Linux; the simulator's `interrupt` check retired), the app build to verify on the Mac; the menu fix (#394) in [c5363fc](https://github.com/idvorkin/exercise-analyzer/commit/c5363fc), verified by simulator build. Its regression test (ea-uwf) was added in [4227e51](https://github.com/idvorkin/exercise-analyzer/commit/4227e51), with review fixes in [d7d0aeb](https://github.com/idvorkin/exercise-analyzer/commit/d7d0aeb) and [e0220e3](https://github.com/idvorkin/exercise-analyzer/commit/e0220e3), and merged in [fa26677](https://github.com/idvorkin/exercise-analyzer/commit/fa26677). It passed 3 of 3 simulator runs with synthetic frames on `e0220e3`. A tap while recording remains to verify on the phone. [Simulator results](../TESTING.md#rung-2c-ui-tests)

#### Use Case:
- **As a** lifter whose set was mislabelled
- **I want to** pick the exercise from the menu and see the set re-read instantly
- **so that** a wrong guess costs me one tap, not another analysis pass

#### Acceptance Criteria:
- **Scenario:** A mislabelled set is switched to the right exercise
- **Given:** a clip is open and analyzed as a Bulgarian split squat
- **and Given:** it is actually a get-up
- **When:** I choose Turkish Get-Up from the exercise menu
- **Then:** the rep count, phases, HUD and gallery update within a second, without the video being re-scanned

- **Scenario:** The exercise is its drawing
- **Given:** a set is open
- **When:** I look at the top line, and tap the drawing there
- **Then:** the top line shows the exercise's drawing in its colour (the Workouts list's family) and "▾", not its name;
  the menu lists Auto and each exercise with its drawing and name, the current one ticked (Igor, 2026-10-20:
  "instead of using words for the exercise, can we use our picto icon, and then clicking it lets us select between
  picto icons"). The names stay in the menu: at that size the split squat and the Bulgarian look alike.
  In Auto mode the menu exposes `Auto-detect` as its accessibility value.

- **Scenario:** Opening another set during an exercise override
- **Given:** set A is fetching rep images for my new exercise choice
- **When:** I open set B before that replay finishes
- **Then:** B keeps its own analysis and playback; A's late replay changes neither B nor its saved entry

- **Scenario:** An interrupted pass
- **Given:** a clip whose offline pass was interrupted by the reader ("Operation Interrupted")
- **and Given:** the status line reads "Analysis interrupted – tap to retry", and no partial track was kept
- **When:** I choose an exercise from the menu (or tap the status to retry)
- **Then:** the clip is re-scanned from the video (an `offline_pass` precedes any `analyzed`), the full skeleton returns, and once the extraction is complete a later switch re-reads instantly without re-scanning

- **Scenario:** The menu answers while the camera runs (#394)
- **Given:** the camera is recording, the count and the clock moving with every frame
- **When:** I open the exercise menu under the drawing and tap a row (an exercise or Auto; the app's switches moved to Settings, 088)
- **Then:** the row takes the tap the first time, as it does on a stored set: the menu closes and the choice holds; the session log shows the pick (`exercise_menu` with what was picked) instead of a run of `ui_touch_cancel` (Igor, 2026-11-25, at the gym: "I can't actually click anything on that menu right now")

- **Issues:** [#57](https://github.com/idvorkin/exercise-analyzer/issues/57) an interrupted pass left a partial track and the mode switch re-read it instead of re-running the clip; [#52](https://github.com/idvorkin/exercise-analyzer/issues/52) late foreground clip operations must not publish into another set; [#394](https://github.com/idvorkin/exercise-analyzer/issues/394) while recording, every touch on the menu's rows was cancelled (23 `ui_touch_cancel`, no pick): the menu was rebuilt with each camera frame

---

### User Story 004:

- **Summary:** Count the swings that are swings, not the walk-in, the setup or the bell park
- **Status:** implemented in [6b74a93](https://github.com/idvorkin/exercise-analyzer/commit/6b74a93), [4344155](https://github.com/idvorkin/exercise-analyzer/commit/4344155), [f3e7955](https://github.com/idvorkin/exercise-analyzer/commit/f3e7955), [7beca0c](https://github.com/idvorkin/exercise-analyzer/commit/7beca0c) (#94); verified on the host (walk-in, pick-up, low-camera and recording-hole fixtures); `capture_gap` on the phone since 2026-09-18; the frames waiting for a stalled screen capped at two (#94) in [3cf9c4a](https://github.com/idvorkin/exercise-analyzer/commit/3cf9c4a), verified on the host and in the simulator build (the simulator has no camera to stall), to verify on the phone (`live_frames_skipped`); the low one-arm top (#97) in [7010e7b](https://github.com/idvorkin/exercise-analyzer/commit/7010e7b), verified on the host, on the phone since 2026-09-18; the far camera (#139, #140) in [22f95cf](https://github.com/idvorkin/exercise-analyzer/commit/22f95cf), the first swing (#148) in [09779df](https://github.com/idvorkin/exercise-analyzer/commit/09779df), the set-down (#149) in [c972f69](https://github.com/idvorkin/exercise-analyzer/commit/c972f69), verified on the host, on the phone since 2026-09-26, Igor's check pending

#### Use Case:
- **As a** lifter who picks the bell up on camera and puts it down on camera
- **I want to** have only real swings counted
- **so that** the count matches what I would count by eye

#### Acceptance Criteria:
- **Scenario:** The first swing counts
- **Given:** I set up over the bell on the floor, as long as I like, then hike it and swing ten times
- **When:** the clip is analyzed as a kettlebell swing
- **Then:** the count is ten: the hike off the floor into the first top is the first rep (Igor, 2026-09-26,
  [#148](https://github.com/idvorkin/exercise-analyzer/issues/148)), and its pictures start at the hike, not the setup
- **and Then:** standing up with the bell, or parking it, is not a rep: the first swing counts only if the bell
  flies to the top within 0.4 s of my arms passing vertical
- **and Then:** while recording, the first swing appears in the count about a second after its top, when my next
  hinge confirms it ([#149](https://github.com/idvorkin/exercise-analyzer/issues/149)); every other swing appears
  at its top

- **Scenario:** Setting the bell down after the last swing is not a rep
- **Given:** I finish a set, bend to set the bell down, and stand up with my arms a little forward
- **When:** the clip is analyzed as a kettlebell swing, whatever the camera angle
- **Then:** standing up is not counted: a swing's top comes within a second of the bottom of its hinge (the hip
  snap), and a slower top counts only when another hinge follows within 2.5 s, as after the hike
  ([#149](https://github.com/idvorkin/exercise-analyzer/issues/149))
- **and Then:** a clip that ends on the top of a real swing still counts that swing

- **Scenario:** A clip with a walk-in, ten swings and a bell park
- **Given:** the clip starts with me walking to the bell and bending to pick it up
- **and Given:** it ends with me parking the bell and reaching for the phone
- **When:** the clip is analyzed as a kettlebell swing
- **Then:** the count is ten and the first rep's frames show the hike, not the walk-in

- **Scenario:** A recording that lost two seconds of frames mid-set
- **Given:** the clip has no frames from 12.7 to 14.9 s and ten swings, two of them cut by the hole
- **When:** the clip is analyzed as a kettlebell swing
- **Then:** the count is eight: the swing after the hole starts at its own top and is counted

- **Scenario:** The camera says when it drops frames
- **Given:** I am recording a set with the app
- **When:** the camera delivers a frame more than 0.25 s after the one before it
- **Then:** the session log has a `capture_gap` event, written from the camera as it happens, saying how long the
  hole was and why frames were dropped; a clip opened later cannot say why, so it gets no such event

- **Scenario:** A stalled screen cannot freeze the recording
- **Given:** I am recording a set with the app
- **When:** the app's screen stops responding for a few seconds mid-set
- **Then:** the recording keeps every frame the camera delivers, with no hole for the stall
- **and Then:** the live count looks only at the newest frames when the screen comes back, at most two of them, and
  skips the ones it fell behind on; the offline pass over the finished clip still sees every frame
- **and Then:** the session log says how many frames the live count skipped, once per second that had any, written
  as it happens so it lands during the stall; Done says how many were skipped in the whole set

- **Scenario:** One-arm swings with the upper arm on the ribs
- **Given:** a set of ten one-arm swings where my upper arm stays close to the body and the forearm lifts the bell to chest height, picked up off the floor after a few seconds of setup
- **When:** the clip is analyzed as a kettlebell swing
- **Then:** every swing is counted, the first off the floor included, each rep's Top picture shows me standing with the bell up, not hinged, and parking the bell and walking to the phone is not a rep

- **Scenario:** Swings filmed from far away and behind me
- **Given:** the phone stands a long way off, behind me and to one side, so my arms point away from it and the bell at chest height reads as a low arm
- **When:** a set of ten swings is analyzed as a kettlebell swing
- **Then:** all ten are counted, and setting the bell down afterwards is still not a rep

- **Issues:** [#4](https://github.com/idvorkin/exercise-analyzer/issues/4), [#15](https://github.com/idvorkin/exercise-analyzer/issues/15), [#16](https://github.com/idvorkin/exercise-analyzer/issues/16); [#94](https://github.com/idvorkin/exercise-analyzer/issues/94) a 9-swing set counted 6: the recording lost 2.2 s to a main-thread hang: the analyzer half in 7beca0c, and the hole itself by capping the frames that wait for the screen, so a stall no longer holds the camera's buffers (host; to verify on the phone); [#97](https://github.com/idvorkin/exercise-analyzer/issues/97) a ten-swing one-arm set counted 5: the arm reads 37–49° at the top and the cut-off was 40 (host: swing-onearm-10reps 5 → 8 and the archived set 73014BDE 6 → 8, the other 33 fixtures and tracks unchanged; a low top counts only on a fast upswing and with the hips locked out, which keeps the bell park out; the last two came back with the first swing, #148: swing-onearm-10reps 10); [#139](https://github.com/idvorkin/exercise-analyzer/issues/139), [#140](https://github.com/idvorkin/exercise-analyzer/issues/140) far-camera swing sets counted 1: a low top counts on a fast upswing when the wrists are near the shoulders (host: swing-farcam-10reps 1 → 10, swing-farcam-5tops 1 → 4, no other fixture or track moves); [#148](https://github.com/idvorkin/exercise-analyzer/issues/148) the first swing counts (host: every swing fixture but swing-4reps and 43 of the 48 archived swing tracks gain their first swing, ten that started over the bell also regain the second (#97), two with a second set in the recording gain that set's first swing too; none gains a rep at its end); [#149](https://github.com/idvorkin/exercise-analyzer/issues/149) standing up after setting the bell down at the end of a set counted as a rep when the arm read over 40° (swing-farcam-10reps 11 for 10 swings; host: 13 sets among the fixtures and archived tracks lose that last rep, all 17 hikes kept, nothing else moves)

---

### User Story 020:

- **Summary:** Turning the phone turns the picture, even mid-set
- **Status:** implemented in [99a8525](https://github.com/idvorkin/exercise-analyzer/commit/99a8525); on the phone, Igor's check pending; distinct segment files in [5c8bdc3](https://github.com/idvorkin/exercise-analyzer/commit/5c8bdc3), verified on the Mac (100 rapid recorders); on the phone since 2026-09-26, Igor's check pending (two quick rotations); kept every segment on a failed join in [bf4d0fe](https://github.com/idvorkin/exercise-analyzer/commit/bf4d0fe) (ea-c0b), verified on the host (`KeptSegmentsTests`) and the app compiled for the iOS Simulator by the driver; to verify on the phone: a join failure shows the problem sheet and `recordings-kept/<id>` holds every segment

#### Use Case:
- **As a** lifter who reframes from portrait to landscape after starting
- **I want to** have the camera follow the phone's rotation while recording
- **so that** the set is not recorded sideways

#### Acceptance Criteria:
- **Scenario:** Rotation during a set
- **Given:** the phone is recording in portrait
- **When:** I turn the phone to landscape and keep swinging
- **Then:** the preview turns with the phone, the rep count continues, and after Done the saved clip plays upright throughout

- **Scenario:** Two quick rotations
- **Given:** the phone is recording
- **When:** I turn it twice within one second
- **Then:** each recording segment has its own movie file, so starting the next segment cannot overwrite or collide with the previous one

- **Scenario:** The segments cannot be joined (ea-c0b)
- **Given:** a set recorded in more than one segment (I turned the phone or paused mid-set)
- **When:** I tap Done and joining the segments into one clip fails
- **Then:** no segment is lost: a copy of every segment, in order, is kept on the phone in a folder of its own for that set, where nothing in the app deletes it, not even deleting the set; the set is still saved from the last segment, as before; and a problem I can copy says the join failed, how many segments were kept and where, and why the join failed, and the session log says the same

- **Issues:** [#22](https://github.com/idvorkin/exercise-analyzer/issues/22)

---

### User Story 021:

- **Summary:** Music keeps playing, whatever the app does
- **Status:** implemented in [4807cb2](https://github.com/idvorkin/exercise-analyzer/commit/4807cb2); verified on the phone

#### Use Case:
- **As a** lifter training to a playlist
- **I want to** record and play back without my music pausing or ducking
- **so that** the app never interrupts the session's rhythm

#### Acceptance Criteria:
- **Scenario:** Recording with music on
- **Given:** music is playing from another app
- **When:** I start the camera, tap Done, and play the clip back
- **Then:** the music plays uninterrupted at the same volume throughout

- **Issues:** none

---

### User Story 029:

- **Summary:** Throw away a false start
- **Status:** implemented in [2eaa003](https://github.com/idvorkin/exercise-analyzer/commit/2eaa003); on the phone, Igor's check pending (needs a recording with no reps)

#### Use Case:
- **As a** lifter whose recording caught nothing (camera pointed wrong, set never happened)
- **I want to** be offered a delete right after the analysis finds no reps
- **so that** empty recordings don't pile up in Workouts

#### Acceptance Criteria:
- **Scenario:** A recording with no reps
- **Given:** I recorded a set with the app and tapped Done
- **and Given:** the analysis found no reps
- **When:** the analysis finishes
- **Then:** the app asks "No reps found in this recording" ("Nothing was saved to Photos. Delete the recording, or keep it to look at?"), "Delete recording" removes the file and its Workouts entry, "Keep it" leaves both, and a clip from Photos is never deleted

- **Issues:** [#31](https://github.com/idvorkin/exercise-analyzer/issues/31)

---

### User Story 044:

- **Summary:** A lock-screen button opens the app into Live
- **Status:** implemented in [e9d47f1](https://github.com/idvorkin/exercise-analyzer/commit/e9d47f1), [6932014](https://github.com/idvorkin/exercise-analyzer/commit/6932014) (#153, the press opens the app again); on the phone since 2026-09-27, Igor's press pending
- **Why:** Igor: "There's a ChatGPT button I can put on my lock screen. Give me an exercise button I can put on my lock screen that pops me open." A Live Activity was considered and rejected: the recording phone is never on its lock screen (locking backgrounds the app and iOS stops the camera; story 019 keeps it awake for exactly this reason), so a live lock-screen scoreboard of the set is impossible. A button that opens the app is what the lock screen can do while recording; between sets the wrist workout has its own Live Activity (064).

#### Use Case:
- **As a** lifter at the rack with a locked phone
- **I want to** press one button on the lock screen and land in the app with the camera already running
- **so that** starting a set costs one press, not unlock, find the app, open it, tap Live

#### Acceptance Criteria:
- **Scenario:** The Exercise control on the lock screen
- **Given:** the Exercise control was added to the lock screen once (long-press → Customize)
- **When:** I press it later, phone locked
- **Then:** the app opens on Live with the camera running, and the log carries `launch_control` (`action: live`)

- **Scenario:** The Exercise control in Control Center
- **Given:** the Exercise control was added to Control Center
- **When:** I tap it
- **Then:** the app opens on Live with the camera running, same as from the lock screen

- **Notes:** An iOS 18 `ControlWidget` in the `ExerciseAnalyzerControls` extension (bundle id
  `com.idvorkin.exerciseanalyzer.controls`). Its `OpenLiveIntent` has `openAppWhenRun` and is declared in both
  the extension and the app with the same name and shape, so the system opens the app and runs the app's
  `perform()` in the app's process; the session logs `launch_control` (`warm`: false when the press launched
  the app cold and waited for the session) and starts the camera, the same route as the `RecordPrompt`
  notification tap. Two handoffs failed first: a UserDefaults flag in the extension's own container (the
  app opened, Live never started), then `OpenURLIntent` with `exerciseanalyzer://live`, which takes only
  universal links, so the press did nothing at all (#153). The extension targets iOS 18; the app stays on 17.

- **Issues:** [#70](https://github.com/idvorkin/exercise-analyzer/issues/70),
  [#153](https://github.com/idvorkin/exercise-analyzer/issues/153) (the press stopped opening the app)

---

### User Story 054:

- **Summary:** Count and score pull-ups
- **Status:** implemented in [b56766b](https://github.com/idvorkin/exercise-analyzer/commit/b56766b), [fbb5459](https://github.com/idvorkin/exercise-analyzer/commit/fbb5459); verified on the host (`pullup-phone-5reps`, `pullup-sim-5reps`) and the simulator; on the phone since 2026-09-19, Igor's check pending (the count of 5 is not his yet)
- **Why:** Igor, 2026-09-19, on a set the app had read as a Bulgarian split squat with no reps: "This is a pull up. Add support."

#### Use Case:
- **As a** lifter who does pull-ups between the kettlebell sets
- **I want to** have them recognised, counted and scored like everything else
- **so that** the whole session is in Workouts, not only the sets with a bell

#### Acceptance Criteria:
- **Scenario:** A set of pull-ups on Auto
- **Given:** the exercise is on Auto and I filmed five pull-ups from behind, feet on the rack's pegs, after fourteen seconds of getting set with my hands on the bar
- **When:** the set is analyzed
- **Then:** it reads "Pull-Up" with 5 reps; getting set and climbing down count nothing; the pills are Hang, Pulling, Top and Lowering, the HUD shows PULL (how much of the way to the bar) and ELBOW, and the rep gallery has four columns per rep, Hang, Up, Top and Down

- **Scenario:** A pull that stops short
- **Given:** a rep where my shoulders stop well under the bar
- **When:** I look at its score
- **Then:** it counts, scores 80 with "Pull higher - chin over the bar" (60 and "Half rep - pull until your chin clears the bar" when it stops further down), and loses 15 more with "Straighten your arms at the bottom" when my arms never straightened in the hang

- **Scenario:** Letting go from the top
- **Given:** I reached the top of the last rep and dropped off the bar on the way down
- **When:** the set is analyzed
- **Then:** that rep counts

- **Notes:** Picked from the exercise menu and the watch's picker like the others ("pull-ups" and its own stick figure in Workouts). How the phases are read, and why the wrists are not trusted at the top: [docs/analysis/pull-up.md](../analysis/pull-up.md). Auto asks "were both hands held over the shoulders for over 40 % of the set" after the get-up's floor rule ([detector.md](../analysis/detector.md)). The set #108 was shaken on had been trimmed to nine seconds around a split squat that never happened, pull-ups cut away; recognising pull-ups stops that, since the trim follows the reps that were found.

- **Issues:** [#108](https://github.com/idvorkin/exercise-analyzer/issues/108), [#109](https://github.com/idvorkin/exercise-analyzer/issues/109) (the same set, reported twice)

---

### User Story 055:

- **Summary:** Count and score split squats with both feet on the floor
- **Status:** implemented in [6d617d8](https://github.com/idvorkin/exercise-analyzer/commit/6d617d8), [836f200](https://github.com/idvorkin/exercise-analyzer/commit/836f200); verified on the host (`splitsquat-barbell-phone`, `SplitSquatAnalyzerTests`) and the simulator; on the phone since 2026-09-19, Igor's check pending (the count of 8 is not his yet); the upright Standing (#118) in [93c65dc](https://github.com/idvorkin/exercise-analyzer/commit/93c65dc), verified on the host and the simulator, on the phone since 2026-09-20, Igor's check pending; the setup and occlusion (#119) in [9b31923](https://github.com/idvorkin/exercise-analyzer/commit/9b31923), verified on the host and the phone (the reported set re-analyzed as ten split squats, `swing-20260920-101753.jsonl`; Igor: "Looks great", the count not confirmed)
- **Why:** Igor, 2026-09-19, on a barbell set the app had read as swings with no reps: "This is a split squat. Let's add support for that."

#### Use Case:
- **As a** lifter who does split squats with a bar on his back
- **I want to** have them recognised, counted and scored
- **so that** the barbell work is in Workouts beside the kettlebell work

#### Acceptance Criteria:
- **Scenario:** A barbell set on Auto
- **Given:** the exercise is on Auto and I filmed eight split squats from the side with the bar on my back, stepping back into each and standing feet together between them, legs alternating
- **When:** the set is analyzed
- **Then:** it reads "Split Squat" with 8 reps, although the plate hides my head the whole time and my arms on the bar look like swinging arms; bending for the bar and walking off count nothing

- **Scenario:** Not a Bulgarian
- **Given:** a set with my rear foot up on a bench
- **When:** it is analyzed on Auto
- **Then:** it is still a Bulgarian split squat, as before

- **Scenario:** A squat is not a split squat
- **Given:** the exercise set to Split Squat and a dip with my feet together
- **When:** it is analyzed
- **Then:** it counts nothing: a bottom counts only with the feet split (by rule; there is no fixture of a plain squat yet, so this one is not verified)

- **Notes:** Igor picked a new exercise (112A) over loosening the Bulgarian's raised-foot rule, which exists to keep setup crouches from counting. The phases run on the hips' height in leg lengths, not the head, and the score is the Bulgarian's: [docs/analysis/split-squat.md](../analysis/split-squat.md). Known limit: a static split squat, feet never together, reads as a Bulgarian on Auto ([detector.md](../analysis/detector.md)); picking Split Squat from the menu reads it right.

- **Scenario:** Standing means fully at the top
- **Given:** a split-squat rep has been analyzed
- **When:** I tap its Standing position in the gallery
- **Then:** I see the highest standing pose before that descent, rather than a frame already sinking or still coming up; the next rep uses its own standing peak

- **Scenario:** Setup and occlusion do not create extra reps
- **Given:** IMG_4362.MOV includes camera setup, unracking, alternating lunges with the rear leg occasionally outside the frame, and reracking
- **When:** it is analyzed as Split Squat
- **Then:** only complete lunges count; setup and reracking count nothing, and a noisy partial rise does not split one lunge into two

- **Issues:** [#112](https://github.com/idvorkin/exercise-analyzer/issues/112), [#118](https://github.com/idvorkin/exercise-analyzer/issues/118) (checkpoint report split from #114), [#119](https://github.com/idvorkin/exercise-analyzer/issues/119) (29 stored pistol reps included setup and duplicates)

---

### User Story 104:

- **Summary:** A set whose recording was cut off comes back as a recovered set
- **Status:** implemented in [fe34eaf](https://github.com/idvorkin/exercise-analyzer/commit/fe34eaf) (ea-bqr); verified on the host (`InFlightRecordingsTests`) and the simulator (a planted two-segment orphan was joined and saved as a recovered set with the live-track models, its folder and an empty one cleared, not adopted again on relaunch, and the launch refresh started its rerun from the clip); the app compiled for the iOS Simulator; a folder whose segments could not be kept is marked and never deleted in [999dd2a](https://github.com/idvorkin/exercise-analyzer/commit/999dd2a), adopted again while its set is unsaved in [ee47c0c](https://github.com/idvorkin/exercise-analyzer/commit/ee47c0c), moved to the kept folder when its set is deleted in [ff79287](https://github.com/idvorkin/exercise-analyzer/commit/ff79287), and camera saves named by set id so two recordings of one length stay two sets in [6ba498b](https://github.com/idvorkin/exercise-analyzer/commit/6ba498b), and a deleted set's folder taken out of recovery before the list is written, so a kill or a failed move never brings the set back, in [66e2b1e](https://github.com/idvorkin/exercise-analyzer/commit/66e2b1e) and [6453812](https://github.com/idvorkin/exercise-analyzer/commit/6453812) (ea-nvv), each verified on the host (`InFlightRecordingsTests`); the mark on a recovered set's row on a workout's page in [5833d31](https://github.com/idvorkin/exercise-analyzer/commit/5833d31) (ea-2tx), verified on the host (`WorkoutTimelineTests`) and the simulator (a recovered set inside a live workout showed the mark under its row, the row uncovered; the tap not exercised); a recovered clip made only from segments that play, and a recording where none plays kept with a copyable problem shown once, in [897c06d](https://github.com/idvorkin/exercise-analyzer/commit/897c06d) (ea-35g), verified on the host (`InFlightRecordingsTests`) and the simulator (a planted playable-plus-unplayable recording came back from its first segment with its folder kept; one with no playable segment made no set, kept its folder and showed the problem on the first launch only); to verify on the phone: a set killed mid-recording comes back marked Recovered, and its tap deletes it, on its card and on a workout page's row; a deleted recovered set stays gone after a relaunch
- **Why:** the 2026-12-14 review (item 1a): a crash, a kill or a lock while recording or before Done had saved the set lost it, although the video was on the phone. Igor, 2026-12-14: save an interrupted recording as a set at the next launch, marked "recovered" so he can delete it.

#### Use Case:
- **As a** lifter whose phone died, locked or closed the app mid-set
- **I want to** find that set in Workouts the next time I open the app
- **so that** a set I filmed is never lost, and one I did not want is one tap from gone

#### Acceptance Criteria:
- **Scenario:** The app was closed mid-set
- **Given:** I was recording a set (paused or turned or not) and the app was closed, crashed or killed before Done had saved it
- **When:** I next open the app
- **Then:** the set is in Workouts at the time I filmed it, from everything that was recorded (its segments joined into one clip, or, when they cannot be joined, the last one, with every segment kept as story 020 keeps them), marked "Recovered" on its card, and, when it was filmed inside a workout, on its row on that workout's page too (in time order and grouped by exercise); it is counted like any other set as the app catches up its sets after the launch; and the session log says which set came back and from how many segments

- **Scenario:** One tap to throw it away
- **Given:** a set marked "Recovered", on its card in Workouts or on its row in a workout's page
- **When:** I tap the mark
- **Then:** the usual delete question for that set appears, saying the video goes with it; confirming removes the set and its video, and it never comes back on a later launch

- **Scenario:** A set saved normally is not recovered
- **Given:** I tapped Done and the set was saved, or I cancelled the recording
- **When:** I next open the app
- **Then:** no recovered set appears, and the recording's working files are cleared; a set I deleted after it was saved does not come back either

- **Scenario:** Recovery that cannot be saved is tried again
- **Given:** a cut-off recording found at launch
- **When:** it cannot be saved as a set then (the phone is full)
- **Then:** nothing is deleted, the failure is in the session log, and the next launch tries again, without copying its segments to the kept folder a second time

- **Scenario:** A segment that will not play is never the recovered clip
- **Given:** a cut-off recording whose last segment (or any segment) was killed before it held a playable frame
- **When:** I next open the app
- **Then:** the set comes back from the segments that play (joined, or the last one that plays), never from one that does not; the recording's folder stays on the phone with every segment, since the set holds only part of it, and goes to the kept folder if I delete the set; only when the kept folder already holds a complete copy of every segment (a join that failed) do those copies stand in for it
- **And when no segment plays:** no set is made and nothing is deleted; a problem I can copy says that the recording could not be played and where its segments are on the phone, shown once for that recording, not at every launch (when another problem is on screen that launch, at a later one); the session log has it every launch, and a later launch tries again

- **Scenario:** Segments that could not be kept are never deleted
- **Given:** a recording whose segments could not be joined, at Done or at launch
- **When:** story 020's copy of them to the kept folder fails too (the phone is full)
- **Then:** the set is still saved from the last segment, the recording's own folder is marked and stays on the phone, never cleared at a later launch (and when that save failed too, a later launch still recovers the set from it); when I delete the set, the folder moves into the set's kept folder instead of being removed, and the set does not come back, and the problem I can copy says where the segments are

- **Scenario:** No segment is deleted before every one is safe elsewhere
- **Given:** a recording of several segments
- **When:** the app is killed while story 020 is copying them to the kept folder, or the phone is too full to write any mark, or I delete the set or throw the recording away while its last segment is on screen
- **Then:** the recording's folder is cleared only once its set holds a clip joined from every segment, or it had only one segment, or the kept folder holds a complete copy of every segment; a copy cut off part way never counts as one, the next recovery copies them again, and deleting a set or a recording from the player never removes a segment from the recording's folder itself

- **Scenario:** A delete that is cut off or half done still holds
- **Given:** I confirmed deleting a set whose recording folder is still on the phone
- **When:** the app is killed right after the set left Workouts, or the folder could not be moved to the kept folder (the phone is full)
- **Then:** the set never comes back at a later launch: the recording's folder is taken out of recovery before the set leaves Workouts, and a folder still left behind carries a mark that it was deleted, so a launch clears it or, when it holds the only copies, tries the move to the kept folder again; nothing that holds the only copies is removed

- **Scenario:** The mark stays
- **Given:** a recovered set
- **When:** it is re-analyzed, trimmed, given a weight, or synced to the iPad
- **Then:** it is still marked "Recovered" on every device

- **Notes:** a recording is written while it happens into a folder of its own under Documents, named for the set it will become, instead of the temporary folder iOS may clear. The set's row in the Workouts list is the mark that it was saved: at launch a folder whose set is in the list (or that holds nothing) is cleared, and any other is adopted. A kill between saving the set and clearing its folder therefore leaves the folder for the next launch to clear, never a second set. Story 020's kept copies of a failed join are a separate folder and stay untouched, and count as a copy only once a `complete` file is written after the last segment is copied (ea-w1p). A `keep-failed` file in the recording's folder marks it as holding the only copies: it is written when the recording starts (a folder whose mark cannot be written is not used, and the recording goes to the temporary folder as before), so no mark has to be written on a full phone, and it is taken away only once the set is saved and its segments are safe elsewhere (joined into its clip, a single segment, or a complete kept copy) (ea-w1p); the app never deletes a marked folder that holds a segment (not at launch, not after adoption), while one that holds nothing, a Done with nothing recorded or a kill before the first frame, is cleared like any other; a marked folder whose set is not saved is still adopted at the next launch, and deleting its set (here or by a sync merge) moves it to `recordings-kept/<id>/in-flight/`, where it is never adopted. That move (or, for an unmarked folder, its removal) happens before the set's row is written out of the list, after the folder is renamed `recordings-in-flight/<id>.deleted` (a rename needs no new space, so it holds on a full phone; when it fails, a `deleted` file written into the folder stands in for it); a launch never adopts a folder under that name, nor one carrying that file while its set is not in the list, clears it when unmarked and retries the move when marked (ea-nvv). Only the phone can show the record path end to end.

- **Issues:** ea-bqr; review 2026-12-14 item 1a; ea-nvv (a failed archive move, or a kill after the list was written, brought a deleted set back); ea-2tx (a workout's own set rows had no Recovered mark); ea-w1p (a kept copy cut off part way, a mark that could not be written, or the player's delete could lose a middle segment); ea-35g (an unplayable tail segment could become the recovered clip and its folder be cleared)
