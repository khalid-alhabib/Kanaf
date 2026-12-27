import XCTest

/// Taps every button on every page, in Arabic and in English, against the local test server.
/// Each tap is recorded as: opened something, changed the screen, no visible change, or crashed.
/// Run with the local server on port 5055 (scratchpad/webserve.sh). Writes only to its demo database.
final class EveryButtonTests: XCTestCase {
    // Tab names in both languages, in order.
    let tabs = [("اليوم", "Today"), ("الإثبات", "Proof"), ("كلمات", "Words"), ("الأرقام", "Numbers"), ("الإعدادات", "Settings")]
    // Never tapped by the sweep: signing out, deleting, and switching language (tested on its own below).
    let skip = ["خروج", "Sign out", "حذف", "Delete", "English", "عربي", "Back", "رجوع"]
    // Ways out of whatever a tap opened.
    let exits = ["إلغاء", "Cancel", "إغلاق", "Close", "فهمت", "Got it", "الحمد لله", "Alhamdulillah", "حسنًا", "OK",
                 "تخطَّ", "Skip", "بإذن الله", "Done", "تم"]

    var results: [String] = []

    override func setUp() { continueAfterFailure = true }

    func launch(_ lang: String, tour: Bool = false, extra: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-lang", lang, "-mathFacts", "YES"]
        var env = ["KANAF_DEBUG_TOKEN": "devtoken", "KANAF_BASE_URL": "http://localhost:5055", "KANAF_TOUCHES": "0"]
        env[tour ? "KANAF_TOUR" : "KANAF_NOTOUR"] = "1"
        extra.forEach { env[$0] = $1 }
        app.launchEnvironment = env
        app.launch()
        return app
    }

    func record(_ lang: String, _ page: String, _ label: String, _ status: String) {
        let line = "RESULT|\(lang)|\(page)|\(label)|\(status)"
        print(line); results.append(line)
    }

    /// A short fingerprint of what's on screen, to tell whether a tap changed anything.
    func screen(_ app: XCUIApplication) -> String {
        func texts(_ s: XCUIElementSnapshot) -> [String] { (s.elementType == .staticText ? [s.label] : []) + s.children.flatMap(texts) }
        return ((try? app.snapshot()).map(texts) ?? []).prefix(60).joined(separator: "|")
    }

    func tabBarShown(_ app: XCUIApplication) -> Bool {
        tabs.contains { app.buttons[$0.0].exists || app.buttons[$0.1].exists }
    }

