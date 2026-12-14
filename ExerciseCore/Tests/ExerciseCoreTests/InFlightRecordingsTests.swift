// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 104 (ea-bqr): a recording is written into Documents/recordings-in-flight/<set id>/ while it happens. At
//  launch a folder whose set is in Workouts (or that holds nothing) is cleared, and any other is adopted as a set
//  marked "Recovered", which keeps its mark through a re-save and a sync merge.

import XCTest

@testable import ExerciseCore

final class InFlightRecordingsTests: XCTestCase {
  private func documents() throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(
      "documents-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir
  }

  /// A recording's folder with segments of the given sizes (0 = a writer that never got a frame).
  @discardableResult
  private func recording(_ id: String, in documents: URL, sizes: [Int]) throws -> URL {
    let folder = InFlightRecordings.folder(documents: documents, id: id)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    for (n, size) in sizes.enumerated() {
      try Data(repeating: 1, count: size).write(to: InFlightRecordings.segment(n + 1, in: folder))
    }
    return folder
  }

  func testWhereARecordingLivesWhileItHappens() {
    let documents = URL(fileURLWithPath: "/var/mobile/Documents", isDirectory: true)
    let folder = InFlightRecordings.folder(documents: documents, id: "S1")
    XCTAssertEqual(folder.path, "/var/mobile/Documents/recordings-in-flight/S1")
    XCTAssertEqual(InFlightRecordings.segment(3, in: folder).lastPathComponent, "segment-3.mov")
  }

  func testNothingInFlightIsNothingToDo() throws {
    XCTAssertEqual(InFlightRecordings.scan(documents: try documents(), saved: []), .init(adopt: [], clear: []))
  }

  func testASetSavedNormallyIsClearedNotAdopted() throws {
    let documents = try documents()
    let folder = try recording("SAVED", in: documents, sizes: [100])
    let scan = InFlightRecordings.scan(documents: documents, saved: ["SAVED"])
    XCTAssertEqual(scan.adopt, [])
    XCTAssertEqual(scan.clear.map(\.standardizedFileURL), [folder.standardizedFileURL])
  }

  func testACutOffRecordingIsAdoptedWithItsSegmentsInOrder() throws {
    let documents = try documents()
    // Eleven segments: segment-10 and segment-11 come after segment-9, not after segment-1.
    let folder = try recording("CUT", in: documents, sizes: Array(repeating: 10, count: 11))
    let scan = InFlightRecordings.scan(documents: documents, saved: ["OTHER"])
    XCTAssertEqual(scan.clear, [])
    XCTAssertEqual(scan.adopt.map(\.id), ["CUT"])
    XCTAssertEqual(
      scan.adopt.first?.segments.map(\.lastPathComponent), (1...11).map { "segment-\($0).mov" })
    XCTAssertEqual(scan.adopt.first?.folder.standardizedFileURL, folder.standardizedFileURL)
  }

  func testEmptySegmentsAreNotARecording() throws {
    let documents = try documents()
    // A cancel before the first frame, or the next segment's writer that never started.
    let empty = try recording("EMPTY", in: documents, sizes: [0])
    try recording("TAIL", in: documents, sizes: [50, 0])
    let scan = InFlightRecordings.scan(documents: documents, saved: [])
    XCTAssertEqual(scan.clear.map(\.standardizedFileURL), [empty.standardizedFileURL])
    XCTAssertEqual(scan.adopt.map(\.id), ["TAIL"])
    XCTAssertEqual(scan.adopt.first?.segments.map(\.lastPathComponent), ["segment-1.mov"])
  }

