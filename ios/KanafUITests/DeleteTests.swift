import XCTest

/// Deleting a log the way a person does: long-press it, choose Delete, confirm in the sheet.
/// Run with the local test server on port 5055 (Khalid has a log there).
final class DeleteTests: XCTestCase {
    func testDeleteLog() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-lang", "ar"]
        app.launchEnvironment = ["KANAF_DEBUG_TOKEN": "dev-khalid", "KANAF_BASE_URL": "http://127.0.0.1:5055",
                                 "KANAF_NOTOUR": "1", "KANAF_TOUCHES": "0", "KANAF_TAB": "1"]
        app.launch()
        let mine = app.staticTexts.containing(NSPredicate(format: "label CONTAINS 'خالد'")).firstMatch
        XCTAssertTrue(mine.waitForExistence(timeout: 10), "Khalid's log is on the Proof page")
        // Press and hold the log, then Delete in its menu.
        mine.press(forDuration: 1.2)
        let menuDelete = app.buttons["حذف"].firstMatch
        XCTAssertTrue(menuDelete.waitForExistence(timeout: 5), "Delete in the menu")
        menuDelete.tap()
        let sheetDelete = app.buttons["حذف"].firstMatch
        XCTAssertTrue(sheetDelete.waitForExistence(timeout: 5), "Delete in the sheet")
        sleep(1)
        print("SHEET|" + app.buttons.allElementsBoundByIndex.map(\.label).joined(separator: ","))
        sheetDelete.tap()
        sleep(3)
        XCTAssertFalse(mine.exists, "the log is gone")
    }
}
