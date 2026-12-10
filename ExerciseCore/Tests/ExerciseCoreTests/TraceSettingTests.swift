//  Story 102 (ea-aup): where the camera windows go. Only a usable address is on, and a test build sends only where
//  its launch says. The default (the Cockpit's own host on port 8318, a saved address winning) is BugKitTracing's,
//  tested there (TraceCollectorTests).

import XCTest

@testable import ExerciseCore

final class TraceSettingTests: XCTestCase {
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