  func testAnAdoptionThatFailedIsFoundAgainAndOnceSavedIsCleared() throws {
    let documents = try documents()
    try recording("CUT", in: documents, sizes: [10, 10])
    // First launch: the save failed, so the set is not in Workouts and nothing was cleared.
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []).adopt.map(\.id), ["CUT"])
    // Next launch: still there, adopted again.
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []).adopt.map(\.id), ["CUT"])
    // Saved, then killed before the folder went: cleared, not a second set.
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: ["CUT"]).adopt, [])
  }

  func testAFolderHoldingTheOnlyCopiesOfAFailedKeepIsNeverClearedButAdoptedWhileUnsaved() throws {
    let documents = try documents()
    // Story 020's copy to recordings-kept failed, so these segments exist nowhere else.
    let saved = try recording("SAVED", in: documents, sizes: [10, 10])
    let cut = try recording("CUT", in: documents, sizes: [10, 10])
    let empty = try recording("EMPTY", in: documents, sizes: [0])
    for folder in [saved, cut, empty] {
      XCTAssertFalse(InFlightRecordings.holdsOnlyCopies(folder))
      try Data().write(to: folder.appendingPathComponent("keep-failed"))
      XCTAssertTrue(InFlightRecordings.holdsOnlyCopies(folder))
    }
    let scan = InFlightRecordings.scan(documents: documents, saved: ["SAVED"])
    XCTAssertEqual(scan.clear, [], "a marked folder is never cleared, saved or not")
    // Its set's save failed too: the next launch still tries to recover it.
    XCTAssertEqual(scan.adopt.map(\.id), ["CUT"])
    XCTAssertEqual(
      scan.adopt.first?.segments.map(\.lastPathComponent), ["segment-1.mov", "segment-2.mov"])
  }

  func testADeletedSetTakesItsFolderButTheOnlyCopiesMoveToTheKeptFolder() throws {
    let documents = try documents()
    let plain = try recording("PLAIN", in: documents, sizes: [10])
    XCTAssertEqual(
      InFlightRecordings.foldersToRemove(forDeleted: "PLAIN", documents: documents).map(\.standardizedFileURL),
      [plain.standardizedFileURL])

    // Story 020's copy failed and the lifter deleted the set: nothing is removed, and no launch brings it back.
    let marked = try recording("MARKED", in: documents, sizes: [10, 10])
    try Data().write(to: marked.appendingPathComponent("keep-failed"))
    XCTAssertEqual(InFlightRecordings.foldersToRemove(forDeleted: "MARKED", documents: documents), [])
    XCTAssertFalse(FileManager.default.fileExists(atPath: marked.path))
    let moved = KeptSegments.folder(documents: documents, id: "MARKED").appendingPathComponent("in-flight")
    for n in 1...2 {
      XCTAssertTrue(FileManager.default.fileExists(atPath: InFlightRecordings.segment(n, in: moved).path))
    }
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []).adopt.map(\.id), ["PLAIN"])
  }

  func testARecoveryThatKeptItsSegmentsBeforeIsSeen() throws {
    let documents = try documents()
    XCTAssertFalse(KeptSegments.holdsSegments(documents: documents, id: "CUT"))
    let segments = try recording("CUT", in: documents, sizes: [10, 10])
    try KeptSegments.keep(
      [InFlightRecordings.segment(1, in: segments), InFlightRecordings.segment(2, in: segments)],
      in: KeptSegments.folder(documents: documents, id: "CUT"))
    XCTAssertTrue(KeptSegments.holdsSegments(documents: documents, id: "CUT"))
    XCTAssertFalse(KeptSegments.holdsSegments(documents: documents, id: "OTHER"))
  }

  func testTwoRecordingsOfTheSameLengthStayTwoSets() throws {
    // Every recording's first segment is segment-1.mov in its own folder; equal lengths must not make them one clip.
    let root = try documents().appendingPathComponent("recents", isDirectory: true)
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    var index = RecentsIndex(entries: [])
    for id in ["SET-A", "SET-B"] {
      let save = RecentSave.recording(
        id: id, clipFile: URL(fileURLWithPath: "/docs/recordings-in-flight/\(id)/segment-1.mov"),
        recordedAt: Date(timeIntervalSince1970: 0), duration: 30, live: AnalysisPipeline(exercise: .kettlebellSwing),
        clipStartedAt: nil)
      XCTAssertEqual(save.originalName, "\(id).mov")
      index = try RecentsSave.save(
        root: root, index: index, id: id, source: save.source, originalName: save.originalName,
        duration: save.duration,
        makeEntry: { save.row(over: $0, analyzedAt: Date(timeIntervalSince1970: 1), newClip: true) },
        writeFiles: { _ in })
    }
    XCTAssertEqual(Set(index.entries.map(\.id)), ["SET-A", "SET-B"])
  }

  // MARK: - the "Recovered" mark

  private func recovered() -> RecentSave {
    var save = RecentSave.recording(
      id: "CUT", clipFile: URL(fileURLWithPath: "/tmp/segment-1.mov"), recordedAt: Date(timeIntervalSince1970: 0),
      duration: 30, live: AnalysisPipeline(exercise: .kettlebellSwing), clipStartedAt: nil)
    save.recovered = true
    return save
  }

  func testARecoveredSetIsMarkedAndKeepsItsMarkThroughALaterSave() {
    let row = recovered().row(over: nil, analyzedAt: Date(timeIntervalSince1970: 10), newClip: true)
    XCTAssertEqual(row.recovered, true)
    // Its re-analysis or a trim saves the same set again, without knowing it was recovered.
    let pass = RecentSave.recording(
      id: "CUT", clipFile: URL(fileURLWithPath: "/tmp/clip.mov"), recordedAt: Date(timeIntervalSince1970: 0),
      duration: 25, live: AnalysisPipeline(exercise: .kettlebellSwing), clipStartedAt: nil)
    XCTAssertEqual(pass.row(over: row, analyzedAt: Date(timeIntervalSince1970: 20), newClip: false).recovered, true)
    XCTAssertNil(pass.row(over: nil, analyzedAt: Date(timeIntervalSince1970: 20), newClip: true).recovered)
  }

  func testTheMarkSurvivesANewerRowFromABuildThatDoesNotKnowIt() {
    var mine = recovered().row(over: nil, analyzedAt: Date(timeIntervalSince1970: 10), newClip: true)
    mine.device = "phone"
    var theirs = mine
    theirs.recovered = nil  // an older build rewrote the row and dropped the field
    theirs.device = "ipad"
    theirs.modifiedAt = Date(timeIntervalSince1970: 99)
    theirs.repCount = 12
    let merged = mine.merged(remote: theirs, me: "phone")
    XCTAssertEqual(merged?.repCount, 12, "their newer row wins")
    XCTAssertEqual(merged?.recovered, true, "and the mark stays")
  }
}