    /// Close sheets, alerts, dialogs, popovers and pushed pages until the tab bar is back.
    func recover(_ app: XCUIApplication, tab: (String, String)) {
        for _ in 0..<5 {
            if app.state != .runningForeground { return }
            if app.alerts.count > 0 {
                let alert = app.alerts.firstMatch
                let out = exits.first { alert.buttons[$0].exists }
                (out.map { alert.buttons[$0] } ?? alert.buttons.element(boundBy: alert.buttons.count - 1)).tap()
                continue
            }
            if let out = exits.first(where: { app.buttons[$0].exists && app.buttons[$0].isHittable }) {
                app.buttons[out].tap(); sleep(1); continue
            }
            let back = app.navigationBars.buttons.firstMatch
            if app.navigationBars.count > 0, back.exists, back.isHittable, !tabBarHidden(app, back) {
                back.tap(); sleep(1); continue
            }
            if !tabBarShown(app) {                    // a sheet without a button: swipe it away
                app.swipeDown(velocity: .fast); sleep(1); continue
            }
            // A popover: tap an empty spot near the top.
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.06)).tap()
            break
        }
        let t = app.buttons[tab.0].exists ? app.buttons[tab.0] : app.buttons[tab.1]
        if t.exists && t.isHittable { t.tap() }
    }

    func tabBarHidden(_ app: XCUIApplication, _ back: XCUIElement) -> Bool { back.label.isEmpty && back.identifier.isEmpty }

    /// Tap every button on one page (scrolling down to reach them all).
    func sweep(_ app: XCUIApplication, lang: String, tab: (String, String)) {
        let page = lang == "ar" ? tab.0 : tab.1
        let tabNames = Set(tabs.flatMap { [$0.0, $0.1] })
        var done = Set<String>()
        for _ in 0..<4 {
            let screenFrame = app.frame
            func buttons(_ s: XCUIElementSnapshot) -> [String] {
                let mine = s.elementType == .button && s.isEnabled && screenFrame.intersects(s.frame) && s.frame.width > 1
                    ? [s.label.isEmpty ? s.identifier : s.label] : []
                return mine + s.children.flatMap(buttons)
            }
            let labels = ((try? app.snapshot()).map(buttons) ?? [])
                .filter { !$0.isEmpty && !tabNames.contains($0) && !done.contains($0) && !skip.contains($0) }
            for label in labels {
                done.insert(label)
                let button = app.buttons[label].firstMatch
                guard button.exists, button.isHittable else { continue }
                let before = screen(app)
                button.tap()
                sleep(2)
                if app.state != .runningForeground {
                    record(lang, page, label, "CRASHED")
                    _ = launch(lang); goTo(app, tab); continue
                }
                let after = screen(app)
                let opened = !tabBarShown(app) || app.alerts.count > 0 || app.sheets.count > 0 || app.popovers.count > 0
                record(lang, page, label, opened ? "opened" : (after != before ? "changed" : "NO VISIBLE CHANGE"))
                recover(app, tab: tab)
                if app.state != .runningForeground { record(lang, page, label + " (closing)", "CRASHED"); _ = launch(lang) }
                goTo(app, tab)
            }
            app.swipeUp()
        }
    }

    func goTo(_ app: XCUIApplication, _ tab: (String, String)) {
        let t = app.buttons[tab.0].exists ? app.buttons[tab.0] : app.buttons[tab.1]
        if t.waitForExistence(timeout: 5), t.isHittable { t.tap() }
        sleep(1)
    }

    func sweepAll(_ lang: String) {
        let app = launch(lang)
        XCTAssertTrue(app.buttons[lang == "ar" ? "اليوم" : "Today"].waitForExistence(timeout: 20), "app didn't open in \(lang)")
        sleep(3)
        for tab in tabs {
            goTo(app, tab)
            sweep(app, lang: lang, tab: tab)
        }
    }

    // MARK: The sweeps

    func test1_EveryButtonArabic() { sweepAll("ar") }
    func test2_EveryButtonEnglish() { sweepAll("en") }

    // MARK: Flows, step by step

    func test3_Tour() {
        for lang in ["ar", "en"] {
            let app = launch(lang, tour: true)
            let next = lang == "ar" ? "التالي" : "Next", start = lang == "ar" ? "ابدأ" : "Start"
            XCTAssertTrue(app.buttons[next].waitForExistence(timeout: 15), "tour didn't open (\(lang))")
            for _ in 0..<4 { app.buttons[next].tap(); sleep(1) }
            XCTAssertTrue(app.buttons[start].exists, "tour has no Start on the last page (\(lang))")
            app.buttons[start].tap(); sleep(1)
            record(lang, "Tour", "Next ×4, Start", tabBarShown(app) ? "ok" : "FAILED")
        }
    }

    func test4_AddThenSwipeDeleteHabit() {
        for lang in ["ar", "en"] {
            let app = launch(lang)
            let settings = lang == "ar" ? "الإعدادات" : "Settings"
            XCTAssertTrue(app.buttons[settings].waitForExistence(timeout: 20)); app.buttons[settings].tap(); sleep(2)
            let add = lang == "ar" ? "إضافة فئة" : "Add a category"
            for _ in 0..<6 where !(app.buttons[add].exists && app.buttons[add].isHittable) { app.swipeUp(); sleep(1) }
            app.buttons[add].tap()
            let field = app.textFields.firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5)); field.tap()
            let name = "Test\(lang)\(Int.random(in: 100...999))"
            field.typeText(name)
            app.buttons[lang == "ar" ? "إضافة" : "Add"].tap()
            sleep(4)
            let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
            for _ in 0..<3 where !(row.exists && row.isHittable) { app.swipeUp() }
            record(lang, "Settings", "Add a category", row.exists ? "ok" : "FAILED (not in list)")
            guard row.exists else { continue }
            if lang == "ar" { row.swipeRight() } else { row.swipeLeft() }   // Arabic mirrors the swipe
            sleep(1)
            let del = app.buttons[lang == "ar" ? "حذف" : "Delete"]
            if del.waitForExistence(timeout: 3) { del.tap() }
            sleep(4)
            record(lang, "Settings", "Swipe to delete a category",
                   app.state != .runningForeground ? "CRASHED" : (row.exists ? "FAILED (still there)" : "ok"))
        }
    }

    /// Adding a habit to quit shows the "leaving" moment; after closing it, the app must still answer taps.
    func test4b_AddQuitHabitDoesNotFreeze() { addHabitThenReopen(quit: true) }
    func test4c_AddBuildHabitThenReopen() { addHabitThenReopen(quit: false) }

    /// Only the leaving moment (shown at launch, no habit added), then open the add sheet.
    func test4d_LeavingMomentAloneThenAdd() {
        let app = launch("en", extra: ["KANAF_LEAVING": "Smoking"])
        let leaving = app.buttons["In sha Allah"]
        XCTAssertTrue(leaving.waitForExistence(timeout: 20)); leaving.tap(); sleep(2)
        app.buttons["Settings"].tap(); sleep(2)
        let add = "Add a category"
        for _ in 0..<6 where !(app.buttons[add].exists && app.buttons[add].isHittable) { app.swipeUp(); sleep(1) }
        app.buttons[add].tap()
        let opened = app.buttons["Cancel"].waitForExistence(timeout: 5)
        print("CHECK|leavingAlone sheetOpened=\(opened)")
        XCTAssertTrue(opened)
    }

    func addHabitThenReopen(quit: Bool) {
        let app = launch("en")
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 20)); app.buttons["Settings"].tap(); sleep(2)
        let add = "Add a category"
        for _ in 0..<6 where !(app.buttons[add].exists && app.buttons[add].isHittable) { app.swipeUp(); sleep(1) }
        app.buttons[add].tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        if quit { app.buttons["Quit"].tap() }
        field.tap()
        let name = (quit ? "Smoking" : "Walk") + "\(Int.random(in: 100...999))"
        field.typeText(name)
        let started = Date()
        app.buttons["Add"].tap()
        let leaving = app.buttons["In sha Allah"]
        if quit {
            record("en", "Settings", "Add a quit habit: leaving moment shows", leaving.waitForExistence(timeout: 10) ? "ok" : "FAILED")
            if leaving.exists { leaving.tap() }
        }
        sleep(2)
        // The app must answer: the new habit is listed, and the add sheet opens and closes again.
        // (Tabs aren't used here: the tab bar shrinks to one button once the page has scrolled.)
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
        let listed = row.waitForExistence(timeout: 10), addShown = app.buttons[add].waitForExistence(timeout: 5)
        var answered = listed && addShown
        if answered {
            app.buttons[add].tap()
            answered = app.buttons["Cancel"].waitForExistence(timeout: 5)
            if let dir = ProcessInfo.processInfo.environment["KANAF_SHOTS"] {
                try? app.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: dir + "/after-add-again-\(quit ? "quit" : "build").png"))
            }
            if answered { app.buttons["Cancel"].tap() }
        }
        print("CHECK|leavingStillThere=\(leaving.exists) quit=\(quit) listed=\(listed) addShown=\(addShown) sheetOpened=\(answered)")
        record("en", "Settings", "App answers after adding a quit habit (\(Int(Date().timeIntervalSince(started)))s)",
               app.state != .runningForeground ? "CRASHED" : (answered ? "ok" : "FAILED (frozen or not in list)"))
        XCTAssertTrue(answered)
    }

    func test5_LogAndNudge() {
        for lang in ["ar", "en"] {
            let app = launch(lang)
            let log = app.buttons[lang == "ar" ? "دوّن" : "Log it"]
            XCTAssertTrue(log.waitForExistence(timeout: 20)); sleep(2); log.tap(); sleep(2)
            let note = app.textViews.firstMatch.exists ? app.textViews.firstMatch : app.textFields.firstMatch
            if note.waitForExistence(timeout: 5) { note.tap(); note.typeText("test") }
            let save = app.buttons.matching(NSPredicate(format: "label IN %@", ["دوّن", "Log it", "حفظ", "Save"])).allElementsBoundByIndex.last
            save?.tap(); sleep(4)
            record(lang, "Today", "Log a habit (write a note, save)",
                   app.state != .runningForeground ? "CRASHED" : (tabBarShown(app) ? "ok" : "FAILED (sheet still open)"))
            recover(app, tab: tabs[0])
            let nudge = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", lang == "ar" ? "نبّه" : "Nudge")).firstMatch
            if nudge.waitForExistence(timeout: 5) {
                nudge.tap(); sleep(1)
                let poem = app.buttons[lang == "ar" ? "بيت شعر عشوائي" : "A random line of poetry"]
                let ok = poem.waitForExistence(timeout: 3)
                if ok { poem.tap() }
                sleep(3)
                record(lang, "Today", "Nudge → random poetry", ok && app.state == .runningForeground ? "ok" : "FAILED")
            } else {
                record(lang, "Today", "Nudge", "not shown (partner hasn't joined in test data)")
            }
        }
    }

    func test6_SwitchLanguage() {
        let app = launch("ar")
        let settings = app.buttons["الإعدادات"]
        XCTAssertTrue(settings.waitForExistence(timeout: 20)); settings.tap(); sleep(2)
        app.buttons["English"].tap(); sleep(3)
        record("ar", "Settings", "English (switch language)", app.buttons["Settings"].waitForExistence(timeout: 5) ? "ok" : "FAILED")
        app.buttons["Settings"].tap(); sleep(2)
        app.buttons["عربي"].tap(); sleep(3)
        record("en", "Settings", "عربي (switch language)", app.buttons["الإعدادات"].waitForExistence(timeout: 5) ? "ok" : "FAILED")
    }

    func test7_ShowTourAgainAndLanguageKeepsYourPlace() {
        let app = launch("ar")
        XCTAssertTrue(app.buttons["الإعدادات"].waitForExistence(timeout: 20)); app.buttons["الإعدادات"].tap(); sleep(2)
        // Show the tour again: it must open.
        app.buttons["عرض الجولة مرة أخرى"].tap()
        let opened = app.buttons["التالي"].waitForExistence(timeout: 5)
        record("ar", "Settings", "عرض الجولة مرة أخرى", opened ? "ok" : "FAILED (tour didn't open)")
        if opened { app.buttons["تخطَّ"].tap(); sleep(2) }
        // Switch language: no tour, and still on Settings.
        app.buttons["English"].tap(); sleep(3)
        let tour = app.buttons["Next"].exists || app.buttons["التالي"].exists
        let onSettings = app.buttons["Show the tour again"].waitForExistence(timeout: 5)
        record("ar", "Settings", "English: no tour, stays on Settings",
               !tour && onSettings ? "ok" : "FAILED (tour: \(tour), on Settings: \(onSettings))")
        app.buttons["Show the tour again"].tap()
        record("en", "Settings", "Show the tour again", app.buttons["Next"].waitForExistence(timeout: 5) ? "ok" : "FAILED")
    }
}

extension EveryButtonTests {
    func test8_ShowTourAgainEnglish() {
        for round in 1...2 {
            let app = launch("en", extra: ["KANAF_TAB": "4"])
            let button = app.buttons["Show the tour again"]
            XCTAssertTrue(button.waitForExistence(timeout: 20))
            sleep(2); button.tap()
            let opened = app.buttons["Next"].waitForExistence(timeout: 6)
            record("en", "Settings", "Show the tour again (fresh launch \(round))", opened ? "ok" : "FAILED")
            app.terminate()
        }
    }
}
