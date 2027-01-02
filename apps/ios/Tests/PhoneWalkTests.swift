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
    @discardableResult private func hears(_ words: String, in target: XCUIApplication) -> XCUIElement {
        let said = target.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch
        XCTAssertTrue(said.waitForExistence(timeout: 30), "never heard \(words)")
        return said
    }

    /// Waits until `element` has gone: the event itself, not a fixed time.
    private func gone(_ element: XCUIElement) {
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: element)
        waitForExpectations(timeout: 10)
    }

    /// `tools/native/phone-walk.sh` runs this one alone, right after a fresh install: the keyboard has never talked to Puma.
    func testAFreshInstallExplainsFullAccess() {
        let (app, _) = apps()
        app.launch()
        XCTAssertTrue(app.staticTexts[PhoneWalk.fullAccess].waitForExistence(timeout: 10))
        picture("R5-0-full-access", of: app)
    }

    /// The whole notetaker: the sheet rises, the words come, it pulls down into the black bar, comes back, stops, and the
    /// note opens.
    func testTheNotetakerStartsFromOneButton() {
        let (app, _) = apps()
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        picture("R18-1-notetaker", of: app)
        app.buttons["Fold the calendar card"].tap()
        XCTAssertTrue(app.staticTexts["Connect your calendar"].waitForExistence(timeout: 5))
        picture("R18-1-folded", of: app)
        app.buttons["Start Notetaker"].tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        let words = hears(PhoneWalk.words, in: app)
        picture("R18-2-sheet", of: app)
        // A person pulls the sheet down from its top edge, over the words, to the foot of the screen.
        let origin = app.coordinate(withNormalizedOffset: .zero), top = words.frame.minY - 60
        origin.withOffset(CGVector(dx: words.frame.midX, dy: top))
            .press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: words.frame.midX, dy: app.frame.maxY - 10)), withVelocity: .fast, thenHoldForDuration: 0)
        gone(app.buttons["Stop"])
        let bar = app.otherElements["Black bar"].firstMatch
        XCTAssertTrue(bar.exists, "the sheet went into the black bar")
        picture("R18-3-bar", of: app)
        bar.tap()
        XCTAssertTrue(app.buttons["Stop"].waitForExistence(timeout: 5))
        picture("R18-4-back", of: app)
        app.buttons["Stop"].tap()
        // Headers stand in small capitals, which is what the label says.
        let header = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Summary' OR label ==[c] 'Transcript'")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 30))
        picture("R18-5-note", of: app)
    }

    /// Only a few words: the page asks whether the note was started by mistake, and Keep keeps it.
    func testAFewWordsAskWhetherItWasStartedByMistake() {
        let (app, _) = apps(hearing: PhoneWalk.short)
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        app.buttons["Start Notetaker"].tap()
        // Whatever the two words are heard as: once they show, the note's line is named by them.
        let named = app.buttons.matching(NSPredicate(format: "label ENDSWITH ', Recording' AND NOT (label BEGINSWITH 'Untitled')")).firstMatch
        XCTAssertTrue(named.waitForExistence(timeout: 30), "never heard the two words")
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.staticTexts["Started by mistake?"].waitForExistence(timeout: 30))
        picture("R18-6-mistake", of: app)
        app.buttons["Keep"].tap()
        gone(app.staticTexts["Started by mistake?"])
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

    /// ✓ is on once Puma says it listens: the walk taps it then, not as soon as it shows.
    private func finish(in host: XCUIApplication) {
        let tick = host.buttons["Finish and paste"]
        expectation(for: NSPredicate(format: "isEnabled == true"), evaluatedWith: tick)
        waitForExpectations(timeout: 10)
        tick.tap()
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
        finish(in: host)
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
        finish(in: host)
        fieldGets(PhoneWalk.words, field)
    }

    /// Puma is not running: the mic opens it, and iOS's way back returns to the app the person was typing in.
    func testTheMicOpensPumaWhenItIsClosed() {
        let (app, host) = apps()
        app.terminate()
        host.launch()
        let (_, keyboard) = pumaKeyboard(in: host)
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15))
        // Started by its link, Puma still hears the recording: nothing asks for the simulator's microphone, the Mac's own.
        let asks = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertFalse(asks.waitForExistence(timeout: 5), "something asked for the microphone: \(asks.label)")
        picture("R4-4-opens-puma", of: app)
    }

    /// Idle, listening and the words heard, at one height: the pictures of the keyboard, next to its approved mocks.
    func testTheKeyboardPutsTheWordsInTheField() {
        let (app, host) = apps()
        app.launch()
        host.launch()
        let (field, keyboard) = pumaKeyboard(in: host)
        let mic = keyboard.buttons["Dictate"]
        XCTAssertTrue(mic.waitForExistence(timeout: 10))
        picture("keyboard-idle", of: host)
        let height = keyboard.frame.height
        mic.tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        picture("keyboard-listening", of: host)
        XCTAssertEqual(keyboard.frame.height, height, accuracy: 0.5)
        hears(PhoneWalk.words, in: host)
        XCTAssertEqual(keyboard.frame.height, height, accuracy: 0.5)
        picture("keyboard-words", of: host)
        finish(in: host)
        fieldGets(PhoneWalk.words, field)
        XCTAssertEqual(keyboard.frame.height, height, accuracy: 0.5)
        picture("keyboard-pasted", of: host)
        // The keyboard has talked to Puma, so it has Full Access: the notes no longer explain it.
        app.activate()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts[PhoneWalk.fullAccess].exists)
    }

    /// The keys type as the system's do, without Puma: a capital first, then small letters, delete, the figures and back.
    func testTheKeysTypeAsTheSystemsDo() {
        let (_, host) = apps()
        host.launch()
        let (field, keyboard) = pumaKeyboard(in: host)
        for key in ["H", "i"] { keyboard.buttons[key].tap() }
        XCTAssertTrue(keyboard.buttons["Shift"].exists)
        keyboard.buttons["Space"].tap()
        keyboard.buttons["Delete"].tap()
        keyboard.buttons["Numbers"].tap()
        keyboard.buttons["2"].tap()
        keyboard.buttons["Letters"].tap()
        keyboard.buttons["Return"].tap()
        fieldGets("Hi2", field)
        picture("keyboard-typed", of: host)
    }

    /// The moments the bench times (docs/bench.md): the keyboard shown again, key presses, and the mic to listening;
    /// `tools/native/phone-moments.sh` reads them, and the keyboard's memory meanwhile. It uses only keys every keyboard of Puma has had, so it runs on an older build too.
    func testTheKeyboardsMoments() {
        let (app, host) = apps()
        app.launch()
        host.launch()
        for _ in 0..<5 {
            let (_, keyboard) = pumaKeyboard(in: host)
            for _ in 0..<10 { keyboard.buttons["Space"].tap() }
            for _ in 0..<10 { keyboard.buttons["Delete"].tap() }
            keyboard.buttons["Dictate"].tap()
            XCTAssertTrue(host.buttons["Cancel"].waitForExistence(timeout: 10))
            host.buttons["Cancel"].tap()
            XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 10))
            // The keyboard goes and comes back: shown again, warm.
            XCUIDevice.shared.press(.home)
            _ = host.wait(for: .runningBackground, timeout: 5)
            host.activate()
        }
    }
}
