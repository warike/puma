import Foundation
import Observation
import PumaCore

/// Everything the person can choose. The one owner of these facts; kept in the store it is given.
@MainActor @Observable public final class Preferences {
    public enum Theme: String, CaseIterable, Sendable { case system, light, dark }

    private enum Key: String { case languages, liveText, hearsMac, noticesCalls, microphone, theme, brain, me, people, lastLanguage }
    /// What is kept once the person said that nobody may write.
    private static let nobody = "off"

    @ObservationIgnored private let store: UserDefaults

    /// The languages to listen for, at least one.
    public private(set) var languages: [String] { didSet { keep(languages, .languages) } }
    public private(set) var writer: Writer?
    /// False: nobody writes until the person said who may.
    public private(set) var hasChosenWriter: Bool
    /// Names given to speakers before, to pick from the next time.
    public private(set) var people: [String] { didSet { keep(people, .people) } }

    public var liveText: Bool { didSet { keep(liveText, .liveText) } }
    public var hearsMac: Bool { didSet { keep(hearsMac, .hearsMac) } }
    public var noticesCalls: Bool { didSet { keep(noticesCalls, .noticesCalls) } }
    /// The microphone's id; nil: whichever macOS uses.
    public var microphone: String? { didSet { keep(microphone, .microphone) } }
    public var theme: Theme { didSet { keep(theme.rawValue, .theme) } }
    public var me: String { didSet { keep(me.isEmpty ? nil : me, .me) } }
    public var lastLanguage: String { didSet { keep(lastLanguage, .lastLanguage) } }

    public init(store: UserDefaults, name: String = NSFullUserName()) {
        self.store = store
        let text = { (key: Key) in store.string(forKey: key.rawValue) }
        let isOn = { (key: Key, usual: Bool) in store.object(forKey: key.rawValue) as? Bool ?? usual }
        let list = { (key: Key) in store.stringArray(forKey: key.rawValue) }
        languages = list(.languages) ?? Language.usual
        people = list(.people) ?? []
        writer = text(.brain).flatMap(Writer.init)
        hasChosenWriter = text(.brain) != nil
        liveText = isOn(.liveText, false)
        hearsMac = isOn(.hearsMac, true)
        noticesCalls = isOn(.noticesCalls, true)
        microphone = text(.microphone)
        theme = text(.theme).flatMap(Theme.init) ?? .system
        me = text(.me) ?? name
        lastLanguage = text(.lastLanguage) ?? "en"
    }

    public var firstName: String? { me.split(separator: " ").first.map(String.init) }

    public func toggle(language code: String) {
        let changed = languages.contains(code) ? languages.filter { $0 != code } : languages + [code]
        if !changed.isEmpty { languages = changed }
    }

    public func choose(_ writer: Writer?) {
        self.writer = writer
        hasChosenWriter = true
        keep(writer?.rawValue ?? Self.nobody, .brain)
    }

    public func remember(_ names: some Collection<String>) {
        people = (names.filter { $0 != me && !people.contains($0) }.sorted() + people)
    }

    private func keep(_ value: Any?, _ key: Key) { store.set(value, forKey: key.rawValue) }
}
