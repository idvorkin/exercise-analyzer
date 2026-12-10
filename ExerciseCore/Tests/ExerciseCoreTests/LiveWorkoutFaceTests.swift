// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  ea-6zv: a running cardio workout is cardio on the Live Activity, the Now bar and the wrist's Set by hand, not a
//  strength hour with "0 sets · 0 reps" (stories 058, 059, 064, 080).

import XCTest

@testable import ExerciseCore

final class LiveWorkoutFaceTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_000_000)
  private var setEnd: Date { start.addingTimeInterval(600) }

  func testOnlyStrengthTakesSetsAndNilIsStrength() {
    XCTAssertTrue(WorkoutKind.strength.takesSets)
    XCTAssertTrue(WorkoutKind.takesSets(nil))
    for kind in WorkoutKind.allCases where kind != .strength {
      XCTAssertFalse(kind.takesSets, "\(kind)")
      XCTAssertFalse(WorkoutKind.takesSets(kind), "\(kind)")
      XCTAssertFalse(LiveWorkoutFace(kind: kind).resting(lastEndedAt: setEnd), "\(kind)")
    }
  }

  func testStrengthIsWorkoutThenRestWithItsTally() {
    let face = LiveWorkoutFace(kind: nil)
    XCTAssertEqual(face, LiveWorkoutFace(kind: .strength))
    XCTAssertEqual(face.symbol, "figure.strengthtraining.traditional")
    XCTAssertEqual(face.title(lastEndedAt: nil), "Workout")
    XCTAssertEqual(face.title(lastEndedAt: setEnd), "Rest")
    XCTAssertFalse(face.resting(lastEndedAt: nil))
    XCTAssertTrue(face.resting(lastEndedAt: setEnd))
    XCTAssertEqual(face.mainClockStart(workoutStart: start, lastEndedAt: nil), start)
    XCTAssertEqual(face.mainClockStart(workoutStart: start, lastEndedAt: setEnd), setEnd)
    XCTAssertEqual(face.tally(sets: 0, reps: 0), "0 sets · 0 reps")
    XCTAssertEqual(face.tally(sets: 1, reps: 10), "1 set · 10 reps")
    XCTAssertEqual(face.setsLine(0), "0 sets")
    XCTAssertEqual(face.setsLine(6), "6 sets")
    XCTAssertEqual(
      face.accessibilityLabel(sets: 6, heartRate: 131), "Workout on the watch, 6 sets, heart rate 131")
  }

  func testEllipticalIsItsNameAndFigureNeverRestNoZeroSets() {
    let face = LiveWorkoutFace(kind: .elliptical)
    XCTAssertFalse(face.takesSets)
    XCTAssertEqual(face.symbol, "figure.elliptical")
    XCTAssertEqual(face.title(lastEndedAt: nil), "Elliptical")
    // A set recorded during it does not turn the clock into REST.
    XCTAssertEqual(face.title(lastEndedAt: setEnd), "Elliptical")
    XCTAssertFalse(face.resting(lastEndedAt: setEnd))
    XCTAssertEqual(face.mainClockStart(workoutStart: start, lastEndedAt: setEnd), start)
    XCTAssertNil(face.tally(sets: 0, reps: 0))
    XCTAssertNil(face.setsLine(0))
    XCTAssertEqual(face.accessibilityLabel(sets: 0, heartRate: 131), "Elliptical on the watch, heart rate 131")
    XCTAssertEqual(face.accessibilityLabel(sets: 0, heartRate: nil), "Elliptical on the watch, heart rate unknown")
  }

  func testASetRecordedDuringCardioStillCounts() {
    let face = LiveWorkoutFace(kind: .run)
    XCTAssertEqual(face.tally(sets: 1, reps: 8), "1 set · 8 reps")
    XCTAssertEqual(face.setsLine(1), "1 set")
    XCTAssertEqual(face.accessibilityLabel(sets: 1, heartRate: 140), "Run on the watch, 1 set, heart rate 140")
  }

  func testCardioGlanceFollowsPhoneSetCorrectionsAndDeletion() {
    let workout = StoredWorkout(start: start, end: setEnd)
    let recorded = RecentEntry(
      id: "swing", analyzedAt: setEnd, recordedAt: setEnd, duration: 30, repCount: 8, bestScore: nil,
      source: .file(name: "clip.mov"), thumbnail: nil, exercise: .kettlebellSwing, originalName: nil,
      clipStartedAt: setEnd.addingTimeInterval(-30))
    let earlier = HandSet(exercise: .pullUp, reps: 3, at: start.timeIntervalSince1970 - 60).entry
    var wire = WorkoutWire(startedAt: start.timeIntervalSince1970, sets: 1, reps: 8)
    wire.kind = .elliptical
    let wrist = WorkoutGlance(wire)

    let original = wrist.with(sets: [recorded, earlier], in: workout)
    XCTAssertEqual(original.face.tally(sets: original.sets, reps: original.reps), "1 set · 8 reps")

    let corrected = recorded.keptByHand(exercise: .kettlebellSwing, reps: 5)
    let edited = wrist.with(sets: [corrected, earlier], in: workout)
    XCTAssertEqual(edited.face.tally(sets: edited.sets, reps: edited.reps), "1 set · 5 reps")
    XCTAssertEqual(edited.exercises, [ExerciseTally(exercise: .kettlebellSwing, sets: 1, reps: 5)])
    XCTAssertEqual(edited.last?.reps, 5)
    XCTAssertTrue(WorkoutGlance.shouldShow(edited, over: original, shownAt: start, now: start))

    let deleted = wrist.with(sets: [earlier], in: workout)
    XCTAssertEqual(deleted.sets, 0)
    XCTAssertEqual(deleted.reps, 0)
    XCTAssertNil(deleted.face.tally(sets: deleted.sets, reps: deleted.reps))
    XCTAssertTrue(deleted.exercises.isEmpty)
    XCTAssertNil(deleted.last)
    XCTAssertTrue(WorkoutGlance.shouldShow(deleted, over: edited, shownAt: start, now: start))

    for kind: WorkoutKind? in [nil, .strength] {
      wire.kind = kind
      let strength = WorkoutGlance(wire).with(sets: [corrected], in: workout)
      XCTAssertEqual(strength.sets, 1)
      XCTAssertEqual(strength.reps, 8)
    }
  }

  func testTheWristAndJoinedTalliesExcludeFutureImports() throws {
    let prior = StoredWorkout(start: start.addingTimeInterval(-600), end: start.addingTimeInterval(-60))
    let priorSet = HandSet(id: "prior", exercise: .pullUp, reps: 3, at: prior.start.timeIntervalSince1970).entry
    let first = HandSet(id: "first", exercise: .kettlebellSwing, reps: 5, at: start.timeIntervalSince1970).entry
    let last = HandSet(id: "last", exercise: .pullUp, reps: 2, at: setEnd.timeIntervalSince1970).entry
    let tomorrow = start.addingTimeInterval(86_400)
    let imported = RecentEntry(
      id: "imported", analyzedAt: setEnd, recordedAt: tomorrow, duration: 30, repCount: 8, bestScore: nil,
      source: .photos(identifier: "clip"), thumbnail: nil, exercise: .kettlebellSwing, originalName: nil,
      clipStartedAt: tomorrow)
    let entries = [priorSet, first, last, imported]
    var live = WorkoutWire(startedAt: start.timeIntervalSince1970)
    live.kind = .elliptical

    let wrist = StoredWorkout(start: live.startDate, end: setEnd)
    let glance = WorkoutGlance(live).with(sets: entries, in: wrist)
    XCTAssertEqual(glance.face.tally(sets: glance.sets, reps: glance.reps), "2 sets · 7 reps")
    XCTAssertEqual(glance.exercises.map(\.reps), [5, 2])
    XCTAssertEqual(glance.last, LastSetTally(exercise: .pullUp, reps: 2, endedAt: setEnd))

    let joined = WorkoutIndex(workouts: [prior]).joining(live, now: setEnd).live
    let page = try XCTUnwrap(
      WorkoutIdentity(start: prior.start).resolve(live: joined, saved: [], now: setEnd))
    XCTAssertEqual(entries.filter(page.contains).map(\.id), ["prior", "first", "last"])
  }

  func testRawValueFromTheActivityAndUnknownIsStrength() {
    XCTAssertEqual(LiveWorkoutFace(raw: "elliptical").kind, .elliptical)
    XCTAssertEqual(LiveWorkoutFace(raw: nil).kind, .strength)
    XCTAssertEqual(LiveWorkoutFace(raw: "strength").kind, .strength)
    XCTAssertEqual(LiveWorkoutFace(raw: "a-kind-from-a-later-build").kind, .strength)
  }

  func testTheGlanceCarriesTheWiresKindAndRepaintsWhenItChanges() {
    var wire = WorkoutWire(startedAt: 0, heartRate: 128)
    XCTAssertEqual(WorkoutGlance(wire).face.kind, .strength)
    wire.kind = .elliptical
    let elliptical = WorkoutGlance(wire)
    XCTAssertEqual(elliptical.face.kind, .elliptical)
    // The phone's sets leave the type alone.
    XCTAssertEqual(elliptical.with(sets: [], in: StoredWorkout(start: start, end: setEnd)).kind, .elliptical)
    let strength = WorkoutGlance(heartRate: 128, sets: 0, reps: 0)
    XCTAssertTrue(WorkoutGlance.shouldShow(elliptical, over: strength, shownAt: start, now: start))
    XCTAssertFalse(WorkoutGlance.shouldShow(elliptical, over: elliptical, shownAt: start, now: start))
    // nil and strength are the same face, so no repaint.
    let explicit = WorkoutGlance(heartRate: 128, sets: 0, reps: 0, kind: .strength)
    XCTAssertFalse(WorkoutGlance.shouldShow(explicit, over: strength, shownAt: start, now: start))
  }
}
