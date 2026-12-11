// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Stories 098 and 099 (ea-w8o): a workout keeps its motion id through a trim, its undo, a merge and a sync; a delete
//  takes its own and no other's. And what the overlap check calls a pass.

import XCTest

@testable import ExerciseCore

final class WorkoutMotionOwnershipTests: XCTestCase {
  private func at(_ minutes: Double) -> Date { Date(timeIntervalSince1970: 1_000_000 + minutes * 60) }

  private func workout(
    _ id: String, _ from: Double, _ to: Double, motion: String?, device: String? = nil
  ) -> StoredWorkout {
    var workout = StoredWorkout(id: id, start: at(from), end: at(to), device: device)
    workout.motionID = motion
    return workout
  }

  private func motion(_ index: WorkoutIndex) -> [String: String?] {
    Dictionary(uniqueKeysWithValues: index.workouts.map { ($0.id, $0.motionID) })
  }

  func testTrimAndUndoTrimKeepTheID() throws {
    var index = WorkoutIndex(workouts: [workout("a", 0, 60, motion: "ma")])
    index.trimEnd(index.workouts[0], to: at(40), now: at(90))
    XCTAssertEqual(motion(index), ["a": "ma"])
    index.extendEnd(index.workouts[0], to: at(60), now: at(91))
    XCTAssertEqual(motion(index), ["a": "ma"])
  }

  /// Two workouts shown as one line: each keeps its own id, and deleting the line takes both and nobody else's.
  func testDeletingAMergedLineTakesItsPartsAndNoOther() throws {
    var index = WorkoutIndex(workouts: [
      workout("a", 0, 30, motion: "ma"), workout("b", 31, 60, motion: "mb"), workout("c", 600, 660, motion: "mc"),
    ])
    let line = try XCTUnwrap(index.sessions().first { $0.contains(at(10)) })
    XCTAssertTrue(line.contains(at(45)), "the two are one line")
    XCTAssertEqual(Set(index.removeSession(line).compactMap(\.motionID)), ["ma", "mb"])
    XCTAssertEqual(motion(index), ["c": "mc"])
  }

