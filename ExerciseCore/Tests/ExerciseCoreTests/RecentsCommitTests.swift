// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  ea-nbp (review 2026-12-14 item 6): a change that drops a set's files (delete, kept by hand, saved to Photos, an
//  undo's stash, another device's delete) writes the index first and removes the files only once the index that no
//  longer names them is on disk. When the index cannot be written, nothing is removed.

import XCTest

@testable import ExerciseCore

final class RecentsCommitTests: XCTestCase {
  private func root() throws -> URL {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(
      "recents-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    return root
  }

  private func entry(_ id: String) -> RecentEntry {
    RecentEntry(
      id: id, analyzedAt: Date(timeIntervalSince1970: 1_700_000_000), recordedAt: nil, duration: 30, repCount: 10,
      bestScore: 80, source: .file(name: "clip.mov"), thumbnail: "thumbnail.jpg", exercise: .kettlebellSwing,
      originalName: nil)
  }

  /// A set's folder with a clip and its analysis in it.
  private func folder(_ id: String, in root: URL) throws -> URL {
    let dir = root.appendingPathComponent(id, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    try Data("clip".utf8).write(to: dir.appendingPathComponent("clip.mov"))
    try Data("{}".utf8).write(to: dir.appendingPathComponent("analysis.json"))
    return dir
  }

  func testTheIndexIsWrittenThenTheFilesGo() throws {
    let root = try root()
    try RecentsIndex(entries: [entry("a"), entry("b")]).save(root: root)
    let gone = try folder("a", in: root)
    let kept = try folder("b", in: root)

    try RecentsIndex(entries: [entry("b")]).commit(root: root, removing: [gone])

    XCTAssertEqual(RecentsIndex.load(root: root).entries.map(\.id), ["b"])
    XCTAssertFalse(FileManager.default.fileExists(atPath: gone.path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: kept.path))
  }

  func testAnIndexThatCannotBeWrittenRemovesNothing() throws {
    let root = try root()
    let clip = try folder("a", in: root)
    // Only the index cannot be written (a folder, not empty, where it goes); the set's folder could be removed.
    let index = root.appendingPathComponent("index.json", isDirectory: true)
    try FileManager.default.createDirectory(at: index, withIntermediateDirectories: true)
    try Data().write(to: index.appendingPathComponent("blocker"))

    XCTAssertThrowsError(try RecentsIndex(entries: []).commit(root: root, removing: [clip]))

    XCTAssertTrue(FileManager.default.fileExists(atPath: clip.appendingPathComponent("clip.mov").path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: clip.appendingPathComponent("analysis.json").path))
  }

  /// A stash dropped by a write that failed, made again by a second trim before the next write works: the index
  /// names it, so it stays, and the undo still has its original.
  func testAQueuedStashTheIndexNamesAgainStays() throws {
    let root = try root()
    let dir = try folder("a", in: root)
    let stash = dir.appendingPathComponent("original.mov")
    try Data("original".utf8).write(to: stash)
    var trimmed = entry("a")
    trimmed.originalBackup = "original.mov"

    try RecentsIndex(entries: [trimmed]).commit(root: root, removing: [stash])

    XCTAssertTrue(FileManager.default.fileExists(atPath: stash.path))
  }

  /// A set deleted by a write that failed, brought back by sync before the next write works: its folder stays.
  func testAQueuedFolderOfASetListedAgainStays() throws {
    let root = try root()
    let dir = try folder("a", in: root)

    try RecentsIndex(entries: [entry("a")]).commit(root: root, removing: [dir])

    XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("clip.mov").path))
  }

  /// A clip moved to Photos: the set's folder stays, the in-app clip the index no longer names goes.
  func testAClipTheIndexNoLongerNamesGoesFromAListedFolder() throws {
    let root = try root()
    let dir = try folder("a", in: root)
    var inPhotos = entry("a")
    inPhotos.source = .photos(identifier: "asset")

    try RecentsIndex(entries: [inPhotos]).commit(root: root, removing: [dir.appendingPathComponent("clip.mov")])

    XCTAssertFalse(FileManager.default.fileExists(atPath: dir.appendingPathComponent("clip.mov").path))
    XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("analysis.json").path))
  }

  func testAFileAlreadyGoneIsNotAFailure() throws {
    let root = try root()
    let missing = root.appendingPathComponent("never", isDirectory: true)
    XCTAssertNoThrow(try RecentsIndex(entries: [entry("a")]).commit(root: root, removing: [missing]))
    XCTAssertEqual(RecentsIndex.load(root: root).entries.map(\.id), ["a"])
  }
}
