import XCTest

/// The phone walk: every screen and button, in the app and in the Puma keyboard over a host field, with sound from a file.
/// Pictures go to the test's attachments; `tools/native/phone-walk.sh` copies them out.
@MainActor final class PhoneWalkTests: XCTestCase {
    /// Puma as `PhoneWalk.puma` starts it, and the host app with its field.
    func apps(hearing clip: String = PhoneWalk.clip, lostAfter: Int? = nil, firstStart: Bool = false) -> (app: XCUIApplication, host: XCUIApplication) {
        continueAfterFailure = false
        return (PhoneWalk.puma(hearing: clip, lostAfter: lostAfter, firstStart: firstStart), XCUIApplication(bundleIdentifier: PhoneWalk.host))
    }

    func picture(_ name: String, of target: XCUIApplication) {
        let shot = XCTAttachment(screenshot: target.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// Opens a tab by its name: at the foot of the iPhone, at the top of the iPad.
    func tab(_ name: String, in app: XCUIApplication) {
        let tab = app.buttons.matching(identifier: name).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "no tab \(name)")
        tab.tap()
    }

    /// Opening Puma makes nothing ready: the Dictation page's round button does, and the bar says so.
    func makeReady(_ app: XCUIApplication) {
        tab("Dictation", in: app)
        app.buttons["Make Puma ready"].tap()
        XCTAssertTrue(app.buttons["End the ready time"].waitForExistence(timeout: 10))
    }

    /// Waits until the recording's words show live in `target`: the event itself, not a fixed time.
    @discardableResult func hears(_ words: String, in target: XCUIApplication) -> XCUIElement {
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
        // The sheet's own bar, "Recording" after its time, goes with it; the same bar stands at the foot, named by its note.
        let sheetWords = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH ', Recording'")).firstMatch
        gone(sheetWords)
        let bar = app.otherElements["Black bar"].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5), "the sheet went into the black bar")
        picture("R18-3-bar", of: app)
        bar.tap()
        XCTAssertTrue(sheetWords.waitForExistence(timeout: 5), "the sheet came back with its own bar")
        gone(app.otherElements["Black bar"])
        picture("R18-4-back", of: app)
        app.buttons["Stop"].firstMatch.tap()
        // The note opens on its pages: the segmented control names them.
        let header = app.buttons.matching(NSPredicate(format: "label ==[c] 'Summary' OR label ==[c] 'Transcript'")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 30))
        picture("R18-5-note", of: app)
        noteAndSearch(in: app)
    }

    /// The microphone goes away while a note is recorded: the note stops by itself and a toast says so, above the sheet
    /// while it is still up, else at the foot of the notes.
    func testALostMicrophoneSaysSoInAToast() {
        let (app, _) = apps(lostAfter: 3)
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        app.buttons["Start Notetaker"].tap()
        let toast = app.staticTexts["The microphone went away"]
        XCTAssertTrue(toast.waitForExistence(timeout: 20), "a toast says the microphone went away")
        // The note stopped: the toast waits while its sheet goes down, then stands clear at the foot of the page.
        gone(app.buttons["Stop"].firstMatch)
        XCTAssertTrue(toast.waitForExistence(timeout: 10), "the toast comes at the foot of the page once the sheet has gone")
        picture("R18-7-toast", of: app)
    }

    /// The note's three pages and its menu, then the search: its picture, and the note it finds by a word that was said.
    private func noteAndSearch(in app: XCUIApplication) {
        for (index, page) in ["Transcript", "Summary", "My thoughts"].enumerated() {
            app.buttons[page].tap()
            picture("R19-\(index + 1)-note-\(page.lowercased().replacingOccurrences(of: " ", with: "-"))", of: app)
        }
        app.buttons["More"].tap()
        XCTAssertTrue(app.buttons["Copy transcript"].waitForExistence(timeout: 5))
        picture("R19-4-note-more", of: app)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.92)).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.buttons["Search"].tap()
        let empty = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'Find your notes'")).firstMatch
        XCTAssertTrue(empty.waitForExistence(timeout: 5))
        picture("R19-5-search-empty", of: app)
        let field = app.searchFields.firstMatch
        field.tap()
        field.typeText(PhoneWalk.words)
        // The dictations of the keyboard's cases may have the word too: one result or more.
        let found = app.descendants(matching: .any).matching(NSPredicate(format: "label MATCHES[c] '[0-9]+ results?'")).firstMatch
        XCTAssertTrue(found.waitForExistence(timeout: 10))
        picture("R19-6-search-results", of: app)
    }

    /// Only a few words: the page asks whether the note was started by mistake, and Keep keeps it.
    func testAFewWordsAskWhetherItWasStartedByMistake() {
        let (app, _) = apps(hearing: PhoneWalk.short)
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 10))
        app.buttons["Start Notetaker"].tap()
        // Whatever the two words are heard as: once they show, the note's line is named by them.
        let named = app.buttons.matching(NSPredicate(format: "label ENDSWITH ', Recording' AND NOT (label BEGINSWITH 'New note')")).firstMatch
        XCTAssertTrue(named.waitForExistence(timeout: 30), "never heard the two words")
        app.buttons["Stop"].tap()
        XCTAssertTrue(app.staticTexts["Started by mistake?"].waitForExistence(timeout: 30))
        picture("R18-6-mistake", of: app)
        app.buttons["Keep"].tap()
        gone(app.staticTexts["Started by mistake?"])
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
        finish(in: host)
        XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 15))
        XCTAssertFalse((field.value as? String ?? "").localizedCaseInsensitiveContains("the"))
        keyboard.buttons["Dictate"].tap()
        XCTAssertTrue(host.buttons["Finish and paste"].waitForExistence(timeout: 10))
        host.buttons["Cancel"].tap()
        XCTAssertTrue(keyboard.buttons["Dictate"].waitForExistence(timeout: 10))
    }

    /// The microphone goes away halfway: what was said still lands in the field. Its sound ends after three seconds, so
    /// its dictation is cut there; named to run after the Dictation page's pictures, which show a whole one.
    func testTheMicrophoneGoingAwayStillPutsTheWordsIn() {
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
        makeReady(app)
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
        tab("Notetaker", in: app)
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
        makeReady(app)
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
