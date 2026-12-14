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
    XCTAssertEqual(
      scan.clear.map(\.standardizedFileURL), [empty.standardizedFileURL],
      "a marked folder with segments is never cleared, saved or not; one that holds nothing has nothing to protect")
    // Its set's save failed too: the next launch still tries to recover it.
    XCTAssertEqual(scan.adopt.map(\.id), ["CUT"])
    XCTAssertEqual(
      scan.adopt.first?.segments.map(\.lastPathComponent), ["segment-1.mov", "segment-2.mov"])
  }

  func testADeletedSetTakesItsFolderButTheOnlyCopiesMoveToTheKeptFolder() throws {
    let documents = try documents()
    let plain = try recording("PLAIN", in: documents, sizes: [10])
    let other = try recording("OTHER", in: documents, sizes: [10])
    XCTAssertNil(InFlightRecordings.retire(deleted: "PLAIN", documents: documents))
    XCTAssertFalse(FileManager.default.fileExists(atPath: plain.path))
    XCTAssertNil(InFlightRecordings.retire(deleted: "NONE", documents: documents), "no folder: nothing to do")

    // Story 020's copy failed and the lifter deleted the set: nothing is removed, and no launch brings it back.
    let marked = try recording("MARKED", in: documents, sizes: [10, 10])
    try Data().write(to: marked.appendingPathComponent("keep-failed"))
    XCTAssertNil(InFlightRecordings.retire(deleted: "MARKED", documents: documents))
    XCTAssertFalse(FileManager.default.fileExists(atPath: marked.path))
    let moved = KeptSegments.folder(documents: documents, id: "MARKED").appendingPathComponent("in-flight")
    for n in 1...2 {
      XCTAssertTrue(FileManager.default.fileExists(atPath: InFlightRecordings.segment(n, in: moved).path))
    }
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []).adopt.map(\.folder), [other])
  }

  func testADeleteKilledAfterTheListWasWrittenDoesNotBringTheSetBack() throws {
    // ea-nvv: the deletion's step before the list is written has run, and the app was killed before anything after.
    let documents = try documents()
    try recording("PLAIN", in: documents, sizes: [10, 10])
    InFlightRecordings.retire(deleted: "PLAIN", documents: documents)
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []).adopt, [])
  }

  func testAFolderLeftUnderADeletedMarkIsClearedNotAdopted() throws {
    // ea-nvv: the folder could not be removed after its deleted mark was written.
    let documents = try documents()
    let left = try recording("LEFT", in: documents, sizes: [10, 10])
    try Data().write(to: InFlightRecordings.deletedMarker(in: left))
    let scan = InFlightRecordings.scan(documents: documents, saved: [])
    XCTAssertEqual(scan.adopt, [])
    XCTAssertEqual(scan.clear.map(\.standardizedFileURL), [left.standardizedFileURL])
    // A set brought back by sync since keeps its row's rule: saved wins.
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: ["LEFT"]).archive, [])
  }

  func testAFolderLeftUnderItsDeletedNameIsNeverAdopted() throws {
    // ea-nvv: killed after the rename, before the removal or the move; nothing in the folder says deleted.
    let documents = try documents()
    let plain = InFlightRecordings.deletedFolder(documents: documents, id: "PLAIN")
    let marked = InFlightRecordings.deletedFolder(documents: documents, id: "MARKED")
    for folder in [plain, marked] {
      try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      try Data(repeating: 1, count: 10).write(to: InFlightRecordings.segment(1, in: folder))
    }
    try Data().write(to: InFlightRecordings.keepFailedMarker(in: marked))
    let scan = InFlightRecordings.scan(documents: documents, saved: [])
    XCTAssertEqual(scan.adopt, [])
    XCTAssertEqual(scan.clear.map(\.standardizedFileURL), [plain.standardizedFileURL])
    XCTAssertEqual(scan.archive, ["MARKED"])
    try InFlightRecordings.archive(id: "MARKED", documents: documents)
    let moved = KeptSegments.folder(documents: documents, id: "MARKED").appendingPathComponent("in-flight")
    XCTAssertTrue(FileManager.default.fileExists(atPath: InFlightRecordings.segment(1, in: moved).path))
    XCTAssertFalse(FileManager.default.fileExists(atPath: marked.path))
  }

  func testWhenTheRenameFailsTheDeletedMarkStandsInForIt() throws {
    // ea-nvv: something already holds the deleted name, so the folder is marked in place instead.
    let documents = try documents()
    let folder = try recording("PLAIN", in: documents, sizes: [10])
    try FileManager.default.createDirectory(
      at: InFlightRecordings.deletedFolder(documents: documents, id: "PLAIN"), withIntermediateDirectories: true)
    try Data().write(
      to: InFlightRecordings.deletedFolder(documents: documents, id: "PLAIN").appendingPathComponent("segment-1.mov"))
    XCTAssertNil(InFlightRecordings.retire(deleted: "PLAIN", documents: documents))
    XCTAssertFalse(FileManager.default.fileExists(atPath: folder.path))
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []).adopt, [])
  }

  func testAFailedArchiveMoveDoesNotBringTheSetBackNorLoseItsSegments() throws {
    // ea-nvv: the phone refused the move to the kept folder (here a file stands where the folder must go).
    let documents = try documents()
    let marked = try recording("MARKED", in: documents, sizes: [10, 10])
    try Data().write(to: marked.appendingPathComponent("keep-failed"))
    let kept = documents.appendingPathComponent("recordings-kept")
    try Data().write(to: kept)
    XCTAssertNotNil(InFlightRecordings.retire(deleted: "MARKED", documents: documents), "the failure is reported")
    XCTAssertFalse(FileManager.default.fileExists(atPath: marked.path), "renamed out of recovery")
    let renamed = InFlightRecordings.deletedFolder(documents: documents, id: "MARKED")
    let scan = InFlightRecordings.scan(documents: documents, saved: [])
    XCTAssertEqual(scan.adopt, [], "a deleted set never comes back")
    XCTAssertEqual(scan.clear, [], "the only copies are never cleared")
    XCTAssertEqual(scan.archive, ["MARKED"], "the next launch tries the move again")
    for n in 1...2 {
      XCTAssertTrue(FileManager.default.fileExists(atPath: InFlightRecordings.segment(n, in: renamed).path))
    }
    // The phone has room again: the launch's retry moves them.
    try FileManager.default.removeItem(at: kept)
    try InFlightRecordings.archive(id: "MARKED", documents: documents)
    let moved = KeptSegments.folder(documents: documents, id: "MARKED").appendingPathComponent("in-flight")
    XCTAssertTrue(FileManager.default.fileExists(atPath: InFlightRecordings.segment(2, in: moved).path))
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: []), .init(adopt: [], clear: []))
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

  /// ea-w1p: a recording's folder is marked as holding the only copies from the moment it is made, so no mark has to
  /// be written later on a full phone; it is released once its set is saved and its segments are safe elsewhere.
  func testARecordingsFolderIsMarkedFromTheStartAndReleasedOnlyOnceSafe() throws {
    let documents = try documents()
    let folder = try InFlightRecordings.begin(id: "REC", documents: documents)
    XCTAssertEqual(
      folder.standardizedFileURL, InFlightRecordings.folder(documents: documents, id: "REC").standardizedFileURL)
    XCTAssertTrue(InFlightRecordings.holdsOnlyCopies(folder))
    try Data(repeating: 1, count: 10).write(to: InFlightRecordings.segment(1, in: folder))
    try Data(repeating: 1, count: 10).write(to: InFlightRecordings.segment(2, in: folder))
    // Saved, then killed before anything else: a launch never clears a marked folder.
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: ["REC"]).clear, [])
    InFlightRecordings.release(folder)
    XCTAssertFalse(InFlightRecordings.holdsOnlyCopies(folder))
    XCTAssertEqual(InFlightRecordings.scan(documents: documents, saved: ["REC"]).clear.count, 1)
  }

  func testARecordingKilledBeforeItsFirstFrameIsClearedThoughMarked() throws {
    let documents = try documents()
    let folder = try InFlightRecordings.begin(id: "KILLED", documents: documents)
    try Data().write(to: InFlightRecordings.segment(1, in: folder))
    let scan = InFlightRecordings.scan(documents: documents, saved: [])
    XCTAssertEqual(scan.adopt, [])
    XCTAssertEqual(scan.clear.map(\.standardizedFileURL), [folder.standardizedFileURL])
  }

  func testSegmentsAreSafeElsewhereOnlyWhenJoinedSingleOrCompletelyKept() {
    XCTAssertTrue(InFlightRecordings.segmentsSafe(count: 1, joined: false, keptComplete: false))
    XCTAssertTrue(InFlightRecordings.segmentsSafe(count: 3, joined: true, keptComplete: false))
    XCTAssertTrue(InFlightRecordings.segmentsSafe(count: 3, joined: false, keptComplete: true))
    XCTAssertFalse(InFlightRecordings.segmentsSafe(count: 3, joined: false, keptComplete: false))
  }

  /// ea-w1p: the player shows a failed join's last segment straight from the recording's folder; deleting the set
  /// or the recording must leave that file to the folder's own rules.
  func testAFileInARecordingsFolderIsKnownAsOne() throws {
    let documents = try documents()
    let folder = InFlightRecordings.folder(documents: documents, id: "REC")
    XCTAssertTrue(InFlightRecordings.contains(InFlightRecordings.segment(3, in: folder), documents: documents))
    XCTAssertFalse(
      InFlightRecordings.contains(documents.appendingPathComponent("recents/REC/clip.mov"), documents: documents))
    XCTAssertFalse(
      InFlightRecordings.contains(
        FileManager.default.temporaryDirectory.appendingPathComponent("swing-recording-1.mov"), documents: documents))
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

  /// ea-35g: a kill before a segment's first fragment leaves a file with bytes but no playable frame. The recovered
  /// clip comes only from the segments that play, and the folder is left (it is not safe) when one was left out.
  func testARecoveredClipComesOnlyFromSegmentsThatPlay() {
    let s = (1...3).map { URL(fileURLWithPath: "/docs/recordings-in-flight/R/segment-\($0).mov") }
    typealias Plan = InFlightRecordings.RecoveryPlan
    XCTAssertEqual(InFlightRecordings.recoveryPlan(segments: s, playable: Set(s)), Plan.join(s))
    XCTAssertEqual(InFlightRecordings.recoveryPlan(segments: s, playable: [s[0], s[1]]), Plan.join([s[0], s[1]]))
    XCTAssertEqual(InFlightRecordings.recoveryPlan(segments: s, playable: [s[0]]), Plan.single(s[0]))
    XCTAssertEqual(InFlightRecordings.recoveryPlan(segments: [s[0]], playable: [s[0]]), Plan.single(s[0]))
    XCTAssertEqual(InFlightRecordings.recoveryPlan(segments: s, playable: []), Plan.unplayable)
    // A failed join falls back to the last segment that plays, not the last one written.
    XCTAssertEqual(Plan.join([s[0], s[1]]).fallback, s[1])
    // Only a clip of every segment lets the folder go.
    XCTAssertTrue(Plan.join(s).coversAll(of: s))
    XCTAssertFalse(Plan.join([s[0], s[1]]).coversAll(of: s))
    XCTAssertFalse(Plan.single(s[0]).coversAll(of: s))
    XCTAssertTrue(Plan.single(s[0]).coversAll(of: [s[0]]))
  }
}
