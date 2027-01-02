import XCTest

/// The phone's two budgets, on a simulator, by hand: `PUMA_BENCH=1` and the recording to hear in `PUMA_LONG`, with the
/// last word it says in `PUMA_LONG_END`. What they measure is in `docs/bench.md`. The walk skips them.
@MainActor final class PhoneBenchTests: XCTestCase {
    private var isBench: Bool { ProcessInfo.processInfo.environment["PUMA_BENCH"] != nil }

    /// A long note, heard from a file: the memory is read from outside the app while this runs, until the last word of the
    /// recording shows on the sheet. Then Stop, and the note opens.
    func testALongNote() throws {
        try XCTSkipUnless(isBench, "a bench, run by hand")
        let env = ProcessInfo.processInfo.environment, end = env["PUMA_LONG_END"] ?? "goodbye"
        let app = XCUIApplication(bundleIdentifier: PhoneWalk.app)
        app.launchArguments = ["-PumaSoundFile", env["PUMA_LONG"] ?? ""]
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 30))
        app.buttons["Start Notetaker"].tap()
        let heard = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", end)).firstMatch
        XCTAssertTrue(heard.waitForExistence(timeout: Double(env["PUMA_LONG_SECONDS"] ?? "2400") ?? 2400), "never heard \(end)")
        app.buttons["Stop"].tap()
        let header = app.staticTexts.matching(NSPredicate(format: "label ==[c] 'Summary' OR label ==[c] 'Transcript'")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 600))
    }

    /// Notes put in the app's folder before it starts, scrolled through fast, up and down: the hitch time of each pass.
    func testScrollingTheNotes() throws {
        try XCTSkipUnless(isBench, "a bench, run by hand")
        let app = XCUIApplication(bundleIdentifier: PhoneWalk.app)
        app.launchArguments = ["-PumaSoundFile", PhoneWalk.clip]
        app.launch()
        XCTAssertTrue(app.buttons["Start Notetaker"].waitForExistence(timeout: 30))
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTOSSignpostMetric.scrollingAndDecelerationMetric], options: options) {
            for _ in 0..<3 { app.swipeUp(velocity: .fast) }
            for _ in 0..<3 { app.swipeDown(velocity: .fast) }
        }
    }
}
