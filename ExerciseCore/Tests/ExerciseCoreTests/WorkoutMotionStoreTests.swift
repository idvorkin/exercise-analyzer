// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-w8o): a motion file is kept once, whole or damaged, confirmed by its exact bytes, found by its
//  workout's id through a restart, and deleted only with its own workout.

import XCTest

@testable import ExerciseCore

final class WorkoutMotionStoreTests: XCTestCase {
  private var folder: URL!
  private var root: URL { folder.appendingPathComponent("phone") }
  private let a = String(repeating: "a", count: 32)
  private let b = String(repeating: "b", count: 32)

  override func setUpWithError() throws {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: folder)
  }

  private func name(_ id: String) -> String { WorkoutMotionID.fileName(id) }

  private func header(_ id: String, start: Double = 1000) -> MotionLogHeader {
    MotionLogHeader(
      workoutID: id, workoutStart: start, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")
  }

  private func batch(_ second: Int) -> MotionBatch {
    MotionBatch(stream: .accelerometer, times: [Int64(second) * 1_000_000], values: [1, 2, Int32(second)])
  }

  private func motion(_ id: String, seconds: Int) throws -> Data {
    try (0..<seconds).reduce(try MotionLog.headerBytes(header(id))) { try $0 + MotionLog.record(batch(1000 + $1)) }
  }

  private func take(
    _ data: Data, as name: String, deleted: Set<String> = [], saved: (String) -> Bool = { _ in true }
  ) throws -> WorkoutMotionStore.Taken {
    let url = folder.appendingPathComponent(UUID().uuidString)
    try data.write(to: url)
    return try WorkoutMotionStore.take(url, name: name, root: root, isDeleted: deleted.contains, isSaved: saved)
  }

  private func held(_ name: String) throws -> Data { try Data(contentsOf: root.appendingPathComponent(name)) }

  func testAWholeFileIsKeptAndConfirmed() throws {
    let data = try motion(a, seconds: 3)
    let taken = try take(data, as: name(a))
    XCTAssertEqual(try held(name(a)), data)
    XCTAssertFalse(taken.damaged)
    XCTAssertTrue(taken.receipt.covers(data, name: name(a)))
    XCTAssertEqual(WorkoutMotionReceipt(userInfo: taken.receipt.userInfo), taken.receipt)
    XCTAssertEqual(WorkoutMotionStore.totalBytes(root: root), data.count)
  }

  func testTheSameFileTwiceIsOneCopyConfirmedAgain() throws {
    let data = try motion(a, seconds: 3)
    XCTAssertEqual(try take(data, as: name(a)), try take(data, as: name(a)))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(a)])
  }

  /// Refused, a damaged file would stay on the watch and be sent again for ever.
  func testADamagedFileIsKeptAsItCameAndConfirmed() throws {
    let whole = try motion(a, seconds: 3)
    var bent = whole
    bent[bent.count - 1] ^= 0xFF
    for (index, data) in [whole.dropLast(2), bent, Data("not motion".utf8), Data()].map({ Data($0) }).enumerated() {
      let id = String(repeating: "\(index)", count: 32)
      let taken = try take(data, as: name(id))
      XCTAssertTrue(taken.damaged)
      XCTAssertEqual(try held(name(id)), data)
      XCTAssertTrue(taken.receipt.covers(data, name: name(id)))
    }
  }

  func testALongerFileReplacesItsOwnBeginningAndNeverTheOtherWay() throws {
    let short = try motion(a, seconds: 2)
    let long = try motion(a, seconds: 5)
    _ = try take(short, as: name(a))
    _ = try take(long, as: name(a))
    let again = try take(short, as: name(a))
    XCTAssertEqual(try held(name(a)), long)
    XCTAssertTrue(again.receipt.covers(short, name: name(a)))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(a)])
  }

  /// Neither copy begins with the other, so neither may be lost.
  func testACopyThatDiffersIsKeptBesideTheFirst() throws {
    let first = try motion(a, seconds: 3)
    var other = try motion(a, seconds: 5)
    other[first.count - 1] ^= 0xFF
    _ = try take(first, as: name(a))
    let taken = try take(other, as: name(a))
    _ = try take(other, as: name(a))
    XCTAssertEqual(try held(name(a)), first)
    XCTAssertTrue(taken.receipt.covers(other, name: name(a)))
    let names = WorkoutMotionStore.names(root: root)
    XCTAssertEqual(names.count, 2)
    XCTAssertEqual(Set(try names.map { try held($0) }), [first, other])
  }

  /// The watch wrote more after the phone confirmed: that confirmation is not for the longer file.
  func testAReceiptCoversOnlyTheBytesItNames() throws {
    let receipt = WorkoutMotionReceipt(name: name(a), data: try motion(a, seconds: 2))
    XCTAssertFalse(receipt.covers(try motion(a, seconds: 3), name: name(a)))
    XCTAssertFalse(receipt.covers(try motion(a, seconds: 2), name: name(b)))
  }

  func testANameThatIsNotAMotionFileIsRefused() throws {
    let data = try motion(a, seconds: 1)
    for bad in [
      "../\(name(a))", "workout-.eamotion", "workout-1.eamotion", "workout-\(a)/2.eamotion", "motion-1.json", "",
    ] {
      XCTAssertThrowsError(try take(data, as: bad), bad)
    }
  }

  /// The watch must be told to let go, and the phone must not bring a deleted workout's motion back.
  func testALateFileOfADeletedWorkoutIsConfirmedAndNotKept() throws {
    let data = try motion(a, seconds: 2)
    var deleted = Set<String>()
    let second = name(a).replacingOccurrences(of: ".eamotion", with: "-2.eamotion")
    XCTAssertFalse(try WorkoutMotionStore.remove(id: a, root: root) { deleted.insert($0) })
    _ = try take(motion(b, seconds: 2), as: name(b), deleted: deleted)
    for file in [name(a), second] {
      let taken = try take(data, as: file, deleted: deleted)
      XCTAssertTrue(taken.receipt.covers(data, name: file))
    }
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(b)])
  }

  /// A workout the phone simply has not heard of yet is not a deleted one.
  func testAnUnknownWorkoutsFileIsKept() throws {
    _ = try take(motion(b, seconds: 2), as: name(b), deleted: [a])
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(b)])
  }

  func testDeletingAWorkoutDeletesAllItsMotionAndNoOthers() throws {
    let second = name(a).replacingOccurrences(of: ".eamotion", with: "-2.eamotion")
    for file in [name(a), second, name(b)] { _ = try take(motion(a, seconds: 1), as: file) }
    XCTAssertTrue(try WorkoutMotionStore.remove(id: a, root: root))
    XCTAssertFalse(try WorkoutMotionStore.remove(id: a, root: root))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(b)])
  }

  // MARK: - A link saved nowhere (ea-8ct)

  /// The phone never confirms what is not saved (Larry, 2026-12-04): a file is kept with no receipt until
  /// workouts.json or motion-links.json on disk links its motion, and a relaunch that lost the link confirms nothing.
  /// A deleted workout's file is confirmed whatever the link.
  func testNoReceiptUntilTheLinkIsSavedOnDisk() throws {
    let documents = folder.appendingPathComponent("documents")
    try FileManager.default.createDirectory(at: documents, withIntermediateDirectories: true)
    let data = try motion(a, seconds: 3)
    let file = name(a)
    let send = {
      try self.take(data, as: file, saved: { WorkoutIndex.savesMotion($0, root: documents) })
    }
    var row = StoredWorkout(id: "w", start: Date(timeIntervalSince1970: 1000), end: Date(timeIntervalSince1970: 2000))
    var memory = WorkoutIndex(workouts: [row])
    memory.workouts[0].motionID = a
    XCTAssertFalse(try send().confirm)
    XCTAssertEqual(try held(file), data)

    try WorkoutIndex(workouts: [row]).save(root: documents)
    XCTAssertFalse(try send().confirm, "relaunched with a list that never got the link")

    var links = PendingMotionLinks()
    links.add(motion: a, owner: "w")
    try links.save(root: documents)
    XCTAssertTrue(try send().confirm)

    try PendingMotionLinks().save(root: documents)
    XCTAssertFalse(try send().confirm)
    try memory.save(root: documents)
    XCTAssertTrue(try send().confirm)

    row.device = "ipad"
    row.motionID = b
    try WorkoutIndex(workouts: [row]).save(root: documents)
    XCTAssertFalse(WorkoutIndex.savesMotion(b, root: documents), "another device's row is not this phone's link")
    XCTAssertTrue(
      try take(
        try motion(b, seconds: 1), as: name(b), deleted: [b], saved: { WorkoutIndex.savesMotion($0, root: documents) }
      ).confirm)
  }

  // MARK: - The watch's cap

  func testTheCapIs500MB() { XCTAssertEqual(WorkoutMotionStore.heldCap, 500_000_000) }

  /// Past the cap a new recording does not start, nothing held is deleted, and a confirmation brings it back under.
  /// Resuming the recording kept from before a restart goes on; a recovery with none kept is a new one and obeys it.
  func testHeldMotionPastTheCapStopsANewRecordingUntilConfirmed() throws {
    let watch = folder.appendingPathComponent("watch")
    try FileManager.default.createDirectory(at: watch, withIntermediateDirectories: true)
    try Data(count: 600).write(to: watch.appendingPathComponent(name(a)))
    XCTAssertTrue(WorkoutMotionStore.mayStart(kept: nil, root: watch, cap: 1000))
    try Data(count: 400).write(to: watch.appendingPathComponent(name(b)))
    XCTAssertFalse(WorkoutMotionStore.mayStart(kept: nil, root: watch, cap: 1000))
    XCTAssertFalse(WorkoutMotionStore.mayStart(kept: "../x", root: watch, cap: 1000))
    XCTAssertTrue(WorkoutMotionStore.mayStart(kept: a, root: watch, cap: 1000))
    XCTAssertEqual(WorkoutMotionStore.names(root: watch), [name(a), name(b)])
    try FileManager.default.removeItem(at: watch.appendingPathComponent(name(a)))
    XCTAssertTrue(WorkoutMotionStore.mayStart(kept: nil, root: watch, cap: 1000))
  }

  /// A kept id whose recording never wrote a file is no recording to resume: past the cap, it records none (ea-s4c).
  func testAKeptIDWithNoFileObeysTheCap() throws {
    let watch = folder.appendingPathComponent("watch-kept")
    try FileManager.default.createDirectory(at: watch, withIntermediateDirectories: true)
    try Data(count: 1200).write(to: watch.appendingPathComponent(name(a)))
    XCTAssertTrue(WorkoutMotionStore.mayStart(kept: a, root: watch, cap: 1000), "its own file: it resumes")
    XCTAssertFalse(WorkoutMotionStore.mayStart(kept: b, root: watch, cap: 1000), "no file of its own: a new one")
    let secondPart = WorkoutMotionID.fileName(b).replacingOccurrences(of: ".eamotion", with: "-2.eamotion")
    try Data(count: 10).write(to: watch.appendingPathComponent(secondPart))
    XCTAssertTrue(WorkoutMotionStore.mayStart(kept: b, root: watch, cap: 1000), "a second part is its own file")
  }

  /// Only a workout that recorded motion, or one the cap stopped, sends held files at its end (ea-s4c).
  func testOnlyARecordingOrCappedWorkoutSendsAtItsEnd() {
    XCTAssertEqual(
      WorkoutMotionEnd.action(recorded: false, capped: false, session: .light), .nothing, "a call sends nothing")
    XCTAssertEqual(
      WorkoutMotionEnd.action(recorded: false, capped: false, session: .workout), .nothing,
      "a workout with motion off sends nothing")
    XCTAssertEqual(
      WorkoutMotionEnd.action(recorded: false, capped: true, session: .workout), .sendHeld,
      "a capped workout sends the held files")
    XCTAssertEqual(
      WorkoutMotionEnd.action(recorded: true, capped: false, session: .workout), .closeAndSend,
      "a recorded workout closes its file and sends")
  }

  /// The public check uses 500 MB: a sparse file just under it starts, one byte more does not.
  func testThePublicCheckUses500MB() throws {
    let watch = folder.appendingPathComponent("watch-sparse")
    try FileManager.default.createDirectory(at: watch, withIntermediateDirectories: true)
    let url = watch.appendingPathComponent(name(a))
    FileManager.default.createFile(atPath: url.path, contents: nil)
    let handle = try FileHandle(forWritingTo: url)
    try handle.truncate(atOffset: 499_999_999)
    try handle.close()
    XCTAssertTrue(WorkoutMotionStore.mayStart(kept: nil, root: watch))
    let more = try FileHandle(forWritingTo: url)
    try more.truncate(atOffset: 500_000_000)
    try more.close()
    XCTAssertFalse(WorkoutMotionStore.mayStart(kept: nil, root: watch))
  }

  // MARK: - A restart

  func testARestartKeepsTheIDAndABadOneIsReplaced() {
    let id = WorkoutMotionID.make()
    XCTAssertTrue(WorkoutMotionID.isID(id))
    XCTAssertEqual(WorkoutMotionID.recovered(kept: id), id)
    XCTAssertNotEqual(WorkoutMotionID.recovered(kept: id), WorkoutMotionID.recovered(kept: nil))
    XCTAssertTrue(WorkoutMotionID.isID(WorkoutMotionID.recovered(kept: "../x")))
  }

  /// Health can give a restarted app a different start time: the same id still means the same file.
  func testARestartWithADifferentStartTimeGoesOnInTheSameFile() throws {
    let url = folder.appendingPathComponent(name(a))
    let first = try MotionLogWriter(url: url, header: header(a, start: 1000), freeBytes: { nil }, nowMicros: 0)
    first.append(batch(1000))
    first.close()
    let again = try MotionLogWriter(
      url: url, header: header(a, start: 1042), freeBytes: { nil }, nowMicros: 1_010_000_000)
    again.append(batch(1010))
    again.close()
    XCTAssertEqual(try MotionLog.read(Data(contentsOf: url)).batches, [batch(1000), batch(1010)])
    _ = try take(Data(contentsOf: url), as: name(a))
    XCTAssertTrue(try WorkoutMotionStore.remove(id: a, root: root))
  }
}
