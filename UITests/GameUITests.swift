import XCTest

@MainActor
final class GameUITests: XCTestCase {
    func testStreetAppears() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.buttons["Sazlama"].waitForExistence(timeout: 20))
    }
}
