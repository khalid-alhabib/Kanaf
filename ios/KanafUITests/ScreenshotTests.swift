import XCTest

/// Screenshots of the main screens, for checking a design change. Needs the local test server on :5055
/// (KANAF_DEBUG_TOKEN=devtoken). Saves PNGs to KANAF_SHOTS.
final class ScreenshotTests: XCTestCase {
    func launch(_ lang: String, extra: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-lang", lang]
        var env = ["KANAF_DEBUG_TOKEN": "devtoken", "KANAF_BASE_URL": "http://localhost:5055",
                   "KANAF_TOUCHES": "0", "KANAF_NOTOUR": "1"]
        extra.forEach { env[$0] = $1 }
        app.launchEnvironment = env
        app.launch()
        return app
    }

    func save(_ app: XCUIApplication, _ name: String) {
        guard let dir = ProcessInfo.processInfo.environment["KANAF_SHOTS"] else { return }
        try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/\(name).png"))
    }

    func tab(_ app: XCUIApplication, _ labels: [String]) {
        for l in labels where app.buttons[l].exists { app.buttons[l].tap(); return }
    }

    func testScreens() {
        for lang in ["ar", "en"] {
            let app = launch(lang)
            XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
            sleep(2); save(app, "\(lang)-today")
            tab(app, ["Numbers", "الأرقام"]); sleep(3); save(app, "\(lang)-numbers")
            app.swipeUp(); sleep(1); save(app, "\(lang)-numbers-2")
            tab(app, ["Settings", "الإعدادات"]); sleep(2)
            for _ in 0..<2 { app.swipeUp() }
            sleep(1); save(app, "\(lang)-settings")
            if lang == "en" {   // the reset button, for real: confirm it, then the message grows out of the island
                let reset = app.buttons["Reset the vs counter"]
                if reset.waitForExistence(timeout: 5) {
                    reset.tap(); sleep(1); save(app, "en-reset-ask")
                    let confirm = app.buttons["Reset"]
                    if confirm.waitForExistence(timeout: 5) { confirm.tap() }
                    usleep(900_000); save(app, "en-island-message")
                    sleep(5); save(app, "en-island-closed")
                }
            }
            app.terminate()
        }
    }

    /// The island message shows in front of the log screen, and the palm opens from Today.
    func testIslandAbovePalm() {
        let app = launch("ar", extra: ["KANAF_ISLAND_DEMO": "1"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let log = app.buttons["دوّن"]
        if log.waitForExistence(timeout: 5) { log.tap() }
        sleep(2)
        for i in 0..<14 { save(app, "island-open-\(i)") }        // frames while it opens
        save(app, "ar-island-over-log")
        sleep(2)
        for i in 0..<12 { save(app, "island-close-\(i)") }       // and while it closes
        sleep(5)
        app.swipeDown(velocity: .fast); sleep(1)
        let palm = app.buttons["palm"]
        if palm.waitForExistence(timeout: 5) { palm.tap(); sleep(2); save(app, "ar-palm-page") }
    }

    /// The island bubble frame by frame, slowed down 8×: for checking it grows from the island exactly.
    func testIslandFrames() {
        let app = launch("ar", extra: ["KANAF_ISLAND_DEMO": "1", "KANAF_ISLAND_SLOW": "1", "KANAF_ISLAND_RED": "1"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let start = Date()
        var i = 0
        while Date().timeIntervalSince(start) < 3 {
            save(app, String(format: "frame-%03d", i)); i += 1
        }
    }

    /// The island bubble can be swiped away: up, and it goes back into the island.
    func testIslandSwipeAway() {
        let app = launch("ar", extra: ["KANAF_ISLAND_DEMO": "1"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        let log = app.buttons["دوّن"]
        if log.waitForExistence(timeout: 5) { log.tap() }
        sleep(1); save(app, "ar-log-simple")
        sleep(3); save(app, "swipe-before")
        let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.09))
        from.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.0)))
        usleep(900_000); save(app, "swipe-after")
    }

    /// Pull to refresh, again and again: never «تعذّر الوصول إلى كنف» when the server is fine.
    func testPullToRefreshNoError() {
        let app = launch("ar")
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 20))
        sleep(2); save(app, "ar-today-five")
        let error = NSPredicate(format: "label CONTAINS %@", "تعذّر")
        for page in ["اليوم", "الأرقام", "اليوم"] {
            tab(app, [page]); sleep(1)
            for _ in 0..<3 {
                app.swipeDown(velocity: .fast)
                usleep(300_000)
                XCTAssertEqual(app.descendants(matching: .any).matching(error).count, 0, "error shown on \(page)")
                sleep(1)
                XCTAssertEqual(app.descendants(matching: .any).matching(error).count, 0, "error shown on \(page)")
            }
        }
    }
}
