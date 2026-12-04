// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-ozd): launch recovery says exactly what it did with each kept link, and rewrites the workout list
//  only when a link was put back.

import XCTest

@testable import ExerciseCore

final class MotionLinkLaunchTests: XCTestCase {
  private func row(_ id: String, motion: String? = nil, device: String? = nil) -> StoredWorkout {
    var row = StoredWorkout(id: id, start: Date(timeIntervalSince1970: 1000), end: Date(timeIntervalSince1970: 2000))
    row.motionID = motion
    row.device = device
    return row
  }

  /// A trim moved the motion to "b": the kept link to "a" is dropped, counted as already owned, and no list write.
  func testALinkWhoseMotionIsAlreadyOwnedNeedsNoListWrite() {
    var index = WorkoutIndex(workouts: [row("b", motion: "m")])
    let before = index
    var links = PendingMotionLinks(links: ["m": "a"])
    let recovery = index.recover(&links)
    XCTAssertEqual(recovery.alreadyOwned, ["m"])
    XCTAssertEqual(recovery.attached, [:])
    XCTAssertEqual(recovery.waiting, [:])
    XCTAssertFalse(recovery.needsListWrite)
    XCTAssertTrue(recovery.needsLinksWrite)
    XCTAssertEqual(index, before)
    XCTAssertEqual(links.links, [:])
  }

  func testALinkPutBackNeedsAListWrite() {
    var index = WorkoutIndex(workouts: [row("a")])
    var links = PendingMotionLinks(links: ["m": "a"])
    let recovery = index.recover(&links)
    XCTAssertEqual(recovery.attached, ["m": "a"])
    XCTAssertTrue(recovery.needsListWrite)
    XCTAssertEqual(index.workouts[0].ownedMotionIDs, ["m"])
  }

  /// Only waiting links: nothing to write at all, so the log must not claim a save.
  func testOnlyWaitingLinksWriteNothing() {
    var index = WorkoutIndex(workouts: [row("ipad", device: "ipad")])
    var links = PendingMotionLinks(links: ["m": "gone", "n": "ipad"])
    let recovery = index.recover(&links)
    XCTAssertEqual(recovery.waiting, ["m": "gone", "n": "ipad"])
    XCTAssertFalse(recovery.needsListWrite)
    XCTAssertFalse(recovery.needsLinksWrite)
    XCTAssertEqual(links.links, ["m": "gone", "n": "ipad"])
  }

  /// The list could not be saved: links put back go back to waiting-to-save, not to "waiting for a workout", and an
  /// already-owned link stays dropped, since the list on disk already names its owner.
  func testAFailedListSaveKeepsAttachedLinksAsUnsaved() {
    var index = WorkoutIndex(workouts: [row("a"), row("b", motion: "o")])
    var links = PendingMotionLinks(links: ["m": "a", "o": "x", "w": "gone"])
    var recovery = index.recover(&links)
    recovery.listSaveFailed(keeping: &links)
    XCTAssertEqual(recovery.unsaved, ["m": "a"])
    XCTAssertEqual(recovery.attached, [:])
    XCTAssertEqual(recovery.waiting, ["w": "gone"])
    XCTAssertEqual(recovery.alreadyOwned, ["o"])
    XCTAssertEqual(links.links, ["m": "a", "w": "gone"])
  }
}
