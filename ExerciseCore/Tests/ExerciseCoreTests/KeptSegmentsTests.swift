// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 020 (ea-c0b, review 2026-12-14 item 1b): when a paused or rotated set's segments cannot be joined, a copy of
//  every segment is kept, in order, in a folder of its own under Documents that nothing else in the app deletes.

import XCTest

@testable import ExerciseCore

final class KeptSegmentsTests: XCTestCase {
  private func temp() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
      "segments-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  /// Segments as the recorder leaves them: temp files with random names, each with its own bytes.
  private func segments(_ count: Int, in dir: URL) throws -> [URL] {
    try (1...count).map { n in
      let url = dir.appendingPathComponent("swing-recording-\(UUID().uuidString).mov")
      try Data("segment \(n)".utf8).write(to: url)
      return url
    }
  }

  func testTheFolderIsTheSetsOwnUnderDocuments() {
    let documents = URL(fileURLWithPath: "/var/mobile/Documents", isDirectory: true)
    XCTAssertEqual(
      KeptSegments.folder(documents: documents, id: "ABC").path, "/var/mobile/Documents/recordings-kept/ABC")
  }

  func testEverySegmentIsCopiedInOrderAndTheOriginalsStay() throws {
    let source = try temp()
    let originals = try segments(3, in: source)
    let folder = try temp().appendingPathComponent("recordings-kept/S1", isDirectory: true)

    let kept = try KeptSegments.keep(originals, in: folder)

    XCTAssertEqual(kept.map(\.lastPathComponent), ["segment-1.mov", "segment-2.mov", "segment-3.mov"])
    for (n, url) in kept.enumerated() {
      XCTAssertEqual(try String(contentsOf: url, encoding: .utf8), "segment \(n + 1)")
      XCTAssertTrue(FileManager.default.fileExists(atPath: originals[n].path), "the scratch file is still there")
    }
  }

  func testKeepingAgainNeverWritesOverWhatWasKept() throws {
    let folder = try temp().appendingPathComponent("recordings-kept/S1", isDirectory: true)
    let first = try KeptSegments.keep(try segments(2, in: try temp()), in: folder)
    let again = try KeptSegments.keep(try segments(1, in: try temp()), in: folder)
    XCTAssertEqual(try String(contentsOf: first[0], encoding: .utf8), "segment 1")
    XCTAssertFalse(first.contains(again[0]))
    XCTAssertEqual(try String(contentsOf: again[0], encoding: .utf8), "segment 1")
  }

  func testAFolderThatCannotBeMadeThrows() throws {
    let blocker = try temp().appendingPathComponent("recordings-kept")
    try Data().write(to: blocker)  // a file where the folder must go
    let originals = try segments(2, in: try temp())
    XCTAssertThrowsError(try KeptSegments.keep(originals, in: blocker.appendingPathComponent("S1")))
    XCTAssertTrue(originals.allSatisfy { FileManager.default.fileExists(atPath: $0.path) })
  }

  /// ea-w1p: a copy cut off part way (a kill, or a segment that would not copy) left the first of three segments in
  /// the kept folder. That is not a kept copy of the recording: the source must not be cleared on its word.
  func testACopyCutOffPartWayDoesNotCountAsKept() throws {
    let documents = try temp()
    let folder = KeptSegments.folder(documents: documents, id: "CUT")
    var originals = try segments(3, in: try temp())
    originals[1] = originals[1].deletingLastPathComponent().appendingPathComponent("gone.mov")  // will not copy
    XCTAssertThrowsError(try KeptSegments.keep(originals, in: folder))
    XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("segment-1.mov").path))
    XCTAssertFalse(KeptSegments.holdsSegments(documents: documents, id: "CUT"))

    // The next recovery copies them all: now they are kept.
    try KeptSegments.keep(try segments(3, in: try temp()), in: folder)
    XCTAssertTrue(KeptSegments.holdsSegments(documents: documents, id: "CUT"))
  }
}
