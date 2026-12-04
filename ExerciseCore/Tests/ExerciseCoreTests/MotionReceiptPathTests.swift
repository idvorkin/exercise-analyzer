// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Story 099 (ea-nm6): what counts as a saved owner is read from disk only, and a link only memory knows is kept apart.

import XCTest

@testable import ExerciseCore

final class MotionReceiptPathTests: XCTestCase {
  private let m = String(repeating: "e", count: 32)
  private var root: URL!

  override func setUp() {
    root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
  }

  override func tearDown() { try? FileManager.default.removeItem(at: root) }

  /// The workout owns the motion in memory after an earlier save failed: a second failure must still keep it apart.
  func testALinkOnlyMemoryKnowsMustBeKeptApart() throws {
    var row = StoredWorkout(id: "a", start: Date(timeIntervalSince1970: 1000), end: Date(timeIntervalSince1970: 2000))
    try WorkoutIndex(workouts: [row]).save(root: root)
    row.motionID = m
    XCTAssertTrue(WorkoutIndex.mustKeepApart(m, root: root), "only memory names it")

    var links = PendingMotionLinks()
    links.add(motion: m, owner: "a")
    try links.save(root: root)
    XCTAssertFalse(WorkoutIndex.mustKeepApart(m, root: root), "the kept link names it")

    try PendingMotionLinks().save(root: root)
    try WorkoutIndex(workouts: [row]).save(root: root)
    XCTAssertFalse(WorkoutIndex.mustKeepApart(m, root: root), "the saved list names it")
  }

  /// A receipt's check reads a damaged list without setting it aside: only launch does that.
  func testCheckingAReceiptLeavesADamagedListAlone() throws {
    let list = root.appendingPathComponent(WorkoutIndex.fileName)
    try Data("not json".utf8).write(to: list)
    XCTAssertFalse(WorkoutIndex.savesMotion(m, root: root))
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path), [WorkoutIndex.fileName])
    XCTAssertEqual(try Data(contentsOf: list), Data("not json".utf8))
  }

  /// A list with one row this build cannot read still answers for the rows it can, and is left as it is.
  func testAListWithAnUnreadableRowStillAnswersAndIsLeftAlone() throws {
    var row = StoredWorkout(id: "a", start: Date(timeIntervalSince1970: 1000), end: Date(timeIntervalSince1970: 2000))
    row.motionID = m
    let encoded = try JSONEncoder().encode(WorkoutIndex(workouts: [row]))
    var json = try JSONSerialization.jsonObject(with: encoded) as? [String: Any]
    var rows = json?["workouts"] as? [Any] ?? []
    rows.append(["id": 7])
    json?["workouts"] = rows
    let list = root.appendingPathComponent(WorkoutIndex.fileName)
    try JSONSerialization.data(withJSONObject: json ?? [:]).write(to: list)
    XCTAssertTrue(WorkoutIndex.savesMotion(m, root: root))
    XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.path), [WorkoutIndex.fileName])
  }
}
