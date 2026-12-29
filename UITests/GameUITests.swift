import XCTest

@MainActor
final class GameUITests: XCTestCase {
    private func capture(_ name: String) {
        let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    private func drag(_ app: XCUIApplication, _ from: CGVector, _ to: CGVector) {
        app.coordinate(withNormalizedOffset: from)
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to), withVelocity: 500, thenHoldForDuration: 0.3)
    }

    func testFingerShovelsSnow() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Sazlama"].waitForExistence(timeout: 20))
        capture("0-start")
        drag(app, CGVector(dx: 0.45, dy: 0.78), CGVector(dx: 0.45, dy: 0.45))
        capture("1-push")
        drag(app, CGVector(dx: 0.4, dy: 0.52), CGVector(dx: 0.9, dy: 0.52))
        drag(app, CGVector(dx: 0.35, dy: 0.3), CGVector(dx: 0.66, dy: 0.43))
        capture("2-after")
    }
}
