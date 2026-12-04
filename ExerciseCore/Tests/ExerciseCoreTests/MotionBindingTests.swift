// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-zib): a motion file no message linked names its workout by the start its header records; the phone
//  binds the id once, narrowly, and what still matches nothing shows as unlinked after 3 days.

import XCTest

@testable import ExerciseCore

final class MotionBindingTests: XCTestCase {
  private let m = String(repeating: "c", count: 32)
  private var root: URL!

  override func setUp() {
    root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: root) }

  private func row(_ id: String, start: Double, motion: String? = nil, device: String? = nil) -> StoredWorkout {
    var row = StoredWorkout(
      id: id, start: Date(timeIntervalSince1970: start), end: Date(timeIntervalSince1970: start + 3600))
    row.motionID = motion
    row.device = device
    return row
  }

  func testOneMatchBindsTheIDOnce() {
    var index = WorkoutIndex(workouts: [row("a", start: 1000.4), row("other", start: 9000)])
    XCTAssertEqual(index.bindMotion(m, start: 1000), .bound(workout: "a"))
    XCTAssertEqual(index.workouts[0].motionID, m)
    XCTAssertEqual(index.bindMotion(m, start: 1000), .owned(workout: "a"), "a second arrival finds it owned")
  }

  func testNoMatchBindsNothing() {
    var index = WorkoutIndex(workouts: [row("a", start: 1002)])
    XCTAssertEqual(index.bindMotion(m, start: 1000), .unmatched(considered: []))
    XCTAssertNil(index.workouts[0].motionID)
  }

  func testTwoMatchesBindNothing() {
    var index = WorkoutIndex(workouts: [row("a", start: 1000.2), row("b", start: 999.7)])
    XCTAssertEqual(index.bindMotion(m, start: 1000), .ambiguous(workouts: ["a", "b"]))
    XCTAssertEqual(index.workouts.compactMap(\.motionID), [])
  }

  func testAnotherDevicesWorkoutIsNeverBound() {
    var index = WorkoutIndex(workouts: [row("ipad", start: 1000, device: "ipad")])
    XCTAssertEqual(index.bindMotion(m, start: 1000), .unmatched(considered: []))
    XCTAssertNil(index.workouts[0].motionID)
  }

  func testAWorkoutWithOtherMotionIsNotTaken() {
    let other = String(repeating: "d", count: 32)
    var index = WorkoutIndex(workouts: [row("a", start: 1000, motion: other)])
    XCTAssertEqual(index.bindMotion(m, start: 1000), .unmatched(considered: ["a"]))
    XCTAssertEqual(index.workouts[0].ownedMotionIDs, [other])
  }

  func testABindSurvivesARelaunch() throws {
    var index = WorkoutIndex(workouts: [row("a", start: 1000)])
    XCTAssertFalse(WorkoutIndex.savesMotion(m, root: root))
    XCTAssertEqual(index.bindMotion(m, start: 1000), .bound(workout: "a"))
    try index.save(root: root)
    XCTAssertTrue(WorkoutIndex.savesMotion(m, root: root))
    var reloaded = WorkoutIndex.load(root: root)
    XCTAssertEqual(reloaded.bindMotion(m, start: 1000), .owned(workout: "a"))
  }

  // MARK: - Unlinked motion

  private func file(_ id: String, start: Double, age days: Double, now: Date, headerID: String? = nil) throws {
    let header = MotionLogHeader(
      workoutID: headerID ?? id, workoutStart: start, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")
    let url = root.appendingPathComponent(WorkoutMotionID.fileName(id))
    try MotionLog.headerBytes(header).write(to: url)
    try FileManager.default.setAttributes(
      [.modificationDate: now.addingTimeInterval(-days * 86_400)], ofItemAtPath: url.path)
  }

  func testOnlyFilesWithNoOwnerForThreeDaysAreUnlinked() throws {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    let (old, young, owned, gone) = (
      String(repeating: "1", count: 32), String(repeating: "2", count: 32), String(repeating: "3", count: 32),
      String(repeating: "4", count: 32)
    )
    try file(old, start: 1000, age: 4, now: now)
    try file(young, start: 2000, age: 1, now: now)
    try file(owned, start: 3000, age: 9, now: now)
    try file(gone, start: 4000, age: 9, now: now)
    let unlinked = WorkoutMotionStore.unlinked(
      root: root, now: now, isOwned: { $0 == owned }, isDeleted: { $0 == gone })
    XCTAssertEqual(unlinked.map(\.motionID), [old])
    XCTAssertEqual(unlinked.first?.workoutStart, 1000)
    XCTAssertGreaterThan(unlinked.first?.bytes ?? 0, 0)
  }

  /// A file whose header names another workout gives no start to bind by: its header is not its own.
  func testAHeaderNamingAnotherWorkoutGivesNoStart() throws {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    let other = String(repeating: "d", count: 32)
    try file(m, start: 1000, age: 4, now: now, headerID: other)
    let url = root.appendingPathComponent(WorkoutMotionID.fileName(m))
    XCTAssertEqual(WorkoutMotionStore.header(of: url)?.workoutID, other)
    let unlinked = WorkoutMotionStore.unlinked(root: root, now: now, isOwned: { _ in false }, isDeleted: { _ in false })
    XCTAssertEqual(unlinked.map(\.motionID), [m])
    XCTAssertNil(unlinked.first?.workoutStart)
  }

  /// Discard deletes the phone's copy and marks it deleted, so the watch's next send is confirmed and goes.
  func testDiscardedUnlinkedMotionIsConfirmedSoTheWatchLetsGo() throws {
    let now = Date(timeIntervalSince1970: 2_000_000_000)
    try file(m, start: 1000, age: 4, now: now)
    var deleted: Set<String> = []
    XCTAssertTrue(try WorkoutMotionStore.remove(id: m, root: root) { deleted.insert($0) })
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [])
    let sent = root.appendingPathComponent("incoming")
    try MotionLog.headerBytes(
      MotionLogHeader(workoutID: m, workoutStart: 1000, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")
    ).write(to: sent)
    let taken = try WorkoutMotionStore.take(
      sent, name: WorkoutMotionID.fileName(m), root: root, isDeleted: { deleted.contains($0) }, isSaved: { _ in false })
    XCTAssertTrue(taken.confirm)
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [], "a discarded motion is not kept again")
  }
}
