// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  The workout rows the phone keeps for story 048 (#82): the index round-trips, a day finds its workouts, and
//  a set's time says whether it belongs to a workout.

import XCTest

@testable import ExerciseCore

final class WorkoutTests: XCTestCase {
  func testMatchingEndingInABatchWinsOverLaterStatus() {
    var ending = WorkoutWire(startedAt: 1001, sets: 7, ending: true)
    ending.motionID = "recorded-motion"
    let status = WorkoutWire(startedAt: 1001, sets: 6)
    let unrelated = WorkoutWire(startedAt: 1003, ending: true, discarded: true)

    let received = WorkoutWire.latest(in: [ending, status, unrelated], matching: 1000)
    XCTAssertEqual(received?.ending, true)
    XCTAssertEqual(received?.discarded, false)
    XCTAssertEqual(received?.motionID, "recorded-motion")
    XCTAssertEqual(received?.sets, 7)
    XCTAssertEqual(WorkoutWire.latest(in: [unrelated, status], matching: 1000), status)
    XCTAssertNil(WorkoutWire.latest(in: [unrelated], matching: 1000))
  }

  func testMatchingDiscardInABatchWinsOverEarlierEnd() {
    let ending = WorkoutWire(startedAt: 1000, ending: true)
    let discard = WorkoutWire(startedAt: 1000, ending: true, discarded: true)
    let status = WorkoutWire(startedAt: 1000)
    XCTAssertEqual(WorkoutWire.latest(in: [ending, discard, status], matching: 1000), discard)
  }

  /// A fixed zone: the dates below are the same instants on every machine.
  private let calendar: Calendar = {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = .gmt
    return c
  }()

  /// #165: the chart's axis is time into the workout.
  func testTheChartAxisCountsFromTheWorkoutsStart() {
    // A 48-minute workout: ticks every 15 min.
    XCTAssertEqual(ElapsedAxis.ticks(window: 0...2880), [0, 900, 1800, 2700])
    XCTAssertEqual(
      ElapsedAxis.ticks(window: 0...2880).map { ElapsedAxis.label($0, fine: false) },
      ["0", "15 min", "30 min", "45 min"])
    // Zoomed to 90 s starting 12 min in: ticks every 30 s, labelled with seconds.
    let zoomed = ElapsedAxis.ticks(window: 720...810)
    XCTAssertEqual(zoomed, [720, 750, 780, 810])
    XCTAssertTrue(ElapsedAxis.isFine(zoomed))
    XCTAssertEqual(zoomed.map { ElapsedAxis.label($0, fine: true) }, ["12:00", "12:30", "13:00", "13:30"])
    // A long workout reads in hours.
    XCTAssertEqual(ElapsedAxis.label(4500, fine: false), "1 h 15 min")
    XCTAssertEqual(ElapsedAxis.label(3600, fine: false), "1 h")
    XCTAssertFalse(ElapsedAxis.isFine(ElapsedAxis.ticks(window: 0...2880)))
    // A workout left running for two days still gets about four ticks, on whole hours.
    let long = ElapsedAxis.ticks(window: 0...158_400)
    XCTAssertLessThanOrEqual(long.count, 5)
    XCTAssertTrue(long.allSatisfy { $0.truncatingRemainder(dividingBy: 3600) == 0 })
  }

  /// #161: the Live Activity takes a new set or rep at once, heart rate only every 30 s, nothing unchanged.
  func testTheGlanceFollowsSetsAtOnceAndHeartRateEveryThirtySeconds() {
    let t0 = Date(timeIntervalSince1970: 1000)
    let shown = WorkoutGlance(heartRate: 120, sets: 6, reps: 47)
    XCTAssertTrue(WorkoutGlance.shouldShow(shown, over: nil, shownAt: t0, now: t0))
    XCTAssertFalse(WorkoutGlance.shouldShow(shown, over: shown, shownAt: t0, now: t0.addingTimeInterval(300)))
    let beat = WorkoutGlance(heartRate: 131, sets: 6, reps: 47)
    XCTAssertFalse(WorkoutGlance.shouldShow(beat, over: shown, shownAt: t0, now: t0.addingTimeInterval(29)))
    XCTAssertTrue(WorkoutGlance.shouldShow(beat, over: shown, shownAt: t0, now: t0.addingTimeInterval(30)))
    let set = WorkoutGlance(heartRate: 131, sets: 7, reps: 55)
    XCTAssertTrue(WorkoutGlance.shouldShow(set, over: shown, shownAt: t0, now: t0.addingTimeInterval(1)))
    XCTAssertEqual(
      WorkoutGlance(WorkoutWire(startedAt: 0, heartRate: 99, sets: 2, reps: 17)),
      WorkoutGlance(heartRate: 99, sets: 2, reps: 17))
  }

