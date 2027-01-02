import XCTest

/// The walk through the pages the tabs hold: Settings and Search from both headers, and the Dictation page.
extension PhoneWalkTests {
    /// Settings and Search open from both headers, and the tabs go between them: Notetaker, its Settings, back, then
    /// Dictation and its search.
    func testSettingsAndSearchFromBothHeaders() {
        let (app, _) = apps()
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
        XCTAssertTrue(app.buttons["Ready in the background"].waitForExistence(timeout: 10))
        picture("INT-1-notetaker-settings", of: app)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        tab("Dictation", in: app)
        XCTAssertTrue(app.buttons["Make Puma ready"].waitForExistence(timeout: 10))
        app.buttons["Search"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
    }

    /// The dictations by day, a whole one first, dictated from the keyboard to its last word; the round button makes
    /// Puma ready, said by the bar in its place; Settings over it, with the system's menu of how long Puma stays ready;
    /// then the search of the dictations.
    func testTheDictationPageAndItsSettings() {
        let (app, host) = apps()
        app.launch()
        makeReady(app)
        host.launch()
        let (field, keyboard) = pumaKeyboard(in: host)
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        hears(PhoneWalk.words, in: host)
        finish(in: host)
        fieldGets(PhoneWalk.words, field)
        // The host and its keyboard go, so nothing keeps Puma ready once its bar is pressed.
        host.terminate()
        app.activate()
        app.buttons["End the ready time"].tap()
        XCTAssertTrue(app.buttons["Make Puma ready"].waitForExistence(timeout: 10))
        // The Dictation page shows the dictation to its last word.
        hears(PhoneWalk.words, in: app)
        picture("R20-1-dictation", of: app)
        app.buttons["Make Puma ready"].tap()
        XCTAssertTrue(app.buttons["End the ready time"].waitForExistence(timeout: 10))
        picture("R20-2-dictation-ready", of: app)
        app.buttons["End the ready time"].tap()
        XCTAssertTrue(app.buttons["Make Puma ready"].waitForExistence(timeout: 10))
        app.buttons["Settings"].tap()
        let menu = app.buttons["Ready in the background"]
        XCTAssertTrue(menu.waitForExistence(timeout: 10))
        picture("R20-3-settings", of: app)
        menu.tap()
        let choice = app.buttons["15 minutes"]
        XCTAssertTrue(choice.waitForExistence(timeout: 5))
        picture("R20-4-settings-menu", of: app)
        choice.tap()
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "value ==[c] '15 minutes'")).firstMatch.waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.buttons["Make Puma ready"].waitForExistence(timeout: 10))
        app.buttons["Search"].tap()
        XCTAssertTrue(app.searchFields.firstMatch.waitForExistence(timeout: 10))
        picture("INT-2-dictation-search", of: app)
    }

    /// The host app's field with the Puma keyboard up.
    func pumaKeyboard(in host: XCUIApplication) -> (field: XCUIElement, keyboard: XCUIElement) {
        let field = host.textFields.firstMatch
        // A second tap on a field that has the keyboard opens the edit menu over it.
        if !((field.value(forKey: "hasKeyboardFocus") as? Bool) ?? false) { field.tap() }
        // The test runner may bring its own keyboard first: the globe goes round to the Puma keyboard.
        let keyboard = host.otherElements["Puma keyboard"]
        let globe = host.buttons.matching(NSPredicate(format: "label ==[c] 'Next keyboard' OR identifier ==[c] 'Next keyboard'")).firstMatch
        for _ in 0..<3 where !keyboard.waitForExistence(timeout: 5) {
            add(XCTAttachment(string: host.debugDescription))
            if globe.exists { globe.tap() }
        }
        XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 10))
        return (field, keyboard)
    }

    /// ✓ is on once Puma says it listens: the walk taps it then, not as soon as it shows.
    func finish(in host: XCUIApplication) {
        let tick = host.buttons["Finish and paste"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: tick)
        waitForExpectations(timeout: 10)
        tick.tap()
    }

    func fieldGets(_ words: String, _ field: XCUIElement) {
        expectation(for: NSPredicate(format: "value CONTAINS[c] %@", words), evaluatedWith: field)
        waitForExpectations(timeout: 30)
    }
}
