// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-8ct): a motion link the phone could not save is kept apart and put back at the next launch, so the
//  workout that owns the motion still deletes it.

import XCTest

@testable import ExerciseCore

final class MotionLinkRecoveryTests: XCTestCase {
  private var root: URL!

  override func setUp() {
    root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: root) }

  private func workout(_ id: String, motion: String? = nil, device: String? = nil) -> StoredWorkout {
    var workout = StoredWorkout(
      id: id, start: Date(timeIntervalSince1970: 1000), end: Date(timeIntervalSince1970: 2000))
    workout.motionID = motion
    workout.device = device
    return workout
  }

  /// The save failed, the app restarted: the list on disk has no link, the kept link puts it back.
  func testALinkKeptApartIsPutBackAfterARestart() throws {
    try WorkoutIndex(workouts: [workout("a", motion: "ma")]).save(root: root)
    var links = PendingMotionLinks()
    links.add(motion: "mb", owner: "a")
    try links.save(root: root)

    var index = WorkoutIndex.load(root: root)
    var loaded = PendingMotionLinks.load(root: root)
    XCTAssertEqual(loaded.links, ["mb": "a"])
    let applied = index.apply(&loaded)
    XCTAssertEqual(applied, ["mb"])
    XCTAssertEqual(loaded.links, [:])
    XCTAssertEqual(Set(index.ownMotionIDs(of: ["a"])), ["ma", "mb"])
  }

  func testALinkWhoseWorkoutIsMissingWaitsAndTakesNoOther() {
    var index = WorkoutIndex(workouts: [workout("b", motion: "mb"), workout("c", device: "ipad")])
    var links = PendingMotionLinks()
    links.add(motion: "mx", owner: "gone")
    links.add(motion: "my", owner: "c")
    XCTAssertEqual(index.apply(&links), [])
    XCTAssertEqual(links.links, ["mx": "gone", "my": "c"])
    XCTAssertEqual(index.ownMotionIDs(of: ["b", "c"]), ["mb"])
  }

  func testPuttingALinkBackTwiceChangesNothing() {
    var index = WorkoutIndex(workouts: [workout("a", motion: "ma")])
    var links = PendingMotionLinks()
    links.add(motion: "ma", owner: "a")
    links.add(motion: "mb", owner: "a")
    XCTAssertEqual(Set(index.apply(&links)), ["ma", "mb"])
    let once = index
    links.add(motion: "mb", owner: "a")
    _ = index.apply(&links)
    XCTAssertEqual(index, once)
    XCTAssertEqual(index.workouts[0].ownedMotionIDs, ["ma", "mb"])
  }

  /// A kept link m→a, then a later save keeps a with m and Trim end drops a: b owns m, so after a relaunch nothing
  /// waits and m stays with b.
  func testALinkWhoseMotionATrimMovedDoesNotWait() throws {
    let a = workout("a", motion: "ma")
    var first = workout("b", motion: "mb")
    first.end = Date(timeIntervalSince1970: 1500)
    var second = a
    second.start = Date(timeIntervalSince1970: 1550)
    var index = WorkoutIndex(workouts: [first, second])
    let line = try XCTUnwrap(index.sessions().first { $0.id == "b" || $0.id == "a" })
    index.trimEnd(line, to: Date(timeIntervalSince1970: 1520), now: Date(timeIntervalSince1970: 3000))
    XCTAssertEqual(index.workouts.map(\.id), ["b"])
    try index.save(root: root)
    var links = PendingMotionLinks()
    links.add(motion: "ma", owner: "a")
    try links.save(root: root)

    var loaded = WorkoutIndex.load(root: root)
    var pending = PendingMotionLinks.load(root: root)
    _ = loaded.apply(&pending)
    XCTAssertEqual(pending.links, [:])
    XCTAssertEqual(Set(loaded.ownMotionIDs(of: ["b"])), ["ma", "mb"])
  }

  func testNoWaitingLinksLeavesNoFile() throws {
    var links = PendingMotionLinks()
    links.add(motion: "m", owner: "a")
    try links.save(root: root)
    links.links = [:]
    try links.save(root: root)
    let file = root.appendingPathComponent(PendingMotionLinks.fileName)
    XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    XCTAssertEqual(PendingMotionLinks.load(root: root).links, [:])
  }
}
