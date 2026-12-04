// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 101 (ea-wmh): counting reps from the wrist's recorded motion, on synthetic motion only. These pin the shape
//  of the answers (a count, no count, low confidence), not tuned numbers.

import XCTest

@testable import ExerciseCore

final class WristRepCounterTests: XCTestCase {
  private func count(
    _ motion: SyntheticMotion, givenSets: Bool = false
  ) throws -> (report: WristRepCounter.Report, sets: [ClosedRange<Double>]) {
    let (data, sets) = try motion.file()
    let contents = try MotionLog.read(data)
    return (WristRepCounter.count(contents, sets: givenSets ? sets : nil), sets)
  }

  func testSteadyRepsAreCounted() throws {
    let (report, _) = try count(
      SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)]))
    XCTAssertEqual(report.source, .deviceMotion)
    XCTAssertEqual(report.sets.count, 1)
    let set = try XCTUnwrap(report.sets.first)
    XCTAssertEqual(set.reps, 10)
    XCTAssertEqual(try XCTUnwrap(set.period), 1.2, accuracy: 0.1)
    XCTAssertGreaterThanOrEqual(set.confidence, 60)
  }

  func testASwingsTwoPushesCountOnce() throws {
    let (report, _) = try count(
      SyntheticMotion(parts: [.rest(seconds: 15), .reps(12, period: 1.3, doublePush: true), .rest(seconds: 15)]))
    XCTAssertEqual(report.sets.map(\.reps), [12])
  }

  func testRestsSplitSets() throws {
    let (report, _) = try count(
      SyntheticMotion(parts: [
        .rest(seconds: 15), .reps(8, period: 1.2), .rest(seconds: 40), .reps(12, period: 1.0), .rest(seconds: 40),
        .reps(6, period: 1.5), .rest(seconds: 15),
      ]))
    XCTAssertEqual(report.sets.map(\.reps), [8, 12, 6])
  }

  /// Given the phone's set times, only motion inside them counts: the burst outside is not a set.
  func testGivenSetTimesOnlyCountInside() throws {
    var motion = SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 40)])
    let (data, sets) = try motion.file()
    motion.parts += [.reps(7, period: 1.2), .rest(seconds: 15)]
    let (longer, _) = try motion.file()
    XCTAssertGreaterThan(longer.count, data.count)
    let report = WristRepCounter.count(try MotionLog.read(longer), sets: sets)
    XCTAssertEqual(report.sets.map(\.reps), [10])
    XCTAssertEqual(try XCTUnwrap(report.sets.first?.start), sets[0].lowerBound, accuracy: 0.01)
  }

  func testAShortSetIsCountedAndLessSure() throws {
    let (short, _) = try count(SyntheticMotion(parts: [.rest(seconds: 15), .reps(2, period: 1.2), .rest(seconds: 15)]))
    let (long, _) = try count(SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)]))
    let set = try XCTUnwrap(short.sets.first)
    XCTAssertEqual(set.reps, 2)
    XCTAssertLessThan(set.confidence, try XCTUnwrap(long.sets.first).confidence)
  }

  /// Get-ups (Larry): 40 s a rep is outside any rhythm the counter believes, so no count, never a made-up number.
  func testASlowMovementHasNoCount() throws {
    let (report, sets) = try count(
      SyntheticMotion(parts: [.rest(seconds: 15), .reps(3, period: 40, amplitude: 0.3), .rest(seconds: 15)]),
      givenSets: true)
    XCTAssertEqual(sets.count, 1)
    let set = try XCTUnwrap(report.sets.first)
    XCTAssertNil(set.reps)
    XCTAssertLessThan(set.confidence, 30)
  }

  /// The hand without the watch (Larry): a weak signal still counts, but says it is unsure; it is never zero reps.
  func testTheOtherHandIsCountedWithLowConfidence() throws {
    let (weak, _) = try count(
      SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2, amplitude: 0.08), .rest(seconds: 15)]),
      givenSets: true)
    let (strong, _) = try count(
      SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)]), givenSets: true)
    let set = try XCTUnwrap(weak.sets.first)
    XCTAssertNotEqual(set.reps, 0)
    XCTAssertLessThan(set.confidence, try XCTUnwrap(strong.sets.first).confidence)
    XCTAssertLessThan(set.confidence, 60)
  }

  func testAGapIsNotCountedAndIsReported() throws {
    let (report, sets) = try count(
      SyntheticMotion(parts: [
        .rest(seconds: 15), .reps(5, period: 1.2), .gap(seconds: 4), .reps(5, period: 1.2), .rest(seconds: 15),
      ]),
      givenSets: true)
    XCTAssertEqual(sets.count, 2)
    let whole = WristRepCounter.count(
      try MotionLog.read(
        try SyntheticMotion(parts: [
          .rest(seconds: 15), .reps(5, period: 1.2), .gap(seconds: 4), .reps(5, period: 1.2), .rest(seconds: 15),
        ]).file().data),
      sets: [sets[0].lowerBound...sets[1].upperBound])
    let set = try XCTUnwrap(whole.sets.first)
    XCTAssertTrue(set.hadGap)
    XCTAssertEqual(set.reps, 10)
    XCTAssertEqual(report.sets.count, 2)
  }

  /// A gap record marks a set only when it is on the stream counted, or on all sensors (MotionGap.stream nil).
  func testOnlyAGapOnTheCountedStreamMarksASet() throws {
    let (data, sets) = try SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)])
      .file()
    let clean = try MotionLog.read(data)
    let set = try XCTUnwrap(sets.first)
    let middle = Int64((set.lowerBound + 3) * 1e6)
    func marked(_ stream: MotionStream?) -> Bool? {
      var contents = clean
      contents.gaps.append(MotionGap(startMicros: middle, endMicros: middle + 2_000_000, reason: "x", stream: stream))
      return WristRepCounter.count(contents, sets: sets).sets.first?.hadGap
    }
    XCTAssertEqual(WristRepCounter.count(clean, sets: sets).sets.first?.hadGap, false)
    XCTAssertEqual(marked(.accelerometer), false)
    XCTAssertEqual(marked(.deviceMotion), true)
    XCTAssertEqual(marked(nil), true)
  }

  /// Given set times on a file with no usable samples: one no-count, zero-confidence line a set, marked as a gap.
  func testGivenSetsWithNoSamplesAreEachReportedAsAGap() throws {
    let (data, sets) = try SyntheticMotion(parts: [
      .rest(seconds: 15), .reps(5, period: 1.2), .rest(seconds: 40), .reps(5, period: 1.2), .rest(seconds: 15),
    ]).file()
    var contents = try MotionLog.read(data)
    contents.batches = []
    XCTAssertEqual(sets.count, 2)
    let report = WristRepCounter.count(contents, sets: sets)
    XCTAssertEqual(report.sets.map(\.start), sets.map(\.lowerBound))
    XCTAssertEqual(report.sets.map(\.reps), [nil, nil])
    XCTAssertEqual(report.sets.map(\.confidence), [0, 0])
    XCTAssertEqual(report.sets.map(\.hadGap), [true, true])
    XCTAssertEqual(WristRepCounter.count(contents, sets: nil).sets, [])
  }

  /// A given set that reaches past the recording at either end had no samples there, so it is a gap.
  func testAGivenSetPastTheRecordingIsAGap() throws {
    let (data, _) = try SyntheticMotion(parts: [.reps(10, period: 1.2), .rest(seconds: 15)]).file()
    let contents = try MotionLog.read(data)
    let first = Double(try XCTUnwrap(contents.batches.flatMap(\.times).min())) / 1e6
    let last = Double(try XCTUnwrap(contents.batches.flatMap(\.times).max())) / 1e6
    let report = WristRepCounter.count(
      contents, sets: [first + 1...first + 12, first - 3...first + 12, last - 12...last + 3])
    XCTAssertEqual(report.sets.map(\.hadGap), [false, true, true])
  }

  func testAcceleromterOnlyCountsFromStrength() throws {
    var motion = SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)])
    motion.source = .accelerometer
    let (report, _) = try count(motion)
    XCTAssertEqual(report.source, .accelerometer)
    XCTAssertEqual(report.sets.map(\.reps), [10])
  }

  /// A tilted wrist (Larry): the same reps land on another of the watch's axes, or across several, and on either
  /// sign. The motion is placed in the watch's own axes, so no attitude convention is assumed by the test either.
  func testATiltedOrSlantedWristCountsTheSame() throws {
    let r = 1 / 3.0.squareRoot()
    let axes: [(String, (Double, Double, Double))] = [
      ("upright", (0, 0, 1)), ("turned 90° onto x", (1, 0, 0)), ("turned 90° onto y", (0, 1, 0)),
      ("upside down", (0, 0, -1)), ("onto -x", (-1, 0, 0)), ("slanted", (r, r, r)), ("slanted, negative", (-r, r, -r)),
      ("between x and z", (0.6, 0, 0.8)),
    ]
    for (name, axis) in axes {
      for doublePush in [false, true] {
        var motion = SyntheticMotion(
          parts: [.rest(seconds: 15), .reps(10, period: 1.2, doublePush: doublePush), .rest(seconds: 15)])
        motion.axis = axis
        let (report, _) = try count(motion)
        XCTAssertEqual(report.sets.map(\.reps), [10], "\(name), double push \(doublePush)")
        XCTAssertGreaterThanOrEqual(report.sets.first?.confidence ?? 0, 60, "\(name), double push \(doublePush)")
      }
    }
  }

  /// Only the attitude changes: an attitude turned 90° must not change the count, since the counter uses none.
  func testTheRecordedAttitudeIsNotUsed() throws {
    let (data, _) = try SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)])
      .file()
    var contents = try MotionLog.read(data)
    let half = Int32((30_000 / 2.0.squareRoot()).rounded())
    for b in contents.batches.indices where contents.batches[b].stream == .deviceMotion {
      for row in 0..<contents.batches[b].times.count {
        // A quarter turn about the watch's y: x y z w = 0, sin 45°, 0, cos 45°.
        contents.batches[b].values[row * 10 + 6] = 0
        contents.batches[b].values[row * 10 + 7] = half
        contents.batches[b].values[row * 10 + 9] = half
      }
    }
    XCTAssertEqual(WristRepCounter.count(contents, sets: nil).sets.map(\.reps), [10])
  }

  func testEveryNumberIsInOnePlace() throws {
    var thresholds = WristRepCounter.Thresholds()
    XCTAssertLessThan(thresholds.minPeriod, thresholds.maxPeriod)
    thresholds.maxPeriod = 0.6
    let report = WristRepCounter.count(
      try MotionLog.read(
        SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)]).file().data),
      sets: nil, thresholds: thresholds)
    XCTAssertTrue(report.sets.allSatisfy { $0.reps == nil }, "a changed threshold changes the answer, not the code")
  }

  // MARK: - The replay tool's report

  func testTheReplayPrintsEachSet() throws {
    let (data, _) = try SyntheticMotion(
      parts: [.rest(seconds: 15), .reps(8, period: 1.2), .rest(seconds: 40), .reps(3, period: 40, amplitude: 0.3)]
    ).file()
    let text = try MotionReplay.report(data, sets: nil)
    XCTAssertTrue(text.contains("source: device motion"), text)
    XCTAssertTrue(text.contains("reps 8"), text)
    XCTAssertTrue(text.contains("no count"), text)
  }

  func testTheReplayCanDumpTheSignal() throws {
    let (data, _) = try SyntheticMotion(parts: [.rest(seconds: 2), .reps(3, period: 1.2)]).file()
    let csv = try MotionReplay.signal(data)
    let lines = csv.split(separator: "\n")
    XCTAssertEqual(lines.first, "seconds,x,y,z")
    XCTAssertGreaterThan(lines.count, 100)
  }

  func testADamagedFileSaysSoAndAnUnreadableOneSaysWhy() throws {
    var (data, _) = try SyntheticMotion(parts: [.rest(seconds: 15), .reps(10, period: 1.2), .rest(seconds: 15)])
      .file()
    data[data.count / 2] ^= 0xFF
    let text = try MotionReplay.report(data, sets: nil)
    XCTAssertTrue(text.contains("damaged records: 1"), text)
    XCTAssertThrowsError(try MotionReplay.report(Data("not motion".utf8), sets: nil))
  }

  func testSetTimesReadFromJSON() throws {
    let sets = try MotionReplay.sets(fromJSON: Data(#"[{"start": 10.5, "end": 20}, {"start": 30, "end": 41.25}]"#.utf8))
    XCTAssertEqual(sets, [10.5...20, 30...41.25])
  }
}
