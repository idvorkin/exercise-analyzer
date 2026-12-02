// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

import XCTest

@testable import ExerciseCore

/// Story 078 (#431): Trim end picks its end on a scrubber, as time from the workout's start.
final class WorkoutTrimScrubTests: XCTestCase {
  private let start = Date(timeIntervalSince1970: 1_000_000)

  /// Igor's elliptical of Nov 30, 4:29–5:28 PM: 58 min and some seconds.
  func testTheScrubberRunsFromAMinuteInToTheLastWholeMinute() {
    XCTAssertEqual(WorkoutTrimScrub.minutes(duration: 58 * 60 + 40), 1...58)
    XCTAssertEqual(WorkoutTrimScrub.minutes(duration: 2 * 60), 1...2)
    XCTAssertNil(WorkoutTrimScrub.minutes(duration: 119), "under two minutes has nothing to trim (story 078)")
  }

  func testAnEndSitsAtItsMinuteFromStartHeldToTheRange() {
    let range = 1...58
    XCTAssertEqual(WorkoutTrimScrub.minute(of: start.addingTimeInterval(48 * 60), start: start, in: range), 48)
    XCTAssertEqual(WorkoutTrimScrub.minute(of: start.addingTimeInterval(41 * 60 + 40), start: start, in: range), 42)
    XCTAssertEqual(WorkoutTrimScrub.minute(of: start.addingTimeInterval(58 * 60 + 40), start: start, in: range), 58)
    XCTAssertEqual(WorkoutTrimScrub.minute(of: start, start: start, in: range), 1)
  }

  func testAScrubberMinuteIsThatManyWholeMinutesAfterTheStart() {
    XCTAssertEqual(WorkoutTrimScrub.end(minute: 48, start: start), start.addingTimeInterval(2_880))
  }

  /// "like 48 minutes, as opposed to the physical time" (#431).
  func testTimeFromStartIsSaidInMinutesThenHours() {
    XCTAssertEqual(WorkoutTrimScrub.elapsed(minutes: 48), "48 min")
    XCTAssertEqual(WorkoutTrimScrub.elapsed(minutes: 60), "1 h 0 min")
    XCTAssertEqual(WorkoutTrimScrub.elapsed(minutes: 72), "1 h 12 min")
    XCTAssertEqual(WorkoutTrimScrub.elapsed(81 * 60 + 59), "1 h 21 min")
    XCTAssertEqual(WorkoutTrimScrub.elapsed(-5), "0 min")
  }
}
