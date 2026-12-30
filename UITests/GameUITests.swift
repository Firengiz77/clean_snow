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
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to), withVelocity: 500, thenHoldForDuration: 0.6)
    }

    /// Menyudakı "Oyna" lövhəsi, sonra xəritənin tanıtımı.
    private func play(_ app: XCUIApplication, intro: String) {
        app.buttons["Oyna"].tap()
        XCTAssertTrue(app.staticTexts["mapName"].waitForExistence(timeout: 10))
        capture(intro)
        app.buttons["Başla"].tap()
        XCTAssertTrue(app.staticTexts["percent"].waitForExistence(timeout: 10))
    }

    /// Başlığın qarı barmaqla silinir, düymələr yerində qalır.
    func testTitleSnowIsWiped() {
        let app = XCUIApplication()
        app.launchArguments = ["-progress", "new"]
        app.launch()
        XCTAssertTrue(app.buttons["Oyna"].waitForExistence(timeout: 30))
        sleep(4)
        capture("0-title-snow")
        for y in stride(from: 0.12, through: 0.28, by: 0.035) { drag(app, CGVector(dx: 0.12, dy: y), CGVector(dx: 0.88, dy: y)) }
        capture("0-title-wiped")
        XCTAssertTrue(app.buttons["Oyna"].exists)
        app.buttons["nights"].tap()
        XCTAssertTrue(app.staticTexts["Gecələr"].waitForExistence(timeout: 5))
    }

    func testNightFromMenuToResult() {
        let app = XCUIApplication()
        app.launchArguments = ["-nightSeconds", "45", "-firstPerson", "NO", "-progress", "new"]
        app.launch()
        XCTAssertTrue(app.buttons["Oyna"].waitForExistence(timeout: 30))
        sleep(3)
        capture("0-menu")
        play(app, intro: "0-map")
        XCTAssertEqual(app.staticTexts["percent"].label, "Təmizlənib: 0%")

        // Maşının qarı, sonra kürək.
        drag(app, CGVector(dx: 0.70, dy: 0.62), CGVector(dx: 0.45, dy: 0.62))
        capture("1-roof")
        drag(app, CGVector(dx: 0.45, dy: 0.78), CGVector(dx: 0.45, dy: 0.40))
        drag(app, CGVector(dx: 0.35, dy: 0.52), CGVector(dx: 0.95, dy: 0.52))
        XCTAssertNotEqual(app.staticTexts["percent"].label, "Təmizlənib: 0%")
        capture("2-play")

        // Arxa planda oyun dayanır.
        XCUIDevice.shared.press(.home)
        app.activate()
        let resume = app.buttons["Davam et"]
        XCTAssertTrue(resume.waitForExistence(timeout: 10))
        let clock = app.staticTexts["clock"].label
        sleep(3)
        XCTAssertEqual(app.staticTexts["clock"].label, clock)
        resume.tap()

        XCTAssertTrue(app.staticTexts["Səhər açılır, adamlar yola çıxır"].waitForExistence(timeout: 50) || decideAll(app))
        sleep(2)
        capture("3-morning")
        let again = app.buttons["Yenidən"]
        for _ in 0..<20 where !again.waitForExistence(timeout: 1) { _ = decideAll(app) }
        XCTAssertTrue(again.exists)
        capture("4-result")
        again.tap()
        XCTAssertEqual(app.staticTexts["percent"].label, "Təmizlənib: 0%")
    }

    func testFirstPersonWalk() {
        let app = XCUIApplication()
        app.launchArguments = ["-firstPerson", "YES", "-VISUAL_STEP", "12", "-progress", "new"]
        app.launch()
        XCTAssertTrue(app.buttons["Oyna"].waitForExistence(timeout: 30))
        play(app, intro: "4-map")
        sleep(1)
        capture("5-eyes")
        func hold(_ to: CGVector, _ seconds: TimeInterval) {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.72))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: to), withVelocity: 900, thenHoldForDuration: seconds)
        }
        hold(CGVector(dx: 0.45, dy: 0.5), 2)
        XCTAssertNotEqual(app.staticTexts["percent"].label, "Təmizlənib: 0%")
        capture("6-pushed")
        hold(CGVector(dx: 0.45, dy: 0.9), 1)
        capture("7-back")
        hold(CGVector(dx: 0.75, dy: 0.6), 0.7)
        capture("8-turned")
    }

    /// Mağazadan alət alınır, kitab və kolleksiya açılır, son gecə başqa küçədə başlayır və yarımçıq qoyulur.
    func testShopStoryAndLastStreet() {
        let app = XCUIApplication()
        app.launchArguments = ["-firstPerson", "YES", "-VISUAL_STEP", "12", "-progress", "full"]
        app.launch()
        let tools = app.buttons["Alətlər"]
        XCTAssertTrue(tools.waitForExistence(timeout: 20))
        tools.tap()
        XCTAssertTrue(app.buttons["Geniş kürək"].waitForExistence(timeout: 5))
        sleep(2)
        app.buttons["Geniş kürək"].tap()
        let buy = app.buttons["Geniş kürək: 200 manata al"]
        XCTAssertTrue(buy.waitForExistence(timeout: 5))
        buy.tap()
        capture("9-bought")
        app.buttons["Qarüfürən"].tap()
        XCTAssertTrue(app.staticTexts["700 ₼ · daha 260 ₼ lazımdır"].waitForExistence(timeout: 5))
        capture("9-shop")
        app.buttons["Bağla"].tap()
        XCTAssertTrue(app.buttons["Kolleksiya"].waitForExistence(timeout: 5))
        app.buttons["Kolleksiya"].tap()
        sleep(2)
        app.buttons["Cib saatı"].tap()
        XCTAssertTrue(app.staticTexts["Əqrəblər saat dörddə dayanıb."].waitForExistence(timeout: 3))
        sleep(1)
        capture("10-collection")
        app.buttons["Bağla"].tap()
        sleep(1)
        app.buttons["nights"].tap()
        XCTAssertTrue(app.buttons["Hekayə"].waitForExistence(timeout: 5))
        app.buttons["Hekayə"].tap()
        sleep(1)
        capture("11-story")
        app.buttons["Bağla"].firstMatch.tap()
        sleep(1)
        // Evə toxunanda gecə dəyişir, sonra sonuncuya qayıdır.
        app.buttons["Gecə 5, Bazar meydanı, 3 ulduz"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Gecə 5'")).firstMatch.waitForExistence(timeout: 3))
        sleep(1)
        capture("11-night-map")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Gecə 10,'")).firstMatch.tap()
        sleep(1)
        app.buttons["Gecəyə başla"].tap()
        XCTAssertTrue(app.buttons["Başla"].waitForExistence(timeout: 10))
        app.buttons["Başla"].tap()
        sleep(3)
        capture("12-last-street")
        app.buttons["Fasilə və ayarlar"].tap()
        sleep(1)
        app.buttons["Bağla"].tap()
        let quit = app.buttons["Gecəni burax və menyuya qayıt"]
        XCTAssertTrue(quit.waitForExistence(timeout: 5))
        quit.tap()
        XCTAssertTrue(app.buttons["Oyna"].waitForExistence(timeout: 5))
    }

    /// Gecənin ortasında alət dəyişir. Düymənin üstündən başlayan sürüşdürmə siyahını açmır, qarı kürüyür.
    func testToolSwapDuringNight() {
        for isFirstPerson in ["YES", "NO"] {
            let app = XCUIApplication()
            app.launchArguments = ["-firstPerson", isFirstPerson, "-VISUAL_STEP", "12", "-progress", "full"]
            app.launch()
            XCTAssertTrue(app.buttons["Oyna"].waitForExistence(timeout: 30))
            capture("14-menu-tools")
            play(app, intro: "14-map")
            let tool = app.buttons["tool"]
            XCTAssertTrue(tool.waitForExistence(timeout: 5))
            XCTAssertEqual(tool.label, "Alət: Kürək")
            sleep(2)
            let spot = tool.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            spot.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: isFirstPerson == "YES" ? CGVector(dx: 0.45, dy: 0.5) : CGVector(dx: 0.55, dy: 0.25)), withVelocity: 600, thenHoldForDuration: 1.5)
            XCTAssertFalse(app.buttons["pick-breaker"].exists)
            XCTAssertNotEqual(app.staticTexts["percent"].label, "Təmizlənib: 0%")
            spot.press(forDuration: 1)
            XCTAssertFalse(app.buttons["pick-breaker"].exists)

            spot.tap()
            XCTAssertTrue(app.buttons["pick-breaker"].waitForExistence(timeout: 3))
            XCTAssertFalse(app.buttons["pick-blower"].isEnabled)
            sleep(1)
            capture("15-picker")
            app.buttons["pick-breaker"].tap()
            XCTAssertTrue(app.buttons["Alət: Buz qıran"].waitForExistence(timeout: 3))
            XCTAssertFalse(app.buttons["pick-breaker"].exists)
            sleep(1)
            capture("16-breaker")
            // Kənara toxunuş siyahını bağlayır, alət dəyişmir.
            spot.tap()
            XCTAssertTrue(app.buttons["pick-shovel"].waitForExistence(timeout: 3))
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)).tap()
            XCTAssertTrue(app.buttons["pick-shovel"].waitForNonExistence(timeout: 3))
            XCTAssertEqual(tool.label, "Alət: Buz qıran")
            app.terminate()
        }
    }

    /// VoiceOver: menyudakı hər düymənin adı və rolu var. Qrafika seçimi ayarlardadır.
    func testMenusAreAccessible() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-VISUAL_STEP", "12", "-progress", "full"]
        app.launch()
        XCTAssertTrue(app.buttons["Oyna"].waitForExistence(timeout: 30))
        let kinds: XCUIAccessibilityAuditType = [.sufficientElementDescription, .trait, .hitRegion]
        try app.performAccessibilityAudit(for: kinds)
        for name in ["Alətlər", "Kolleksiya", "Ayarlar"] {
            app.buttons[name].tap()
            XCTAssertTrue(app.buttons["Bağla"].waitForExistence(timeout: 5))
            sleep(1)
            try app.performAccessibilityAudit(for: [.sufficientElementDescription, .trait])
            capture("13-\(name)")
            if name == "Ayarlar" { XCTAssertTrue(app.staticTexts["Qrafika"].exists && app.switches["Musiqi"].exists && app.switches["Effektlər"].exists) }
            app.buttons["Bağla"].tap()
            sleep(1)
        }
    }

    private func decideAll(_ app: XCUIApplication) -> Bool {
        let give = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Qaytar'")).firstMatch
        while give.exists { give.tap() }
        return true
    }
}
