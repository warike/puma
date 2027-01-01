import XCTest

/// The phone walk: every screen and button, in the app and in the Puma keyboard over a host field, with sound from a file.
/// Pictures go to the test's attachments; `tools/native/phone-walk.sh` copies them out.
@MainActor final class PhoneWalkTests: XCTestCase {
    private func apps(hearing clip: String = PhoneWalk.clip, lostAfter: Int? = nil) -> (app: XCUIApplication, host: XCUIApplication) {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: PhoneWalk.app)
        app.launchArguments = ["-PumaSoundFile", clip] + (lostAfter.map { ["-PumaSoundLostAfter", "\($0)"] } ?? [])
        return (app, XCUIApplication(bundleIdentifier: PhoneWalk.host))
    }

    private func picture(_ name: String, of target: XCUIApplication) {
        let shot = XCTAttachment(screenshot: target.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Waits until the recording's words show live in `target`: the event itself, not a fixed time.
    private func hears(_ words: String, in target: XCUIApplication) {
        let said = target.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch
        XCTAssertTrue(said.waitForExistence(timeout: 30), "never heard \(words)")
    }

    func testTheNotetakerStartsFromOneButton() {
        let (app, _) = apps()
        app.launch()
        XCTAssertTrue(app.staticTexts["Full Access lets the keyboard talk to Puma. Nothing leaves this phone."].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["Hears the room, not the other side of a phone call."].exists)
        picture("R5-1-notes", of: app)
        app.buttons["Start Notetaker"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        hears(PhoneWalk.words, in: app)
        picture("R5-2-notetaker", of: app)
        app.buttons["Stop"].tap()
        // Headers stand in small capitals, which is what the label says.
        let header = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Summary' OR label ==[c] 'Transcript'")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 30))
        picture("R5-3-note", of: app)
    }

    /// The host app's field with the Puma keyboard up.
    private func pumaKeyboard(in host: XCUIApplication) -> (field: XCUIElement, keyboard: XCUIElement) {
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

    private func fieldGets(_ words: String, _ field: XCUIElement) {
        expectation(for: NSPredicate(format: "value CONTAINS[c] %@", words), evaluatedWith: field)
        waitForExpectations(timeout: 30)
    }

    /// ✓ after silence puts nothing in, and the mic starts the next dictation.
    func testNothingHeardLeavesTheMicReady() {
        let (app, host) = apps(hearing: PhoneWalk.silence)
        app.launch()
        host.launch()
        let (field, keyboard) = pumaKeyboard(in: host)
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        host.buttons["Finish and paste"].tap()
        XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 15))
        XCTAssertFalse((field.value as? String ?? "").localizedCaseInsensitiveContains("the"))
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        host.buttons["Cancel"].tap()
        XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 10))
    }

    /// The microphone goes away halfway: what was said still lands in the field.
    func testALostMicrophoneStillPutsTheWordsIn() {
        let (app, host) = apps(lostAfter: 3)
        app.launch()
        host.launch()
        let (field, keyboard) = pumaKeyboard(in: host)
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        fieldGets("move", field)
        XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 15))
    }

    /// The keyboard leaves mid-dictation: nothing goes in, and when it comes back the mic works.
    func testTheKeyboardLeavingEndsItsDictation() {
        let (app, host) = apps()
        app.launch()
        host.launch()
        var (field, keyboard) = pumaKeyboard(in: host)
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        _ = host.wait(for: .runningBackground, timeout: 5)
        host.activate()
        (field, keyboard) = pumaKeyboard(in: host)
        XCTAssertFalse(host.buttons["Finish and paste"].exists)
        XCTAssertFalse((field.value as? String ?? "").localizedCaseInsensitiveContains(PhoneWalk.words))
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        hears(PhoneWalk.words, in: host)
        host.buttons["Finish and paste"].tap()
        fieldGets(PhoneWalk.words, field)
    }

    func testTheKeyboardPutsTheWordsInTheField() {
        let (app, host) = apps()
        app.launch()
        host.launch()
        let (field, keyboard) = pumaKeyboard(in: host)
        let mic = keyboard.buttons["Dictate"]
        XCTAssertTrue(mic.waitForExistence(timeout: 10))
        picture("R4-1-keyboard", of: host)
        let height = keyboard.frame.height
        mic.tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        hears(PhoneWalk.words, in: host)
        let pill = host.descendants(matching: .any)["Puma pill"].frame, words = host.descendants(matching: .any)["Puma words"].frame
        XCTAssertEqual(words.minX, pill.minX, accuracy: 0.5)
        XCTAssertEqual(words.maxX, pill.maxX, accuracy: 0.5)
        XCTAssertEqual(keyboard.frame.height, height, accuracy: 0.5)
        picture("R4-2-recording", of: host)
        host.buttons["Finish and paste"].tap()
        fieldGets(PhoneWalk.words, field)
        XCTAssertEqual(keyboard.frame.height, height, accuracy: 0.5)
        picture("R4-3-pasted", of: host)
        for key in ["Space", "Delete", "Return", "Next keyboard"] { XCTAssertTrue(host.buttons[key].exists, key) }
    }
}
