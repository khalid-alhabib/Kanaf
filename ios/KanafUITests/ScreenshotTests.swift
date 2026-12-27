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
}
