# Workouts

Training as sets per day and exercise, kept honest over time.

Part of the [user stories](README.md); persona, format and the Status vocabulary are described there.

---

### User Story 012:

- **Summary:** See a day's training as sets per exercise, not a list of files
- **Status:** implemented in [bf074c8](https://github.com/idvorkin/exercise-analyzer/commit/bf074c8), [8747d9b](https://github.com/idvorkin/exercise-analyzer/commit/8747d9b), [f8633a8](https://github.com/idvorkin/exercise-analyzer/commit/f8633a8); verified by simulator screenshot; the repeated-exercise row (#78, #79) in [cdbc435](https://github.com/idvorkin/exercise-analyzer/commit/cdbc435), verified on the simulator, on the phone since 2026-09-16; the workout line (048) in [b2df153](https://github.com/idvorkin/exercise-analyzer/commit/b2df153); the card's picture (#110) in [c460df5](https://github.com/idvorkin/exercise-analyzer/commit/c460df5), verified on the host (`PersonCropTests`) and the simulator, on the phone since 2026-09-19; the A drawings (#120) in [d6a139f](https://github.com/idvorkin/exercise-analyzer/commit/d6a139f), verified on the simulator, on the phone since 2026-09-20; the folded day's chips (#129) in [553d211](https://github.com/idvorkin/exercise-analyzer/commit/553d211) and the workout line's figure (#130) in [198b92c](https://github.com/idvorkin/exercise-analyzer/commit/198b92c), verified on the simulator, on the phone since 2026-09-22; Igor's check pending (the year on the header, the cards, the chips); a workout day opens, it does not expand (#163) in [a98d4c5](https://github.com/idvorkin/exercise-analyzer/commit/a98d4c5), verified on the simulator, installed on the phone 2026-09-28, Igor's check pending; workouts under 30 minutes apart are one line (#169) in [96a7de3](https://github.com/idvorkin/exercise-analyzer/commit/96a7de3), verified on the host (`WorkoutTests`) and the simulator, on the phone since 2026-09-28, Igor's check pending; the fold memory (#121, "Which days start folded") in [140b758](https://github.com/idvorkin/exercise-analyzer/commit/140b758), a choice equal to the day's default kept too, so it outlasts the day aging past a week, in [2de049f](https://github.com/idvorkin/exercise-analyzer/commit/2de049f), verified on the host (`DayFoldsTests`) and by build, the relaunch pending the phone; a workout day reads like the other days (#185) in [6d7b5db](https://github.com/idvorkin/exercise-analyzer/commit/6d7b5db), verified on the simulator (`SWING_WORKOUTS_FOLDED=1` screenshot: "2×10 [swing]" over "6:28 AM · 31 min · ♥ 125"), on the phone since 2026-10-01, Igor's check pending; the date under "Today"/"Yesterday" and drawings never cut to "…" (#186) in [a398378](https://github.com/idvorkin/exercise-analyzer/commit/a398378), verified by simulator screenshot, on the phone since 2026-10-01; the drawings wrapping in the iPad's sidebar in [380b816](https://github.com/idvorkin/exercise-analyzer/commit/380b816), verified on the iPad simulator by the pipeline's test step (a seeded six-exercise day); a workout day's header speaks its exercises in [0b74751](https://github.com/idvorkin/exercise-analyzer/commit/0b74751), by build, not heard with VoiceOver; the running workout's day counts sets by exercise, no reps (#192) in [e264e7a](https://github.com/idvorkin/exercise-analyzer/commit/e264e7a), by build, not seen on a screen; the diamond on a day with every set on video (#242), built 2026-10-10, verified on the host (`AllOnVideoTests`), the simulator look and the phone pending; the tight day list (#266, Igor picked ~76 pt on the 2026-10-17 decisions page) on `feat/2026-10-17-tight-list-266`, lint only, the simulator screenshot pending; the diamond drawn as a camcorder (#390) on `fix/390-camcorder-icon`, verified by simulator screenshot (iPhone 17, Workouts with the drawings row open), the phone pending

#### Use Case:
- **As a** lifter reviewing the week
- **I want to** open Workouts and see each day's exercises with their sets, reps and best score
- **so that** I can see what I did and how it went without opening any clip

#### Acceptance Criteria:
- **Scenario:** Viewing today's workout
- **Given:** today I analyzed three swing sets and two get-up sets
- **When:** I open Workouts
- **Then:** today shows Kettlebell Swing with 3 sets and their total reps, Turkish Get-Up with 2 sets, and each set as a thumbnail with its reps, score and time; every other day is headed by its weekday, date and year ("Wednesday, Apr 10 ’24")

- **Scenario:** The same exercise on several days
- **Given:** swings on Saturday and swings again today
- **When:** I open Workouts and expand Saturday
- **Then:** Saturday's swing row draws with every one of its sets, the same as today's; a day's header never counts sets its rows do not show

- **Scenario:** A day that was a workout on the wrist
- **Given:** a workout started and ended on the watch that day ([048](05-watch.md))
- **When:** I open Workouts
- **Then:** the day's header reads like any other day's, "8×8 [swing] · 5×2 [get-up]" beside the title, and under it a green line per workout, "[lifter] 9:02 AM · 58 min · ♥ 128 ›" (the start, the length, the average heart rate; #185), above the rows of the sets that fall outside every workout (the rest are on the workout's page, 053, #163); a day with a workout and no set on camera is still listed, with the line and no rows

- **Scenario:** A set's picture shows the lift
- **Given:** a set of swings filmed upright, and a set that counted no reps
- **When:** I look at their cards
- **Then:** the swing's card is cut from the whole frame in the card's own shape around me at the first rep's bottom, so I see myself head to feet with the bell, not the middle of a tall crop (a back with no hips or legs); when the frame is too narrow for all of me at that shape, the cut runs the full width from just over my head down. The set with no reps shows the middle moment somebody was on camera, not a blank card. Sets analyzed before this keep their picture until they are analyzed again

- **Scenario:** Recognizable exercise drawings
- **Given:** any of the eight exercises appears in Workouts
- **When:** I look at its header or a card with no thumbnail
- **Then:** I see the approved A figure in that exercise's color: standing swing with the bell out front, compact pistol, rear-foot bench for Bulgarian, overhead bell for get-up, narrow-grip pull-up, overhead-barbell split squat, the mint sit-up rising and the indigo half-kneeling turn (061); subtle arrows show swing, pull-up, sit-up and rotation motion; available set photos stay visible

- **Scenario:** Which days start folded
- **Given:** I open Workouts
- **When:** I read the day list
- **Then:** today and the last seven days start open, older days start folded; a day I fold or open by hand stays as I left it, through closing Workouts and relaunching the app, and keeps that choice as it ages past a week (Igor, 2026-09-20: "Have workouts remember what's collapsed", [#121](https://github.com/idvorkin/exercise-analyzer/issues/121)); a day with a workout from the wrist does not fold at all, its workout lines open the workout (053, #163)

- **Scenario:** A folded day says what was done
- **Given:** a day of eight swing sets of eight and five get-up sets of two, folded shut
- **When:** I read its header
- **Then:** beside the title it says "8×8 [swing] · 5×2 [get-up]", the count of sets by the reps of each with the exercise's drawing in place of its word, "4×8–10" when the sets differed; opened, the header reads "13 sets · 74 reps · 45 min" as before and the rows carry the rest; VoiceOver says "8 by 8 swings, 5 by 2 get-ups" (Igor, 2026-09-22: "when I have a collapsed workout, maybe let's show an icon like 8x8 swings, 3xTGUs … Use the icons for that", [#129](https://github.com/idvorkin/exercise-analyzer/issues/129)); "Today" and "Yesterday" carry their date under the word, and drawings that do not fit beside the title go on their own line under it, wrapping at the edge where even that line is too narrow (the iPad's sidebar), never cut to "…" ([#186](https://github.com/idvorkin/exercise-analyzer/issues/186))

- **Scenario:** The workout line wears the workout's sign
- **Given:** a day with a workout from the wrist
- **When:** I read its green line
- **Then:** it begins with the lifter figure the playback screen's "‹" uses, not a watch; the words are unchanged (Igor, 2026-09-22: "don't show watch … whatever we use for workout", [#130](https://github.com/idvorkin/exercise-analyzer/issues/130))

- **Scenario:** A workout day reads like the other days (#185)
- **Given:** Monday's workout of nine swing sets of 9–11 and five get-up sets of two, and Sunday with no workout, folded
- **When:** I read the day list
- **Then:** Monday's header says "9×9–11 [swing] · 5×2 [get-up]" beside its title, as folded Sunday does, in place of "14 sets · 100 reps · 38 min"; the green line under it is "[lifter] 8:37 AM · 45 min · ♥ 135 ›", without the word "Workout" (the lifter says it), the max or "in Health", and a tap on it still opens the workout; VoiceOver still reads "Workout 8:37 AM …" (Igor, 2026-10-01, picked C on the design canvas: "this one build and deploy, maybe drop word workout and put the things on the second line, drop max")

- **Scenario:** The day of the running workout counts sets (#192)
- **Given:** a workout running on the wrist, three swing sets and ten get-up sets in
- **When:** I read Today's header in Workouts
- **Then:** it says "[swing] 3 · [get-up] 10", the drawing first and the sets only, no reps; once the workout ends the day reads "3×10 [swing] …" like the other days (Igor, 2026-10-05, from the phone: "Phone should show sets with little icons and no reps. Like workout summary while live"; then "instead of 3x10, I want icon 3; icon 10")

- **Scenario:** A day with all its videos wears a camcorder (#242, #390)
- **Given:** Saturday, Sep 19 had three sets, every one filmed, and Thursday had nine filmed sets and two typed on the wrist
- **When:** I read the day list, on the phone or the iPad
- **Then:** Saturday's title ends in a small cyan camcorder (VoiceOver "Every set on video") and Thursday's does not; a day with only a wrist workout and no sets has none; the camcorder on the title is a mark to pick the day to demo, not a filter (showing only those days is 073's row) (Igor, 2026-10-10, from the phone: "Add a diamond to a workout that has all its videos … when I wanna demo it, I can show the right one"; then 2026-11-25, from the gym: "Make diamond a camcorder icon", so it reads as video at a glance, here, on 073's filter and on its button)

- **Scenario:** The day list is tight (#266)
- **Given:** six workout days on the phone, each a title line and one green workout line
- **When:** I read the day list
- **Then:** the days sit close: about 77 pt per workout day (the 25 pt title, 4 pt, the 36 pt workout line, 4 pt above and below the day, 4 pt between days) instead of today's 95 pt (8 pt above and below, 14 pt between), so six workout days fit where five did; every line is still a full-width target and nothing else moves (Igor, 2026-10-13, from the phone: "tighten up the vertical spacing, there's a lot of dead space between the workouts")

- **Notes:** Where the history lives ([#159](https://github.com/idvorkin/exercise-analyzer/issues/159), decided 2026-09-27, nothing to build): every set, its analysis and pictures, and `workouts.json` sit in the app's Documents folder with nothing excluded from backup, so iCloud Backup and Quick Start carry the whole list to a new phone; Photos clips travel with iCloud Photos, workouts and heart rate with Health. The issue stays open until Igor confirms iCloud Backup is on.

- **Issues:** [#8](https://github.com/idvorkin/exercise-analyzer/issues/8); [#35](https://github.com/idvorkin/exercise-analyzer/issues/35); [#242](https://github.com/idvorkin/exercise-analyzer/issues/242) the diamond; [#390](https://github.com/idvorkin/exercise-analyzer/issues/390) the diamond drawn as a camcorder; [#78](https://github.com/idvorkin/exercise-analyzer/issues/78), [#79](https://github.com/idvorkin/exercise-analyzer/issues/79) Saturday's four swing sets drew as a blank band under a header that counted them (the row's id was the exercise name, repeated across days); [#110](https://github.com/idvorkin/exercise-analyzer/issues/110) Igor asked for the workout page's previews to be more representative (the cards showed a hunched back; sets with no reps a blank); [#120](https://github.com/idvorkin/exercise-analyzer/issues/120) the exercise drawings, approved in Lavish on 2026-09-20; [#121](https://github.com/idvorkin/exercise-analyzer/issues/121) keep my folds; [#129](https://github.com/idvorkin/exercise-analyzer/issues/129) the folded day's chips (simulator screenshot with `SWING_WORKOUTS_FOLDED=1`); [#130](https://github.com/idvorkin/exercise-analyzer/issues/130) the workout line's figure; [#266](https://github.com/idvorkin/exercise-analyzer/issues/266) the tight day list, not built

---

### User Story 013:

- **Summary:** Re-analyzing a clip updates the set instead of duplicating it
- **Status:** implemented in [ddd1d6f](https://github.com/idvorkin/exercise-analyzer/commit/ddd1d6f); verified on the simulator (same clip twice, one entry); the failure-safe save (#52) in [b6a7fb3](https://github.com/idvorkin/exercise-analyzer/commit/b6a7fb3), [3691163](https://github.com/idvorkin/exercise-analyzer/commit/3691163), verified on the host and the simulator; on the phone since 2026-09-26

#### Use Case:
- **As a** lifter who opens the same clip twice
- **I want to** see one entry for it in Workouts
- **so that** my daily totals are not inflated by re-analysis

#### Acceptance Criteria:
- **Scenario:** The same Photos clip is opened twice
- **Given:** a clip from Photos is already in Workouts
- **When:** I open the same clip again
- **Then:** Workouts still shows one entry for it, with the newer analysis

- **Scenario:** Saving the newer analysis fails
- **Given:** a stored set with a playable clip, analysis and rep pictures
- **When:** saving its replacement fails while copying, encoding or writing files or publishing the index
- **Then:** the previous set remains listed and opens with its previous clip, analysis and pictures; an interrupted save is recovered when the app next opens

- **Scenario:** Re-analyzing a trimmed set keeps Undo trim
- **Given:** a stored set has an untrimmed original kept for Undo trim
- **When:** its newer analysis is saved successfully
- **Then:** one entry remains with the new analysis, its original backup and the metadata needed to undo the trim

- **Scenario:** The same file is opened again
- **Given:** a file named clip.mov is already in Workouts
- **When:** I open a file with the same name and a length within 0.1 s
- **Then:** Workouts still shows one entry for it, with the newer analysis; the older set is retired only once the
  newer one is saved

- **Issues:** [#52](https://github.com/idvorkin/exercise-analyzer/issues/52), review finding 4: a failed re-save must not lose the stored set or its Undo trim backup

---

### User Story 014:

- **Summary:** Surface the gym videos I haven't analyzed yet, and mark the ones I have
- **Status:** implemented in [f4da4a2](https://github.com/idvorkin/exercise-analyzer/commit/f4da4a2), [17f2398](https://github.com/idvorkin/exercise-analyzer/commit/17f2398); on the phone, Igor's check pending (the simulator cannot grant Photos); the tabs are 052's; the cloud-identifier mapping off the main thread (#348) on `fix/2026-11-05-bug-pull`, by build only

#### Use Case:
- **As a** lifter who records first and reviews later
- **I want to** see recent set-sized videos from Photos at the top of Workouts
- **so that** I don't hunt through the picker for the clip I shot this morning

#### Acceptance Criteria:
- **Scenario:** This morning's clips, one of them already analyzed
- **Given:** Photos holds three videos from today between 10 s and 10 min long, one of which is already a set in Workouts
- **When:** I open Workouts and open the From Photos strip
- **Then:** the two I have not analyzed are under New and the other under Analyzed, dimmed and marked Analyzed;
  tapping the analyzed one opens its set, tapping either new one opens that clip in place

- **Scenario:** A slow Photos never stops the app opening (#348)
- **Given:** Photos is busy (photolibraryd at work, as at 11:24 PM on Nov 1) and Health opens the app in the background for a workout on the wrist
- **When:** Workouts appears
- **Then:** the app opens and the strip fills in when Photos answers which of another device's sets are here (#222); that answer, where the main thread waited on Nov 1, never holds it, so the system's 10 s scene-creation watchdog (0x8BADF00D) does not fire there; the strip's own fetch of recent videos still runs on the main thread (#296)

- **Notes:** How the strip folds, its tabs and what it remembers are story 052's.

- **Issues:** [#8](https://github.com/idvorkin/exercise-analyzer/issues/8); [#348](https://github.com/idvorkin/exercise-analyzer/issues/348) a background launch killed by the scene-create watchdog, the main thread waiting in `RecentsStore.localIdentifiers(forCloud:)` under `WorkoutGalleryView`'s appear

---

### User Story 015:

- **Summary:** Old sets are re-read when the analyzer improves
- **Status:** implemented in [d269b25](https://github.com/idvorkin/exercise-analyzer/commit/d269b25), [c92e8c6](https://github.com/idvorkin/exercise-analyzer/commit/c92e8c6), [9e5e61e](https://github.com/idvorkin/exercise-analyzer/commit/9e5e61e); verified on the simulator (22 stale entries refreshed) and the host (`StoredSetPlan` tests); the decode, analysis and encoding off the main thread with each set's cost in `recents_refreshed` ([#320](https://github.com/idvorkin/exercise-analyzer/issues/320)) in [ae49f29](https://github.com/idvorkin/exercise-analyzer/commit/ae49f29), [81e27dd](https://github.com/idvorkin/exercise-analyzer/commit/81e27dd), and a set saved again here meanwhile skipped (`changed_here`) in [af287bb](https://github.com/idvorkin/exercise-analyzer/commit/af287bb), lint only (no compiler for the app here), the app build and a launch after an analyzer bump pending

#### Use Case:
- **As a** lifter whose old sets were counted by an older analyzer
- **I want to** have them re-analyzed automatically after an update
- **so that** Workouts never shows a count the current app would disagree with

#### Acceptance Criteria:
- **Scenario:** Launch after an analyzer update
- **Given:** Workouts holds sets analyzed by a previous version
- **When:** I launch the updated app
- **Then:** those sets are re-analyzed in the background and their counts in Workouts update without me opening them; the app stays responsive meanwhile, since reading, re-counting and encoding each set run off the main thread (the write stays on it, timed as `save_ms`)

- **Scenario:** A stale set keeps its own exercise
- **Given:** a stale get-up in Workouts and the exercise menu fixed on Swing
- **When:** the set is re-read
- **Then:** it is re-read as a get-up (a stored set re-reads as its own exercise unless the mode is Auto)

- **Issues:** [#42](https://github.com/idvorkin/exercise-analyzer/issues/42) a stale get-up reopened under a fixed Swing mode was re-read as swings

---

### User Story 031:

- **Summary:** Open an old set whose clip now lives only in iCloud
- **Status:** implemented in [f8633a8](https://github.com/idvorkin/exercise-analyzer/commit/f8633a8); on the phone, Igor's check pending (needs an iCloud-only clip); a set whose video is not on this device opens nothing (#270) in [21bfa27](https://github.com/idvorkin/exercise-analyzer/commit/21bfa27) (PR #274), verified by the simulator build, on the iPad since 2026-10-15, Igor's check pending (tap a Sep 12 or Sep 21 set); a Photos clip gone after the push leaves the player (#303) in [ca21952](https://github.com/idvorkin/exercise-analyzer/commit/ca21952), verified on the simulator (`clip_missing`), to verify on the phone; the alert names the Photos or the in-app reason in [d997cb5](https://github.com/idvorkin/exercise-analyzer/commit/d997cb5), to verify on the phone

#### Use Case:
- **As a** lifter looking back at a set from months ago
- **I want to** tap it in Workouts and watch it download from iCloud
- **so that** an old set opens like a recent one instead of a tap that seems to do nothing

#### Acceptance Criteria:
- **Scenario:** A set from last spring, optimized off the phone
- **Given:** a set in Workouts whose clip Photos keeps only in iCloud
- **When:** I tap it
- **Then:** the screen shows "Downloading from iCloud" with its progress until the clip plays, or says the clip is no longer in Photos, and the session log records the fetch (`recents_tap`, `photos_fetch` with seconds, in_cloud and any error)

- **Scenario:** A set whose video is not on this device (#270)
- **Given:** on the iPad, a set recorded on the phone before iCloud sync, its clip an in-app file the phone never uploaded (`in_photos: false` in the log)
- **When:** I tap it on a workout's page or in the day list
- **Then:** the page I tapped on says "That set's video is not on this device" and nothing opens; what was playing stays as it was, paused. It used to push the player first and look up the file after, so the previous set's video stayed on screen under the tapped set's header with a one-line "That clip's file is missing" (Igor, 2026-10-15: "Wrong video got loaded. I clicked on something else from the workout."). The log says `recents_missing` with `where: page`

- **Scenario:** A set whose Photos video is gone (#303)
- **Given:** I just watched a set and went back with "‹"
- **and Given:** another set whose clip Photos no longer has (deleted, or not yet on this device)
- **When:** I tap that set
- **Then:** the player closes once the lookup fails and the page I tapped on says "That set's video is not on this device", with why; the previous set does not come back on screen. It used to stay on the player with only a one-line "That clip is no longer in Photos" (Igor, 2026-10-19: "I just clicked on the previous screen, which had a Bulgarian split squat. I don't think I switched videos"). The log says `recents_missing`, then `clip_not_here` with `left_player: true`; the simulator's `clip_missing` check asks that

- **Issues:** [#35](https://github.com/idvorkin/exercise-analyzer/issues/35), [#270](https://github.com/idvorkin/exercise-analyzer/issues/270), [#303](https://github.com/idvorkin/exercise-analyzer/issues/303)

---

### User Story 032:

- **Summary:** A Photos clip I trimmed and saved stays analyzed
- **Status:** implemented in [48d4c33](https://github.com/idvorkin/exercise-analyzer/commit/48d4c33); on the phone, Igor's check pending (Photos); its Hide analyzed toggle superseded by 052 (the New tab)

#### Use Case:
- **As a** lifter who imports every set from Photos
- **I want to** have a trimmed-and-saved set count as analyzed in the From Photos strip
- **so that** a set I trimmed does not come back as "new"

#### Acceptance Criteria:
- **Scenario:** A trimmed set stays analyzed
- **Given:** a clip I analyzed, trimmed and saved back to Photos in place of the original
- **When:** I open the strip
- **Then:** it is under Analyzed, not New, because its new Photos identity is the one Workouts knows

- **Notes:** The strip's tabs, folding and memory are story 052's; there is no Hide analyzed button.

- **Issues:** [#41](https://github.com/idvorkin/exercise-analyzer/issues/41); [#93](https://github.com/idvorkin/exercise-analyzer/issues/93) replaced the toggle with tabs

---

### User Story 035:

- **Summary:** A set made by older models is run through the new ones when I reopen it (technical)
- **Status:** implemented in [818d952](https://github.com/idvorkin/exercise-analyzer/commit/818d952), [a37440b](https://github.com/idvorkin/exercise-analyzer/commit/a37440b), [9e5e61e](https://github.com/idvorkin/exercise-analyzer/commit/9e5e61e); verified on the host (`StoredSetPlan` tests), the simulator (the smoke checks) and the phone (a reopened pre-detector get-up logged `analyzed` with reason rerun_models); the track past its clip (#80) in [95b5173](https://github.com/idvorkin/exercise-analyzer/commit/95b5173), verified on the host and the simulator, Igor's check pending (the reopened pistol set); the set switch (#52) in [920e803](https://github.com/idvorkin/exercise-analyzer/commit/920e803), verified on the host and the simulator; the catch-up giving up on a set whose clip is gone (#77, 599F988A replayed on 7 launches of 2026-10-10) in [373e890](https://github.com/idvorkin/exercise-analyzer/commit/373e890), verified on the host (`just test`, lint) and by `just build-sim`, the phone pending

#### Use Case:
- **As a** developer shipping a new model (a detector, a bigger pose model)
- **I want to** have every stored analysis record the model set that produced its track, and have a set reopened under a different model set go back to its video and run the current models
- **so that** old sets gain what a new model sees without a manual re-import, while sets whose clip is gone keep what they have

#### Acceptance Criteria:
- **Scenario:** Reopening a set after the model set changed
- **Given:** a swing set in Workouts analyzed by the pose model alone, with its clip still in Photos or in the app
- **When:** I open it with the bell detector switched on (it is off by default, story 034)
- **Then:** the app runs the offline pass again from the video as the set's own exercise (a fixed mode does not change it), stores the result on the same entry with the model set, shows the bell's dot where the detector tracked one, and a second open runs nothing; a set whose clip is missing says so ("That clip is no longer in Photos") and is left unchanged

- **Scenario:** The gallery catches up on its own after a model or its settings change
- **Given:** stored sets whose tracks lack a model this build runs, or were made by the detector at other settings (the model set names the detector with its floor and box cap)
- **When:** I launch the app and leave it on the gallery
- **Then:** those sets go through the models again from their clips one at a time in the background (`recents_rerun` and `offline_pass` with `where: refresh` in the log), each replacing its own entry, without my opening them; opening a set while that runs takes priority and the interrupted set waits for the next launch; a set whose clip is out of reach is refreshed from its stored poses, and that replay runs today's tracker over the stored sightings (the bell a set was saved with is never kept through a replay)

- **Scenario:** The gallery's catch-up gives up on a set whose clip is gone (#77)
- **Given:** a stored set that lacks a model this build runs, and whose clip is not in Photos or the app
- **When:** I launch the app again and again
- **Then:** the first launch replays its stored poses (`recents_missing` with `where: refresh`) and the later
  ones leave it alone until the models change again, instead of fetching and replaying it on every launch

- **Scenario:** A stored track that runs past its clip
- **Given:** a set whose stored track ends later than its clip plays (the pistol set of 2025-12-08: 1221 frames to 40.66 s over a 38.68 s clip, the skeleton two seconds ahead of the lifter)
- **When:** I open it
- **Then:** the set goes back to its video (`recents_rerun` with reason track_past_clip, then `analyzed` with reason rerun_timeline), the pass keeps only frames the player can reach and logs the read's clock against the clip's in `offline_pass` (read_end_s, clip_s, segments, timeline_mapped, frames_dropped), the skeleton sits on the lifter, and a second open runs nothing

- **Scenario:** Opening a stored set while another set is rendering
- **Given:** set A's foreground re-analysis is still preparing its rep images
- **When:** I open an already analyzed set B
- **Then:** B opens with its own video and analysis; A's late render cannot adopt its reps, save into either entry, change B's metadata or progress, or start extra playback

- **Issues:** [#18](https://github.com/idvorkin/exercise-analyzer/issues/18), [#49](https://github.com/idvorkin/exercise-analyzer/issues/49), [#80](https://github.com/idvorkin/exercise-analyzer/issues/80) the track past its clip; [#52](https://github.com/idvorkin/exercise-analyzer/issues/52) late foreground clip operations must not publish into another set

---

### User Story 038:

- **Summary:** See what I did today at a glance when the Workouts sheet is collapsed
- **Status:** superseded by 058 in [8f3cffe](https://github.com/idvorkin/exercise-analyzer/commit/8f3cffe); before that implemented in [52ecac2](https://github.com/idvorkin/exercise-analyzer/commit/52ecac2), [d6a139f](https://github.com/idvorkin/exercise-analyzer/commit/d6a139f)

- **Notes:** There is no Workouts sheet to collapse any more: the log is home (058). A folded day's chips say what
  was done (012, #129), and a set's green workout strip leads to the running workout's page. The sheet's criteria
  are in git history.

- **Issues:** [#58](https://github.com/idvorkin/exercise-analyzer/issues/58), [#120](https://github.com/idvorkin/exercise-analyzer/issues/120)

---

### User Story 052:

- **Summary:** Tell the From Photos strip which clips are not workouts, and see each clip's state
- **Status:** implemented in [6253a6e](https://github.com/idvorkin/exercise-analyzer/commit/6253a6e), [5fc6977](https://github.com/idvorkin/exercise-analyzer/commit/5fc6977) (#103); verified on the host (`PhotosClipStateTests`) and by build (the simulator cannot be given Photos); on the phone since 2026-09-19, Igor's check pending (the look, the fold, the long-press); the folded row as one small line (#266) on `feat/2026-10-17-tight-list-266`, lint only, the simulator screenshot pending
- **Why:** Igor, 2026-09-18, looking at the strip: "Maybe in the top strip we have different states like Analyzed / imported / ignored."

#### Use Case:
- **As a** lifter whose Photos library holds gym clips and everything else
- **I want to** mark a suggested clip as not a workout, and see which clips are new, analyzed or ignored
- **so that** the strip only offers work I have not done and never the same wrong clip twice

#### Acceptance Criteria:
- **Scenario:** Ignoring a clip
- **Given:** the strip suggests a clip that is not a workout
- **When:** I long-press it and choose "Not a workout clip"
- **Then:** it leaves the suggestions and stays out across launches; it is listed under Ignored, where "Bring back" returns it

- **Scenario:** The strip is one line until I ask for it
- **Given:** Photos holds 3 new clips and I have never opened the strip
- **When:** I open Workouts
- **Then:** From Photos is one line, "From Photos" and "3 new" with a chevron, and the workouts start right under it (Igor, 2026-09-19: "make the photos on the workout opener collapse by default", [#103](https://github.com/idvorkin/exercise-analyzer/issues/103)); a tap opens the strip on its New tab, another closes it

- **Scenario:** The folded row is one small line (#266)
- **Given:** the strip folded and 3 new clips in Photos
- **When:** I open Workouts
- **Then:** From Photos is a single caption line, "From Photos · 3 new ›" in the secondary colour with no icon circle, about 30 pt of the screen instead of today's 66 (a 44 pt row, 8 pt above it, 14 pt under), between What's new and the first day; the whole line is still the tap that opens the strip, and the open strip is as it was (Igor, 2026-10-13, from the phone: "From Photos takes up too much space")

- **Scenario:** The strip shows work to do
- **Given:** Photos holds 3 new clips, 9 analyzed and 2 ignored from the last two weeks
- **When:** I open Workouts and open the strip
- **Then:** the strip is on "New 3" with those clips, beside "Analyzed 9" and "Ignored 2", one tap each; an empty tab says so ("No new clips in the last two weeks")

- **Scenario:** The strip remembers how I left it
- **Given:** I left the strip open on its Analyzed tab
- **When:** I relaunch the app and open Workouts
- **Then:** the strip is still open, on Analyzed

- **Scenario:** Ignored clips do not crowd out new ones
- **Given:** the twelve newest set-sized videos in Photos are all ignored or analyzed and a new one sits behind them
- **When:** I open Workouts
- **Then:** the new clip is on the New tab: each tab keeps its own newest twelve of the 36 looked at

- **Scenario:** Opening an ignored clip
- **Given:** a clip under Ignored
- **When:** I tap it
- **Then:** it is analyzed like any other and moves to Analyzed: a clip that became a set is a set, whatever I said before

- **Notes:** This story is the strip's contract: how it folds, its tabs and what it remembers. 014 says which clips
  it offers and what a tap opens; 032 that a clip trimmed and saved back stays analyzed. It replaced 032's Hide
  analyzed toggle. Igor picked 93A on the board of 2026-09-18 (tabs; 93B was one strip with three badges). On 2026-09-18 the log's `photos_suggestions` read matched 31, shown 12, already analyzed 9; the event now carries `new` and `ignored`, and `photos_ignore` logs each change. The ignored identifiers live in UserDefaults (`ignoredPhotosClips`). Open: what "imported" means to Igor; the board read it as a clip opened but never finished analyzing (a blue Opened badge), which is not built, because nothing records that today and the meaning is not confirmed.

- **Issues:** [#93](https://github.com/idvorkin/exercise-analyzer/issues/93); [#103](https://github.com/idvorkin/exercise-analyzer/issues/103) fold the strip by default; [#266](https://github.com/idvorkin/exercise-analyzer/issues/266) the folded row as one small line, not built

---

### User Story 053:

- **Summary:** See a whole workout on one page: the sets in time, the rests between them, the heart rate across them
- **Status:** implemented in [20f99e3](https://github.com/idvorkin/exercise-analyzer/commit/20f99e3), [c97cf1d](https://github.com/idvorkin/exercise-analyzer/commit/c97cf1d), [48f8daf](https://github.com/idvorkin/exercise-analyzer/commit/48f8daf); verified on the host (`WorkoutTimelineTests`), the simulator (`SWING_OPEN_WORKOUT=1`) and the phone (the Health read, 2026-09-18); "‹ Workout" on any set (#99) in [ebbcdf8](https://github.com/idvorkin/exercise-analyzer/commit/ebbcdf8) and the bar tap (#101) in [caa6407](https://github.com/idvorkin/exercise-analyzer/commit/caa6407), verified on the simulator, on the phone since 2026-09-19; the A drawings (#120) in [d6a139f](https://github.com/idvorkin/exercise-analyzer/commit/d6a139f), on the phone since 2026-09-20; the row's drawing (#127) in [90d5ffa](https://github.com/idvorkin/exercise-analyzer/commit/90d5ffa), the pinch and pan (#125) in [3070998](https://github.com/idvorkin/exercise-analyzer/commit/3070998), the live landing (#123) in [6579404](https://github.com/idvorkin/exercise-analyzer/commit/6579404), the swipe while zoomed (#128) in [92da327](https://github.com/idvorkin/exercise-analyzer/commit/92da327), verified on the simulator, on the phone since 2026-09-22; the live page (#52) in [bdcfda4](https://github.com/idvorkin/exercise-analyzer/commit/bdcfda4), [b639300](https://github.com/idvorkin/exercise-analyzer/commit/b639300), verified on the host and the simulator (`live_workout`), on the phone since 2026-09-26; the axis in time into the workout (#165) in [1a3d625](https://github.com/idvorkin/exercise-analyzer/commit/1a3d625), verified on the host (`WorkoutTests`) and the simulator, and about four ticks on a workout left running (#165) in [f63a0af](https://github.com/idvorkin/exercise-analyzer/commit/f63a0af), verified on the host; the Time / Grouped switch (#164) in [5bf8ded](https://github.com/idvorkin/exercise-analyzer/commit/5bf8ded), verified on the host (`WorkoutTimelineTests`) and the simulator; a workout day opens, it does not expand (#163) in [a98d4c5](https://github.com/idvorkin/exercise-analyzer/commit/a98d4c5), verified on the simulator; all three installed on the phone 2026-09-28, Igor's check pending; workouts under 30 minutes apart are one (#169) in [96a7de3](https://github.com/idvorkin/exercise-analyzer/commit/96a7de3), verified on the host (`WorkoutTests`) and the simulator, on the phone since 2026-09-28; Igor's check pending (the pinch, the swipe, the landing mid-workout, the axis, the switch, the merged sessions); a workout day's header a label, not a do-nothing button, and the grouped switch logged, in [d80c7ed](https://github.com/idvorkin/exercise-analyzer/commit/d80c7ed), verified by build; a set added from a tap on the chart (#178) in [902986e](https://github.com/idvorkin/exercise-analyzer/commit/902986e), verified on the host (`HandSetTests`) and the simulator (`add_from_chart`), not yet on the phone; no set from a tap past the workout's end in [8ff97e6](https://github.com/idvorkin/exercise-analyzer/commit/8ff97e6), simulator (`add_from_chart`, which now reads the page's counts); on the iPad's reused page (#244) the series reset when the workout changes in [08bcc67](https://github.com/idvorkin/exercise-analyzer/commit/08bcc67), keyed on the page's workout identity so the live → saved hand-over keeps it in [9171b56](https://github.com/idvorkin/exercise-analyzer/commit/9171b56), a fresh page and chart window per workout in [f1dd7fd](https://github.com/idvorkin/exercise-analyzer/commit/f1dd7fd), and no other workout's series drawn or logged before the reset in [38412ac](https://github.com/idvorkin/exercise-analyzer/commit/38412ac); the stale chart window reproduced live on the simulator, the series reset (08bcc67) on the iPad by device build 2026-10-10, the rest awaiting the iPad; the running workout joined at once to the session it continues (#238) built on `feat/2026-10-17-heart-now-194-195`, host `WorkoutJoinTests`, lint only; the heart now on the running workout's page (#194) built on `feat/2026-10-17-heart-now-194-195` (Igor picked build on the 2026-10-17 decisions page): `WorkoutPageSnapshot.heartLine` in ExerciseCore (`WorkoutTimelineTests`, host), the chart's line ending on the same reading; lint only, the simulator build pending; the chart pinned above the rows on the iPad (#269) in [91be83f](https://github.com/idvorkin/exercise-analyzer/commit/91be83f) (PR #274), verified by the simulator build, on the iPad since 2026-10-15, Igor's check pending; the line drawn live from the wrist's readings (#308) on `feat/2026-10-26-live-heart-graph`: `LiveHeartRate` and `HeartRateSeries.filled(withLive:)` in ExerciseCore (`LiveHeartRateTests`), host tests on a Linux toolchain; the app build and a live workout pending; the rest since the last set ticking on the running workout's page (#342) on `fix/2026-11-01-rest-and-kg`, compiled for the simulator, a live workout pending; the heart rate now large at top right (#347) on `fix/2026-11-05-bug-pull`, seen on the simulator's seeded live page with two sets (nothing moved, no text covered), a live workout pending; the times line without AM/PM so two-digit hours clear the number (ea-rh8) in PR #355 (989ffd7), seen on the simulator's live page ("6:12–7:54 · 102 min", the number clear), on the phone since 2026-11-09; the iPad's full-screen heart chart (#357) on `fix/2026-11-10-elliptical-ipad-zoom` (ea-r6n), by build only, the iPad simulator pending; the simulator's `live_workout` check shortened to the hand-over (1 → 2 sets live, the saved page keeping both, Health asked again) on `humble-ladder-8-live-workout`, the pretend workout ending 3 s in instead of 25 s; it no longer asserts the live clock and window growing, which no host test covers either; the page's tick moved after the second seed (b7d80a3) so the live page counts both sets before the end; `live_workout` and `delete_workout` ok on the iPhone 17 simulator (274664b)
- **Why:** Igor, 2026-09-18: "I probably have a workout view where I look at the whole workout together. That's probably an interesting view I need as well."

#### Use Case:
- **As a** lifter who just ended a workout of nine sets
- **I want to** see the session as one picture, when each set fell, how long I rested, what my heart did
- **so that** I can tell how the session went, not only how each set went

#### Acceptance Criteria:
- **Scenario:** Opening a workout
- **Given:** today has an ended workout (8:43–9:00 AM, 9 sets, ♥ 129 avg, 153 max) on the day's green line
- **When:** I tap the green line
- **Then:** the page shows the heart rate from 8:43 to 9:00 with each set marked on the same time axis. On the upright phone and the iPad's regular workout page, the sets appear below the chart in order with reps, score, peak heart rate and the rest that followed. Tapping a set's row opens it.

- **Scenario:** The chart stays while the sets scroll on the iPad (#269)
- **Given:** a fourteen-set workout's page on the iPad
- **When:** I scroll down the sets
- **Then:** the totals, the chart, its legend and the Time / Grouped switch stay above the rows and only the rows move (Igor, 2026-10-15: "when I'm scrolling Workouts don't move the heart rate"); on the upright phone the page scrolls as one

- **Scenario:** The chart counts from the workout's start (#165)
- **Given:** a 48-minute workout's page
- **When:** I read the chart's time axis
- **Then:** it reads time into the workout, "0 · 15 min · 30 min · 45 min", not the time of day; zoomed in to under a few minutes it steps by 15 or 30 s and reads "12:00 · 12:30"; the header and the rows keep the time of day ("8:37 AM", "Set 1 · 8:42 AM"). Rules: `ElapsedAxis` (ExerciseCore, `WorkoutTests`) (Igor, 2026-09-27: "In graph view switch to relative time not time of day")

- **Scenario:** The sets by time or by exercise (#164)
- **Given:** a workout's page with sets of more than one exercise
- **When:** I pick "Grouped" in the Time / Grouped switch above the sets
- **Then:** the sets list under one header per exercise, in the order each exercise first came ("3 sets · 30 swings"), each set keeping its number and rest from the time order; "Time" puts them back in order; the choice holds for the next workout I open, and a workout of one exercise shows no switch. Rules: `WorkoutTimeline.groups` (ExerciseCore, `WorkoutTimelineTests`) (Igor, 2026-09-28: "On the workout page, let me switch from grouped to time")

- **Scenario:** How fast the heart came down
- **Given:** a set whose heart rate peaked at 150 ten seconds after its last rep and read 118 a minute after the set ended, with a rest of 2:15
- **When:** I read its row
- **Then:** it says "♥ 150 · −32" over "rest 2:15" (the unit is in the legend above the rows: with it in every row the line wrapped)

- **Scenario:** A rest shorter than a minute
- **Given:** a set that peaked at 150 and whose next set started 30 s after it ended, with the heart at 130
- **When:** I read its row
- **Then:** it says "♥ 150 · −20/30s": the drop over the rest I got, with the rest's length beside it because it does not compare with a full minute's drop

- **Scenario:** A set recorded while the workout page is open appears on it
- **Given:** the running workout's page is open
- **When:** another recorded set arrives, including while I review a set and return to this page
- **Then:** its chart band appears, and the regular workout page shows its row and includes it in the totals. The full chart window and duration advance, and Health is re-read every 20 seconds while the page is active, without resetting a zoomed window.

- **Scenario:** The workout ends while its page is open
- **Given:** the running workout's page with its recorded sets
- **When:** the wrist ends and saves that workout
- **Then:** the same page resolves the saved workout, retains its sets, reads the saved workout's heart rate, and holds the final duration and chart span

- **Scenario:** A tap on a set's bar opens the set
- **Given:** the regular workout chart above the set rows on the upright phone or iPad, with each recorded set as a band behind the line
- **When:** I tap a band, or within a thumb's width (24 pt) of one
- **Then:** that set opens on the playback screen, as a tap on its row does (Igor, 2026-09-18: "if I click one of the vertical bars, let that open the video"); a tap far from every band adds a set there (below)

- **Scenario:** A set the camera missed, added where it happened (#178)
- **Given:** the regular workout chart above the set rows, and a set of pull-ups at about 7:20 AM that nothing filmed or typed on the wrist
- **When:** I tap the chart at 7:20, away from every band
- **Then:** the by-hand sheet opens titled "Add a set at 7:20 AM", on the exercise and count of the set before that moment (the first set's when the tap is before them all, 10 swings with no set); Save puts a by-hand set at the tapped moment into the workout's rows, chart and totals, as a set typed on the wrist would be (059); Cancel adds nothing. A tap past the workout's end (a workout under a minute still draws a minute) or on a workout whose type is not strength (an elliptical, #356, story 05-watch) adds nothing. On the regular chart, a tap within 24 pt of a typed set's mark (and of no band) opens that set's "Set exercise and reps" sheet to check or correct it (Igor, 2026-09-30, picked on review). Rules: `WorkoutTimeline.handSet(at:)` and `typedRow(near:slop:)` (ExerciseCore, `HandSetTests`) (Igor, 2026-09-30: "Let's be able to add a set manually from the screen as well. put the time when it happened, although you could guess … closest to where my finger")

- **Scenario:** Back to the workout from one of its sets
- **Given:** I opened a set from a workout's page
- **When:** I tap the green "‹" with the lifter sign at the head of the playback screen's top line, left of the rep count (Igor, 2026-09-18: "make the workout go into the top line, or give me a sign"; its own line above the phase pills lay over the zoomed lifter, #98)
- **Then:** Workouts opens on that workout's page again, not on the day list; starting the camera takes the button away

- **Scenario:** The button is there however the set was opened
- **Given:** a set that was done inside a stored workout, opened from the day list, from the Photos strip, or reopened at launch
- **When:** it is on the playback screen
- **Then:** the sign is there all the same and opens that workout's page; a set done outside every workout has no button

- **Scenario:** A row shows the set
- **Given:** a workout of swings and pistols
- **When:** I read its rows
- **Then:** each starts with the set's own picture, and one line above the rows says what the red numbers are: peak, the drop in the 60 s after the set (or in the rest when it was shorter), the rest before the next

- **and Then:** when a set has no picture, its row uses the same colored A exercise drawing as Workouts in its place ([#120](https://github.com/idvorkin/exercise-analyzer/issues/120))

- **Scenario:** The row's exercise is its drawing, not its word
- **Given:** the same workout
- **When:** I read its rows
- **Then:** each says the count and then the exercise's colored A drawing, "9 [swing]" and "2 [get-up]", the score capsule after it; VoiceOver still reads "9 swings, score 80, set 2 at 8:44 AM" (Igor, 2026-09-21: "On workout view show icons not words for exercise", [#127](https://github.com/idvorkin/exercise-analyzer/issues/127))

- **Scenario:** Pinch to zoom the chart, drag to pan it
- **Given:** a 45-minute workout of fourteen sets, each set a 3 pt band on the phone-wide chart
- **When:** I pinch the chart open over the get-ups
- **Then:** the window narrows around the moment under my fingers, down to a minute of the workout, the bands become bands and the time axis relabels; a drag pans the window, and pinching closed past the whole workout puts the chart back as it was. On the regular chart, a tap within 24 pt of a band still opens its set. Those 24 pt cover fewer seconds when zoomed in (Igor, 2026-09-21: "I need to be able to zoom, have it be nice and smooth and usable", "only zoom when each line ain't thick enough", [#125](https://github.com/idvorkin/exercise-analyzer/issues/125), [#126](https://github.com/idvorkin/exercise-analyzer/issues/126)).

- **Scenario:** A sideways swipe on the zoomed graph pans it, never leaves the page
- **Given:** the chart zoomed in
- **When:** I swipe left or right across the graph, from anywhere on it, the edge included
- **Then:** the window slides under my finger and the page stays. While the workout page's chart is zoomed the swipe-back is off and "‹" is a button in the bar that still goes back to the day list. On the layout with rows, an up-and-down swipe scrolls the page as before. Unzoomed, the swipe-back is as it always was (Igor, 2026-09-22: "when I'm zoomed, I need to be able to swipe back and forth. Swiping in the workout view is taking me back, but that should not be the case if I'm in the graph", [#128](https://github.com/idvorkin/exercise-analyzer/issues/128)).

- **Scenario:** Mid-workout, Workouts is the workout
- **Given:** a workout running on the wrist
- **When:** I open Workouts
- **Then:** it opens on the running workout's page (the day list one "‹" behind it), and the green "‹" on any set recorded since the workout began, however it was opened, comes back to that page too; once the workout ends, Workouts opens on the day list as before (Igor, 2026-09-21: "If I'm in a live workout take me back to live workout", [#123](https://github.com/idvorkin/exercise-analyzer/issues/123))

- **Scenario:** A workout day opens, it does not expand (#163)
- **Given:** a day with a workout line under its header
- **When:** I look at the day in Workouts
- **Then:** its title is a plain label (no fold arrow, not a button: VoiceOver reads the day and its totals, nothing to press); the green workout lines, each ending in a chevron, are the way in and open the workout's page; the sets inside a workout are on that page, not under the day; sets recorded outside every workout that day stay under the workout lines, by exercise as before; a day with no workout folds as it always did (Igor, 2026-09-28: "If I'm on the work page and I have a workout, don't let me expand a workout, just make me click on it")

- **Scenario:** Workouts under half an hour apart are one (#169)
- **Given:** a workout 7:48–7:50 AM and another 7:51–7:54 AM (ended by mistake and started again)
- **When:** I look at the day in Workouts or open the workout
- **Then:** one green line reads "7:48 AM · 6 min" (#185), with the sets and reps of both, the higher max and the time-weighted average heart rate; its page spans 7:48 to 7:54 with every set and the heart rate between; a workout that starts 30 minutes or more after the last one ended stays its own line; Health keeps both records. A workout still running joins the one before it at once (#238): its line reads "Since 7:48 AM · ♥ 128 · on the watch", the earlier line is gone, and its page and the Now bar count from 7:48 with both parts' sets. Rules: `WorkoutIndex.sessions` (ExerciseCore, `WorkoutTests`) and, while one runs, `WorkoutIndex.joining` (`WorkoutJoinTests`) (Igor, 2026-09-28: "if I have multiple workouts with a diff of less than 30 minutes, let's just merge them into one")

- **Scenario:** A workout that is still running
- **Given:** a workout running on the wrist
- **When:** I tap "Since 8:43 AM · ♥ 128 · on the watch" (048)
- **Then:** the same page shows the workout up to now, and nothing is kept until it ends

- **Scenario:** The heart now, while the workout runs (#194)
- **Given:** the running workout's page, two sets in, the workout so far "♥ 142 avg · 157 max", and the wrist reading 148 right now
- **When:** I read the heart line under the header
- **Then:** it reads "♥ 148 now · 142 avg · 157 max", the now being the wrist's reading the phone already mirrors (048's "Since 8:44 AM · ♥ 148"), changing as the wrist reports; the chart's line reaches the same reading at its right end; once the workout ends the line is "♥ 142 avg · 157 max" as before (Igor, 2026-10-05, from this page mid-workout: "Oh live view exists needs current heart rate too")

- **Scenario:** The rest since the last set, ticking, while the workout runs (#342)
- **Given:** the running workout's page with at least one set, the last one ended at 12:21 (a recording's kept clip, the last rep and about 5 s after it; a set typed by hand, its save)
- **When:** I look at the header between sets
- **Then:** under the times a large orange "Rest 1:42" counts up from that set's end, restarting when the next set lands (the wrist's rest clock and the lock screen's start at Done, so they can read a few seconds less); a workout with no set yet, and a saved workout, show no rest line (Igor, 2026-11-01, from this page mid-workout: "Add rest counter from last rep on this screen if doing weights")

- **Scenario:** The heart rate now, large, while the workout runs (#347)
- **Given:** the running workout's page on the phone propped on an elliptical, the wrist reading 148
- **When:** I glance at it at arm's length
- **Then:** at top right, laid over the empty right of the times and the Rest line, above the long sets line, "148" in large red numerals alone, following each reading; it takes no room, so the chart and the rows sit where they would without it, and it covers none of the lines' text, even at 10:03–11:45 · 102 min, because the times line carries no AM/PM (Igor, 2026-11-09: "don't need am pm"; with both, two-digit hours ran under the number, ea-rh8); the small "148 now · 143 avg · 162 max" line stays and says what it is; a saved workout, or a running one before its first reading, shows none (Igor, 2026-11-04, on the elliptical: "put big heart rate in upper right see dead space here"; 2026-11-05: "it should only be in dead space not shift stuff down")

- **Scenario:** The heart chart full screen on the iPad (#357)
- **Given:** a workout's page on the iPad
- **When:** I tap the round see-through button at the chart's top left (over the workout's start; the top right is where a running workout's newest readings draw)
- **Then:** the chart takes the whole screen, with the workout's day as its title and Done at top right; it keeps the zoom and place it had; a labelled line every 10 bpm (the page has one about every 20) and a time line halfway between each labelled one, so it reads like graph paper; pinch and drag still zoom and pan, a tap opens nothing (Done first); Done returns to the page as it was; the phone has no button (`ui workout_chart_full`, on true / false) (Igor, 2026-11-10: "Give me a full screen button on the iPad … I want to make it take over the whole screen … maybe it goes to every 10 … I can see graph paper, not just horizontal lines")

- **Scenario:** The line draws live while the workout runs (#308)
- **Given:** the running workout's page is open, and Health's samples reach the phone a minute or two behind the wrist (#107)
- **When:** the wrist sends its readings, every few seconds
- **Then:** the chart's line runs up to now, Health's samples where Health has them and past its newest one the wrist's readings as the phone received them, its right end moving at least every 5 s; as Health catches up its samples replace the wrist's; once the workout ends its page keeps the wrist's tail until Health has the stretch (at most ten minutes), and only Health's series is ever saved (Igor, 2026-10-25: "Add a live workout showing the active heart rate graph updating live")

- **Scenario:** No heart rate
- **Given:** a workout whose heart rate Health cannot give (read refused, samples not arrived)
- **When:** I open its page
- **Then:** the sets still sit on the time axis with their rests, and the chart says there is no heart rate

- **Notes:** Igor picked the page (95A) on the board of 2026-09-18 and asked to "keep full heart rate data so we can see time to drop as well": the whole workout's series, rests included, is read from Health (a minute before to three after) and kept in `Documents/workouts/<id>/heartrate.json`, re-read on every open and replaced when Health has more. The heart lags the work, so a set's peak is looked for up to 30 s past its end (or the next set's start), and the drop is that peak minus the reading 60 s after the set's end, or at the next set's start when the rest was shorter (Igor, 2026-09-18: "drop in 60 seconds or however much total rest I got"; he picked this over "time to get back under X", which is not built). A set is placed by `clipStartedAt` (story 051); sets from before it fall back to `recordedAt`, which for a set recorded in the app is the end of the recording, so they sit up to one set length late. The day and exercise grouping of 012 stays for sets outside every workout; a workout day lists only those (#163). `WorkoutTimeline` in ExerciseCore does the arithmetic; the page only draws it.

- **Issues:** [#95](https://github.com/idvorkin/exercise-analyzer/issues/95); [#101](https://github.com/idvorkin/exercise-analyzer/issues/101) a tap on a set's bar opens it (host `WorkoutTimelineTests`, simulator `SWING_WORKOUT_BAR_TAP=0.58` opened the middle seeded set); [#99](https://github.com/idvorkin/exercise-analyzer/issues/99) Igor: "sometimes … I can get back to the workout, and sometimes I can't": the button existed only for a set opened from the workout's page; [#127](https://github.com/idvorkin/exercise-analyzer/issues/127) the drawing in place of the word (simulator screenshot of the seeded workout's rows); [#125](https://github.com/idvorkin/exercise-analyzer/issues/125), [#126](https://github.com/idvorkin/exercise-analyzer/issues/126) pinch-zoom and pan (simulator: `SWING_WORKOUT_ZOOM=3` narrowed the 620 s seed to a 206 s window from 330 s, and `SWING_WORKOUT_BAR_TAP=0.12` then opened the middle set through the scroll where unzoomed it hit nothing; the pinch itself is Igor's check on the phone); [#128](https://github.com/idvorkin/exercise-analyzer/issues/128) the swipe went back instead of panning: the chart draws its own window and owns the sideways drag, the swipe-back is off while zoomed (simulator: `SWING_WORKOUT_ZOOM=3 SWING_WORKOUT_PAN=100 SWING_WORKOUT_BAR_TAP=0.35` opened the middle set through the pan where the same tap unpanned hit nothing; the "‹" button in the zoomed screenshot; the swipe itself is Igor's check); [#123](https://github.com/idvorkin/exercise-analyzer/issues/123) the live landing (simulator, before 058 removed the sheet and its `SWING_SHOW_WORKOUTS` hook: `SWING_SHOW_WORKOUTS=1 SWING_LIVE_WORKOUT=30` logged `ui open_live_workout` then `workout_page live: true`; `SWING_OPEN_RECENT=<set> SWING_BACK_TO_WORKOUT=1 SWING_LIVE_WORKOUT=<minutes covering it>` logged `back_to_workout from_page: false` and the live page); [#165](https://github.com/idvorkin/exercise-analyzer/issues/165) the axis in time into the workout (host `WorkoutTests`; simulator `SWING_LIVE_WORKOUT=30`: the axis read "0 · 10 min · 20 min"); [#164](https://github.com/idvorkin/exercise-analyzer/issues/164) the Time / Grouped switch (host `WorkoutTimelineTests`; simulator `SWING_OPEN_WORKOUT=1` launched with `-workoutPageGrouped YES` over a seeded workout of three swing sets and a split squat: two headers, sets numbered 1–3 and 4); [#163](https://github.com/idvorkin/exercise-analyzer/issues/163) a workout day does not expand (simulator screenshot of Workouts: Saturday's title without its arrow, the three workout lines, and under them only the 11:58 AM swing and pistol sets that fall outside every workout; Yesterday, with no workout, still folds); [#169](https://github.com/idvorkin/exercise-analyzer/issues/169) workouts under 30 minutes apart are one (host `WorkoutTests`; simulator screenshot of Workouts: Saturday's 7:48–7:50 and 7:51–7:54 workouts read as one line "7:48 AM–7:54 AM", the 6:28–7:00 one, 48 minutes earlier, stays its own); [#178](https://github.com/idvorkin/exercise-analyzer/issues/178) a set added from the chart (host `HandSetTests`; simulator `add_from_chart` in `just test-sim`: `SWING_WORKOUT_BAR_TAP=0.05 SWING_WORKOUT_ADD_SAVE=1` logged `workout_bar_tap hit: false, adding: true` then `set_by_hand where: workout_chart`; a screenshot of the sheet read "Add a set at 7:20 AM", 10 swings); [#201](https://github.com/idvorkin/exercise-analyzer/issues/201) a chart tap trapped on a workout whose end is before its start (host `WorkoutTests`); [#244](https://github.com/idvorkin/exercise-analyzer/issues/244) on the iPad the page kept the previous workout's heart rate, an empty chart; [#194](https://github.com/idvorkin/exercise-analyzer/issues/194) the heart now on the running workout's page (host `WorkoutTimelineTests`); [#308](https://github.com/idvorkin/exercise-analyzer/issues/308) the line drawn live (host `LiveHeartRateTests`); [#342](https://github.com/idvorkin/exercise-analyzer/issues/342) the rest since the last set on the running workout's page; [#347](https://github.com/idvorkin/exercise-analyzer/issues/347) the heart rate now, large, at top right

---

### User Story 056:

- **Summary:** Delete a set, and be told whether its video goes with it
- **Status:** implemented in [59309e7](https://github.com/idvorkin/exercise-analyzer/commit/59309e7), [6652736](https://github.com/idvorkin/exercise-analyzer/commit/6652736); verified on the host (`RecentsIndexTests`) and the simulator (`SWING_DELETE_SET=prompt` and `=confirm`, a delete during a re-analysis); on the phone since 2026-09-19, Igor's check pending. Index first, files second in [da7ca63](https://github.com/idvorkin/exercise-analyzer/commit/da7ca63) (ea-nbp); verified on the host (`RecentsCommitTests`) and the app compiled for the iOS Simulator by the driver; to verify on the phone: a full disk keeps every set whole and Settings shows the problem.
- **Why:** Igor, 2026-09-19, on a nine-second leftover clip: "I need to be able to delete a video. Program needs to be helped [handled] differently if it's on disk or not, if it's already not saved on disk. Say this would be the final delete or something"

#### Use Case:
- **As a** lifter with a false start or a leftover clip among my sets
- **I want to** delete it from where I am looking at it, and know beforehand whether the video itself is gone after
- **so that** Workouts holds only real sets and I never lose a video I thought was safe in Photos

#### Acceptance Criteria:
- **Scenario:** A set whose video is only in the app
- **Given:** a stored set marked "kept in app" is on the playback screen
- **When:** I tap "⋯" at the end of the bottom bar and "Delete set…" in its menu (since #174, 2026-10-17: Igor moved
  it out of the row, where a slip between Share and Camera reached it)
- **Then:** playback pauses and a dialog asks "Delete this set and its video?", says it is the only copy and that deleting is final, and offers "Delete for good" or keeping it; Delete for good removes the set, its video and its pictures, and the screen returns to the start

- **Scenario:** A set whose video is in Photos
- **Given:** a stored set whose video is in Photos
- **When:** I pick "Delete set…" under "⋯"
- **Then:** the dialog asks "Remove this set from Workouts?" and says the video stays in Photos (and, when an untrimmed original is kept for Undo trim, that it goes with the set); Remove takes the set out of Workouts and Photos is not touched

- **Scenario:** From the Workouts list
- **Given:** Workouts is open
- **When:** I long-press a set and pick "Delete set and video…" or "Remove from Workouts…"
- **Then:** the same dialog asks first

- **Scenario:** A set deleted while the app is still working on it
- **Given:** a stored set is being re-analyzed (a new build's refresh, a re-run, a trim under way)
- **When:** I delete it
- **Then:** it stays deleted: the pass that finishes afterwards is not saved, and "⋯" on the playback screen waits until a pass I started is done

- **Scenario:** The phone cannot save the list of sets (ea-nbp)
- **Given:** the phone cannot write the list of my sets (it is full)
- **When:** I delete a set, keep one by hand, a recording is moved to Photos, an undo's spare copy is let go, or another device's delete arrives
- **Then:** no set's video, pictures or analysis is removed until the list that no longer names them is saved; the list on the phone still names every set whose files are there, so after a relaunch each one opens whole (a deleted one may come back until the list can be saved, and the delete reaches it again by sync); the files go at the next save that works; the session log has an `error` saying what was being saved and why it failed, and Settings shows it as a problem I can copy until a save works

- **Notes:** The words come from `SetDeletionPrompt` (ExerciseCore) by where the video lives (`RecentEntry.isInPhotos`). The session does the delete (`delete(set:from:)`), so a set that is on screen is let go of first and cannot be saved back; `set_deleted` logs id, in_photos, reps, on_screen and where (review, workouts). The code review of 59309e7 found a deleted set could come back: a pass saves by id, or under a fresh id once the screen's entry is gone, seconds after it started. So `RecentsStore.save` refuses an id removed since launch, the session remembers nothing for a clip it deleted until the next clip is loaded, and a trim that finishes after the delete throws its file away; each logs `remember_skipped`. The "no reps found" offer after a recording (029) is unchanged.

- **Issues:** [#111](https://github.com/idvorkin/exercise-analyzer/issues/111)

---

### User Story 057:

- **Summary:** Watch a run of back-to-back sets as one video, each rest a two-second card
- **Status:** not implemented ([#124](https://github.com/idvorkin/exercise-analyzer/issues/124)); the plan and its trade-off are on the issue, waiting for Igor's pick
- **Why:** Igor, 2026-09-21, on the workout page after five get-up sets in a row: "I think I also want a feature to be able to merge all of the Turkish get-ups that are back-to-back like that into a single video and maybe have an interstitial saying how long I rested and how much my heart rate dropped in there. For like 2 seconds in the joint video, and then keep the metadata so I can still click and jump to the right rep"

#### Use Case:
- **As a** lifter who did five get-up sets one after another
- **I want to** watch them as a single video with each rest told in two seconds, and still jump to any rep
- **so that** the block reads as it was done, not as five clips, and a rest's length and my heart's recovery sit where they happened

#### Acceptance Criteria:
- **Scenario:** Playing a run of sets as one
- **Given:** a workout whose page shows sets 10–14 as get-ups back to back (rests 3:22, 2:52, 3:22, 4:09)
- **When:** I ask for the run as one video from the workout page
- **Then:** the five sets play in order, and between each pair a two-second card says "rest 3:22 · ♥ 160 · −28": the rest before the next set, the set's peak and its drop in the 60 s after it, the same numbers as the set's row on the workout page (053); the count and the rep gallery run across all five, and a tap on a rep seeks to that set's rep

- **Scenario:** Keeping it
- **Given:** the joined run on screen
- **When:** I save it
- **Then:** one video goes to Photos with the cards in it; the five sets stay five sets in Workouts, each with its own analysis

- **Notes:** A run is consecutive sets of one exercise in one workout with no other exercise between them; the card's numbers are the workout page's (053: peak, the drop over 60 s or the shorter rest, the rest before the next), not the heart at the next set's start. Two builds are possible and the issue weighs them: a queue player with generated card items (no file, instant, the gallery maps rep → item + time) or a composition export (a real file for Photos, the cards drawn into it, minutes of encoding for a run of get-ups).

- **Issues:** [#124](https://github.com/idvorkin/exercise-analyzer/issues/124)

---

### User Story 058:

- **Summary:** The log is home: a set, a workout's page and the camera are each a screen with a way back
- **Status:** implemented in [8f3cffe](https://github.com/idvorkin/exercise-analyzer/commit/8f3cffe); verified on the simulator (launch on the log, a set and back, a workout's page and back, the live page); the live page (#52) in [bdcfda4](https://github.com/idvorkin/exercise-analyzer/commit/bdcfda4), [b639300](https://github.com/idvorkin/exercise-analyzer/commit/b639300), verified on the host and the simulator; camera Cancel back where it was opened (#146) in [53c4ea4](https://github.com/idvorkin/exercise-analyzer/commit/53c4ea4), verified on the host (`CameraNavigationTests`); on the phone since 2026-09-26, Igor's check pending; the Photos picker opening the player with a set already loaded in [9113539](https://github.com/idvorkin/exercise-analyzer/commit/9113539), found by Codex's review of PR #187, verified by build only (the simulator cannot drive the picker); Live as a round button bottom right, no bar (#280, Igor picked A on the right side, 2026-10-17) in [fe2cb88](https://github.com/idvorkin/exercise-analyzer/commit/fe2cb88), verified on the simulator (`just build-sim`, the sim-smoke checks and a screenshot of Workouts with the round button bottom right and the list scrolling under it), on the phone since 2026-10-17 (270088d); 20 pt lower (#283) in [539b004](https://github.com/idvorkin/exercise-analyzer/commit/539b004), verified on the host (`just test`, lint) and the simulator (build, Workouts screenshots closed and open, iPhone 17), phone pending; the drop capped by the bottom safe-area inset (a home-button iPhone keeps its 8 pt padding on screen) in [4aec66b](https://github.com/idvorkin/exercise-analyzer/commit/4aec66b), verified on the host (`just test`, lint) and the simulator (build of 4aec66b, iPhone 17 Workouts screenshot), phone pending; landing on the running workout once per launch, not once per list life (ea-trz, the list built twice at launch ran the launch hooks twice), in [3b6bc67](https://github.com/idvorkin/exercise-analyzer/commit/3b6bc67), host `just test` and lint, the simulator check (`ONLY=live_workout`) pending; a live workout arriving after the list is up still lands within 10 s (Codex on PR #289), in [2f35218](https://github.com/idvorkin/exercise-analyzer/commit/2f35218), host `just test` and lint, the late arrival to verify on device; the strip on a cardio workout says its type and no "0 sets" (ea-6zv) on `cardio-live-surfaces-6zv`, verified on the host (`LiveWorkoutFaceTests`)
- **Why:** Igor, 2026-09-22, on the three architectures ([proposal](https://claude.ai/artifact/46aiQ5J8WxTuZbJBfJZpwZ)): "build the flow for B, I like that". The app opened on an empty player with a menu card, Workouts was a sheet over it with a Close, and a set's way back to the list was the folder button, the card, then Workouts again.

#### Use Case:
- **As a** lifter opening the app at the gym or on the couch
- **I want to** land on my workouts and move between them, a set and the camera the way every iOS app does
- **so that** I always know where I am and "‹" always takes me one step back

#### Acceptance Criteria:
- **Scenario:** Opening the app
- **Given:** no workout running on the wrist
- **When:** the app opens
- **Then:** the Workouts list is the screen, full height, with "…" at the top (Photos, Files, Report a problem, Instrumented run, GitHub) and Live as a round red 60 pt button floating in the bottom-right corner, low, just above the home indicator (#283), no bar under the list: the list scrolls under it and its last row ends above it (#280; Igor: "I think we can make lives smaller. Maybe just a small record button", then "a but right"); no menu card, no sheet, no Close

- **Scenario:** Opening mid-workout
- **Given:** a workout running on the wrist
- **When:** the app opens
- **Then:** the running workout's page is on screen, the list one "‹" behind it (#123); it lands once per launch,
  so the list built again in the same launch (ea-trz) does not push the page a second time, and a workout the
  wrist hands over within 10 s of the list coming up still lands, while the list is the screen

- **Scenario:** A set and back
- **Given:** the list, or a workout's page
- **When:** I tap a set
- **Then:** the set plays full screen with a "‹" at the head of the HUD (with the lifter figure when the set belongs to a workout); "‹" pauses it and goes back to the page I came from, or to the set's workout page when it has one, else to the list. The screen edges stay the frame steppers' (030): there is no edge swipe back

- **Scenario:** The camera
- **Given:** any screen
- **When:** I tap Live, or Record on the wrist
- **Then:** the camera comes up over the running workout's page when there is one (so the set's "‹" leads there), else over the list; it has no "‹": Done turns it into the set, Cancel takes it away and leaves me where it was opened from: the list, a workout's page, or the set I was watching, reopened on its own page (#146); on the wrist or the phone, in watch mode or not

- **Scenario:** Between sets, mid-workout
- **Given:** a set on screen while a workout runs on the wrist
- **When:** I tap the green workout strip under the count ("Workout 12:03 · ♥ 131 · 6 sets ›")
- **Then:** the running workout's page opens; on the camera the strip only reads

- **Scenario:** The strip on a cardio workout (ea-6zv)
- **Given:** a set or the camera on screen while an elliptical (or any type but strength) runs on the wrist, with no set recorded inside it
- **When:** I look at the strip under the count
- **Then:** it reads "[elliptical figure] Elliptical 12:03 · ♥ 131 ›", the type's figure and name in place of the lifter and "Workout", and no "0 sets"; once a set is recorded inside it, "· 1 set" follows the heart rate as on any workout; VoiceOver reads "Elliptical on the watch, heart rate 131". The type is the running page's: a workout joined to a strength hour before it (#238) reads as that page does, strength (080) (Igor, on the elliptical: "When I'm elliptical do not set reps")

- **Scenario:** The strip counts sets from the joined workout (ea-6zv)
- **Given:** a saved workout with a recorded set has joined the workout running now (#238), and there is a saved clip dated tomorrow
- **When:** I look at the strip or listen with VoiceOver
- **Then:** its count includes the set from the earlier part of the joined workout and excludes the future-dated clip.

- **Notes:** This story is the home screen's contract. It supersedes the start card (025) and the Workouts sheet
  with its collapsed summary (038, #58): the log is the one place the app starts from. Anything that loads a clip (a picker, Files, the Photos strip, an
  instrumented run, a hook) puts the player on screen; the camera cancelled or the set deleted takes it away. The rule is
  `CameraNavigation` in ExerciseCore (host tests); the app keeps the path the camera was opened from.

- **Issues:** the architecture pick on 2026-09-22; [#280](https://github.com/idvorkin/exercise-analyzer/issues/280) Live as a round button in the corner; [#283](https://github.com/idvorkin/exercise-analyzer/issues/283) a little lower; [#146](https://github.com/idvorkin/exercise-analyzer/issues/146) Cancel landed on the list instead of where the camera was opened

---

### User Story 062:

- **Summary:** Put my own exercise and count on a set, even when the camera got it wrong, and keep it without its video
- **Status:** implemented in [8007b50](https://github.com/idvorkin/exercise-analyzer/commit/8007b50); verified on the host (`HandSetTests`) and by build; on the phone since 2026-09-28, Igor's check pending (the sheet)
- **Why:** Igor, 2026-09-27, from the phone on a pull-up set counted 0: "Press and hold on [the] workouts to change what it was" and "I press and hold. Let me pop up a screen to pick the exercise and pick the reps, and leave that in even though I delete the video"

#### Use Case:
- **As a** lifter looking back at a workout with a set the camera miscounted, or a set I typed as the wrong exercise
- **I want to** say what the set was and how many reps, from a long press
- **so that** the workout's sets and reps are right, and the set stays even when I do not keep its video

#### Acceptance Criteria:
- **Scenario:** Correcting a recorded set
- **Given:** a pull-up set in Workouts counted 0 by the camera, its video only in the app
- **When:** I long-press its card (day list) or its row (workout page), tap "Set exercise and reps…", leave Pull-Up picked, step the count to 6 and tap "Save 6 pull-ups"
- **Then:** the set stays at its time with "6 pull-ups" and a "by hand" tag, no picture and no score; its video is gone from the app, as the line above Save said ("The set's video is deleted from the app; the set stays with this count."), and the workout's sets and reps count 6

- **Scenario:** A set whose video is in Photos
- **Given:** the set's video is in Photos
- **When:** I open the same sheet
- **Then:** the line above Save reads "The set stops pointing at its video; the video stays in Photos.", and after Save the video is still in Photos
- **And:** the clip no longer shows in the Photos suggestions as a new set (it is listed under Ignored, 052); "Bring back" in the Ignored tab restores it

- **Scenario:** Changing a set typed by hand
- **Given:** a set typed on the wrist as 8 swings that were split squats
- **When:** I long-press it, tap "Split Squat" and Save
- **Then:** it reads "8 split squats · by hand", and no line about a video shows, since there is none

- **Scenario:** Nothing brings the video back
- **Given:** a re-analysis of that set was running when I saved (the launch refresh or a re-run)
- **When:** it finishes
- **Then:** the set keeps my exercise and count; the pass's result is dropped (`remember_skipped`)

- **Notes:** The sheet shows every exercise, count-only ones included (061), as drawn tiles, the count as − N + with
  60 pt buttons (held, they repeat), starting at the set's count (10 for a set counted 0). Save is
  `RecentEntry.keptByHand` (ExerciseCore, host tests): same id and time, source `byHand`, no thumbnail, score, backup
  or analysis version, so a new `AnalysisVersion` skips it; `RecentsStore.keepByHand` drops the set's folder, adds
  a Photos clip's identifier to the suggestions' ignored list (`PhotosSuggestions.ignore`), and `save` refuses to put a pass's result over it. A set on screen is let go of as a delete does. Log:
  `set_kept_by_hand` ([DEBUGGING.md](../DEBUGGING.md)).

- **Issues:** [#156](https://github.com/idvorkin/exercise-analyzer/issues/156), [#157](https://github.com/idvorkin/exercise-analyzer/issues/157)

### User Story 065:

- **Summary:** Delete a workout from Workouts
- **Status:** implemented in [e3277b5](https://github.com/idvorkin/exercise-analyzer/commit/e3277b5) ([#138](https://github.com/idvorkin/exercise-analyzer/issues/138); [#151](https://github.com/idvorkin/exercise-analyzer/issues/151) was its duplicate); verified on the host (`WorkoutTests`) and the simulator (`delete_workout`, Health skipped there); the long-press, the dialog and the Health delete pending the phone
- **Why:** Igor, from the phone, 2026-09-26: "Let me delete a workout"; on the Health record, 2026-09-29: "Delete it from Health too"

#### Use Case:
- **As a** lifter whose wrist started a workout by mistake, or ended one twice
- **I want to** delete that workout from the Workouts list
- **so that** the day shows the sessions I did, not the false starts

#### Acceptance Criteria:
- **Scenario:** Deleting a workout that has no sets
- **Given:** a green workout line on a day, with no set recorded inside it
- **When:** I long-press the line and choose "Delete workout…", and confirm
- **Then:** the line is gone from the day and from the phone's list, and the wrist's record is gone from Health
- **And:** when Health refuses (permission declined), the line still goes and the phone says Health kept its record

- **Scenario:** Deleting a line that merged several workouts
- **Given:** workouts under 30 minutes apart, shown as one line (#169)
- **When:** I delete that line
- **Then:** every workout inside it goes, from the list and from Health

- **Scenario:** The running workout
- **Given:** the line of a workout still running on the wrist
- **When:** I long-press it
- **Then:** there is no "Delete workout…"; the watch owns it until it ends

- **Scenario:** Deleting a workout that has sets
- **Given:** a workout with sets inside it
- **When:** I long-press its line and choose "Delete workout…"
- **Then:** the sets stay, under the day as sets outside any workout (053, #163); only the workout row and its heart-rate file go

- **Notes:** The phone keeps a row per ended workout in `Documents/workouts.json` and its heart rate under `Documents/workouts/<id>/` (053); both go. The phone never learned the Health record's id, so it finds the records this app or its watch app wrote that start within a minute of each deleted row, after asking Health to read workouts (a prompt the first time). Health lets an app delete only what it wrote; whether it treats the watch app's records as the phone app's is the phone check. The heart-rate samples the wrist wrote stay in Health. `workout_deleted` logs what went.

- **Issues:** [#138](https://github.com/idvorkin/exercise-analyzer/issues/138), [#151](https://github.com/idvorkin/exercise-analyzer/issues/151)

---

### User Story 066:

- **Summary:** The bell's weight on each set of the workout page
- **Status:** Igor picked C on the 2026-10-01 decisions page, built as B first: the tap, the carried weight and the load are implemented in [0a6ab95](https://github.com/idvorkin/exercise-analyzer/commit/0a6ab95), verified on the host (`HandSetTests`) and the simulator (`SWING_SET_BELL_KG=24` on the first of the seeded workout's two swing sets: the page read "24 kg" on set 1, a dimmer "24 kg" on set 2 and "480 kg moved"; `=sheet` showed the picker with 24 selected and the chip "24 kg" on the playback line); not yet on the phone; VoiceOver says a carried weight is carried in [b61014d](https://github.com/idvorkin/exercise-analyzer/commit/b61014d), by build. The detector's "28 kg?" guess (C's second half) is not built: `set_bell_kg` logs the detector's reading beside each tap so its accuracy can be judged first ([#179](https://github.com/idvorkin/exercise-analyzer/issues/179)); the weight in both by-hand pickers (#271, Igor picked A on the 2026-10-17 decisions page) built on `feat/2026-10-17-heart-now-194-195`: `HandSet.kg`, `HandSet.startKg`, `RecentEntry.lastBellKg` and `WatchStatus.bellKg` in ExerciseCore (`HandSetTests`, host); the watch screenshot (`just watch-screens`, setByHand on the 49 mm and the 40 mm: "24 kg" under the count, Save and Cancel on the face; since ea-xrf in [1989efe](https://github.com/idvorkin/exercise-analyzer/commit/1989efe) and the review fix after it a full-width "kg 24" row whose second tap opens the bell tiles, Save the green checkmark at top right, verified on the host (`just test`, lint) and the simulator (the build, `just watch-screens` setByHand and setByHandExercise on the Apple Watch SE 3 40mm), the watch install pending) and the simulator build and checks (`add_from_chart`), the phone sheet and the wrist pending; the weight row on the edit sheet too (#286) on `fix/2026-10-17-edit-weight-286`, lint only, the build pending; 36 kg in every picker, grey ([#334](https://github.com/idvorkin/exercise-analyzer/issues/334), Igor: "Add 36 as a kb weight"), on `fix/2026-10-31-kb-36`, host `just test`, the build pending (the detector still knows 8 … 32 only); 8 kg off the wrist's bells, the phone's sheets keeping theirs ([#343](https://github.com/idvorkin/exercise-analyzer/issues/343)), on `fix/2026-11-01-rest-and-kg`, host `HandSetTests`, compiled for the simulator, the watch pending; a new workout's first set at the exercise's starting weight, dimmer (#374, ea-1e9), on `feat/374-start-weights`, verified on the host (`StartingWeightTests`, `HandSetTests`, `WorkoutEventsTests`) and compiled for the simulator (`just build-sim`), the page and the playback chip by eye on the phone pending; the by-hand sheet's weight picker inline, bells or plates by the exercise's last weight (#380, ea-uaj), on `feat/380-inline-weight`, host (`BarbellTests`) and `just build-sim`, the sheet on the phone pending; the starting weights for new workouts only, a workout begun before the moment this build first ran on the phone staying as recorded (#374), on `feat/374-start-cutoff`, host (`StartingWeightTests`, `HandSetTests`, `WorkoutEventsTests`) and `just build-sim`, a past workout's page on the phone pending
- **Why:** Igor, by voice, 2026-09-18: "If I can figure out the weight, that would be great."

#### Use Case:
- **As a** lifter reading a workout's page
- **I want to** see the bell's weight on each set
- **so that** the page shows the load, not only the reps

#### Acceptance Criteria:
- **Scenario:** The weight on a set
- **Given:** a workout of swing sets where I set 24 kg on the first and 28 kg on the fourth
- **When:** I read its rows on the workout page
- **Then:** sets 1 and 4 say "24 kg" and "28 kg"; sets 2–3 and 5 on carry the weight before them, dimmer; a get-up set in between carries nothing from the swings (it shows the get-up's own starting weight, below); the totals add reps × kg over the sets with a weight, carried and starting weights included; VoiceOver reads "10 swings, 24 kilograms, …"

- **Scenario:** A new workout's first set starts at the exercise's starting weight (#374)
- **Given:** a new workout whose first swing set, first get-up set or first split-squat set (how reverse lunges are logged) has no weight of mine
- **When:** I read its row on the workout page, or the weight chip on its playback line
- **Then:** it shows the exercise's starting weight, dimmer, as a carried weight is shown: swings "24 kg", get-ups "24 kg", split squats "78 lb" (the safety squat bar with a 10 lb plate a side); the next sets of that exercise without a weight of their own show it too, until a set gets its own weight, which then carries as before; one tap on the weight sets the set's own, and the sheet opens on the starting weight with no "No weight" to offer (nothing is stored to clear); the workout's "kg moved", the exercise's progression card and the sets Larry is sent count it, as they count a carried weight; VoiceOver says "…, 24 kilograms, the starting weight"; an exercise with no starting weight (pull-ups, pistols, Bulgarians) starts with no weight, as before; the starting weights are one short table, each exercise and its weight (Igor, 2026-11-25, on the questions page: "First swings start 24, First TGU @ 24, Reverse Lunges start w/Safety bar @ 10"; 2026-11-26, via Larry, confirming the lunges: 10 lb a side, 78 lb)

- **Scenario:** Past workouts stay as recorded (#374)
- **Given:** a workout that began before the starting weights came in (the moment the build that brought this rule first ran on the phone, kept once and never moved), whose first swing set has no weight of mine
- **When:** I read its rows on the workout page, its playback chip, its "kg moved", the exercise's progression card, or the sets Larry is sent for it (live or in its summary, sent again or not)
- **Then:** that set shows no weight ("kg?" on the chip) and counts nothing toward the load, as before #374; a weight I set on a set in it still carries to the sets after it as before; a workout that began after that moment shows the starting weights as in the scenario above; updating the app again keeps the moment, and it is never earlier than the starting weights' first build, so no update changes a past workout's totals; the moment is each device's own, so a fresh install (or the iPad) starts its own, and a workout begun before it, brought back over iCloud, shows no starting weight there (Igor, 2026-11-26, via Larry: "starting weights apply to NEW workouts only")

- **Scenario:** Setting the weight
- **Given:** a set with no weight, or the wrong one
- **When:** I tap the weight on the playback screen's top line ("kg?" when nothing says, "24 kg" dimmer when carried), or long-press its row on the workout page (the only way for a set typed by hand)
- **Then:** "The bell's weight" opens with nine big buttons, 8 … 36 kg in the competition bell's own colour (36 grey, #334) and "Other" (±2 kg steps), the current weight marked; one tap saves it and closes; "No weight" clears the set's own weight (a carried one has none to clear, so it is not offered); a re-analysis or keeping the set by hand keeps it

- **Scenario:** The weight in the by-hand pickers, remembered per exercise (#271)
- **Given:** my last swing set, in any workout, was 24 kg
- **When:** I add a swing set by hand, on the watch's count page or the phone's "Add a set at …" sheet
- **Then:** the picker shows a weight under the reps, already on 24 kg; on the phone nine buttons, None and 8 … 36 kg in the bells' colours (or the plates, inline, for an exercise whose last weight was plates, 083, #380), and Save reads "Save 10 swings · 24 kg"; on the watch a full-width "kg 24" row under the reps row, which a tap turns green and gives the Crown to step None, 12 … 36 kg (no 8 on the wrist, #343; a last 8 kg opens on 12), and a second tap opens every bell as a 44 pt tile, one tap picking it (ea-xrf); picking another exercise moves the weight to that exercise's last one until I touch the weight; Save stores it on the set as a tapped weight would. The wrist learns the phone's last weights from the status the phone sends it, and a set typed on the wrist since the phone's last set wins. Editing a stored set's exercise and reps ("Set exercise and reps", from Workouts or a workout's page) shows the same row, opened on that set's own weight (None when it has none); a change of exercise leaves it, and Save stores it with the exercise and reps, "Save 10 swings · 24 kg" (#286, 2026-10-17: "I should be able to set weight here as well, like I do on the watch"); the long-press of the scenario above still sets it alone (Igor, 2026-10-15: "add weight to the watch manual picker and the manual picker, and remember the weight from the last set we did on that exercise")

- **Scenario:** The detector's guess (not built yet)
- **Given:** a set analyzed with the bell detector on
- **When:** I read it with no weight of mine
- **Then:** it says the detector's reading as "28 kg?", until my tap replaces it

- **Notes:** `BellColor.palette` maps the bell's hue to the competition code (pink 8 … red 32) and the playback screen's status line already says "· 28 kg bell" for the open set, but the weight is not stored on the set and the detector is off by default (034), so a colour reading alone cannot fill the page. Gym light moves a dark red/orange bell between the 28 and 16 readings.

- **Issues:** [#102](https://github.com/idvorkin/exercise-analyzer/issues/102); [#374](https://github.com/idvorkin/exercise-analyzer/issues/374) a new workout's first set starts at the exercise's starting weight, workouts before the cutoff stay as recorded; [#271](https://github.com/idvorkin/exercise-analyzer/issues/271) the weight in the by-hand pickers (host `HandSetTests`); [#343](https://github.com/idvorkin/exercise-analyzer/issues/343) 8 kg off the wrist's bells (host `HandSetTests`)

---

### User Story 068:

- **Summary:** On an iPad, Workouts stays beside what I opened
- **Status:** implemented in [adb4576](https://github.com/idvorkin/exercise-analyzer/commit/adb4576), [31c8683](https://github.com/idvorkin/exercise-analyzer/commit/31c8683) (a sidebar set replaces the page), [5bd29ee](https://github.com/idvorkin/exercise-analyzer/commit/5bd29ee) (a tap pauses the set, the camera hides the log), [0511fbe](https://github.com/idvorkin/exercise-analyzer/commit/0511fbe) (Live and "…" dimmed under the camera); verified by iPad Pro 13-inch simulator screenshots (landscape, the log alone and with a set open; portrait, the log) and the phone's navigation checks (`ONLY=live_workout`, `ONLY=cancel_reopen`); the camera case is traced in the code only, the simulator has no camera; on Igor's iPad since 2026-10-08; no Live button on the iPad (#269) in [91be83f](https://github.com/idvorkin/exercise-analyzer/commit/91be83f) (PR #274), verified by the simulator build, on the iPad since 2026-10-15, Igor's check pending

#### Use Case:
- **As a** lifter looking back over my workouts on an iPad
- **I want to** keep the day list on screen while a workout's page or a set is open
- **so that** I go from one workout or set to the next with one tap, not back and in again

#### Acceptance Criteria:
- **Scenario:** Nothing open yet
- **Given:** the app opens on an iPad in landscape
- **When:** I look at the screen
- **Then:** Workouts, with its "…" menu and no Live button (the iPad views, it does not record; Igor, 2026-10-15:
  "on the iPad get rid of the live button", [#269](https://github.com/idvorkin/exercise-analyzer/issues/269)), is
  a sidebar on the left; the right says "Pick a workout" until I tap something

- **Scenario:** Opening from the sidebar
- **Given:** the sidebar is up
- **When:** I tap a workout's line or a set
- **Then:** its page or the set opens on the right, the sidebar stays, and "‹" on the set goes back to the page it
  was opened from, as on the phone (058); a set tapped in the sidebar while a page is open replaces that page,
  so "‹" goes back to the log and "‹ Workout" to the set's own workout

- **Scenario:** The log beside a playing set or the camera
- **Given:** a set is playing beside the sidebar, or the camera is up
- **When:** I tap a workout or a set in the log
- **Then:** the playing set pauses first, as "‹" pauses it; while the camera is up the log is hidden and, swiped
  back in, its taps do nothing and its "…" menu is dimmed (its Live button was dimmed too, until #269 took Live
  off the iPad), so the recording keeps its screen and Done's set lands under its own workout

- **Scenario:** The phone, and a narrow iPad window
- **Given:** an iPhone, or the app in a narrow split-view window on an iPad
- **When:** I use it
- **Then:** it is the phone's stack as before: the log at the root and pages pushed over it

- **Notes:** Viewing only (Igor, 2026-10-01). The sidebar and the pages share the one navigation path, so the
  camera, the hooks and "‹ Workout" (#99) behave as on the phone. The system decides when the sidebar shows (the
  13-inch keeps it in portrait too) and its toggle sits in the log's bar; the player hides the navigation bar (the
  edge swipe is the frame steppers', 030), so a set has no toggle of its own.

- **Issues:** [#53](https://github.com/idvorkin/exercise-analyzer/issues/53)

---

### User Story 069:

- **Summary:** Another app can open Exercise Analyzer
- **Status:** implemented in 80c2fcd; verified on the simulator that iOS routes `exerciseanalyzer://` to this app (the built Info.plist declares it; `simctl openurl` offers *Open in "Exercise Analyzer"*); the `open_url` line and the tap from Grabber Native still to be checked on the phone
- **Issues:** context-grabber [#142](https://github.com/idvorkin/context-grabber/issues/142)

#### Use Case:
- **As a** lifter whose home screen is Grabber Native
- **I want to** tap *Exercise Analyzer* there and land in this app
- **so that** the camera is one tap from where I already am, not a hunt through the home screen

#### Acceptance Criteria:
- **Scenario:** The link
- **Given:** this app is installed on the phone
- **When:** another app opens `exerciseanalyzer://`
- **Then:** this app comes to the front where it was, and the session log has an `open_url` line with the link

---

### User Story 070:

- **Summary:** My sets and workouts are on every device I am signed into: the phone records, the iPad shows the same history
- **Status:** planned 2026-10-07 (design C below, Igor: "I need that"); step 1, the phone's mirror into the container, in [da3631c](https://github.com/idvorkin/exercise-analyzer/commit/da3631c) (the entitlement) and [eb307c5](https://github.com/idvorkin/exercise-analyzer/commit/eb307c5) (`SyncStore`), verified on the simulator against a plain folder (`SWING_SYNC_DIR`: 14 sets and 7 workouts, 255 files, 15 MB in 4 s); [3a6f59e](https://github.com/idvorkin/exercise-analyzer/commit/3a6f59e) has `SWING_SYNC_DIR` track later changes too and writes `row.json` after the set's files; step 2, the read side (every row stamped with its device, `SyncMerge`, the metadata query, the other devices' files copied in), in [6cc72f5](https://github.com/idvorkin/exercise-analyzer/commit/6cc72f5) and [a6d6704](https://github.com/idvorkin/exercise-analyzer/commit/a6d6704), verified with two simulators on one folder: the iPad simulator read the phone simulator's 14 sets and 7 workouts (`sync_read`: 432 files, 26 MB, 18 s after launch) and shows them in Workouts with their pictures; step 3, clips (recordings to Photos once their set is left, the backlog behind one alert, cloud identifiers on the rows and mapped back on open), in [a84fe26](https://github.com/idvorkin/exercise-analyzer/commit/a84fe26), then [3c72269](https://github.com/idvorkin/exercise-analyzer/commit/3c72269) (the session asked before each clip, a trigger during a run runs once more, copies of Photos videos left out), [bfba0d1](https://github.com/idvorkin/exercise-analyzer/commit/bfba0d1) (an asset saved while its set was opened is reused, not saved twice) and [fb3488e](https://github.com/idvorkin/exercise-analyzer/commit/fb3488e) (the backlog prompt an alert, so Not now shows), verified by the `photos_export` smoke check on the iPhone 17 simulator (14 clips into the simulator's Photos, none left in the app, the newest set reopened from Photos; the cloud-identifier mapping itself needs two devices on one iCloud account, so it waits for the phone and iPad); step 4, changes and deletes both ways (the row stamped with its last changer and the time, dated tombstones, the later change winning), in [dae2c08](https://github.com/idvorkin/exercise-analyzer/commit/dae2c08), verified by `scripts/sync-smoke.sh` on the iPhone 17 sync and iPad mini simulators (a bell weight set on the iPad reached the phone and the set became the iPad's; a set deleted on the iPad went from the phone, its tombstone in the container); step 5, the one-time upload of the history, is step 1's first launch (the ledger starts empty, so every set and workout goes up; 109 sets, ~270 MB on the phone); the 2026-10-07 Codex review's fixes, in PR [#227](https://github.com/idvorkin/exercise-analyzer/pull/227) (one commit each: [#218](https://github.com/idvorkin/exercise-analyzer/issues/218) a set that moved on while its clip saved is left alone, [#219](https://github.com/idvorkin/exercise-analyzer/issues/219) add-only Photos access keeps the clip, [#220](https://github.com/idvorkin/exercise-analyzer/issues/220) a watch set counts as taken only once written, [#221](https://github.com/idvorkin/exercise-analyzer/issues/221) a synced set shows only once its analysis is here, [#222](https://github.com/idvorkin/exercise-analyzer/issues/222) another device's set known by this device's asset identifier, [#223](https://github.com/idvorkin/exercise-analyzer/issues/223) leaving the app from a set saves its clip, [#224](https://github.com/idvorkin/exercise-analyzer/issues/224) a refused cloud delete is retried, [#225](https://github.com/idvorkin/exercise-analyzer/issues/225) heart-rate series travel), verified by the host tests (`PhotosExportDecisionTests`) and the `photos_export` smoke check plus a trimmed-set-on-background case on the iPhone 17 simulator; the issues stay open until seen on the phone; on the phone, iPad and watch since 2026-10-08 04:30 (Xcode signed in, the App ID given the iCloud capability): the phone's first launch mirrored 124 jobs, 3,579 files, 272 MB in 36 s; recordings only, into the "Exercise Analyzer" album, in [d93a1ef](https://github.com/idvorkin/exercise-analyzer/commit/d93a1ef) (PR #230, [#229](https://github.com/idvorkin/exercise-analyzer/issues/229)); the iPad never read a set ([#231](https://github.com/idvorkin/exercise-analyzer/issues/231)): the Sync status screen and a log line for every step of sync (the scenario below) built 2026-10-09, verified by `just build-sim`, on the iPad and the phone for the logs that name the cause: the watchdog killed the iPad inside the main-thread download loop, fixed and merged in PR #232 ([af75cfc](https://github.com/idvorkin/exercise-analyzer/commit/af75cfc)), the iPad read 124 sets and 15 workouts on 2026-10-09 (`sync_read`); a workout page on the iPad asks Health once instead of logging "Authorization not determined" on every open ([#239](https://github.com/idvorkin/exercise-analyzer/issues/239)), built 2026-10-10, by simulator build; the ledger scoped to the iCloud account and the container looked up again on an account change ([#226](https://github.com/idvorkin/exercise-analyzer/issues/226)) on `fix/2026-10-17-tap-targets-174`, `SyncLedgerScopeTests` on the host, lint only, the build pending; a switch mid-pass keeps that pass's prints and tombstones out of the new ledger, and the container stays detached until the new lookup attaches (Codex on PR #287), in [5615e62](https://github.com/idvorkin/exercise-analyzer/commit/5615e62), host `just test` and lint, the account switch itself not driven; a record from before the account was kept is dropped, not adopted, and only the newest container lookup attaches (Codex on PR #287), in [647444b](https://github.com/idvorkin/exercise-analyzer/commit/647444b), `SyncLedgerScopeTests` on the host; account switching dropped (Igor, 2026-10-17): the ledger scoping, the account record and the mid-pass guard removed, the re-lookup and newest-lookup-wins kept, on `chore/2026-10-17-drop-account-switch` (ea-d66), host `just test` and lint, compiled for the simulator (Build Succeeded); iCloud signing in while the app is open to verify on device; typed beats measured in the merge (`RecentEntry.merged`, `editedAt` apart from `modifiedAt`, the store's edits and refreshes stamped apart), the launch refresh after the first sync read, a delete outliving a re-analysis (on open or at launch), on `fix/2026-10-26-typed-beats-measured` ([#312](https://github.com/idvorkin/exercise-analyzer/issues/312)), `SyncMergeTests` on the host (Linux toolchain, ExerciseCore only), the app build and `scripts/sync-smoke.sh` pending; recordings marked as recorded here (`RecentEntry.recordedHere`, the camera's row built by `RecentSave.recording`) and the exporter's choice moved to `PhotosExportPlan` (state-machine finding 1: every recording since #200 was taken for an import), on `humble-ladder-4-export`, `PhotosExportPlanTests` on the host (Linux; the camera's row failed it before the fix), the `photos_export` smoke check ok on the iPhone 17 simulator (274664b), a recording reaching Photos on the phone to verify; rows saved before the mark keep their old guess and their clips stay in the app, the `swing-recording-` name guess dropped (Igor's ea-359 pick) in 274664b, verified on the host (`PhotosExportPlanTests`); the mark kept when an older build on the other device rewrites the row (PR #367 review) in [c713310](https://github.com/idvorkin/exercise-analyzer/commit/c713310), verified on the host (`SyncMergeTests`); which rows go up moved to `SyncPlan` on `humble-ladder-5-sync`, step 4 verified by `SyncPlanTests` on the host (Linux) instead of `scripts/sync-smoke.sh`'s edit and delete checks, which now checks steps 1 and 2 only, the app build and that run to verify on the Mac; Mirror reads the delete marker first in 29df5ff (ea-6jm); verified on the host (SyncTombstoneTests) and the app compiled for the iOS Simulator by the driver; to verify on two devices: a delete on the iPad is not undone by the phone.
- **Why:** Igor, 2026-10-07, the day the iPad got the app (#53): "now that we're multi-device, we need to build that sync feature, right?" and "I need that". The phone is where sets are filmed and typed; the iPad is where they are looked at (story 067, #53): the history has to be the same on both.

#### Use Case:
- **As a** lifter who films on the phone and reviews on the iPad
- **I want to** open Workouts on the iPad and see every set and workout the phone has, with their pictures, counts and heart rate, and play their clips
- **so that** the iPad is a window on the same history, not a second one

#### Acceptance Criteria:
- **Scenario:** A set filmed on the phone shows on the iPad
- **Given:** I recorded a set of 10 swings on the phone, and the iPad is signed into the same iCloud account with the app installed
- **When:** I open Workouts on the iPad, within a minute on Wi-Fi
- **Then:** the set is in its day with the same count, pictures, score and time; opening it plays the clip from Photos (downloading from iCloud first if it must, story 031's "Downloading from iCloud") with the same reps and gallery; the set's analysis is read, not re-run

- **Scenario:** Typed sets and workouts travel too
- **Given:** a workout on the wrist with two sets typed by hand (059) ended an hour ago
- **When:** I open Workouts on the iPad
- **Then:** the day shows the workout line ("8:41 AM · 49 min · ♥ 137") and the typed sets as the phone does, and the workout's page draws its heart rate and sets

- **Scenario:** An edit on one device reaches the other
- **Given:** on the iPad I set a set's bell weight to 24 kg, and on the phone I kept a set by hand as 9 pull-ups
- **When:** I look at the other device
- **Then:** each change is there; the last change to a set wins when both devices changed the same set, except that what I typed beats a re-analysis (next scenario)

- **Scenario:** What I typed beats a re-analysis on the other device
- **Given:** on the iPad I kept a phone-filmed set by hand as 9 swings and set another set's bell to 24 kg, while the phone was closed
- **When:** the phone launches a build with a new analyzer, re-analyzes its stored sets, and both devices read the container
- **Then:** both devices show the 9 typed swings and the 24 kg bell; the other set's count is the new analysis; a count kept by hand beats a measured one and the weight of the later hand edit beats a re-analysis, whichever was written later; the phone's launch refresh waits for its first sync read (up to 10 s) before it decides which sets are its own to re-analyze

- **Scenario:** A delete reaches the other device
- **Given:** I removed a set from Workouts on the phone
- **When:** I open the iPad
- **Then:** the set is gone there too, its pictures and analysis with it; the clip stays in Photos as the phone's own delete leaves it

- **Scenario:** A re-analysis does not bring a deleted set back
- **Given:** I removed a set on the iPad while the phone was closed
- **When:** the phone, before it has read the delete, re-analyzes that set (I open it after an analyzer update, or the launch refresh reaches it)
- **Then:** the set is gone on both devices once they read the container; only an edit I make by hand after the delete (a weight, a count kept by hand) keeps it

- **Scenario:** Sending a change never undoes a delete it has not read (ea-6jm)
- **Given:** I removed a set or a workout on the iPad
- **When:** the phone, before it has read that delete, sends its own copy of the same set or workout to iCloud (an analyzer update, a Photos name, a backfill, any change the phone makes by itself)
- **Then:** the phone first reads the delete there: its copy goes only when I changed it by hand after the delete (a workout: changed after it), and otherwise it sends nothing and leaves the delete, which then removes the item on the phone too; a delete iCloud has not brought down to the phone yet, or one it cannot read, is never overwritten: the phone asks for it, sends nothing for that item this time, and decides once it has read it

- **Scenario:** Recordings go to Photos
- **Given:** I record a set on the phone
- **When:** I leave the set (the next set, the camera, the app to the background) or launch the app again
- **Then:** the clip has been saved to Photos by itself, as "Save to Photos" does, into the "Exercise Analyzer" album, so iCloud Photos carries it to the iPad; while the set is on screen it stays in the app, so Undo trim still works (leaving the app from the set saves its clip too, unless a trim can still be undone; the set points at the asset once I leave it in the app), and nothing is written while the camera is live; a clip that is a copy of a video already in Photos (a trim whose replace I declined, a pick without library access) is not saved again; the set's counts and pictures stay in the app either way

- **Scenario:** The recordings left in the app since 2026-10-08 stay there
- **Given:** sets recorded on the phone since the live count was kept at Done (#200), whose rows name the recorder's file, so the exporter took them for imports and left their clips only in the app (the 2026-11-07 state-machine audit, finding 1)
- **When:** I launch the build that marks recordings as recorded here
- **Then:** those sets keep the guess they were saved under and their clips stay in the app, nothing goes to Photos without asking (Igor's ea-359 pick); a set I record from this build on is marked and goes to Photos as any recording does

- **Scenario:** The sets from before go to Photos once
- **Given:** 49 sets from before this build have their clips only in the app, 36 of them recordings made here
- **When:** the build first launches
- **Then:** one alert asks "Save 36 recordings to Photos?" with their size — the recordings made here; an imported file (a pick, a share) stays in the app, its original is in the library already (Igor, 2026-10-08: "I don't want to resync", #229); "Save them" saves them one by one from then on, whenever no set is open, into the "Exercise Analyzer" album; "Not now" asks again a day later

- **Scenario:** I can see what sync is doing
- **Given:** the iPad shows none of the phone's sets
- **When:** I open ⋯ › Sync status on either device
- **Then:** the screen says whether this device has an iCloud account and the container, what the iCloud query found (how many files, downloaded, not downloaded, downloading, with errors), how many of this device's files are uploaded, uploading or not uploaded, the last mirror and read passes with their counts, every device seen in the container with its sets and workouts, and the last twenty sync events; "Sync now" runs a mirror and a read pass; and the session log carries a line for every step (the container lookup, each mirror pass and file, the query's gathering and every update, each read pass with what it found per device, foreground and background, a status line every 30 s), so the cause is read from the log, not guessed ([#231](https://github.com/idvorkin/exercise-analyzer/issues/231))

- **Scenario:** Offline, and back
- **Given:** the gym has no signal
- **When:** I record sets and end the workout, then come home
- **Then:** nothing waits on the network at the gym, and the iPad has the sets once both devices have been online

- **Scenario:** iCloud late (#226)
- **Given:** the phone had no container when the app opened (iCloud signed out, or slow to answer)
- **When:** iCloud becomes available while the app is open
- **Then:** the container is looked up again on the change, so mirroring starts without a relaunch; an older lookup
  finishing last attaches nothing (`sync_container_stale`); and signing out and back in writes nothing again
- **Notes:** one lifter, one iCloud account (Igor, 2026-10-17: "Get rid of account switching. We do not need it."):
  another account's container is not re-seeded, and the ledger is never reset for one

- **Notes:** Design C, picked 2026-10-07 over A (iCloud Drive carrying the clips too: ~1.2 GB and two devices writing index.json) and B (CloudKit records: the right shape, 5+ sessions). What moves by iCloud Drive is small: per set its row, analysis.json and pictures (~2.5 MB, ~270 MB for the 109 sets); clips (18 MB each) move by iCloud Photos, which already carries them, and a set names its clip by the asset's cloud identifier (`PHCloudIdentifier`), the same on every device, mapped back to a local identifier on each. The container `iCloud.com.idvorkin.exerciseanalyzer` holds `sets/<id>/` (row.json, analysis.json, the rep pictures, heartrate.json) and `workouts/<id>.json` (with `<id>.heartrate.json` beside it), each written by the device that made or last changed it, never by two: the index each device shows is the merge of what it reads, so there is no shared index file to conflict. Deletes are tombstones (`deleted.json` in the set's folder). The steps: (1) the container and entitlement, a `SyncStore` that mirrors every new or changed set and workout into it (phone); (2) the iPad reads the container (`NSMetadataQuery`), merges rows into its Recents index, copies each merged set's analysis and pictures in as it merges (the cards need their thumbnails in the list, so not on open); (3) cloud identifiers for Photos clips (`RecentEntry.cloudIdentifier`, named by the owner when it mirrors the set, mapped back to a local identifier by the device that opens it), recordings to Photos by themselves once their set is left, the one-time export of the backlog behind one alert; (4) edits and deletes both ways: a change made here to any set stamps the row with this device and the time (`modifiedAt`), so the set is this device's to write from then on and the later change wins when both devices changed it, except that what the lifter typed beats a re-analysis (a count kept by hand, the later typed weight, `editedAt` and `bellKgEditedAt` apart from `modifiedAt`, #312); a delete of any set writes a tombstone dated when the delete happened (`deleted.json`, `workouts/<id>.deleted.json`), which removes the set everywhere unless it was changed after the delete (for a set, edited by hand after it, `RecentEntry.outlives(deletedAt:)`: a re-analysis dated later does not count; a tombstone is not written over such a row, and an owner whose change is newer than a tombstone writes its row again); the launch refresh waits for the first sync read (up to 10 s) and re-analyzes only this device's own sets; (5) the one-time upload of the history, which is (1)'s first launch: the mirror's ledger starts empty, so everything goes up. The phone keeps writing its own Documents as today; the container is a copy, so an iCloud outage costs nothing but freshness.

- **Issues:** [#209](https://github.com/idvorkin/exercise-analyzer/issues/209); [#53](https://github.com/idvorkin/exercise-analyzer/issues/53) the iPad it serves; [#231](https://github.com/idvorkin/exercise-analyzer/issues/231) the iPad never read a set (the watchdog); [#239](https://github.com/idvorkin/exercise-analyzer/issues/239) the iPad never asked Health

---

### User Story 073:

- **Summary:** Find the days I did an exercise, and the days on video, by tapping the drawings
- **Status:** implemented in [a77f343](https://github.com/idvorkin/exercise-analyzer/commit/a77f343); Igor picked A on the 2026-10-17 decisions page; built on `feat/2026-10-17-day-filter-265`: the rule is `DayFilter` (ExerciseCore, `DayFilterTests`, 6 host tests), the row in `WorkoutGalleryView`; lint only, the simulator screenshot pending ([#265](https://github.com/idvorkin/exercise-analyzer/issues/265)). The row folded behind a filter button on the From Photos line: Igor picked A on the 2026-10-17 Lavish page; in [0ebdbb5](https://github.com/idvorkin/exercise-analyzer/commit/0ebdbb5) and its test hook in [200baea](https://github.com/idvorkin/exercise-analyzer/commit/200baea), verified on the host (`just test`, lint) and the simulator (build, Workouts screenshots closed and open, iPhone 17), phone pending; the button disabled, with no chevron, reading "No day matches" while no day matches (Codex on PR #284) in [3acc2f8](https://github.com/idvorkin/exercise-analyzer/commit/3acc2f8), verified on the host (`just test`, lint) and the simulator (build of 4aec66b, iPhone 17 Workouts screenshot), phone pending ([#282](https://github.com/idvorkin/exercise-analyzer/issues/282))
- **Why:** Igor, 2026-10-13, from the phone on Workouts: "some kind of search thing where I can search for a workout by what I did and if I had a video; the pretty icons, I like them"

#### Use Case:
- **As a** lifter looking for the last day I did pistols, or for a day on video to show someone
- **I want to** tap an exercise's drawing, or the video camcorder, above the day list and see only the days that match
- **so that** I find the day in two taps instead of scrolling the whole history reading headers

#### Acceptance Criteria:
- **Scenario:** Only the days with that exercise
- **Given:** a history of swings most days and pistols on four of them, and Workouts open
- **When:** I tap the pistol drawing in the row of drawings above the days
- **Then:** the list shows only the four pistol days, each header unchanged (its whole "10×10 [swing] · 5×2 [pistol]"), the pistol drawing drawn selected in its colour and the other drawings dimmed; a second tap on it shows every day again; the row holds only the exercises in my history, in the order they last appeared, and wraps rather than scrolls

- **Scenario:** Only the days on video
- **Given:** the same history, three days with every set filmed (the diamond of 012)
- **When:** I tap the camcorder at the end of the row (a diamond until #390; filled while it is on)
- **Then:** only the days wearing the camcorder remain; with an exercise picked as well, only the days that match both; VoiceOver reads the row as "Show only: pistol squat, selected" and so on

- **Scenario:** A filter is for looking, not a setting
- **Given:** the pistol drawing picked and one of its days opened
- **When:** I come back with "‹", and later relaunch the app
- **Then:** "‹" comes back to the same pistol days, so I can try the next one; after a relaunch the list is whole again, since nothing is stored; the days keep their folds through it. A day with no match shows "No day matches" with the way back (a second tap)

- **Scenario:** The drawings stay folded until I want them
- **Given:** Workouts open with more than one exercise in my history, or a day on video
- **When:** I tap the filter button at the end of the From Photos line
- **Then:** the row of drawings opens under the line, and a pick closes it again, unless no day matches: then it stays
  open with "No day matches", the picked drawing in reach for the second tap, and the button goes quiet (no chevron,
  no tap, VoiceOver reads "No day matches") so it cannot fold the row into an empty list; closed, the days start right under
  the line, and the button reads the filter that is on (the picked drawing, the camcorder, or a plain filter icon when
  none), so a filter left on is never out of sight

- **Notes:** A, this story: a row of the exercise drawings plus the diamond above the days, one tap each, the gym-first
  target. #282: the open row cost about 50 pt above the days; A there (picked) folds it behind a button on the From
  Photos line, B (drawings squeezed onto that line, under the 36 pt targets) and C (in the ⋯ menu, two taps and out of
  sight) not chosen. B, not chosen: a search field with words ("pistol", "video"), which means typing at the rack. The day list
  already computes each day's exercises and its diamond, so the filter is a predicate over the days the gallery draws,
  nothing new is stored, and the strip, What's new and the Live button stay where they are.

- **Issues:** [#265](https://github.com/idvorkin/exercise-analyzer/issues/265) the row of drawings and the diamond; [#282](https://github.com/idvorkin/exercise-analyzer/issues/282) the row behind a filter button; [#390](https://github.com/idvorkin/exercise-analyzer/issues/390) the video diamond drawn as a camcorder

---

### User Story 075:

- **Summary:** See one exercise across weeks: sets, reps, the bell, the load and the score per week
- **Status:** built on `feat/2026-10-26-progression` ([#314](https://github.com/idvorkin/exercise-analyzer/issues/314)): the numbers are `ProgressionSeries` (ExerciseCore, `ProgressionSeriesTests`, 7 tests), the card `ProgressionCard` in Workouts; host tests on a Linux toolchain; app build pending; a workout's first sets count at the exercise's starting weight (066, #374) on `feat/374-start-weights`, host (`StartingWeightTests`); only a workout begun after the cutoff, past ones as recorded, on `feat/374-start-cutoff`, host (`StartingWeightTests`)
- **Why:** #180 asks what changed in a session where the weight went up; every view so far is per set or per workout (the 2026-10-26 review, P2)

#### Use Case:
- **As a** lifter who has weeks of weighed sets
- **I want to** see an exercise's weeks side by side
- **so that** I can tell whether the load and the form are going up together

#### Acceptance Criteria:
- **Scenario:** Picking a drawing shows its weeks
- **Given:** I swung in three of the last four weeks, some sets with a bell weight
- **When:** I tap the swing drawing above the days in Workouts (story 073)
- **Then:** above the swing days a card shows "Kettlebell Swing by week": a bar per week of the load (reps × kg), and one line per week, newest first, such as "Oct 5 · 4 sets · 46 reps · 24 kg · load 1104 · score 78"; a week without swings has no bar and no line

- **Scenario:** The weight carries as on the workout page
- **Given:** in one workout I set 16 kg on the first swing set only
- **When:** the card counts that week's load
- **Then:** every swing set after it in that workout counts at 16 kg, as the page shows it, and a workout's swing sets before any weight of mine count at the starting weight, 24 kg (066, #374), when the workout began after the starting weights came in (a workout before them counts those sets at nothing, as recorded); a set outside every workout counts at the last weight typed that day, which the page and the HUD do not show, never at one from another day and never at a starting weight

- **Scenario:** No weight yet
- **Given:** no swing set has a weight, and none is inside a workout (where the starting weight counts, 066)
- **When:** I pick the swing drawing
- **Then:** the bars are reps per week, and the lines leave out kg and load; a set typed by hand counts its reps, with no score

- **Notes:** read off the index only, so it costs nothing at launch. The week starts on the calendar's first weekday. The last twelve calendar weeks show, this one included; an older week is left out even when fewer than twelve have swings, and with none in those twelve there is no card. Not yet: the heart-rate drop per week (each workout's heart-rate file, not the index) and the JSON hand-off for Larry (#277).

- **Issues:** [#314](https://github.com/idvorkin/exercise-analyzer/issues/314); [#180](https://github.com/idvorkin/exercise-analyzer/issues/180) the ask

---

### User Story 078:

- **Summary:** A workout left running too long is trimmed to when I stopped, in Workouts and in Health
- **Status:** built on `feat/2026-10-29-workout-end` ([#331](https://github.com/idvorkin/exercise-analyzer/issues/331)): `WorkoutIndex.trimEnd` and `WorkoutQuiet.suggestedEnd` in ExerciseCore (`WorkoutTests`, `WorkoutQuietTests`, host), Trim end on the workout page, `WorkoutMirror.trimEnd` saving the shorter Health record; on the phone since 2026-11-01, where no trim reached Health (#349: the read-workouts ask timed out unseen); the ask moved to the page's opening on `fix/2026-11-05-bug-pull`, by build only, the sheet and a real Health trim to verify on the phone; Undo trim (#346) on the same branch, `WorkoutIndex.untrimmedEnd` / `extendEnd` on the host (`WorkoutTests`), the sheet's button and Oct 30's undo to verify on the phone; the route kept and the route ask (ea-err) on `fix/ea-err-route-kept`, story 094's Status; the scrubber and time from start (#431, ea-2fj) in [f2b31f9](https://github.com/idvorkin/exercise-analyzer/commit/f2b31f9), [4a69ffe](https://github.com/idvorkin/exercise-analyzer/commit/4a69ffe), [d873f82](https://github.com/idvorkin/exercise-analyzer/commit/d873f82) (one rest minute, one time formatter; after the simulator check): `WorkoutTrimScrub` on the host (`WorkoutTrimScrubTests`), the sheet on the simulator (iPhone 17, `SWING_TRIM_SHEET`, opening at 40 min and at 48 min), a drag and a real trim on the phone pending; the Trim end crash fix (#452, #453, ea-91u) in [aa20eca](https://github.com/idvorkin/exercise-analyzer/commit/aa20eca4a6721a730f4ac5346e01e3bbe8391908) and [1f108bd](https://github.com/idvorkin/exercise-analyzer/commit/1f108bddc46dec43be0af0a6c0261e7cdfeb55f7) shares Health authorization request sets between the phone and watch in ExerciseCore (`HealthAccessTests`, host, failing before the fix), the app and watch built Debug and Release; the trim on the phone to verify on device
- **Why:** Igor, 2026-10-27 (#330): "If leave gym then end workout and let me trim end time." On 2026-10-29 he picked the trim with the watch's ask (077) and leaving the gym as an option (079).

#### Use Case:
- **As a** lifter whose workout ran on after I left the gym
- **I want to** set a saved workout's end to when I actually stopped
- **so that** its length, heart rate and Health's record are the training, not the drive home and the afternoon

#### Acceptance Criteria:
- **Scenario:** Trimming a forgotten workout
- **Given:** a saved workout of two minutes or more, recorded on this device, on its page (Trim end, the scissors at top right; the running workout has none, and another device's workout says to trim it there)
- **When:** I tap Trim end, pick an end at least a minute earlier (the sheet opens on "Heart back at rest: at 24 min, 10:20", the minute nearest to when the heart settled after the last set, if the heart rate says so) and Save
- **Then:** the line and the page end there, a merged line's later parts go (065's tombstones carry it to the other devices), the stored heart rate (each trimmed part's and the line's own) is cut to match and the row's average and peak are the kept time's, and in Health the wrist's long record is replaced by one from the same start to the new end with its sets up to there (`workout_trimmed`). Outdoor routes follow [story 094](05-watch.md#user-story-094). The sets stay. When Health refuses to replace the workout, the list is still trimmed, a short record already saved is deleted again so Health never holds both, and an alert says Health kept its longer record

- **Scenario:** Picking the end by time from start, on a scrubber (#431)
- **Given:** the Trim end sheet of a workout that ran 4:29–5:28 PM, 58 min
- **When:** I drag the scrubber, which runs from 1 min to the workout's last whole minute, a minute a step
- **Then:** the readout says how far in the end is, "Ends 48 min in" ("1 h 12 min" past an hour), live as I drag, with the clock time and the change beneath it ("4:29–5:17 PM · was 58 min"); "Heart back at rest" says its time from start too ("at 41 min", the nearest whole minute, with that minute's clock time) and moves the scrubber there; Undo trim says its length ("Undo trim: back to 1 h 21 min, ends 10:34 AM"); the end is saved as before, whole minutes from the start; VoiceOver reads the scrubber's value as the time from start. Trimming the start, a second handle, is its own story (ea-3ku)

- **Scenario:** Undoing a trim (#346)
- **Given:** a workout of this device I trimmed from 81 minutes to 24 (on Nov 4 by mistake, on Oct 30's workout)
- **When:** I tap Trim end and, at the top of the sheet, "Undo trim: back to 1 h 21 min, ends 10:34 AM"
- **Then:** the line and the page end at 10:34 again, its heart rate drawn and averaged over the whole time from Health (which keeps the wrist's readings through any trim), and a Health record the trim shortened is saved again to 10:34 (`workout_untrimmed`). After two trims Undo goes back to the first end; parts a trim dropped from a merged line do not come back as their own rows, their time is the last part's; a workout recorded since inside the time given back stays its own line, the end stopping 30 minutes short of it; a trim from before #346 is undone from the end Health still holds, since none of those reached Health (#349); a workout never trimmed offers no Undo; a trimmed line now under two minutes, too short to trim again, opens the sheet with Undo alone. Outdoor routes follow [story 094](05-watch.md#user-story-094).

- **Scenario:** Health asks before the first edit (#349)
- **Given:** Health has never been asked to let this app read workouts (the wrist's records must be found to replace them)
- **When:** Workouts opens in the foreground with a workout on its list (Delete lives there, on a line's long-press), or I open a saved workout of this device
- **Then:** Health's permission sheet shows at once, on the list or the page, with nothing else on screen (`workout_auth` with for: edit), so a Trim end, Change type or Delete afterwards reaches Health. The sheet asks to read and save workout routes too (094, ea-err). A phone that answered before routes were included is asked once more. Once answered, neither screen asks again. Before #349 the ask came inside the edit as its sheet closed, never showed, and timed out 14 minutes later, so every trim and type change stayed in Workouts only

- **Scenario:** Trim end never crashes on Health's permission check (#452, #453, ea-91u)
- **Given:** a saved workout of this device, on its page, Health asked or not
- **When:** I tap Trim end (or Undo trim, or Change type) and Save
- **Then:** the app stays open, the edit checks the same Health request used when the page opens, and the edit goes on as above. Route handling follows [story 094](05-watch.md#user-story-094).

- **Issues:** [#452](https://github.com/idvorkin/exercise-analyzer/issues/452), [#453](https://github.com/idvorkin/exercise-analyzer/issues/453) (ea-91u: Trim end aborted the app in Health's permission check); [#331](https://github.com/idvorkin/exercise-analyzer/issues/331); [#431](https://github.com/idvorkin/exercise-analyzer/issues/431) Igor: "Trimming should probably give me scrubbers or at least time from start, like 48 minutes, as opposed to the physical time"; [#349](https://github.com/idvorkin/exercise-analyzer/issues/349) (edits never reached Health); [#346](https://github.com/idvorkin/exercise-analyzer/issues/346) Igor: "Let me undo trim."

---

### User Story 082:

- **Summary:** A workout started as the wrong type is changed to the right one later, in Workouts and in Health
- **Status:** built on `feat/2026-11-01-workout-types` ([#340](https://github.com/idvorkin/exercise-analyzer/issues/340)): Change type on the workout page, `WorkoutMirror.changeKind` re-saving the Health records as the new type (Trim end's re-save, generalized); the app build, the menu and a real Health change on the phone pending; the route kept (ea-err) on `fix/ea-err-route-kept`, story 094's Status
- **Why:** Igor, 2026-11-01: "and then cahnge a workotu if I want later"

#### Use Case:
- **As a** lifter who tapped Start workout before a run, or picked the wrong tile under Other… (081)
- **I want to** change a saved workout's type from its page
- **so that** Workouts and Health's record say what I actually did, without deleting the workout and losing its sets and heart rate

#### Acceptance Criteria:
- **Scenario:** Changing a strength workout to a run
- **Given:** a saved workout recorded on this device, on its page (Change type, its own sign at top right beside Trim end; the running workout has none, and another device's workout says to change it there)
- **When:** I tap Change type and pick Run from Strength, Elliptical, Run, Walk, Hike (093), Bike, Row, Stairs, HIIT and Yoga
- **Then:** every row of the line becomes a run, so the line reads "Run · …" with the runner sign, and in Health each of the wrist's records in it is replaced by one of that type with the same start, end and sets (`workout_kind_changed`); sync carries the change to the other devices; the sets and heart rate stay; when Health refuses to replace the workout, the list still changes, a record already saved is deleted again so Health never holds both, and an alert says Health kept the old type. Outdoor routes follow [story 094](05-watch.md#user-story-094).

- **Issues:** [#340](https://github.com/idvorkin/exercise-analyzer/issues/340)

---

### User Story 083:

- **Summary:** A barbell set's weight is entered as plates per side on a chosen bar, and the app adds it up
- **Status:** implemented on `feat/2026-11-24-barbell-plates-377` (ea-dbl), verified on the host (`BarbellTests`: 148 lb on the safety squat bar, the carry, the load in kg, the progression, the by-hand pickers, sync merges including a row rewritten by an older build) and the simulator (iPhone 17, a seeded workout: the page read "148 lb", a dimmer carried "148 lb", "24 kg" and "1,432 kg moved"; "Add a set at …" showed the Bar chip after the bells); the plate sheet's taps and press and hold, by eye on the phone, pending; the "−" under each plate, "Empty bar" and the 8-plate side (#387) on `fix/387-plates-off`, verified on the host (`BarbellTests`: the cap on adding, a stored load over it kept) and the simulator (iPhone 17, the plates sheet before and after), the taps on the phone pending; split squats offered the bar, not bells, and the loaded bar drawn (#388) on `fix/388-lunges-plates`, verified on the host (`BarbellTests`: which exercises take a bar, the drawing's plates) and the simulator (iPhone 17, the add sheet on Split Squat and the plates sheet, before and after), the phone pending; the weight picker inline in the by-hand sheet, bells or plates by the exercise's last weight kind with a "Bells instead" / "Plates instead" link, no Bar tile and no second plates sheet (#380, ea-uaj) on `feat/380-inline-weight`, verified on the host (`BarbellTests`: `picksPlates`, `platesStart`) and compiled for the simulator (`just build-sim`), the sheet's layout on the simulator and the phone pending
- **Why:** Igor, 2026-11-24, logging reverse lunges with the safety squat bar: the weight entry should be in plates. "That can be my barbell weight input. Oh, I actually really like that feature."

#### Use Case:
- **As a** lifter loading a barbell or the safety squat bar
- **I want to** pick the bar and tap the plates I put on each side
- **so that** the set's weight is the real total in pounds without doing the sum in my head between sets

#### Acceptance Criteria:
- **Scenario:** Plates on the safety squat bar
- **Given:** the weight sheet of any set (the playback line's weight chip, a row's long-press on the workout page), switched from Bell to Barbell
- **When:** I pick "SSB 58" (the safety squat bar; "Barbell 45" is the 45 lb bar, the segments' short labels since 086) and tap the 45 lb plate once
- **Then:** the sheet reads "148 lb" and "45/side"; each plate (10, 25, 35, 45 lb) is a big button with its count per side, one tap adding one to each side and a press and hold taking one off; Save stores the set's weight and closes, and "No weight" clears the set's own weight as it does for a bell

- **Scenario:** Taking plates off, and a bar that is full (#387)
- **Given:** the plates sheet with 45 lb ×3 a side
- **When:** I take one off, or keep tapping 45
- **Then:** under each plate that is on the bar sits a "−" button of its own (at least 44 pt, beside the plate, not inside it) that takes one off each side, and "Empty bar" takes them all off; a press and hold on the plate still works too; a side holds at most 8 plates, so the ninth tap does nothing and the sheet says "The bar is full: 8 plates a side" with the plates dimmed until one comes off; a load stored or synced with more is shown as it is, never cut (Igor, 2026-11-25, at the gym, after tapping his way to 45 ×15, 1,448 lb, and two holds that slid and were cancelled: "How to turn down plates. Obvious can't go up this high")

- **Scenario:** A barbell weight on the workout page
- **Given:** a workout of lunge sets where the first has 148 lb on the safety squat bar
- **When:** I read its rows
- **Then:** the first says "148 lb" and the next sets of that exercise carry it, dimmer, as a bell's weight is carried (066); VoiceOver says "148 pounds, safety squat bar, 45 per side"; the workout's "kg moved" counts the set at its weight in kg (148 lb is 67 kg), and so does the exercise's progression card

- **Scenario:** The weight picker inline under the reps, bells or plates by the exercise (#380)
- **Given:** "Add a set at …" or "Set exercise and reps" on the phone
- **When:** I look under the reps
- **Then:** the weight picker is right there in the sheet, never a second sheet over it: either the bells (None and 8 … 36 kg in their colours) or the plates (None, the bar segments, the drawn loaded bar, the total, the plate buttons with their "−", as in "Plates on the safety squat bar"); which one is the kind of the exercise's last weight: the set's own weight when it has one, else the exercise's last weight in any workout, else its starting weight (066), else plates for an exercise that takes a bar (split squats, how reverse lunges are logged) and bells for every other; so swings open on the bells and lunges on the plates; a small "Plates instead" (or "Bells instead") link at the bottom of the picker switches it for this sheet (a weight of the other kind is cleared until I pick one), and picking another exercise goes back to that exercise's kind; tapping a plate or a bar makes the set's weight those plates, None clears it, and Save reads "Save 10 reps · 148 lb"; the plates open on the set's plates, else the exercise's last plates, else its starting plates (78 lb on the safety squat bar for split squats), else 45 lb per side on the Barbell (Igor, 2026-11-24: "Have a selector but not the kettlebell selector for things that take a barbell. … clean up these UIs"; 2026-11-25, on the questions page: yes, inline under the reps, chosen by the last weight's kind, with a "Bells instead" link)

- **Scenario:** Split squats take a bar, not bells (#388)
- **Given:** "Set exercise and reps" or "Add a set at …" with Split Squat picked and no bell weight on it or before it
- **When:** I look at the weight picker
- **Then:** it shows the plates, not the kettlebell tiles (the scenario above); a bell already stored on the set opens the bells with it picked, so it is never lost; the weight sheet of a split-squat set with no weight (the playback chip, a row's long-press) opens on Barbell (Igor, 2026-11-25, at the gym: "Don't do reverse lunges with kb weights; think about nice design graphical for this")

- **Scenario:** The loaded bar, drawn
- **Given:** the plates sheet with 45, 45 and 10 a side on the safety squat bar
- **When:** I look above the total
- **Then:** a drawing of the bar shows the same plates on both sleeves, heaviest nearest the middle as they are loaded, each plate as tall as its weight is heavy and in its colour (45 blue, 35 yellow, 25 green, 10 white, the bumper colours of their kg sizes), and each plate's button wears its colour; the drawing changes with every tap, and VoiceOver reads the total and the plates as before

- **Scenario:** One weight per set, on every device
- **Given:** a set with a bell weight
- **When:** I give it a barbell weight on one device
- **Then:** the bell's weight is gone from the set, the later weight edit wins on every device as for a bell (070), and a device on an older build that rewrites the set (a re-analysis) does not erase the plates

- **Notes:** the plates are stored as the bar and a count of each plate on one side, in pounds; the total is the bar plus twice the side. The watch's plates and #375's 65 lb bar are story 086, its own "−" and "Empty bar" too (ea-71t); a count-only reverse lunge exercise and a typed weight are not part of this story. Which exercises take a bar: Split Squat only, for now (the reverse lunges on the safety squat bar are logged as it; Bulgarians are done with dumbbells, #131); the watch's weight row is unchanged. A new workout's first split-squat set starts at 78 lb, the safety squat bar with a 10 lb plate a side (066's starting weight, #374).

- **Issues:** [#377](https://github.com/idvorkin/exercise-analyzer/issues/377); [#375](https://github.com/idvorkin/exercise-analyzer/issues/375) (the same ask for reverse lunges, earlier); [#387](https://github.com/idvorkin/exercise-analyzer/issues/387) no visible way to take a plate off (the holds slid and were cancelled) and no ceiling (45 ×15 a side); [#388](https://github.com/idvorkin/exercise-analyzer/issues/388) split squats (reverse lunges) were offered kettlebell tiles; [#380](https://github.com/idvorkin/exercise-analyzer/issues/380) the weight picker inline under the reps, bells or plates by the exercise's last weight

---

### User Story 084:

- **Summary:** The running workout's data goes to Larry's Cockpit as it happens, stored there for him
- **Status:** implemented on `feat/2026-11-24-workout-events-376` (ea-6ap), the shape agreed with Larry on 2026-11-24; verified on the host (`WorkoutEventsTests`) and the simulator (iPhone 17, switch on, `SWING_LIVE_WORKOUT=2 SWING_WORKOUT_EVOLVE=1` against a stand-in Cockpit at `SWING_COCKPIT_URL`: `POST /workout` with the Cockpit's Origin took started, two sets and ended, each once, oldest first, `workout_event` logging queued and sent; the first send waited ~15 s behind the launch's model load); the Cockpit's route is Larry's (cockpit-772.2); on the phone with a real workout, ticks with the screen locked and the first real POST, pending. A simulator sends nowhere without `SWING_COCKPIT_URL` (ea-d8k, dc3403d): verified on the host (`WorkoutSyncTests.testASimulatorSendsOnlyToAStandInCockpit`) and by a simulator build. A 401, 403, 408, 429, 5xx or unknown answer waits instead of being refused (ea-57u, [ac6adda](https://github.com/idvorkin/exercise-analyzer/commit/ac6adda)): verified on the host (`WorkoutEventsTests.testOnlyAMalformedEventIsRefusedEverythingElseWaits`); on the phone, pending
- **Why:** Igor, 2026-11-24, on the elliptical: "All the apps should be able to talk to Larry. So if I'm doing a workout, you can be sending workout stats to Larry"; then "I'm less interested in how the coaching sounds, and more interested in getting the data first, 'cause I actually have a lot of data that's not being stored around my workouts."

#### Use Case:
- **As a** lifter whose coach is Larry
- **I want to** have every workout's heart rate, time, sets and weights reach Larry's Cockpit while I train
- **so that** the data around my workouts is stored, and a coach can later read it live

#### Acceptance Criteria:
- **Scenario:** Off until I turn it on
- **Given:** a fresh install
- **When:** I run a workout
- **Then:** nothing is sent; the "Send workouts to Larry" switch in Settings (088, the gear on Workouts) is off, and once on, every workout goes, with no choice per workout

- **Scenario:** A workout as it happens
- **Given:** the switch on and a workout started on the watch
- **When:** I train
- **Then:** the Cockpit hears `started` within seconds (the workout's type, its start, where its numbers come from), a `tick` every 30 s (every 10 s on a call, 090) with the heart rate now, average and peak, the time since the start and the sets and reps so far, a `set` as each set is counted (camera or by hand: its exercise, reps, start and end, score, and weight in the unit lifted, a bell's in kg, a barbell's in lb with the bar and the plates per side, 083); a set changed after it went (a weight picked later, a recount) goes again with the same set id, and the latest one stands; and `ended` when I end or discard it (a workout whose end the phone missed ends when it was last heard), which wakes Larry; times are UTC, heart rate in bpm, durations in whole seconds

- **Scenario:** No signal at the gym
- **Given:** the switch on and the Cockpit out of reach
- **When:** the workout goes on
- **Then:** `started`, the sets, any level change and `ended` wait and go oldest first, each once, when it is back (tried again on their own, 30 s after a miss and doubling to 10 min, and whenever the app comes to the front); only the newest tick waits, not every one missed; anything older than a day is dropped; a Cockpit that is busy, restarting, not letting the phone in yet or slow to answer (a 401, 403, 408, 429 or any 5xx) is a miss like no signal, and the events wait and are tried again the same way; only an answer that says the event itself is malformed (400, 413, 415 or 422, or a 409 naming no other workout) is a refusal, logged with what the Cockpit said and not sent again; a Cockpit without the route yet is "not yet", and the events wait

- **Scenario:** A simulator never reaches Larry's real Cockpit
- **Given:** the app running in a simulator, with the switch on (left on from a check) and no stand-in Cockpit named
- **When:** a test workout runs or the archive sync comes due
- **Then:** nothing is sent anywhere and the session log says once that there is no Cockpit to send to; with a stand-in Cockpit named, the simulator sends to it as the phone sends to the real one; the phone always sends to the real one

- **Notes:** `POST /workout` on the Cockpit, idempotent by each event's id, the same contract as Grabber's arrivals (`POST /context`). A machine's name, incline and intensity ride on `started` and every tick, and a `level` event marks each change, at the time it was made on the wrist (085). No location and no heart-rate zone: the Cockpit works the zone out.

- **Issues:** [#376](https://github.com/idvorkin/exercise-analyzer/issues/376), ea-d8k

---

### User Story 087:

- **Summary:** Every workout the phone holds reaches Larry's Cockpit whole, even one the live events missed
- **Status:** implemented on `feat/2026-11-25-workout-sync` (ea-ya3), to the Cockpit's contract of 2026-11-25 and Larry's answers on the thread; verified on the host (`WorkoutSyncTests` against a fake Cockpit: paging, not-yet, matching by id and start, what is and is not sent, a set in a merged line's gap, the summary body, a pass then a second pass sending nothing, the 409, no answer and refusals); the simulator check is in the PR; on the phone against the real Cockpit, pending. A deleted workout marked discarded (ea-a6d) on `feat/2026-11-25-discarded-workouts`: verified on the host (`WorkoutSyncTests`: the last copy of each own workout of a merged line with its sets, weights and peaks, kept across a relaunch; sent once under the Cockpit's id; never-held and already-discarded settled unsent; no answer kept and retried under the same id; a taken discard whose answer was lost not resent; same-second `rev`; deleting the oldest workout) and on the simulator against a local stand-in Cockpit (deleted with the Cockpit down, sent marked discarded on the next launch, nothing on the third); on the phone, pending. A summary whose sets differ from the wrist's count logs both (ea-d8k, dc3403d): verified on the host (`WorkoutSyncTests.testASummaryWhoseSetsDoNotMatchTheWristsCountSaysBoth`). A workout of this phone's deleted on another device, marked discarded (ea-j3d) on `feat/ea-j3d-deleted-elsewhere`: verified on the host (`WorkoutSyncTests`: the iPad's tombstone takes out the phone's own workout and the iPad's, only the phone's goes, marked discarded under the Cockpit's id with its sets and peaks; the phone's own Delete's tombstone read back keeps no second copy) and on the simulator against a local stand-in Cockpit (a plain folder for iCloud: the workout sent whole on the first launch, its tombstone planted as the iPad writes it, sent marked discarded on the second, nothing on the third); on the phone with a real iPad, pending. A deleted set marked deleted in its workout's summary (ea-hp8) on `feat/ea-hp8-deleted-sets`, to the contract of Cockpit main 17f5c28: verified on the host (`WorkoutSyncTests` against the fake Cockpit: the deleted set with all its facts, its carried weight and peak, marked deleted under a `-x` id, not counted as sent, then forgotten once the listing shows it; kept across a relaunch; a delete in the same second as the last copy still newer; never held, another device's workout and a discarded workout forgotten unsent; no answer retried under the same id; the listing widened to it) and on the simulator against a local stand-in Cockpit (the workout sent whole on the first launch, Delete set on the second sent it again with that set marked deleted, the third sent nothing and forgot it); on the phone, pending. A whole workout answered 401, 403, 408 or 429 waits instead of being marked refused (ea-57u, [ac6adda](https://github.com/idvorkin/exercise-analyzer/commit/ac6adda)): verified on the host (`WorkoutSyncTests.testAnUnauthorizedOrBusyCockpitIsNotARefusal`)
- **Why:** Igor, 2026-11-25 (via Larry, thread igor2-88g.1620): "Can we have cockpit required missing workouts and last version it has of a workout… Really for igor2 storage."

#### Use Case:
- **As a** lifter whose coach is Larry
- **I want to** have the Cockpit ask for any workout it is missing, or holds an older version of, and get it whole
- **so that** igor2 keeps a complete archive of my workouts, even when a live event was dropped or a set changed later

#### Acceptance Criteria:
- **Scenario:** The Cockpit is missing a workout
- **Given:** "Send workouts to Larry" on, and a workout the wrist recorded that the Cockpit never heard (the switch was off, the events waited over a day, the app was not running)
- **When:** the app launches, comes to the front, or a workout's live events have all gone
- **Then:** the phone asks the Cockpit which workouts it holds (every page, from the phone's oldest workout on), and sends the missing workout once, whole: its type, start, end, heart rate average and peak, the wrist's sets and reps, and every set inside it (exercise, reps, start and end, score, by hand, the weight it shows as in 084, and its heart-rate peak from the workout's heart rate: Health's, or the wrist's readings kept in memory when they hold more, as for a workout that just ended before Health caught up, or else the stored copy); it goes under an id the phone uses for that workout every time, so a resend is not a second copy

- **Scenario:** The Cockpit holds an older version
- **Given:** the switch on and a workout the Cockpit holds
- **When:** the phone's record of it is newer than the last whole copy the Cockpit took (a weight picked later, a recount, a set added or synced in, Trim end), or the Cockpit never took a whole copy (it only heard the live events), or the Cockpit only guessed its end, or a set of it is one the Cockpit does not have
- **Then:** the whole workout is sent again, matched to the Cockpit's workout by id or else by a start within 2 s, and sent under the Cockpit's id; a workout the Cockpit already holds as the phone has it is not sent; a workout the Cockpit says it holds under another id (it started within 2 s of it) is sent again under that id

- **Scenario:** It never gets in the way
- **Given:** the switch on
- **When:** a workout is running, or live events still wait, or the Cockpit does not answer the question (an older Cockpit without it, no signal)
- **Then:** nothing is sent by this; the live events of 084 always go first, and a whole workout only once none wait; an older Cockpit is sent no whole workout at all; one whole workout goes at a time, oldest first, at most 50 per launch (the rest on a later launch), and the question is asked again at most every 5 minutes except right after a workout's live events have gone; a whole workout the Cockpit refuses as malformed (084's refusals) is logged and not sent again until it changes; no answer, or an answer 084 counts as a miss (401, 403, 408, 429, 5xx), is tried again as the live events are (30 s doubling to 10 min, and on coming to the front), under the same id; with the switch off nothing is asked or sent

- **Scenario:** A workout deleted on the phone stays in the archive, marked deleted
- **Given:** a workout this phone recorded that the Cockpit holds, not marked discarded
- **When:** it goes from the phone: Delete workout (065, each workout of a merged line), a part Trim end drops (078), the wrist's Discard landing after the workout was saved, or a Delete made on another device (the iPad) whose deletion reaches the phone through iCloud (070)
- **Then:** the phone keeps its last copy of the workout as it was just before (every set inside it with its weight and its heart-rate peak, from the same heart rate a whole workout uses, read before the record goes), across relaunches, and sends it once, whole, marked discarded, under the Cockpit's id (matched by id or else by a start within 2 s), as soon as nothing live waits; the Cockpit keeps the workout and its sets and marks it deleted; no answer keeps the copy and tries again as any whole workout does, under the same id; the copy goes once the Cockpit has taken it (or refused it, logged), or once its list shows the workout discarded already, or once a whole listing holds no such workout (it never had it: nothing to mark); a workout the Cockpit holds discarded is never sent back as live, and a deleted workout's copy is never sent again once the Cockpit shows it discarded; a delete made with the switch off is kept and goes once it is on (switching off does not drop it); at most the 200 newest deletions wait

- **Scenario:** A set deleted from a workout stays in the archive, marked deleted
- **Given:** a workout this phone recorded that the Cockpit holds, not marked discarded, with a set the Cockpit holds in it
- **When:** the set goes: Delete set (#111) on the phone, a Delete of it on another device reaching the phone through iCloud (070), or the same clip saved again under a new set
- **Then:** the phone keeps the set as it was just before, across relaunches, and sends the workout again whole, its live sets as always and that set with all its facts (exercise, reps, start and end, weight, heart-rate peak) marked deleted, under a new id and with a `computed_at` newer than the Cockpit's last copy; the Cockpit keeps the set and marks it deleted; the deleted set is not counted among the sets sent, so it raises no count mismatch; no answer tries again under the same id; the phone forgets the set once the Cockpit's list shows it last carried by a whole copy that marked it deleted, or once a whole listing has it in no workout this phone sends (the Cockpit never had it, or holds it under another device's workout), or once its workout shows discarded, or once the set is back among the live ones (its delete lost to a later change on another device), which never goes marked deleted; a set deleted and then its workout deleted goes only with the workout's discard; a delete made with the switch off is kept and goes once it is on; at most the 500 newest deleted sets wait

- **Scenario:** A whole workout whose sets do not add up says so
- **Given:** a workout the wrist counted some sets in, with a different number of saved sets inside it on the phone
- **When:** it is sent whole
- **Then:** it is still sent as it is, and the session log's line for it names both counts, so an archive copy with fewer sets than the wrist counted can be traced to the phone

- **Notes:** `GET /workout/have` (paged by `next`) and a `type: "summary"` body on `POST /workout`, the Cockpit's contract `docs/workout-sync-contract.md` (story 340 there). One summary per workout the wrist recorded, the same unit as the live events' workout; a set in the gap between two workouts shown as one line goes with the earlier one. Only this phone's own workouts are sent, never a row synced in from another device. A workout the Cockpit heard discarded is not sent back. The Cockpit keeps what the phone deleted (Larry, 2026-11-25: "don't tombstone and don't drop it. Send a fresh summary with a newer computed_at and discarded: true"): the deleted workout's summary has its own id, built from when it was deleted, so it is never mistaken for a repeat of the last live copy, and its `computed_at` is when it is sent, newer than any copy before. A set's heart-rate peak in a summary replaces the live one, so it is read from Health before sending (stored for the page as opening it does), taking the live readings for a just-ended workout when they hold more samples, and the merged line's stored heart rate only when neither has any. A workout of this phone's deleted on another device is sent by this phone, which recorded it and sends its whole copies, once the deletion arrives (ea-j3d): its last copy is the row as the phone held it, with its sets and the heart rate the phone has for it (Health's when fuller, as on Delete); the other device sends nothing for it, and a workout another device recorded is that device's to send. A deleted set goes as a per-set `deleted: true` in the summary's `set_list` (Larry, 2026-11-25: "a per-set deleted: true in set_list, and I'll make the Cockpit honour it"), because the Cockpit updates sets by id and never deletes one a summary leaves out; it carries its full last facts, since the Cockpit replaces a set with the summary's copy. The Cockpit's `have` keeps listing a deleted set, mapped to the summary that carried the deletion (contract, Cockpit main 17f5c28).

- **Issues:** ea-ya3, ea-a6d, ea-d8k, ea-j3d, ea-hp8

---

### User Story 088:

- **Summary:** The app's switches sit behind a Settings button on Workouts, and the Larry switch says whether it is working
- **Status:** implemented on `feat/392-settings`, verified on the host (`LarrySendStatusTests`: the status line on, off, never sent, minutes and hours ago, a problem cleared by the next send) and the simulator (iPhone 17, Workouts with the gear, the Settings sheet open, before and after), the phone pending; the miss or refusal as a copyable BugKit problem, not auto-filed (ea-57u, [ac6adda](https://github.com/idvorkin/exercise-analyzer/commit/ac6adda)), verified by no rung on this branch yet (the gate does not compile the app), the build and simulator pending
- **Why:** Igor, 2026-11-25, at the gym (#392): "Where is my sync setting button I don't see it."; then, by voice: "that sync switch is hidden and doesn't work at all. I can't actually click anything on that menu right now, so let's have a high-level settings button from the main menu." The switch lived at the bottom of the recording screen's exercise menu, and the ⋯ menu's "Sync status" (the iCloud one) wore the gear he looked for.

#### Use Case:
- **As a** lifter whose workouts go to Larry
- **I want to** find the app's switches from the Workouts screen in one tap, and see that sending is working
- **so that** I can turn it on at the gym and trust it without reading logs

#### Acceptance Criteria:
- **Scenario:** One tap to the switches
- **Given:** Workouts open, on the phone or the iPad, nothing recording
- **When:** I tap the gear beside ⋯ at the top
- **Then:** a Settings sheet opens with "Send workouts to Larry" and "Bell detector (slower pass)", each a switch with a line under it saying what it does, then the Updates row (story 095); Done closes it; the exercise menu under the drawing keeps only Auto, the exercises and what Auto detected; the ⋯ menu's iCloud "Sync status" wears a cloud, not the gear

- **Scenario:** The Larry switch shows it is working
- **Given:** "Send workouts to Larry" on
- **When:** I open Settings
- **Then:** under the switch it reads "On · last sent 4 min ago" (just now, minutes, hours, days), "On · nothing sent yet" before the first, and " · 2 waiting" when events wait for the Cockpit; after a miss or a refusal a second line says what Larry's Cockpit answered ("No answer from Larry's Cockpit, trying again: …", "Larry's Cockpit refused one: …"), as a problem I can copy whole (what it said, where in the app, the build and how many wait), gone at the next send; off, it reads "Off · nothing goes to Larry"; the last send is remembered across launches

- **Notes:** the same switches as before, moved, not new ones: the Larry switch is 084's and 087's, the bell detector 034's. What a send is: any live event or whole workout the Cockpit took (084, 087).

- **Issues:** [#392](https://github.com/idvorkin/exercise-analyzer/issues/392); [#394](https://github.com/idvorkin/exercise-analyzer/issues/394) the exercise menu's rows could not be tapped while recording

---

### User Story 096:

- **Summary:** A workout's page turned on its side is the heart rate, big, for a phone propped up during a session
- **Status:** implemented in [8c46e93](https://github.com/idvorkin/exercise-analyzer/commit/8c46e93); verified on the host (`just test`, lint) and the simulator (iPhone 17, a seeded 20-minute workout opened with `SWING_OPEN_WORKOUT=1`: upright as before; with `SWING_LANDSCAPE=1` the chart fills the screen with a line every 10 bpm and the log has `ui workout_sideways on=true`); the portrait scroll position kept, gesture state cleared on rotation and the header rules shared in [1aa18a8](https://github.com/idvorkin/exercise-analyzer/commit/1aa18a8), verified on the host only, the simulator rerun pending; on the phone, Igor's check pending, including rotation mid-gesture and restoration of the portrait scroll position
- **Why:** Igor, 2026-11-30, from the live Workout page in portrait: "Support rotstiom" (#418), read as "support rotation";
  asked which he meant, he chose a proper sideways Workout page with a bigger heart-rate chart, for a propped phone
  (2026-12-01, via Larry).

#### Use Case:
- **As a** lifter with the phone propped on its side between sets
- **I want to** see the workout's heart rate across the whole screen when the phone is sideways
- **so that** I can read where my heart is from across the room without picking the phone up

#### Acceptance Criteria:
- **Scenario:** Turning the phone on its side
- **Given:** a workout's page open on the phone (running or ended)
- **When:** I turn the phone to landscape
- **Then:** the page is one line of the times and the heart line ("132 now · 130 avg · 160 max") over the heart-rate
  chart, which takes the rest of the screen; the chart has a line every 10 bpm, as the iPad's full-screen chart
  does (#357); the sets stay as bands on it; a running workout's current heart rate is a big red number at the line's
  end, and its rest since the last set ticks beside it

- **Scenario:** Back upright
- **Given:** the sideways page
- **When:** I turn the phone back to portrait
- **Then:** the totals, chart and sets return at the portrait scroll position I left, in Time or Grouped order. The chart keeps the time window it last showed, and the next pinch or drag starts from that window, even if rotation interrupted the previous gesture.

- **Scenario:** Pinch and drag on the sideways chart
- **Given:** the sideways page
- **When:** I pinch or drag the chart
- **Then:** it zooms and pans as upright; a tap on it opens nothing (there are no rows to open from here)

- **Notes:** the iPad keeps its own layout (its chart is already pinned, with its full-screen button, #269, #357).
  The log says `ui workout_sideways on=<bool>` each time the page turns. A page that never logs it never turned:
  iOS's Portrait Orientation Lock (Control Center) keeps every app upright, and the app cannot override it (#426:
  on 1070 Igor opened a saved workout twice, no `workout_sideways`, every touch inside portrait bounds).
- **Issues:** [#418](https://github.com/idvorkin/exercise-analyzer/issues/418), [#426](https://github.com/idvorkin/exercise-analyzer/issues/426)

---

### User Story 097:

- **Summary:** Each incline or intensity change set on the wrist is a labelled mark on the workout's heart-rate chart
- **Status:** implemented in [08ec5b0](https://github.com/idvorkin/exercise-analyzer/commit/08ec5b0); verified on the host
  (`just test`, lint; `LevelLogTests`: yesterday's run marks 5 at +0:40 and 8 at +5:00 and not the 21 two seconds
  before End, incline and machine labels, a discard, the saved file read back) and the simulator (iPhone 17, a seeded
  20-minute elliptical with `SWING_LIVE_LEVELS=40:5,300:8,780:11`: marks 5, 8, 11 upright and sideways; ended with
  `SWING_WORKOUT_EVOLVE=1` and a 21 at 1201 s, the saved page marks 5 and 8 and not the 21, `workout_saved levels=3`);
  on the phone, Igor's check of a real elliptical session pending. The values kept inside the plot, clear of the line
  above (#426), in [ad4fe74](https://github.com/idvorkin/exercise-analyzer/commit/ad4fe74) with the headroom
  workout-wide while zoomed in [9f07d80](https://github.com/idvorkin/exercise-analyzer/commit/9f07d80); verified on
  the simulator (screenshots upright and sideways); on the phone, pending. Workouts saved before this get their
  marks from the Cockpit (#425) in [a4fd950](https://github.com/idvorkin/exercise-analyzer/commit/a4fd950) and
  [2e238a9](https://github.com/idvorkin/exercise-analyzer/commit/2e238a9) (only the part's own workout's settings;
  never over a log written meanwhile); verified on the host (`LevelBackfillTests` on Nov 30's real sequence); on
  the phone, pending
- **Why:** Igor, 2026-12-01, via Larry: show the machine's changes on the heart-rate chart, live and afterwards,
  labelled with the new value, so heart rate can be read against each level. Yesterday's elliptical went from 5 to
  8 at +5 min, with a stray 21 two seconds before the end.

#### Use Case:
- **As a** lifter on the elliptical (or a treadmill, a bike, a rower, the stairs) who sets its level on the wrist (085)
- **I want to** see on the heart-rate chart when I changed the incline or the intensity, and to what
- **so that** I can see how my heart answered each level, during the session and after it

#### Acceptance Criteria:
- **Scenario:** A change during the workout
- **Given:** a running cardio workout's page, its chart drawing the heart rate
- **When:** I set intensity 8 on the wrist at +5:00 (085)
- **Then:** a thin vertical mark stands on the chart at +5:00, labelled "8" at its top; an incline change is
  labelled with an up-slope arrow ("↗3"), both changed at once read "8 ↗3", and a new machine reads its name
  ("Treadmill"); the marks draw on the portrait page and on the sideways page (096) alike, and zoom and pan with
  the chart

- **Scenario:** The same marks after it ended
- **Given:** a cardio workout that ended with level changes
- **When:** I open its page from Workouts
- **Then:** the chart shows the same marks at the same times, one per change, as it did live

- **Scenario:** A stray change while stopping
- **Given:** a workout whose last change came under 5 seconds before it ended (a 21 two seconds before End)
- **When:** its page opens, live or saved
- **Then:** that change has no mark; changes before then keep theirs

- **Scenario:** The values stay clear of the line above
- **Given:** a page with marks, upright or sideways (096)
- **When:** it draws
- **Then:** each value sits inside the chart, over its mark, below the times and heart line, never across them

- **Scenario:** A workout saved before the phone kept its changes
- **Given:** a cardio workout saved before this story (Nov 30's elliptical), whose changes reached Larry's Cockpit
  as they were made (085)
- **When:** I open its page from Workouts
- **Then:** its marks appear a moment later, read once from the Cockpit and kept with the workout, so the next open
  needs no Cockpit; the stray last-seconds rule still holds (Nov 30: 5, 8, incline 0 and back to 8; not the 21
  four seconds before End)

- **Scenario:** A workout with no changes
- **Given:** a strength workout, a cardio one never set on the wrist, or one saved before this whose changes the
  Cockpit doesn't hold (the phone was offline, or the Cockpit can't be reached now)
- **When:** its page opens
- **Then:** the chart looks as it did before, with no marks, and nothing says why

- **Notes:** the phone keeps each change it hears from the wrist, at the time the wrist made it (`machineAt`), and
  saves them with the workout as it saves the heart rate. Only the first setting's machine name, with no number,
  is no mark (085 sends no `level` for it either). A change made while the phone app was not running is not
  heard, and has no mark, unless the Cockpit holds it (#425): a saved workout with no kept changes asks the Cockpit
  once per launch for its span's settings (`level_backfill` in the log).
- **Issues:** [#425](https://github.com/idvorkin/exercise-analyzer/issues/425) marks for workouts saved before this; [#420](https://github.com/idvorkin/exercise-analyzer/issues/420), ea-htv; [#426](https://github.com/idvorkin/exercise-analyzer/issues/426) the values ran into the line above sideways

---
