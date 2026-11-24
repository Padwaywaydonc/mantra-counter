import XCTest

final class MeditationUITests: XCTestCase {
    func testHoldingScreenOpensMeditation() {
        let app = XCUIApplication()
        app.launch()
        app.staticTexts["todayCount"].press(forDuration: 1.5)
        let opened = app.staticTexts["Meditation"].waitForExistence(timeout: 3)

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "after-hold"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(opened, "Meditation screen did not open after holding the counter")
    }

    func testButtonOpensMeditation() {
        let app = XCUIApplication()
        app.launch()
        app.buttons["startMeditation"].tap()
        XCTAssertTrue(app.staticTexts["Meditation"].waitForExistence(timeout: 3),
                      "Meditation screen did not open from the button")
    }

    func testMeditationStartsByItselfAfterTenSeconds() {
        let app = XCUIApplication()
        app.launch()
        app.staticTexts["todayCount"].press(forDuration: 1.5)
        XCTAssertTrue(app.staticTexts["Meditation"].waitForExistence(timeout: 3))
        let started = app.staticTexts["time left"].waitForExistence(timeout: 14)

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "auto-started"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(started, "Meditation did not start by itself after the 10 s choice window")
    }

    func testHistoryScreenshot() {
        let app = XCUIApplication()
        app.launchArguments = ["-screenshotDemo"]
        app.launch()
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["History"].waitForExistence(timeout: 3))

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "history"
        shot.lifetime = .keepAlways
        add(shot)
    }
}
