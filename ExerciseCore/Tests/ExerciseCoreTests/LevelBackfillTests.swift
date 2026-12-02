// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

// #425: a workout saved before 097 has no levels.json; its marks come from the Cockpit's events. The oracle is the
// Nov 30 elliptical as the Cockpit holds it (GET /workout, 2026-12-01): started with no numbers at 00:29:14Z, then
// level 5/5 at :27, 8/8 at 00:34:28, incline 0 at 00:45:32 and back to 8 at :38, a stray 21 at 01:28:08 four
// seconds before the end at 01:28:12. Ticks repeat the setting in force and must add no mark.

import ExerciseCore
import Foundation
import XCTest

final class LevelBackfillTests: XCTestCase {
  private let start = LevelBackfillTests.date("2026-12-01T00:29:14Z")
  private let end = LevelBackfillTests.date("2026-12-01T01:28:12Z")

  private static func date(_ iso: String) -> Date {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime]
    guard let date = f.date(from: iso) else { fatalError("bad fixture time \(iso)") }
    return date
  }

  private func machine(_ incline: Int?, _ intensity: Int?) -> Any {
    ["name": "Elliptical", "incline": incline as Any? ?? NSNull(), "intensity": intensity as Any? ?? NSNull()]
  }

  private func answer(_ events: [[String: Any]]) -> Data {
    (try? JSONSerialization.data(withJSONObject: ["ok": true, "events": events, "sessions": []])) ?? Data()
  }

  private var novemberThirty: [[String: Any]] {
    [
      ["type": "started", "at": "2026-12-01T00:29:14Z", "machine": machine(nil, nil)],
      ["type": "level", "at": "2026-12-01T00:29:27Z", "machine": machine(5, 5)],
      ["type": "tick", "at": "2026-12-01T00:30:00Z", "machine": machine(5, 5)],
      ["type": "level", "at": "2026-12-01T00:34:28Z", "machine": machine(8, 8)],
      ["type": "tick", "at": "2026-12-01T00:40:00Z", "machine": machine(8, 8)],
      ["type": "level", "at": "2026-12-01T00:45:32Z", "machine": machine(0, 8)],
      ["type": "level", "at": "2026-12-01T00:45:38Z", "machine": machine(8, 8)],
      ["type": "level", "at": "2026-12-01T01:28:08Z", "machine": machine(21, 8)],
      ["type": "ended", "at": "2026-12-01T01:28:12Z"],
      // Another day's workout in the same answer: outside the span, so no mark.
      ["type": "level", "at": "2026-12-01T16:01:00Z", "machine": machine(3, 3)],
    ]
  }

  func testNovemberThirtyMarksEachChangeOnceAndNotTheStray() throws {
    let log = try XCTUnwrap(LevelBackfill.log(status: 200, body: answer(novemberThirty), start: start, end: end))
    let marks = log.marks(endingAt: end)
    XCTAssertEqual(marks.map(\.label), ["5 ↗5", "8 ↗8", "↗0", "↗8"])
    XCTAssertEqual(marks.first?.at, Self.date("2026-12-01T00:29:27Z").timeIntervalSince1970)
  }

  func testTheLogKeepsTheStrayForTheMarksToDrop() throws {
    // The 21 is kept in the file, as a live log keeps it; only the marks leave it out (097's 5 s rule).
    let log = try XCTUnwrap(LevelBackfill.log(status: 200, body: answer(novemberThirty), start: start, end: end))
    XCTAssertEqual(log.changes.last?.label, "↗21")
  }

  func testAWorkoutEndingJustBeforeLendsNoSetting() throws {
    // A treadmill started 00:00:00Z ended at 00:28:14Z, a minute before the elliptical, on 3/↗1: its settings are
    // inside the 120 s slack by time but belong to another workout, so the elliptical's marks are Nov 30's alone.
    let before: [[String: Any]] = [
      [
        "type": "level", "at": "2026-12-01T00:28:10Z", "started_at": "2026-12-01T00:00:00Z",
        "machine": ["name": "Treadmill", "incline": 1, "intensity": 3],
      ]
    ]
    let ours = novemberThirty.map { event -> [String: Any] in
      var event = event
      event["started_at"] = "2026-12-01T00:29:14Z"
      return event
    }
    let log = try XCTUnwrap(LevelBackfill.log(status: 200, body: answer(before + ours), start: start, end: end))
    XCTAssertEqual(log.marks(endingAt: end).map(\.label), ["5 ↗5", "8 ↗8", "↗0", "↗8"])
  }

  func testTheWristStartingAMomentEarlierStillCounts() throws {
    let early: [[String: Any]] = [
      [
        "type": "level", "at": "2026-12-01T00:28:30Z", "started_at": "2026-12-01T00:28:20Z",
        "machine": machine(5, 5),
      ]
    ]
    let log = try XCTUnwrap(LevelBackfill.log(status: 200, body: answer(early), start: start, end: end))
    XCTAssertEqual(log.marks(endingAt: end).map(\.label), ["5 ↗5"])
  }

  func testNoAnswerNoChangesOrAnErrorMeansNoLog() {
    XCTAssertNil(LevelBackfill.log(status: nil, body: nil, start: start, end: end), "offline")
    XCTAssertNil(LevelBackfill.log(status: 403, body: answer(novemberThirty), start: start, end: end), "refused")
    XCTAssertNil(LevelBackfill.log(status: 200, body: Data("not json".utf8), start: start, end: end), "garbage")
    let ticksOnly: [[String: Any]] = [
      ["type": "started", "at": "2026-12-01T00:29:14Z", "machine": machine(nil, nil)],
      ["type": "tick", "at": "2026-12-01T00:30:00Z", "machine": machine(nil, nil)],
    ]
    XCTAssertNil(LevelBackfill.log(status: 200, body: answer(ticksOnly), start: start, end: end), "never set")
  }

  func testTheRequestAsksFromBeforeTheStartWithThePhonesOrigin() throws {
    let cockpit = try XCTUnwrap(URL(string: "https://cockpit.example"))
    let request = LevelBackfill.request(cockpit: cockpit, start: start)
    XCTAssertEqual(request.httpMethod, "GET")
    XCTAssertEqual(request.url?.path, "/workout")
    XCTAssertEqual(request.url?.query, "since=2026-12-01T00:19:14Z")
    XCTAssertEqual(request.value(forHTTPHeaderField: "Origin"), "https://cockpit.example")
  }
}