  /// Trim end drops a whole later part: its file stays and counts, through an undo, a second trim and a save, until
  /// the workout that is left is deleted.
  func testATrimmedAwayPartsMotionGoesWithTheWorkoutThatIsLeft() throws {
    let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: root) }
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    let ids = (0..<4).map { _ in WorkoutMotionID.make() }
    for id in ids { try Data(count: 10).write(to: root.appendingPathComponent(WorkoutMotionID.fileName(id))) }
    var index = WorkoutIndex(workouts: [
      workout("a", 0, 30, motion: ids[0]), workout("b", 31, 60, motion: ids[1]), workout("c", 61, 90, motion: ids[2]),
      workout("other", 600, 660, motion: ids[3]),
    ])
    func line() throws -> StoredWorkout { try XCTUnwrap(index.sessions().first { $0.contains(at(5)) }) }
    index.trimEnd(try line(), to: at(60.5), now: at(700))
    XCTAssertEqual(index.workouts.map(\.id), ["a", "b", "other"])
    index.trimEnd(try line(), to: at(20), now: at(701))
    XCTAssertEqual(index.workouts.map(\.id), ["a", "other"])
    index.extendEnd(try line(), to: at(90), now: at(702))
    index = try JSONDecoder().decode(WorkoutIndex.self, from: JSONEncoder().encode(index))
    XCTAssertEqual(WorkoutMotionStore.totalBytes(root: root), 40, "trimmed motion is kept and counted")

    let before = index
    let gone = index.removeSession(try line())
    let owned = before.ownMotionIDs(of: gone.map(\.id))
    XCTAssertEqual(Set(owned), Set(ids[0...2]))
    for id in owned { try WorkoutMotionStore.remove(id: id, root: root) }
    XCTAssertEqual(WorkoutMotionStore.names(root: root), [WorkoutMotionID.fileName(ids[3])])
  }

  func testALateEndingAttachesMotionToTheTrimSurvivor() throws {
    var index = WorkoutIndex(workouts: [
      workout("a", 0, 30, motion: "ma"), workout("b", 31, 60, motion: "mb"),
      workout("placeholder", 61, 90, motion: nil),
      workout("other", 600, 660, motion: "other-motion"),
    ])
    let first = index.trimEnd(index.sessions()[0], to: at(60.5), now: at(700), trackingMotionOf: "placeholder")
    XCTAssertEqual(first.removed.map(\.id), ["placeholder"])
    XCTAssertEqual(first.motionOwner, "b")
    let second = index.trimEnd(index.sessions()[0], to: at(20), now: at(701), trackingMotionOf: first.motionOwner)
    XCTAssertEqual(second.removed.map(\.id), ["b"])
    let owner = try XCTUnwrap(second.motionOwner)
    XCTAssertEqual(owner, "a")
    XCTAssertEqual(index.workouts.first { $0.id == owner }?.untrimmedEnd, at(90))
    XCTAssertTrue(index.keepTrimmedMotion("late-motion", on: owner))
    XCTAssertEqual(index.workouts.map(\.id), ["a", "other"])
    XCTAssertEqual(Set(index.ownMotionIDs(of: [owner])), ["ma", "mb", "late-motion"])
    XCTAssertEqual(index.ownMotionIDs(of: ["other"]), ["other-motion"])

    index.removeSession(index.sessions()[0])
    XCTAssertFalse(index.keepTrimmedMotion("late-motion", on: owner))
    XCTAssertEqual(index.workouts.map(\.id), ["other"])
  }

  func testTheIDSurvivesTheFileAndAnOlderRowHasNone() throws {
    let saved = try JSONEncoder().encode(workout("a", 0, 60, motion: "ma"))
    XCTAssertEqual(try JSONDecoder().decode(StoredWorkout.self, from: saved).motionID, "ma")
    let older = try JSONEncoder().encode(workout("a", 0, 60, motion: nil))
    let json = try XCTUnwrap(String(bytes: older, encoding: .utf8))
    XCTAssertFalse(json.contains("motionID"))
    XCTAssertNil(try JSONDecoder().decode(StoredWorkout.self, from: older).motionID)
  }

  func testTheIDTravelsOnTheWire() throws {
    var wire = WorkoutWire(startedAt: 1000)
    let json = try XCTUnwrap(String(bytes: try JSONEncoder().encode(wire), encoding: .utf8))
    XCTAssertFalse(json.contains("motionID"))
    wire.motionID = "ma"
    XCTAssertEqual(try JSONDecoder().decode(WorkoutWire.self, from: JSONEncoder().encode(wire)).motionID, "ma")
  }

  /// Another device's rows come and go; this phone's own keep their ids.
  func testASyncKeepsThisDevicesIDs() {
    var index = WorkoutIndex(workouts: [workout("a", 0, 60, motion: "ma")])
    _ = index.merge(
      remote: [
        workout("b", 100, 160, motion: "mb", device: "ipad"), workout("a", 0, 60, motion: nil, device: "phone"),
      ],
      tombstones: [:], me: "phone")
    XCTAssertEqual(motion(index), ["a": "ma", "b": "mb"])
  }

  /// Deleted on another device: this phone's own motion goes; one from another device is not this phone's to take.
  func testADeleteFromAnotherDeviceNamesOnlyThisPhonesMotion() {
    var trimmed = workout("a", 0, 60, motion: "ma")
    trimmed.trimmedMotionIDs = ["trimmed-motion"]
    let before = WorkoutIndex(workouts: [
      trimmed, workout("b", 100, 160, motion: "mb", device: "ipad"),
      workout("c", 200, 260, motion: "mc"), workout("d", 300, 360, motion: nil),
    ])
    var after = before
    let result = after.merge(
      remote: [], tombstones: ["a": at(900), "b": at(900), "d": at(900)], me: "phone")
    XCTAssertEqual(before.ownMotionIDs(of: result.removedIDs), ["ma", "trimmed-motion"])
    XCTAssertEqual(motion(after), ["c": "mc"])
  }

  // MARK: - The overlap check

  private typealias Turn = MotionOverlapVerdict.Turn

  private func verdict(
    normal: Turn = Turn(normal: 50), fast: Turn = Turn(accelerometer: 800, deviceMotion: 200),
    both: Turn = Turn(normal: 50, accelerometer: 800, deviceMotion: 200), again: Turn = Turn(normal: 50),
    accelerometerHz: Double = 800, motionHz: Double = 200
  ) -> MotionOverlapVerdict {
    .of(
      normal: normal, fast: fast, both: both, again: again, normalHz: 50, accelerometerHz: accelerometerHz,
      motionHz: motionHz)
  }

  func testSteadySensorsPass() {
    XCTAssertEqual(verdict().line, "Done: pass")
    XCTAssertTrue(verdict(normal: Turn(normal: 46), again: Turn(normal: 45)).pass)
  }

  func testASlowedNormalSensorFails() {
    XCTAssertEqual(
      verdict(both: Turn(normal: 30, accelerometer: 800, deviceMotion: 200)).line,
      "Done: fail (normal slowed by fast)")
    XCTAssertFalse(verdict(again: Turn(normal: 0)).pass)
  }

  func testASlowedOrMissingFastSensorFails() {
    XCTAssertFalse(verdict(both: Turn(normal: 50, accelerometer: 400, deviceMotion: 200)).pass)
    XCTAssertFalse(verdict(fast: Turn()).pass)
    XCTAssertEqual(verdict(accelerometerHz: 0, motionHz: 0).reason, "no fast sensors")
  }

  func testAnErrorInAnyTurnFails() {
    XCTAssertFalse(verdict(again: Turn(normal: 50, failed: true)).pass)
  }
}
