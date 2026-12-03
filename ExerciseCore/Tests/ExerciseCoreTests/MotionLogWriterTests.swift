// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): the workout's file survives a restart, says where motion is missing, and stops when space is low.

import XCTest

@testable import ExerciseCore

final class MotionLogWriterTests: XCTestCase {
  private var folder: URL!
  private var url: URL { folder.appendingPathComponent("motion/workout.eamotion") }
  private let header = MotionLogHeader(
    workoutID: "a", workoutStart: 1000, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")

  override func setUp() {
    folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
  }

  override func tearDown() {
    try? FileManager.default.removeItem(at: folder)
  }

  private func batch(_ second: Int64, _ stream: MotionStream = .accelerometer) -> MotionBatch {
    let start = second * 1_000_000
    let values = (1...Int32(2 * stream.columns)).map { $0 }
    return MotionBatch(stream: stream, times: [start, start + 999_000], values: values)
  }

  private func writer(now: Int64 = 0, free: @escaping () -> Int64? = { nil }) throws -> MotionLogWriter {
    try MotionLogWriter(url: url, header: header, freeBytes: free, nowMicros: now)
  }

  private func contents() throws -> MotionLogContents { try MotionLog.read(Data(contentsOf: url)) }

  private func part(_ number: Int) -> URL { folder.appendingPathComponent("motion/workout-\(number).eamotion") }

  /// Writes these seconds, then overwrites the length of the record at `index`.
  private func damageLength(
    _ length: [UInt8], ofRecord index: Int, seconds: ClosedRange<Int64>, in file: URL
  ) throws -> Data {
    let writer = try writer()
    XCTAssertEqual(writer.url.lastPathComponent, file.lastPathComponent)
    var ends = [writer.bytes]
    for second in seconds {
      writer.append(batch(second))
      ends.append(writer.bytes)
    }
    writer.close()
    var data = try Data(contentsOf: file)
    data.replaceSubrange(ends[index] + 2..<ends[index] + 6, with: length)
    try data.write(to: file)
    return data
  }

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
      try contents().gaps,
      [
        MotionGap(
          startMicros: 1_000_999_000, endMicros: 1_005_000_000, reason: "no_samples", stream: .accelerometer)
      ])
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

  /// Lengths that are impossible, past the end of the file, and too short, on the first, a middle and the last record.
  func testAFileWithADamagedLengthIsLeftAloneAndTheWorkoutGoesOn() throws {
    for length: [UInt8] in [[0xFF, 0xFF, 0xFF, 0xFF], [0, 0, 0x30, 0], [1, 0, 0, 0]] {
      for index in [0, 2, 5] {
        try? FileManager.default.removeItem(at: folder)
        let name = "\(length) at \(index)"
        let before = try damageLength(length, ofRecord: index, seconds: 1000...1005, in: url)
        let again = try writer(now: 1_010_000_000)
        XCTAssertEqual(again.url.lastPathComponent, "workout-2.eamotion", name)
        again.append(batch(1010))
        again.close()
        XCTAssertEqual(try Data(contentsOf: url), before, name)
        let rest = try MotionLog.read(Data(contentsOf: part(2)))
        XCTAssertEqual(rest.header, header, name)
        XCTAssertEqual(rest.batches, [batch(1010)], name)
        XCTAssertEqual(rest.gaps.last?.reason, "restarted", name)
        XCTAssertEqual(rest.gaps.last?.endMicros, 1_010_000_000, name)
      }
    }
  }

  /// A record of the right length whose contents changed, on the first, a middle and the last record, with the file
  /// whole or cut inside its last record.
  func testAFileWithADamagedRecordIsLeftAloneAndTheWorkoutGoesOn() throws {
    for index in [0, 2, 5] {
      for cut in [0, 3] where index < 5 || cut == 0 {
        try? FileManager.default.removeItem(at: folder)
        let name = "record \(index), cut \(cut)"
        let first = try writer()
        var ends = [first.bytes]
        for second in 1000...1005 {
          first.append(batch(Int64(second)))
          ends.append(first.bytes)
        }
        first.close()
        var before = try Data(contentsOf: url)
        before[ends[index + 1] - 4] ^= 0xFF
        before.removeLast(cut)
        try before.write(to: url)
        let again = try writer(now: 1_010_000_000)
        XCTAssertEqual(again.url.lastPathComponent, "workout-2.eamotion", name)
        again.append(batch(1010))
        again.close()
        XCTAssertEqual(try Data(contentsOf: url), before, name)
        XCTAssertEqual(try MotionLog.read(Data(contentsOf: part(2))).batches, [batch(1010)], name)
      }
    }
  }

