// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 070, step 4 (ea-6jm, review 2026-12-14 item 3): before the mirror writes a set's or a workout's row over
//  its delete marker in the iCloud container, it reads the marker. The row goes only when it was changed after the
//  delete (SyncMerge's rule); otherwise, or when the marker cannot be read yet, both stay for the read pass.

import XCTest

@testable import ExerciseCore

final class SyncTombstoneTests: XCTestCase {
  private let deletedAt = Date(timeIntervalSince1970: 1_800_000_000)

  private func folder() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
      "tombstone-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  /// The marker as SyncStore writes it: `{"deletedAt": <seconds since 1970>}`.
  private func stone(in dir: URL, name: String = "deleted.json", at date: Date) throws -> URL {
    let url = dir.appendingPathComponent(name)
    try Data("{\"deletedAt\":\(date.timeIntervalSince1970)}".utf8).write(to: url)
    return url
  }

  private func set(edited: Date?) -> RecentEntry {
    var entry = RecentEntry(
      id: "s1", analyzedAt: Date(timeIntervalSince1970: 1_700_000_000), recordedAt: nil, duration: 30, repCount: 10,
      bestScore: 80, source: .file(name: "clip.mov"), thumbnail: "thumbnail.jpg", exercise: .kettlebellSwing,
      originalName: nil)
    entry.editedAt = edited
    return entry
  }

  func testNoMarkerLetsTheRowGo() throws {
    let url = try folder().appendingPathComponent("deleted.json")
    XCTAssertEqual(SyncTombstone.check(url, rowWins: { _ in false }), .none)
  }

  func testAMarkerNewerThanTheSetsLastEditStands() throws {
    let url = try stone(in: try folder(), at: deletedAt)
    let untouched = set(edited: nil)
    let editedBefore = set(edited: deletedAt.addingTimeInterval(-60))
    XCTAssertEqual(SyncTombstone.check(url, rowWins: untouched.outlives(deletedAt:)), .deleteStands(deletedAt))
    XCTAssertEqual(SyncTombstone.check(url, rowWins: editedBefore.outlives(deletedAt:)), .deleteStands(deletedAt))
  }

  func testASetEditedAfterTheDeleteWins() throws {
    let url = try stone(in: try folder(), at: deletedAt)
    let editedAfter = set(edited: deletedAt.addingTimeInterval(60))
    XCTAssertEqual(SyncTombstone.check(url, rowWins: editedAfter.outlives(deletedAt:)), .rowWins)
  }

  func testAWorkoutChangedAtTheSameMomentAsItsDeleteLoses() throws {
    // SyncMerge: a workout tombstone wins when deletedAt >= changedAt, so the row must be strictly later.
    let url = try stone(in: try folder(), name: "W1.deleted.json", at: deletedAt)
    var workout = StoredWorkout(id: "W1", start: deletedAt.addingTimeInterval(-3600), end: deletedAt)
    XCTAssertEqual(SyncTombstone.check(url, rowWins: workout.outlives(deletedAt:)), .deleteStands(deletedAt))
    workout.modifiedAt = deletedAt.addingTimeInterval(1)
    XCTAssertEqual(SyncTombstone.check(url, rowWins: workout.outlives(deletedAt:)), .rowWins)
  }

  func testAMarkerThatCannotBeReadIsLeftForTheReadPass() throws {
    let dir = try folder()
    let garbled = dir.appendingPathComponent("deleted.json")
    try Data("{\"deleted".utf8).write(to: garbled)
    XCTAssertEqual(SyncTombstone.check(garbled, rowWins: { _ in true }), .unread)

    let failing = try stone(in: try folder(), at: deletedAt)
    struct Busy: Error {}
    XCTAssertEqual(SyncTombstone.check(failing, rowWins: { _ in true }, read: { _ in throw Busy() }), .unread)
  }

  func testAMarkerICloudHasNotBroughtDownYetIsUnread() throws {
    // iCloud keeps a file not yet downloaded as `.<name>.icloud` beside where it will be.
    let dir = try folder()
    let url = dir.appendingPathComponent("W1.deleted.json")
    XCTAssertEqual(SyncTombstone.placeholder(url), dir.appendingPathComponent(".W1.deleted.json.icloud"))
    try Data().write(to: SyncTombstone.placeholder(url))
    XCTAssertEqual(SyncTombstone.check(url, rowWins: { _ in true }), .unread)
  }
}
