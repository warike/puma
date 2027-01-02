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
        picture("INT-2-dictation-search", of: app)
    }

    /// The dictations by day; the round button makes Puma ready, said by the bar in its place; Settings over it, with
    /// the system's menu of how long Puma stays ready.
    func testTheDictationPageAndItsSettings() {
        let (app, _) = apps()
        app.launch()
        tab("Dictation", in: app)
        XCTAssertTrue(app.buttons["Make Puma ready"].waitForExistence(timeout: 10))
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
    }
}
