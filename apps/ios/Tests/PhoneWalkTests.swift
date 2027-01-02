import XCTest

/// The phone walk: every screen and button, in the app and in the Puma keyboard over a host field, with sound from a file.
/// Pictures go to the test's attachments; `tools/native/phone-walk.sh` copies them out.
@MainActor final class PhoneWalkTests: XCTestCase {
    /// `firstStart`: the first start shows; else it counts as finished, whatever the fresh case left behind, so a case
    /// never depends on another.
    private func apps(hearing clip: String = PhoneWalk.clip, lostAfter: Int? = nil, firstStart: Bool = false) -> (app: XCUIApplication, host: XCUIApplication) {
        continueAfterFailure = false
        let app = XCUIApplication(bundleIdentifier: PhoneWalk.app)
        app.launchArguments = ["-PumaSoundFile", clip] + (lostAfter.map { ["-PumaSoundLostAfter", "\($0)"] } ?? [])
            + (firstStart ? [] : ["-welcomeFinished", "YES"])
        return (app, XCUIApplication(bundleIdentifier: PhoneWalk.host))
    }

    private func picture(_ name: String, of target: XCUIApplication) {
        let shot = XCTAttachment(screenshot: target.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Opens a tab by its name: at the foot of the iPhone, at the top of the iPad.
    private func tab(_ name: String, in app: XCUIApplication) {
        let tab = app.buttons.matching(identifier: name).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "no tab \(name)")
        tab.tap()
    }

    /// Opening Puma makes nothing ready: the Dictation page's round button does, and the bar says so.
    private func makeReady(_ app: XCUIApplication) {
        tab("Dictation", in: app)
        app.buttons["Make Puma ready"].tap()
        XCTAssertTrue(app.buttons["Puma is ready"].waitForExistence(timeout: 10))
    }

    /// Waits until the recording's words show live in `target`: the event itself, not a fixed time.
    private func hears(_ words: String, in target: XCUIApplication) {
        let said = target.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", words)).firstMatch
        XCTAssertTrue(said.waitForExistence(timeout: 30), "never heard \(words)")
    }

    /// `tools/native/phone-walk.sh` runs this one alone, right after a fresh install: the keyboard has never talked to Puma.
    /// The first start comes first, each step skipped; with no recording to hear, the simulator's microphone is not
    /// allowed, so it begins at the microphone's step. Then the notes explain Full Access.
    func testAFreshInstallExplainsFullAccess() {
        let (app, _) = apps(hearing: "", firstStart: true)
        app.launch()
        for (page, title) in ["Puma listens when you ask", "Add the Puma keyboard", "Allow Full Access"].enumerated() {
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 10), title)
            picture("R20-welcome-\(page + 1)", of: app)
            app.buttons["Skip"].tap()
        }
        XCTAssertTrue(app.staticTexts["Try it"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["Skip"].exists)
        picture("R20-welcome-4", of: app)
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts[PhoneWalk.fullAccess].waitForExistence(timeout: 10))
        picture("R5-0-full-access", of: app)
    }

    func testTheNotetakerStartsFromOneButton() {
        let (app, _) = apps()
        app.launch()
        XCTAssertTrue(app.staticTexts["Hears the room, not the other side of a phone call."].waitForExistence(timeout: 10))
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

    /// The dictations by day; the round button makes Puma ready, said by the bar in its place; Settings over it, with
    /// the system's menu of how long Puma stays ready.
    func testTheDictationPageAndItsSettings() {
        let (app, _) = apps()
        app.launch()
        tab("Dictation", in: app)
        XCTAssertTrue(app.buttons["Make Puma ready"].waitForExistence(timeout: 10))
        picture("R20-1-dictation", of: app)
        app.buttons["Make Puma ready"].tap()
        XCTAssertTrue(app.buttons["Puma is ready"].waitForExistence(timeout: 10))
        picture("R20-2-dictation-ready", of: app)
        app.buttons["Puma is ready"].tap()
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
        makeReady(app)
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
        makeReady(app)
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
        makeReady(app)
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

    func testTheKeyboardPutsTheWordsInTheField() {
        let (app, host) = apps()
        app.launch()
        makeReady(app)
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
        // The globe is the keyboard's only where iOS draws none of its own under it.
        for key in ["Space", "Delete", "Return"] { XCTAssertTrue(host.buttons[key].exists, key) }
        // The keyboard has talked to Puma, so it has Full Access: the notes no longer explain it.
        app.activate()
        tab("Notetaker", in: app)
        XCTAssertTrue(app.staticTexts["Hears the room, not the other side of a phone call."].waitForExistence(timeout: 10))
        XCTAssertFalse(app.staticTexts[PhoneWalk.fullAccess].exists)
    }
}
