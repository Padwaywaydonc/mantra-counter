import XCTest

/// App Store screenshots: run on the largest iPhone simulator (6.9") in CI.
final class StoreScreenshotsUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-screenshotDemo"]
        app.launch()
    }

    func testStoreScreenshots() {
        XCTAssertTrue(app.staticTexts["todayCount"].waitForExistence(timeout: 5))
        snap("1-counter")

        app.buttons["startMeditation"].tap()
        XCTAssertTrue(app.staticTexts["Meditation"].waitForExistence(timeout: 3))
        snap("2-meditation")
        app.buttons["Close"].firstMatch.tap()

        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.staticTexts["History"].waitForExistence(timeout: 3))
        snap("3-history")
        app.navigationBars.buttons.firstMatch.tap()

        app.navigationBars.buttons.element(boundBy: app.navigationBars.buttons.count - 1).tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 3))
        snap("4-settings")
    }

    private func snap(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
