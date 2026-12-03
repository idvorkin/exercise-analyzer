// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 098 (ea-w8o): a workout's motion file reads back what was written, and damage costs only what it touched.

import XCTest

@testable import ExerciseCore

final class MotionLogTests: XCTestCase {
  private let header = MotionLogHeader(
    workoutID: "a", workoutStart: 1_700_000_000, accelerometerHz: 800, deviceMotionHz: 200, source: "batched")

  /// A second of samples that move like a swing with sensor noise, from a fixed seed.
  private func second(_ stream: MotionStream, hz: Int, at index: Int = 0) -> MotionBatch {
    var seed = UInt64(index + 1) &* 0x9E37_79B9_7F4A_7C15
    func noise() -> Double {
      seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
      return Double(Int(seed >> 33) % 2001 - 1000) / 1000
    }
    var times: [Int64] = []
    var values: [Int32] = []
    for i in 0..<hz {
      let t = Double(index) + Double(i) / Double(hz)
      times.append(1_700_000_000_000_000 + Int64(t * 1_000_000))
      for column in 0..<stream.columns {
        let swing = sin(t * 2 * .pi / 1.2 + Double(column)) * 3000
        values.append(Int32((swing + noise() * 8).rounded()))
      }
    }
    return MotionBatch(stream: stream, times: times, values: values)
  }

  private func file(_ records: [Data]) throws -> Data {
    records.reduce(try MotionLog.headerBytes(header), +)
  }

  func testBothStreamsAndGapsReadBackExactly() throws {
    let accelerometer = second(.accelerometer, hz: 800)
    let motion = second(.deviceMotion, hz: 200)
    let gap = MotionGap(startMicros: 1_700_000_001_000_000, endMicros: 1_700_000_004_000_000, reason: "restarted")
    let read = try MotionLog.read(
      file([MotionLog.record(accelerometer), MotionLog.record(gap), MotionLog.record(motion)]))
    XCTAssertEqual(read.header, header)
    XCTAssertEqual(read.batches, [accelerometer, motion])
    XCTAssertEqual(read.gaps, [gap])
    XCTAssertEqual(read.damaged, 0)
    XCTAssertFalse(read.truncated)
  }

  func testAGapKeepsWhichStreamStopped() throws {
    let gaps = [
      MotionGap(startMicros: 1, endMicros: 2, reason: "no_samples", stream: .deviceMotion),
      MotionGap(startMicros: 3, endMicros: 4, reason: "restarted"),
    ]
    let read = try MotionLog.read(file(gaps.map { try MotionLog.record($0) }))
    XCTAssertEqual(read.gaps, gaps)
    XCTAssertEqual(read.gaps.map(\.stream), [.deviceMotion, nil])
  }

  func testExtremeValuesAndUnevenTimesReadBack() throws {
    let batch = MotionBatch(
      stream: .accelerometer, times: [5, 5, 4, 9_000_000_000_000_000],
      values: [.max, .min, 0, .min, .max, -1, 1, 2, 3, 0, 0, 0])
    XCTAssertEqual(try MotionLog.read(file([MotionLog.record(batch)])).batches, [batch])
  }

  /// The watch can stop at any byte: the records already whole are kept, and nothing is made up.
  func testAFileCutAnywhereKeepsItsWholeRecords() throws {
    let head = try MotionLog.headerBytes(header)
    let first = try MotionLog.record(second(.deviceMotion, hz: 20))
    let whole = head + first + (try MotionLog.record(second(.deviceMotion, hz: 20, at: 1)))
    for length in head.count...whole.count {
      let read = try MotionLog.read(whole.prefix(length))
      let expected = length == whole.count ? 2 : length >= head.count + first.count ? 1 : 0
      XCTAssertEqual(read.batches.count, expected, "cut at \(length)")
      XCTAssertEqual(read.damaged, 0, "cut at \(length)")
      let betweenRecords = [head.count, head.count + first.count, whole.count].contains(length)
      XCTAssertEqual(read.truncated, !betweenRecords, "cut at \(length)")
    }
  }

  func testADamagedRecordIsSkippedAndTheNextIsRead() throws {
    let head = try MotionLog.headerBytes(header)
    let first = try MotionLog.record(second(.accelerometer, hz: 50))
    let next = second(.accelerometer, hz: 50, at: 1)
    var data = head + first + (try MotionLog.record(next))
    data[head.count + MotionLog.recordHead + 3] ^= 0xFF
    let read = try MotionLog.read(data)
    XCTAssertEqual(read.batches, [next])
    XCTAssertEqual(read.damaged, 1)
  }

  func testAnImpossibleLengthStopsInsteadOfCrashing() throws {
    let head = try MotionLog.headerBytes(header)
    var data = head + (try MotionLog.record(second(.accelerometer, hz: 50)))
    for i in 2..<6 { data[head.count + i] = 0xFF }
    let read = try MotionLog.read(data)
    XCTAssertEqual(read.batches, [])
    XCTAssertEqual(read.damaged, 1)
  }

  func testOtherFilesAndLaterVersionsAreRefused() throws {
    XCTAssertThrowsError(try MotionLog.read(Data("{\"rows\":[]}".utf8))) {
      XCTAssertEqual($0 as? MotionLogError, .notAMotionLog)
    }
    var later = try MotionLog.headerBytes(header)
    later[4] = 9
    XCTAssertThrowsError(try MotionLog.read(later)) { XCTAssertEqual($0 as? MotionLogError, .unsupportedVersion(9)) }
    var bent = try MotionLog.headerBytes(header)
    bent[12] ^= 0xFF
    XCTAssertThrowsError(try MotionLog.read(bent)) { XCTAssertEqual($0 as? MotionLogError, .badHeader) }
  }

  func testABatchWithTheWrongNumberOfValuesIsNotWritten() {
    XCTAssertThrowsError(try MotionLog.record(MotionBatch(stream: .accelerometer, times: [1], values: [1, 2])))
    XCTAssertThrowsError(try MotionLog.record(MotionBatch(stream: .accelerometer, times: [], values: [])))
  }

  /// The published check value for CRC-32.
  func testChecksumIsTheStandardOne() {
    XCTAssertEqual(MotionLog.crc32(Data("123456789".utf8)), 0xCBF4_3926)
  }

  /// Invented motion, so a first guess only: real wrist noise decides the real size (story 098's measuring plan).
  func testAnHourOfInventedMotionStaysUnderThirtyMegabytes() throws {
    var bytes = 0
    for i in 0..<10 {
      bytes += try MotionLog.record(second(.accelerometer, hz: 800, at: i)).count
      bytes += try MotionLog.record(second(.deviceMotion, hz: 200, at: i)).count
    }
    print("MOTION_BYTES_PER_HOUR \(bytes * 360)")
    XCTAssertLessThan(bytes * 360, 30_000_000)
  }
}
