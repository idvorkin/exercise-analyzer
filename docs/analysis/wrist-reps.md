# Wrist reps: counting from the watch's recorded motion

Code: `ExerciseCore/Sources/ExerciseCore/WristRepCounter.swift`; replay tool: `ExerciseCore/Sources/motionreps`.
Story 101 (ea-wmh). Igor, via Larry (2026-12-04): "Can we detect reps". The wrist's mirror of
[generic-reps.md](generic-reps.md): the same idea (a rhythm by autocorrelation, then peaks above a hysteresis
band), on the wrist's acceleration instead of skeleton heights.

**Status: untuned.** Built and tested on synthetic motion only. No number below has met a real recording.
Larry (2026-12-04): tune nothing, and ship nothing to the watch, until real recordings exist.

## Method

1. **Signal.** Device motion's user acceleration (gravity removed), turned upright by the recorded attitude
   quaternion: its vertical part, in g. A file with acceleration only uses its strength minus 1 g. Which way
   CoreMotion's quaternion turns is to be checked on the first real file (an upright attitude reads the same
   either way, so the synthetic tests cannot tell).
2. **Resample** to `sampleHz` (50). A grid point farther than `maxSampleGap` (0.1 s) from a recorded sample is
   missing, not interpolated: a gap reads as zero and marks its set.
3. **Band-pass**: subtract a `highPassSeconds` (1.6 s) moving average, then smooth with `smoothSeconds` (0.12 s).
4. **Sets.** Given set times, count inside each. Without them, the wrist is active where the moving RMS of the
   unfiltered signal over `envelopeSeconds` (1.5 s) is above `activeFloor` (0.03 g); rests shorter than
   `minRestSeconds` (10 s) are bridged, and stretches shorter than `minSetSeconds` (2 s) dropped.
5. **Rhythm.** Pearson autocorrelation at lags from `minPeriod` (0.5 s) to `maxPeriod` (6 s), with at least
   `minOverlapSeconds` (1 s) of overlap; the shortest local peak within `shorterLagShare` (0.9) of the best is the
   period. Below `minPeriodicity` (0.4) there is **no count**: a get-up, 30 to 60 s a rep, lands here, and gets
   no made-up number (Larry).
6. **Count** peaks above `hysteresisFraction` (0.3) of half the set's p95-p5 range, each after a dip as far below
   zero, at least `minGapRatio` (0.6) of a period after the last: a swing's second push is not a rep.
7. **Confidence** 0-100 = 100 × periodicity × strength × enough, where strength is the band-passed RMS over
   `strongRMS` (0.3 g), capped at 1, and enough is the reps over `surelyReps` (4), capped at 1. The hand without
   the watch (Igor swaps hands between sets) has a weak signal: it is counted when it can be, and is less sure,
   never zero (Larry). With no count, confidence is half of periodicity × strength.

## Tuning, once real files exist

`swift run motionreps <file>.eamotion [--sets sets.json]` prints each set; `--signal` prints the band-passed
signal as CSV to lay over the video. Judge against the camera's counts and the sets Igor confirmed (076's
labels), fixture first, as generic-reps.md does. Every number above is a field of `WristRepCounter.Thresholds`,
so tuning changes no logic.

## Checked on synthetic motion

Steady reps, a two-push swing, rests between sets, given set times, a 2-rep set, a 40 s get-up, a weak off-hand
set, a gap, acceleration only, a damaged file, and the replay's text and CSV (`WristRepCounterTests`). With the
minimum gap off, the swing counted 24 instead of 12; with no weak-signal penalty, the off-hand set claimed 99%
confidence: both tests failed, so they bite.
