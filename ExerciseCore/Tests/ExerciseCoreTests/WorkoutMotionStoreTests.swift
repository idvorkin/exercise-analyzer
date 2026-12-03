// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-w8o): a motion file is kept once, confirmed by its exact bytes, and deleted only with its own workout.

import XCTest

@testable import ExerciseCore

final class WorkoutMotionStoreTests: XCTestCase {
  private var folder: URL!
  private var root: URL { folder.appendingPathComponent("phone") }

  override func setUpWithError() throws {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: folder)
  }

  private func name(_ start: Double) -> String { MotionLog.fileName(workoutStart: start) }

  private func motion(_ start: Double, seconds: Int) throws -> Data {
    let header = MotionLogHeader(workoutStart: start, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")
    return try (0..<seconds).reduce(try MotionLog.headerBytes(header)) { data, second in
      let time = Int64(start * 1_000_000) + Int64(second) * 1_000_000
      return data + (try MotionLog.record(MotionBatch(stream: .accelerometer, times: [time], values: [1, 2, 3])))
    }
  }

  private func sent(_ data: Data) throws -> URL {
    let url = folder.appendingPathComponent(UUID().uuidString)
    try data.write(to: url)
    return url
  }

  func testAWholeFileIsKeptAndConfirmed() throws {
    let data = try motion(1000, seconds: 3)
    let receipt = try WorkoutMotionStore.take(sent(data), name: name(1000), root: root)
    XCTAssertEqual(try Data(contentsOf: root.appendingPathComponent(name(1000))), data)
    XCTAssertTrue(receipt.covers(data, name: name(1000)))
    XCTAssertEqual(WorkoutMotionReceipt(userInfo: receipt.userInfo), receipt)
    XCTAssertEqual(WorkoutMotionStore.totalBytes(root: root), data.count)
  }

  func testTheSameFileTwiceIsOneCopyConfirmedAgain() throws {
    let data = try motion(1000, seconds: 3)
    let first = try WorkoutMotionStore.take(sent(data), name: name(1000), root: root)
    let second = try WorkoutMotionStore.take(sent(data), name: name(1000), root: root)
    XCTAssertEqual(first, second)
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(1000)])
  }

  func testACutOrDamagedFileIsNotTakenNorConfirmed() throws {
    let data = try motion(1000, seconds: 3)
    XCTAssertThrowsError(try WorkoutMotionStore.take(sent(data.dropLast(2)), name: name(1000), root: root))
    var bent = data
    bent[bent.count - 1] ^= 0xFF
    XCTAssertThrowsError(try WorkoutMotionStore.take(sent(bent), name: name(1000), root: root))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [])
  }

  func testALongerFileReplacesAShorterOneAndNeverTheOtherWay() throws {
    let short = try motion(1000, seconds: 2)
    let long = try motion(1000, seconds: 5)
    _ = try WorkoutMotionStore.take(sent(short), name: name(1000), root: root)
    _ = try WorkoutMotionStore.take(sent(long), name: name(1000), root: root)
    XCTAssertThrowsError(try WorkoutMotionStore.take(sent(short), name: name(1000), root: root)) {
      XCTAssertEqual($0 as? WorkoutMotionStore.Refused, .older)
    }
    XCTAssertEqual(try Data(contentsOf: root.appendingPathComponent(name(1000))), long)
  }

  /// The watch wrote more after the phone confirmed: that confirmation is not for the longer file.
  func testAReceiptCoversOnlyTheBytesItNames() throws {
    let receipt = WorkoutMotionReceipt(name: name(1000), data: try motion(1000, seconds: 2))
    XCTAssertFalse(receipt.covers(try motion(1000, seconds: 3), name: name(1000)))
    XCTAssertFalse(receipt.covers(try motion(1000, seconds: 2), name: name(2000)))
  }

  func testANameThatIsNotAMotionFileOrNotItsOwnIsRefused() throws {
    let data = try motion(1000, seconds: 1)
    for bad in ["../workout-1.eamotion", "workout-.eamotion", "workout-1/2.eamotion", "motion-1.json", ""] {
      XCTAssertThrowsError(try WorkoutMotionStore.take(sent(data), name: bad, root: root), bad)
    }
    XCTAssertThrowsError(try WorkoutMotionStore.take(sent(data), name: name(2000), root: root))
  }

  /// The watch must be told to let go, and the phone must not bring a deleted workout's motion back.
  func testALateFileOfADeletedWorkoutIsConfirmedAndNotKept() throws {
    var deleted = WorkoutMotionStore.Deleted()
    deleted.add(1000)
    let data = try motion(1000, seconds: 2)
    let receipt = try WorkoutMotionStore.take(sent(data), name: name(1000), root: root, deleted: deleted)
    XCTAssertTrue(receipt.covers(data, name: name(1000)))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [])
  }

  /// A workout the phone simply has not heard of yet is not a deleted one.
  func testAnUnknownWorkoutsFileIsKept() throws {
    var deleted = WorkoutMotionStore.Deleted()
    deleted.add(1000)
    _ = try WorkoutMotionStore.take(sent(motion(2000, seconds: 2)), name: name(2000), root: root, deleted: deleted)
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(2000)])
  }

  func testASecondFileGoesWithItsWorkout() throws {
    let second = name(1000).replacingOccurrences(of: ".eamotion", with: "-2.eamotion")
    _ = try WorkoutMotionStore.take(sent(motion(1000, seconds: 1)), name: name(1000), root: root)
    _ = try WorkoutMotionStore.take(sent(motion(1000, seconds: 2)), name: second, root: root)
    XCTAssertEqual(WorkoutMotionStore.names(root: root).count, 2)
    XCTAssertTrue(try WorkoutMotionStore.remove(workoutStart: 1000, root: root))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [])
  }

  func testDeletingAWorkoutDeletesOnlyItsOwnMotion() throws {
    for start in [1000.0, 1000.5, 2000] {
      _ = try WorkoutMotionStore.take(sent(motion(start, seconds: 1)), name: name(start), root: root)
    }
    XCTAssertTrue(try WorkoutMotionStore.remove(workoutStart: 1000, root: root))
    XCTAssertFalse(try WorkoutMotionStore.remove(workoutStart: 1000, root: root))
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [name(1000.5), name(2000)])
  }
}
