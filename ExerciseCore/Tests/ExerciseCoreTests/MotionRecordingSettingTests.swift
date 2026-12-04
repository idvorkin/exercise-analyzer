// Ultralytics 🚀 AGPL-3.0 License - https://ultralytics.com/license

//  Stories 098 and 100 (ea-bgl; Igor: "Let's do auto record"): every workout records motion unless the phone's
//  Settings switched it off, and the switch reaches the watch in the status the phone already sends.

import XCTest

@testable import ExerciseCore

final class MotionRecordingSettingTests: XCTestCase {
  private var defaults: UserDefaults!
  private let suite = "MotionRecordingSettingTests-\(UUID().uuidString)"

  override func setUp() { defaults = UserDefaults(suiteName: suite) }
  override func tearDown() { defaults.removePersistentDomain(forName: suite) }

  private func status(recordMotion: Bool?) -> WatchStatus {
    var status = WatchStatus(
      recording: false, frame: FrameStatus(personSeen: false, clippedEdges: [], coverage: 0), reps: 0, phase: "",
      elapsed: 0, camera: "", exercise: "")
    status.recordMotion = recordMotion
    return status
  }

  /// A watch that never heard from the phone records: on is the default.
  func testOnUntilThePhoneSaysOff() {
    XCTAssertTrue(MotionRecordingSetting.isOn(defaults))
  }

  /// The old watch switch was off by default; that stored "off" must not turn auto record off.
  func testTheOldWatchSwitchIsIgnored() {
    defaults.set(false, forKey: "recordWorkoutMotion")
    XCTAssertTrue(MotionRecordingSetting.isOn(defaults))
  }

  func testThePhonesOffIsRememberedAndOnTurnsItBack() {
    MotionRecordingSetting.take(status(recordMotion: false), into: defaults)
    XCTAssertFalse(MotionRecordingSetting.isOn(defaults))
    MotionRecordingSetting.take(status(recordMotion: nil), into: defaults)
    XCTAssertFalse(MotionRecordingSetting.isOn(defaults), "an older phone that says nothing changes nothing")
    MotionRecordingSetting.take(status(recordMotion: true), into: defaults)
    XCTAssertTrue(MotionRecordingSetting.isOn(defaults))
  }

  func testTheSwitchTravelsInTheStatusAndAnOlderPhoneSaysNothing() throws {
    let off = try JSONDecoder().decode(
      WatchStatus.self, from: JSONEncoder().encode(status(recordMotion: false)))
    XCTAssertEqual(off.recordMotion, false)
    var json = try XCTUnwrap(
      JSONSerialization.jsonObject(with: JSONEncoder().encode(status(recordMotion: true))) as? [String: Any])
    json["recordMotion"] = nil
    let older = try JSONDecoder().decode(WatchStatus.self, from: JSONSerialization.data(withJSONObject: json))
    XCTAssertNil(older.recordMotion)
  }

  /// The phone's own switch: on at first, and what it sends.
  func testThePhonesSwitchIsOnAtFirstAndSent() {
    XCTAssertTrue(MotionRecordingSetting.phoneSwitch(defaults))
    defaults.set(false, forKey: MotionRecordingSetting.phoneKey)
    XCTAssertFalse(MotionRecordingSetting.phoneSwitch(defaults))
  }
}
