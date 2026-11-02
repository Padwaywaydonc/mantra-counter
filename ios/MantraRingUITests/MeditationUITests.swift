import XCTest

final class MeditationUITests: XCTestCase {
    func testHoldingScreenOpensMeditation() {
        let app = XCUIApplication()
        app.launch()
        app.staticTexts["0"].press(forDuration: 1.5)
        let opened = app.staticTexts["Meditation"].waitForExistence(timeout: 3)

        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "after-hold"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertTrue(opened, "Meditation screen did not open after holding the counter")
    }
}
