// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-d1m): the deletion record decides. A kept link to a deleted motion never comes back at launch, and
//  a deleted motion's file left behind is removed then.

import XCTest

@testable import ExerciseCore

final class MotionDeleteLinkTests: XCTestCase {
  private let m = String(repeating: "f", count: 32)
  private let n = String(repeating: "9", count: 32)
  private var root: URL!

  override func setUp() {
    root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: root) }

  /// The link file still names a deleted motion (its rewrite failed on a full disk): launch drops it as deleted.
  func testALinkToADeletedMotionIsDroppedNotWaiting() {
    var index = WorkoutIndex(workouts: [])
    var links = PendingMotionLinks(links: [m: "gone", n: "gone"])
    let recovery = index.recover(&links, isDeleted: { $0 == self.m })
    XCTAssertEqual(recovery.deleted, [m])
    XCTAssertEqual(recovery.waiting, [n: "gone"])
    XCTAssertFalse(recovery.needsListWrite)
    XCTAssertTrue(recovery.needsLinksWrite)
    XCTAssertEqual(links.links, [n: "gone"])
  }

  /// Even when its workout is still in the list, a deleted motion is not put back on it.
  func testADeletedMotionIsNeverPutBack() {
    var index = WorkoutIndex(workouts: [
      StoredWorkout(id: "a", start: Date(timeIntervalSince1970: 1000), end: Date(timeIntervalSince1970: 2000))
    ])
    var links = PendingMotionLinks(links: [m: "a"])
    let recovery = index.recover(&links, isDeleted: { $0 == self.m })
    XCTAssertEqual(recovery.deleted, [m])
    XCTAssertEqual(recovery.attached, [:])
    XCTAssertEqual(index.workouts[0].ownedMotionIDs, [])
  }

  /// A deleted motion's files left behind are removed; anyone else's stay.
  func testLaunchRemovesFilesOfDeletedMotion() throws {
    for name in [WorkoutMotionID.fileName(m), WorkoutMotionID.fileName(n)] {
      try Data(count: 10).write(to: root.appendingPathComponent(name))
    }
    let part = WorkoutMotionID.fileName(m).replacingOccurrences(of: ".eamotion", with: "-2.eamotion")
    try Data(count: 10).write(to: root.appendingPathComponent(part))
    let result = WorkoutMotionStore.removeDeleted(root: root, isDeleted: { $0 == self.m })
    XCTAssertEqual(result.removed, [m])
    XCTAssertEqual(result.left, [])
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [WorkoutMotionID.fileName(n)])
  }

  /// One part of a deleted motion goes and another cannot: the motion is named as left, not as removed.
  func testADeletedMotionWithAPartLeftIsNotNamedRemoved() throws {
    let first = WorkoutMotionID.fileName(m)
    try Data(count: 10).write(to: root.appendingPathComponent(first))
    let stuck = root.appendingPathComponent(first.replacingOccurrences(of: ".eamotion", with: "-2.eamotion"))
    try FileManager.default.createDirectory(at: stuck, withIntermediateDirectories: true)
    try Data(count: 10).write(to: stuck.appendingPathComponent("inside"))
    try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: stuck.path)
    defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: stuck.path) }
    let result = WorkoutMotionStore.removeDeleted(root: root, isDeleted: { $0 == self.m })
    XCTAssertEqual(result.removed, [])
    XCTAssertEqual(result.left, [m])
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [stuck.lastPathComponent])
  }
}