  /// One changed byte (the magic, the version, the length, the JSON), an empty file, and a file cut inside its header.
  func testAFileWithADamagedHeaderIsLeftAloneAndTheWorkoutGoesOn() throws {
    let damages: [(String, (inout Data) -> Void)] = [
      ("magic", { $0[0] ^= 0xFF }), ("version", { $0[4] ^= 0xFF }), ("length", { $0[5] ^= 0xFF }),
      ("json", { $0[12] ^= 0xFF }), ("empty", { $0 = Data() }), ("cut", { $0 = $0.prefix(30) }),
    ]
    for (name, damage) in damages {
      try? FileManager.default.removeItem(at: folder)
      let first = try writer()
      first.append(batch(1000))
      first.close()
      var before = try Data(contentsOf: url)
      damage(&before)
      try before.write(to: url)
      for second: Int64 in [1010, 1012] {
        let again = try writer(now: second * 1_000_000)
        XCTAssertEqual(again.url.lastPathComponent, "workout-2.eamotion", name)
        again.append(batch(second))
        again.close()
      }
      XCTAssertEqual(try Data(contentsOf: url), before, name)
      let rest = try MotionLog.read(Data(contentsOf: part(2)))
      XCTAssertEqual(rest.header, header, name)
      XCTAssertEqual(rest.batches, [batch(1010), batch(1012)], name)
      XCTAssertEqual(
        rest.gaps.first, MotionGap(startMicros: 1_000_000_000, endMicros: 1_010_000_000, reason: "restarted"), name)
    }
  }

  func testAnUndamagedContinuationIsTakenUpAgainAndADamagedOneMovesOn() throws {
    let first = try damageLength([0xFF, 0xFF, 0xFF, 0xFF], ofRecord: 0, seconds: 1000...1001, in: url)
    let second = try damageLength([0, 0, 0x30, 0], ofRecord: 1, seconds: 1003...1006, in: part(2))
    let third = try writer(now: 1_010_000_000)
    third.append(batch(1010))
    third.close()
    let again = try writer(now: 1_012_000_000)
    again.append(batch(1012))
    again.close()
    XCTAssertEqual(try Data(contentsOf: url), first)
    XCTAssertEqual(try Data(contentsOf: part(2)), second)
    XCTAssertEqual(try MotionLog.read(Data(contentsOf: part(3))).batches, [batch(1010), batch(1012)])
    XCTAssertFalse(FileManager.default.fileExists(atPath: part(4).path))
  }

  func testAHalfWrittenRecordIsCutWhereverItStopped() throws {
    let first = try writer()
    first.append(batch(1000))
    let kept = first.bytes
    first.append(batch(1001))
    first.close()
    let whole = try Data(contentsOf: url)
    for length in kept..<whole.count {
      try whole.prefix(length).write(to: url)
      let again = try writer(now: 1_001_500_000)
      XCTAssertEqual(again.url, url, "cut at \(length)")
      again.append(batch(1002))
      again.close()
      let read = try contents()
      XCTAssertEqual(read.batches, [batch(1000), batch(1002)], "cut at \(length)")
      XCTAssertEqual(read.damaged, 0, "cut at \(length)")
    }
  }

  func testARestartBeforeAnySampleIsMarkedFromTheStart() throws {
    try writer().close()
    try writer(now: 1_010_000_000).close()
    XCTAssertEqual(
      try contents().gaps, [MotionGap(startMicros: 1_000_000_000, endMicros: 1_010_000_000, reason: "restarted")])
  }

  func testEachStreamsMissingTimeIsMarkedAcrossARestart() throws {
    let first = try writer()
    first.append(batch(1000))
    for second in 1000..<1004 { first.append(batch(Int64(second), .deviceMotion)) }
    first.close()
    let again = try writer(now: 1_010_000_000)
    again.append(batch(1030))
    again.append(batch(1010, .deviceMotion))
    again.close()
    XCTAssertEqual(
      try contents().gaps,
      [
        MotionGap(
          startMicros: 1_000_999_000, endMicros: 1_003_999_000, reason: "no_samples", stream: .accelerometer),
        MotionGap(startMicros: 1_003_999_000, endMicros: 1_010_000_000, reason: "restarted"),
        MotionGap(
          startMicros: 1_010_000_000, endMicros: 1_030_000_000, reason: "no_samples", stream: .accelerometer),
      ])
  }

  func testALateFirstBatchIsMarked() throws {
    let writer = try writer()
    writer.append(batch(1030))
    writer.close()
    XCTAssertEqual(
      try contents().gaps,
      [
        MotionGap(
          startMicros: 1_000_000_000, endMicros: 1_030_000_000, reason: "no_samples", stream: .accelerometer)
      ])
  }

  func testALongFileIsTakenUpAgain() throws {
    let first = try writer()
    for second in 1000..<4600 { first.append(batch(Int64(second))) }
    first.close()
    let again = try writer(now: 4_610_000_000)
    again.append(batch(4610))
    again.close()
    let read = try contents()
    XCTAssertEqual(read.batches, (1000..<4600).map { batch($0) } + [batch(4610)])
    XCTAssertEqual(
      read.gaps.last, MotionGap(startMicros: 4_599_999_000, endMicros: 4_610_000_000, reason: "restarted"))
  }

  func testAnotherWorkoutsFileIsLeftAlone() throws {
    try writer().close()
    let before = try Data(contentsOf: url)
    let other = MotionLogHeader(
      workoutID: "b", workoutStart: 1000, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")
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