  /// #181, #182: the Live Activity's reps by exercise in the order first done, and the last set, whose recording's
  /// end starts the rest clock; sets from before the workout stay out, and a new set shows at once.
  func testTheGlanceCountsTheWorkoutsSetsByExerciseAndKnowsTheLast() {
    let start = Date(timeIntervalSince1970: 10_000)
    let workout = StoredWorkout(start: start, end: start.addingTimeInterval(720))
    func set(
      _ id: String, _ kind: ExerciseKind, reps: Int, at offset: TimeInterval, length: TimeInterval = 30
    ) -> RecentEntry {
      let begin = start.addingTimeInterval(offset)
      return RecentEntry(
        id: id, analyzedAt: begin.addingTimeInterval(length + 5), recordedAt: begin.addingTimeInterval(length),
        duration: length, repCount: reps, bestScore: 80, source: .file(name: "clip.mov"), thumbnail: nil,
        exercise: kind, originalName: nil, clipStartedAt: begin)
    }
    let sets = [
      set("before", .pullUp, reps: 5, at: -600),
      set("s1", .kettlebellSwing, reps: 10, at: 60),
      set("g1", .turkishGetUp, reps: 2, at: 300, length: 120),
      set("s2", .kettlebellSwing, reps: 12, at: 600),
    ]
    let glance = WorkoutGlance(heartRate: 140, sets: 3, reps: 24).with(sets: sets, in: workout)
    XCTAssertEqual(
      glance.exercises,
      [
        ExerciseTally(exercise: .kettlebellSwing, sets: 2, reps: 22),
        ExerciseTally(exercise: .turkishGetUp, sets: 1, reps: 2),
      ])
    XCTAssertEqual(
      glance.last, LastSetTally(exercise: .kettlebellSwing, reps: 12, endedAt: start.addingTimeInterval(630)))
    let typed = HandSet(exercise: .pullUp, reps: 8, at: start.addingTimeInterval(700).timeIntervalSince1970).entry
    let next = glance.with(sets: sets + [typed], in: workout)
    XCTAssertEqual(next.last?.endedAt, start.addingTimeInterval(700))
    XCTAssertTrue(WorkoutGlance.shouldShow(next, over: glance, shownAt: start, now: start.addingTimeInterval(1)))
    XCTAssertTrue(WorkoutGlance(heartRate: 140, sets: 3, reps: 24).with(sets: [], in: workout).exercises.isEmpty)
  }

  /// Rest starts when Done stopped the recording, not where the kept clip ends (Codex's review of PR #187): a
  /// trim keeps less than was recorded, and a paused set has no first frame, so its clip span is the stop plus
  /// its length, in the future.
  func testRestStartsWhenTheRecordingStoppedWhateverTheClipKept() {
    let start = Date(timeIntervalSince1970: 1_000)
    let stopped = start.addingTimeInterval(160)
    let workout = StoredWorkout(start: start, end: stopped)
    func recorded(clipStartedAt: Date?) -> RecentEntry {
      RecentEntry(
        id: "r", analyzedAt: stopped.addingTimeInterval(5), recordedAt: stopped, duration: 30, repCount: 10,
        bestScore: 80, source: .photos(identifier: "p"), thumbnail: nil, exercise: .kettlebellSwing,
        originalName: nil, clipStartedAt: clipStartedAt)
    }
    let glance = WorkoutGlance(heartRate: 140, sets: 1, reps: 10)
    let trimmed = recorded(clipStartedAt: start.addingTimeInterval(110))  // kept 1110–1140 of 1100–1160
    XCTAssertEqual(glance.with(sets: [trimmed], in: workout).last?.endedAt, stopped)
    let paused = recorded(clipStartedAt: nil)
    XCTAssertEqual(glance.with(sets: [paused], in: workout).last?.endedAt, stopped)
  }

