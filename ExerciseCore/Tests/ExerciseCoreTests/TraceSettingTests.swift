//  Story 102 (ea-aup): where the camera windows go. The default is the Cockpit's own host on port 8318; a saved
//  address wins, a cleared one is off, and a test build sends only where its launch says.

import XCTest

@testable import ExerciseCore

final class TraceSettingTests: XCTestCase {
  let cockpit = URL(string: "https://cockpit.example.ts.net")

  func testTheDefaultIsTheCockpitsHostOnPort8318() {
    let expected = "https://cockpit.example.ts.net:8318/v1/traces"
    XCTAssertEqual(TraceSetting.defaultAddress(cockpit: cockpit), expected)
    XCTAssertEqual(
      TraceSetting.defaultAddress(cockpit: URL(string: "https://Cockpit.Example.ts.net:8443/builds/?x=1")), expected)
    XCTAssertEqual(TraceSetting.state(TraceSetting.defaultAddress(cockpit: cockpit)), .on)
  }

  func testNoCockpitMeansNoDefault() {
    XCTAssertEqual(TraceSetting.defaultAddress(cockpit: nil), "")
    for none in ["https://no-address.invalid", "http://cockpit.example", "cockpit.example", "https://"] {
      XCTAssertEqual(TraceSetting.defaultAddress(cockpit: URL(string: none)), "", none)
    }
  }

  func testASavedAddressWinsAndAClearedOneStaysCleared() {
    XCTAssertEqual(TraceSetting.address(saved: nil, cockpit: cockpit), "https://cockpit.example.ts.net:8318/v1/traces")
    XCTAssertEqual(TraceSetting.address(saved: "", cockpit: cockpit), "", "cleared stays off")
    XCTAssertEqual(TraceSetting.address(saved: " https://mine.example/ ", cockpit: cockpit), "https://mine.example/")
    XCTAssertEqual(TraceSetting.address(saved: nil, cockpit: nil), "")
  }

  func testOnlyAnAddressThatCanBeUsedIsOn() {
    for off in ["", "  "] { XCTAssertEqual(TraceSetting.state(off), .off) }
    for on in ["https://collector.example:1234/v1/traces", "http://127.0.0.1:4318/v1/traces"] {
      XCTAssertEqual(TraceSetting.state(on), .on, on)
    }
    for wrong in ["http://collector.example/", "collector.example", "https://", "https://me:pw@collector.example/"] {
      XCTAssertEqual(TraceSetting.state(wrong), .wrong, wrong)
    }
  }

  func testATestBuildSendsOnlyToTheCollectorItsLaunchNames() {
    let setting = "https://collector.example/v1/traces"
    let test = "http://127.0.0.1:4318/v1/traces"
    XCTAssertEqual(TraceSetting.collector(hook: nil, testBuild: false, setting: setting), setting, "the phone")
    XCTAssertEqual(TraceSetting.collector(hook: nil, testBuild: true, setting: setting), "", "a simulator")
    XCTAssertEqual(TraceSetting.collector(hook: test, testBuild: true, setting: setting), test)
    XCTAssertEqual(TraceSetting.collector(hook: "", testBuild: true, setting: setting), "", "an empty hook is none")
  }
}
