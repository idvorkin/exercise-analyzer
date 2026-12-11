import XCTest

/// The exercise menu takes a tap while frames stream in (story 003, #394, ea-uwf). At the gym every touch on the
/// menu's rows was cancelled while recording: the menu was built inline in the HUD, which re-renders with every
/// camera frame, so its rows were rebuilt under the finger. The simulator has no camera, so the `SWING_FRAME_TICK`
/// launch hook stands in: the player's HUD with made-up frames at 30 a second, the count moving with each.
final class ExerciseMenuTapUITests: XCTestCase {
  override func setUp() {
    continueAfterFailure = false
  }

  func testMenuRowTakesATapWhileFramesUpdate() {
    let app = XCUIApplication()
    app.launchEnvironment["SWING_FRAME_TICK"] = "30"
    // Auto at every launch (the argument domain wins over the pick the last run saved), so the tap below always
    // changes the choice: a tap on the row already ticked would change nothing and pass on a menu that is broken.
    app.launchArguments += ["-exerciseMode", "auto"]
    app.launch()

    let menu = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Exercise: '")).firstMatch
    XCTAssertTrue(menu.waitForExistence(timeout: 30), "the HUD's exercise menu never showed")
    XCTAssertNotEqual(menu.label, "Exercise: Pistol Squat", "the pick must be a change")

    // The frames are flowing: the count moves on its own before the menu opens.
    let count = app.staticTexts["hud_count"]
    XCTAssertTrue(count.waitForExistence(timeout: 10), "no count on the HUD")
    let before = count.label
    let moving = NSPredicate(format: "label != %@", before)
    XCTAssertEqual(
      XCTWaiter.wait(for: [expectation(for: moving, evaluatedWith: count)], timeout: 5), .completed,
      "the count never moved: the frame-tick hook is not running")

    menu.tap()
    let row = app.buttons["Pistol Squat"]
    XCTAssertTrue(row.waitForExistence(timeout: 5), "the menu did not open on Pistol Squat's row")

    // Leave the simulator on Auto, as it was: the pick persisted, and a later smoke or screenshot run on this
    // simulator would otherwise analyze every clip as a pistol squat. Through the menu, because a `defaults delete`
    // from outside does not reach the app's cached defaults.
    addTeardownBlock {
      let auto = app.buttons["Auto-detect"]
      if !auto.exists { menu.tap() }
      XCTAssertTrue(auto.waitForExistence(timeout: 5), "the menu did not open on Auto-detect")
      auto.press(forDuration: 0.3)
      let restored = XCTNSPredicateExpectation(
        predicate: NSPredicate(format: "value == %@", "Auto-detect"), object: menu)
      XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 5), .completed, "the menu did not return to Auto-detect")
    }

    // A finger's touch, not a synthesized blip: a 0.3 s press outlasts ten frames, as a tap at the gym did. A bare
    // `tap()` slipped through the broken menu once in three runs (2026-12-10).
    row.press(forDuration: 0.3)

    let picked = NSPredicate(format: "label == %@", "Exercise: Pistol Squat")
    XCTAssertEqual(
      XCTWaiter.wait(for: [expectation(for: picked, evaluatedWith: menu)], timeout: 5), .completed,
      "the tap on Pistol Squat did not land; the menu reads \(menu.label)")

    // And the frames were still flowing after the pick, so the tap landed under them.
    let after = count.label
    let stillMoving = NSPredicate(format: "label != %@", after)
    XCTAssertEqual(
      XCTWaiter.wait(for: [expectation(for: stillMoving, evaluatedWith: count)], timeout: 5), .completed,
      "the count stopped moving")
  }
}
