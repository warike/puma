import XCTest

/// What the walk needs to know: the apps, and the recording it speaks with. `tools/native/phone-walk.sh` makes the
/// recording with `say -o` and hands its path and words over as PUMA_CLIP and PUMA_WORDS.
enum PhoneWalk {
    static let app = "tech.warike.puma"
    static let host = "tech.warike.puma.host"
    static var clip: String { ProcessInfo.processInfo.environment["PUMA_CLIP"] ?? "" }
    /// Two words and nothing more.
    static var short: String { ProcessInfo.processInfo.environment["PUMA_SHORT"] ?? "" }
    /// Four seconds in which nobody speaks.
    static var silence: String { ProcessInfo.processInfo.environment["PUMA_SILENCE"] ?? "" }
    /// The recording's last word: once it shows, all of it was heard, and the field must end up with it.
    static var words: String { ProcessInfo.processInfo.environment["PUMA_WORDS"] ?? "lunch" }
    /// The notes' line until the keyboard has talked to Puma.
    static let fullAccess = "Full Access lets the keyboard talk to Puma. Nothing leaves this phone."

    /// Puma, not yet launched, the one way the walk and the bench start it: hearing `clip`, losing its sound after
    /// `lostAfter` seconds when given. `firstStart`: the first start shows; else it counts as finished, as `WelcomeModel`
    /// keeps it under `welcomeStep`, whatever the case before left behind, so a case never depends on another.
    @MainActor static func puma(hearing clip: String, lostAfter: Int? = nil, firstStart: Bool = false) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: Self.app)
        app.launchArguments = ["-PumaSoundFile", clip] + (lostAfter.map { ["-PumaSoundLostAfter", "\($0)"] } ?? [])
            + (firstStart ? [] : ["-welcomeStep", "finished"])
        return app
    }
}