  /// The wrist's Retry rides the workout's wire (#189): an old watch app's wire has no such key and asks nothing.
  func testAWireFromAnOldWatchAsksForNoStatus() throws {
    let old = #"{"startedAt":1000,"sets":2,"reps":17,"ending":false,"discarded":false}"#
    XCTAssertNil(try JSONDecoder().decode(WorkoutWire.self, from: Data(old.utf8)).wantsStatus)
    var asking = WorkoutWire(startedAt: 1000)
    asking.wantsStatus = true
    let data = try JSONEncoder().encode(asking)
    XCTAssertEqual(try JSONDecoder().decode(WorkoutWire.self, from: data).wantsStatus, true)
  }

  private func date(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
    guard let date = calendar.date(from: DateComponents(year: 2026, month: 9, day: day, hour: hour, minute: minute))
    else { preconditionFailure("September 2026 in UTC always makes a date; the test's own components are wrong") }
    return date
  }

  func testIndexRoundTripsThroughItsFile() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    XCTAssertEqual(WorkoutIndex.load(root: root), WorkoutIndex())  // no file yet reads as empty
    let index = WorkoutIndex(workouts: [
      StoredWorkout(
        id: "a", start: date(16, 9, 2), end: date(16, 10), heartRateAverage: 128, heartRateMax: 156, sets: 6, reps: 47)
    ])
    try index.save(root: root)
    XCTAssertEqual(WorkoutIndex.load(root: root), index)
  }

  /// A row this build cannot read is dropped, not the whole list, and the file as found is kept beside it.
  func testABadWorkoutRowIsDroppedNotTheList() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: root) }
    try WorkoutIndex(workouts: [
      StoredWorkout(id: "a", start: date(16, 9), end: date(16, 10)),
      StoredWorkout(id: "b", start: date(16, 17), end: date(16, 18)),
    ]).save(root: root)
    let url = root.appendingPathComponent(WorkoutIndex.fileName)
    var file = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
    var rows = try XCTUnwrap(file["workouts"] as? [[String: Any]])
    rows[1]["start"] = "yesterday"
    file["workouts"] = rows
    try JSONSerialization.data(withJSONObject: file).write(to: url)
    let loaded = WorkoutIndex.load(root: root)
    XCTAssertEqual(loaded.workouts.map(\.id), ["a"])
    guard case .droppedRows(1, let kept)? = loaded.damage else {
      return XCTFail("damage: \(String(describing: loaded.damage))")
    }
    XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent(kept).path))
    // A save after the load writes what decoded; the copy still has both rows.
    try loaded.save(root: root)
    XCTAssertEqual(WorkoutIndex.load(root: root).workouts.map(\.id), ["a"])
    XCTAssertNil(WorkoutIndex.load(root: root).damage)
  }

  /// #169: a workout wholly inside another (two watch sessions overlapping) and one sharing a start are one
  /// session, which ends at the latest end and counts every set.
  func testOverlappingWorkoutsAreOneSession() {
    let index = WorkoutIndex(workouts: [
      StoredWorkout(id: "outer", start: date(16, 9), end: date(16, 10), sets: 4, reps: 32),
      StoredWorkout(id: "inner", start: date(16, 9, 20), end: date(16, 9, 30), sets: 1, reps: 8),
      StoredWorkout(id: "twin", start: date(16, 9), end: date(16, 9, 5), sets: 1, reps: 5),
    ])
    let sessions = index.sessions()
    XCTAssertEqual(sessions.count, 1)
    XCTAssertEqual(sessions[0].start, date(16, 9))
    XCTAssertEqual(sessions[0].end, date(16, 10))
    XCTAssertEqual(sessions[0].sets, 6)
    XCTAssertEqual(sessions[0].reps, 45)
    XCTAssertNil(sessions[0].heartRateAverage)
  }

  /// #169: workouts under 30 minutes apart are one session; a longer gap starts a new one.
  func testWorkoutsUnderHalfAnHourApartAreOneSession() {
    let index = WorkoutIndex(workouts: [
      StoredWorkout(
        id: "b", start: date(16, 7, 48), end: date(16, 7, 50), heartRateAverage: 150, heartRateMax: 170, sets: 1,
        reps: 8),
      StoredWorkout(
        id: "a", start: date(16, 7, 0), end: date(16, 7, 30), heartRateAverage: 120, heartRateMax: 150, sets: 4,
        reps: 30),
      StoredWorkout(id: "c", start: date(16, 7, 51), end: date(16, 7, 54), sets: 1, reps: 5),
      StoredWorkout(id: "evening", start: date(16, 18), end: date(16, 19), sets: 2, reps: 20),
    ])
    let sessions = index.sessions()
    XCTAssertEqual(sessions.map(\.id), ["a", "evening"])
    let morning = sessions[0]
    XCTAssertEqual(morning.start, date(16, 7, 0))
    XCTAssertEqual(morning.end, date(16, 7, 54))
    XCTAssertEqual(morning.sets, 6)
    XCTAssertEqual(morning.reps, 43)
    XCTAssertEqual(morning.heartRateMax, 170)
    // 30 min at 120 and 2 min at 150, weighted by time; c has no heart rate and does not count.
    XCTAssertEqual(morning.heartRateAverage, 122)
    XCTAssertEqual(sessions[1], index.workouts[3])
    // Exactly 30 minutes apart is two sessions.
    let apart = WorkoutIndex(workouts: [
      StoredWorkout(id: "x", start: date(16, 9), end: date(16, 9, 30)),
      StoredWorkout(id: "y", start: date(16, 10), end: date(16, 10, 5)),
    ])
    XCTAssertEqual(apart.sessions().map(\.id), ["x", "y"])
  }

  /// #333: an elliptical workout travels the wire and the row; rows and wires from before #333 read as strength;
  /// a merged line is elliptical only when every part was.
  func testEllipticalTravelsAndOldRowsAreStrength() throws {
    var wire = WorkoutWire(startedAt: 1_000)
    wire.kind = .elliptical
    XCTAssertEqual(try JSONDecoder().decode(WorkoutWire.self, from: JSONEncoder().encode(wire)).kind, .elliptical)
    let oldWire = Data(#"{"startedAt":1000,"sets":0,"reps":0,"ending":false,"discarded":false}"#.utf8)
    XCTAssertNil(try JSONDecoder().decode(WorkoutWire.self, from: oldWire).kind)
    let oldRow = Data(#"{"id":"a","start":0,"end":600,"sets":1,"reps":5}"#.utf8)
    XCTAssertNil(try JSONDecoder().decode(StoredWorkout.self, from: oldRow).kind)

    var cardio = StoredWorkout(id: "e", start: date(16, 7, 0), end: date(16, 7, 20))
    cardio.kind = .elliptical
    var more = StoredWorkout(id: "f", start: date(16, 7, 25), end: date(16, 7, 40))
    more.kind = .elliptical
    let lifting = StoredWorkout(id: "g", start: date(16, 7, 45), end: date(16, 8, 30), sets: 4, reps: 30)
    XCTAssertEqual(WorkoutIndex(workouts: [cardio, more]).sessions().map(\.kind), [.elliptical])
    XCTAssertEqual(WorkoutIndex(workouts: [cardio, more, lifting]).sessions().map(\.kind), [nil])
    XCTAssertEqual(WorkoutIndex(workouts: [cardio]).sessions().map(\.kind), [.elliptical])
  }

  /// #339: a run then a row is no one kind; two runs are a run. Every kind maps to its own Health activity type
  /// and back, and an activity this app never records maps to none.
  func testOtherKindsMergeOnlyWithTheirOwnAndRoundTripHealth() {
    var run = StoredWorkout(id: "r", start: date(16, 7, 0), end: date(16, 7, 20))
    run.kind = .run
    var again = StoredWorkout(id: "s", start: date(16, 7, 25), end: date(16, 7, 40))
    again.kind = .run
    var row = StoredWorkout(id: "w", start: date(16, 7, 25), end: date(16, 7, 40))
    row.kind = .row
    XCTAssertEqual(WorkoutIndex(workouts: [run, again]).sessions().map(\.kind), [.run])
    XCTAssertEqual(WorkoutIndex(workouts: [run, row]).sessions().map(\.kind), [nil])

    XCTAssertEqual(Set(WorkoutKind.allCases.map(\.healthActivity)).count, WorkoutKind.allCases.count)
    for kind in WorkoutKind.allCases { XCTAssertEqual(WorkoutKind(healthActivity: kind.healthActivity), kind) }
    XCTAssertNil(WorkoutKind(healthActivity: 46))  // swimming
    XCTAssertEqual(WorkoutKind.other.first, .elliptical)
    XCTAssertFalse(WorkoutKind.other.contains(.strength))
  }

  /// 078 (#331): trimming a merged line ends the part running past the new end there and drops parts after it.
  func testTrimEndEndsThePartAcrossItAndDropsTheOnesAfter() {
    var index = WorkoutIndex(workouts: [
      StoredWorkout(id: "a", start: date(16, 7, 0), end: date(16, 7, 30)),
      StoredWorkout(id: "b", start: date(16, 7, 40), end: date(16, 9, 0)),
      StoredWorkout(id: "c", start: date(16, 9, 10), end: date(16, 11, 30)),
      StoredWorkout(id: "evening", start: date(16, 18), end: date(16, 19)),
    ])
    let morning = index.sessions()[0]
    XCTAssertEqual(morning.end, date(16, 11, 30))
    let now = date(16, 20)
    let result = index.trimEnd(morning, to: date(16, 8, 15), now: now)
    XCTAssertEqual(result.trimmed.map(\.id), ["b"])
    XCTAssertEqual(result.removed.map(\.id), ["c"])
    XCTAssertEqual(index.workouts.map(\.id), ["a", "b", "evening"])
    XCTAssertEqual(index.workouts[1].end, date(16, 8, 15))
    XCTAssertEqual(index.workouts[1].modifiedAt, now)
    XCTAssertEqual(index.sessions()[0].end, date(16, 8, 15))
    // An end outside the line changes nothing.
    let unchanged = index
    XCTAssertTrue(index.trimEnd(index.sessions()[0], to: date(16, 6), now: now).trimmed.isEmpty)
    XCTAssertTrue(index.trimEnd(index.sessions()[0], to: date(16, 9), now: now).trimmed.isEmpty)
    XCTAssertEqual(index, unchanged)
  }

  /// #346: Undo trim gives the line back its first end, as one row, and stops short of the workout after it.
  func testUndoTrimRunsTheLineOnToItsFirstEnd() {
    var index = WorkoutIndex(workouts: [
      StoredWorkout(id: "a", start: date(16, 7, 0), end: date(16, 7, 30)),
      StoredWorkout(id: "b", start: date(16, 7, 40), end: date(16, 9, 0)),
      StoredWorkout(id: "c", start: date(16, 9, 10), end: date(16, 11, 30)),
      StoredWorkout(id: "evening", start: date(16, 18), end: date(16, 19)),
    ])
    let now = date(16, 20)
    XCTAssertNil(index.untrimmedEnd(of: index.sessions()[0]))
    index.trimEnd(index.sessions()[0], to: date(16, 10), now: now)
    index.trimEnd(index.sessions()[0], to: date(16, 8, 15), now: now)
    let trimmed = index.sessions()[0]
    // Twice trimmed, the first trim's end; kept on the part ending the line only.
    XCTAssertEqual(index.untrimmedEnd(of: trimmed), date(16, 11, 30))
    XCTAssertEqual(index.workouts.map(\.untrimmedEnd), [nil, date(16, 11, 30), nil])
    XCTAssertEqual(index.extendEnd(trimmed, to: date(16, 11, 30), now: now)?.id, "b")
    XCTAssertEqual(index.sessions()[0].end, date(16, 11, 30))
    XCTAssertNil(index.untrimmedEnd(of: index.sessions()[0]))
    XCTAssertTrue(index.workouts.allSatisfy { $0.untrimmedEnd == nil })
    // A workout recorded inside the time given back stays its own line: a merge gap short of it.
    XCTAssertEqual(index.extendEnd(index.sessions()[0], to: date(16, 19, 30), now: now)?.end, date(16, 17, 30))
    XCTAssertEqual(index.sessions().map(\.end), [date(16, 17, 30), date(16, 19)])
    // Nothing to give back is no change.
    let unchanged = index
    XCTAssertNil(index.extendEnd(index.sessions()[0], to: date(16, 9), now: now))
    XCTAssertEqual(index, unchanged)
  }

  /// 065: deleting a merged line deletes every workout inside it and nothing outside it.
  func testDeletingASessionRemovesEveryWorkoutInIt() {
    var index = WorkoutIndex(workouts: [
      StoredWorkout(id: "a", start: date(16, 7, 0), end: date(16, 7, 30)),
      StoredWorkout(id: "b", start: date(16, 7, 48), end: date(16, 7, 50)),
      StoredWorkout(id: "evening", start: date(16, 18), end: date(16, 19)),
    ])
    let morning = index.sessions()[0]
    XCTAssertEqual(index.parts(of: morning).map(\.id), ["a", "b"])
    XCTAssertEqual(index.removeSession(morning).map(\.id), ["a", "b"])
    XCTAssertEqual(index.workouts.map(\.id), ["evening"])
    XCTAssertEqual(index.sessions().map(\.id), ["evening"])
  }

  /// #169: a page opened on a workout that then merged into a session (the live one saved within 30 minutes of the
  /// last) finds the session.
  func testAPageFindsTheSessionItsWorkoutMergedInto() {
    let session = StoredWorkout(id: "a", start: date(16, 7, 0), end: date(16, 7, 54))
    XCTAssertEqual(
      WorkoutIdentity(start: date(16, 7, 48)).resolve(live: nil, saved: [session], now: date(16, 8)), session)
    XCTAssertEqual(
      WorkoutIdentity(start: date(16, 7, 0)).resolve(live: nil, saved: [session], now: date(16, 8)), session)
    XCTAssertNil(WorkoutIdentity(start: date(16, 8, 30)).resolve(live: nil, saved: [session], now: date(16, 9)))
  }

  func testASetBelongsToTheWorkoutThatCoversItsTime() {
    let workout = StoredWorkout(start: date(16, 9, 2), end: date(16, 10))
    XCTAssertTrue(workout.contains(date(16, 9, 18)))
    XCTAssertFalse(workout.contains(date(16, 10, 5)))
    XCTAssertEqual(workout.duration, 58 * 60)
  }

  /// #201: a row whose end is before its start (a skewed clock, a damaged file) covers nothing, and asking does not
  /// trap the way building `start...end` does.
  func testAnInvertedWorkoutCoversNothing() {
    let workout = StoredWorkout(start: date(16, 10), end: date(16, 9, 2))
    XCTAssertFalse(workout.contains(date(16, 9, 18)))
    XCTAssertFalse(workout.contains(date(16, 10)))
    XCTAssertFalse(workout.contains(date(16, 9, 2)))
  }

  func testWireDecodesWithoutTheOptionalHeartRate() throws {
    let data = Data(#"{"startedAt":1789000000,"sets":0,"reps":0,"ending":false,"discarded":false}"#.utf8)
    let wire = try JSONDecoder().decode(WorkoutWire.self, from: data)
    XCTAssertNil(wire.heartRate)
    XCTAssertEqual(wire.startDate, Date(timeIntervalSince1970: 1_789_000_000))
  }
}
