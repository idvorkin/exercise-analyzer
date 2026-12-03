// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): the workout's file survives a restart, says where motion is missing, and stops when space is low.

import XCTest

@testable import ExerciseCore

final class MotionLogWriterTests: XCTestCase {
  private var folder: URL!
  private var url: URL { folder.appendingPathComponent("motion/\(MotionLog.fileName(workoutStart: 1000))") }
  private let header = MotionLogHeader(workoutStart: 1000, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")

  override func setUp() {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: folder)
  }

  private func batch(_ second: Int64) -> MotionBatch {
    let start = second * 1_000_000
    return MotionBatch(stream: .accelerometer, times: [start, start + 999_000], values: [1, 2, 3, 4, 5, 6])
  }

  private func writer(now: Int64 = 0, free: @escaping () -> Int64? = { nil }) throws -> MotionLogWriter {
    try MotionLogWriter(url: url, header: header, freeBytes: free, nowMicros: now)
  }

  private func contents() throws -> MotionLogContents { try MotionLog.read(Data(contentsOf: url)) }

  func testSteadyBatchesAreKeptWithoutGaps() throws {
    let writer = try writer()
    for second in 1000..<1003 { writer.append(batch(Int64(second))) }
    writer.close()
    let read = try contents()
    XCTAssertEqual(read.batches, [batch(1000), batch(1001), batch(1002)])
    XCTAssertEqual(read.gaps, [])
    XCTAssertEqual(writer.samples, [.accelerometer: 6])
    XCTAssertEqual(writer.bytes, try Data(contentsOf: url).count)
  }

  func testMissingSecondsAreMarked() throws {
    let writer = try writer()
    writer.append(batch(1000))
    writer.append(batch(1005))
    writer.close()
    XCTAssertEqual(
      try contents().gaps, [MotionGap(startMicros: 1_000_999_000, endMicros: 1_005_000_000, reason: "no_samples")])
  }

  /// The app stopped halfway through a record, then took the workout up again: both parts read back.
  func testARestartCutsTheHalfRecordAndGoesOn() throws {
    let first = try writer()
    first.append(batch(1000))
    first.append(batch(1001))
    first.close()
    let whole = try Data(contentsOf: url)
    try whole.prefix(whole.count - 3).write(to: url)

    let again = try writer(now: 1_010_000_000)
    again.append(batch(1010))
    again.close()
    let read = try contents()
    XCTAssertEqual(read.batches, [batch(1000), batch(1010)])
    XCTAssertEqual(read.gaps, [MotionGap(startMicros: 1_000_999_000, endMicros: 1_010_000_000, reason: "restarted")])
    XCTAssertFalse(read.truncated)
    XCTAssertEqual(read.damaged, 0)
  }

  func testAnotherWorkoutsFileIsLeftAlone() throws {
    try writer().close()
    let before = try Data(contentsOf: url)
    let other = MotionLogHeader(workoutStart: 5000, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")
    XCTAssertThrowsError(try MotionLogWriter(url: url, header: other, freeBytes: { nil }, nowMicros: 0))
    XCTAssertEqual(try Data(contentsOf: url), before)
  }

  func testLowStorageStopsMotionAndKeepsWhatIsWritten() throws {
    var free: Int64 = 2_000_000_000
    let writer = try writer(free: { free })
    writer.append(batch(1000))
    free = MotionLogWriter.freeFloor - 1
    writer.append(batch(1001))
    free = 2_000_000_000
    writer.append(batch(1002))
    XCTAssertEqual(writer.state, .lowStorage)
    writer.close()
    let read = try contents()
    XCTAssertEqual(read.batches, [batch(1000)])
    XCTAssertEqual(read.gaps.map(\.reason), ["low_storage"])
  }

  func testNothingIsWrittenAfterClose() throws {
    let writer = try writer()
    writer.append(batch(1000))
    writer.close()
    let size = try Data(contentsOf: url).count
    writer.append(batch(1001))
    XCTAssertEqual(try Data(contentsOf: url).count, size)
  }
}
