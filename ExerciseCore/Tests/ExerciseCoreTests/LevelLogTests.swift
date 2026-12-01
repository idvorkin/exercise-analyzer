// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  #420 (story 097): the machine changes the wrist makes, kept for the marks on the workout's heart-rate chart.
//  The oracle is Igor's elliptical run as Larry described it (2026-12-01): intensity 5, then 8 at +5 min, and a
//  stray 21 two seconds before the end.

import XCTest

@testable import ExerciseCore

final class LevelLogTests: XCTestCase {
  private let start = 1_000_000.0

  private func wire(
    _ machine: WorkoutEvent.Machine?, changedAt: Double? = nil, startedAt: Double? = nil, discarded: Bool = false
  ) -> WorkoutWire {
    var w = WorkoutWire(startedAt: startedAt ?? start, heartRate: 120, discarded: discarded)
    w.machine = machine
    w.machineAt = changedAt.map { start + $0 }
    return w
  }

  private func at(_ seconds: Double) -> Date { Date(timeIntervalSince1970: start + seconds) }

  private func elliptical(_ intensity: Double?, incline: Double? = nil) -> WorkoutEvent.Machine {
    WorkoutEvent.Machine(name: "Elliptical", incline: incline, intensity: intensity)
  }

  /// Yesterday's run: the name at Start, 5 at +0:40, 8 at +5:00, a stray 21 two seconds before a 20-minute end.
  private func yesterday() -> LevelLog {
    var log = LevelLog()
    _ = log.record(wire(elliptical(nil)), at: at(1))
    _ = log.record(wire(elliptical(5), changedAt: 40), at: at(42))
    _ = log.record(wire(elliptical(5), changedAt: 40), at: at(60))  // a tick repeating the setting
    _ = log.record(wire(elliptical(8), changedAt: 300), at: at(302))
    _ = log.record(wire(elliptical(21), changedAt: 1198), at: at(1199))
    return log
  }

  func testYesterdaysRunMarksFiveAndEightButNotTheStrayTwentyOne() {
    let marks = yesterday().marks(endingAt: at(1200))
    XCTAssertEqual(marks.map(\.label), ["5", "8"])
    XCTAssertEqual(marks.map(\.at), [start + 40, start + 300], "each at the time the wrist made it")
  }

  func testWhileItRunsEveryChangeSoFarIsMarked() {
    XCTAssertEqual(yesterday().marks(endingAt: nil).map(\.label), ["5", "8", "21"])
  }

  func testAChangeSixSecondsBeforeTheEndIsKept() {
    var log = LevelLog()
    _ = log.record(wire(elliptical(8), changedAt: 300), at: at(301))
    XCTAssertEqual(log.marks(endingAt: at(306)).map(\.label), ["8"])
    XCTAssertEqual(log.marks(endingAt: at(304)).map(\.label), [])
  }

  func testTheMachineNameAloneIsNoMark() {
    var log = LevelLog()
    XCTAssertFalse(log.record(wire(elliptical(nil)), at: at(1)))
    XCTAssertTrue(log.changes.isEmpty)
  }

  func testInclineBothAndANewMachineReadAsTheyChanged() {
    var log = LevelLog()
    _ = log.record(wire(elliptical(5), changedAt: 10), at: at(11))
    _ = log.record(wire(elliptical(5, incline: 3), changedAt: 20), at: at(21))
    _ = log.record(wire(elliptical(7, incline: 4), changedAt: 30), at: at(31))
    _ = log.record(wire(WorkoutEvent.Machine(name: "Treadmill"), changedAt: 40), at: at(41))
    XCTAssertEqual(log.changes.map(\.label), ["5", "↗3", "7 ↗4", "Treadmill"])
  }

  func testAMessageWithoutAMachineChangesNothing() {
    var log = yesterday()
    XCTAssertFalse(log.record(wire(nil), at: at(400)))
    XCTAssertEqual(log.changes.count, 3)
  }

  func testANewWorkoutStartsAgainAndADiscardKeepsNothing() {
    var log = yesterday()
    _ = log.record(wire(elliptical(6), changedAt: 5000, startedAt: start + 4000), at: at(5001))
    XCTAssertEqual(log.changes.map(\.label), ["6"])
    XCTAssertTrue(log.record(wire(nil, startedAt: start + 4000, discarded: true), at: at(5100)))
    XCTAssertTrue(log.changes.isEmpty)
  }

  func testWithoutTheWristsTimeTheChangeIsWhenThePhoneHeardIt() {
    var log = LevelLog()
    _ = log.record(wire(elliptical(9)), at: at(77))
    XCTAssertEqual(log.changes.first?.at, start + 77)
  }

  func testSavedBesideTheWorkoutAndReadBack() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let log = yesterday()
    try log.save(to: folder)
    let read = try XCTUnwrap(LevelLog.load(from: folder))
    XCTAssertEqual(read.marks(endingAt: at(1200)).map(\.label), ["5", "8"])
    XCTAssertNil(LevelLog.load(from: folder.appendingPathComponent("none")), "a workout saved before 097")
  }

  func testNoChangesWritesNoFile() throws {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    try LevelLog().save(to: folder)
    XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(LevelLog.fileName).path))
  }
}
