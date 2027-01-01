import Foundation
import Observation
import PumaCore

/// Everything the person can choose. The one owner of these facts; kept in the store it is given.
@MainActor @Observable public final class Preferences {
    public enum Theme: String, CaseIterable, Sendable { case system, light, dark }
    /// Where the controls float: a pill at the side of the screen, or the black around the camera.
    public enum Place: String, CaseIterable, Sendable { case side, notch }
    public enum Side: String, Sendable { case left, right }

    private enum Key: String { case languages, liveText, hearsMac, noticesCalls, microphone, theme, brain, connected, me, people, lastLanguage, place, side, height, shortcuts }
    /// What is kept once the person said that nobody may write.
    private static let nobody = "off"

    @ObservationIgnored private let store: UserDefaults

    /// The languages to listen for, at least one.
    public private(set) var languages: [String] { didSet { keep(languages, .languages) } }
    public private(set) var writer: Writer?
    /// False: nobody writes until the person said who may.
    public private(set) var hasChosenWriter: Bool
    /// The providers the person connected in Puma. Signed in to the command line alone is not connected.
    public private(set) var connected: Set<Provider> { didSet { keep(connected.map(\.rawValue).sorted(), .connected) } }
    /// Names given to speakers before, to pick from the next time.
    public private(set) var people: [String] { didSet { keep(people, .people) } }

    public var liveText: Bool { didSet { keep(liveText, .liveText) } }
    public var hearsMac: Bool { didSet { keep(hearsMac, .hearsMac) } }
    public var noticesCalls: Bool { didSet { keep(noticesCalls, .noticesCalls) } }
    /// The microphone's id; nil: whichever macOS uses.
    public var microphone: String? { didSet { keep(microphone, .microphone) } }
    public var theme: Theme { didSet { keep(theme.rawValue, .theme) } }
    public var place: Place { didSet { keep(place.rawValue, .place) } }
    /// The side the pill was dragged to; nil: never dragged.
    public private(set) var side: Side? { didSet { keep(side?.rawValue, .side) } }
    /// How high the pill stands, from 0 at the bottom of the screen to 1.
    public private(set) var height: Double { didSet { keep(height, .height) } }
    public var me: String { didSet { keep(me.isEmpty ? nil : me, .me) } }
    public var lastLanguage: String { didSet { keep(lastLanguage, .lastLanguage) } }
    /// The keys the person chose; the defaults for the rest. Kept only for the actions they changed.
    public var shortcuts: ShortcutMap { didSet { keep(shortcuts.stored.isEmpty ? nil : shortcuts.stored, .shortcuts) } }

    public init(store: UserDefaults, name: String = NSFullUserName()) {
        self.store = store
        let text = { (key: Key) in store.string(forKey: key.rawValue) }
        let isOn = { (key: Key, usual: Bool) in store.object(forKey: key.rawValue) as? Bool ?? usual }
        let list = { (key: Key) in store.stringArray(forKey: key.rawValue) }
        languages = list(.languages) ?? Language.usual
        people = list(.people) ?? []
        writer = text(.brain).flatMap(Writer.init)
        hasChosenWriter = text(.brain) != nil
        // Before Connect, choosing Claude was all it took.
        connected = Set((list(.connected) ?? (text(.brain) == Writer.claude.rawValue ? [Provider.claude.rawValue] : [])).compactMap(Provider.init))
        liveText = isOn(.liveText, false)
        hearsMac = isOn(.hearsMac, true)
        noticesCalls = isOn(.noticesCalls, true)
        microphone = text(.microphone)
        theme = text(.theme).flatMap(Theme.init) ?? .system
        place = text(.place).flatMap(Place.init) ?? .side
        side = text(.side).flatMap(Side.init)
        height = store.object(forKey: Key.height.rawValue) as? Double ?? 0.5
        me = text(.me) ?? name
        lastLanguage = text(.lastLanguage) ?? "en"
        shortcuts = ShortcutMap(stored: store.dictionary(forKey: Key.shortcuts.rawValue))
        if list(.connected) == nil { keep(connected.map(\.rawValue).sorted(), .connected) }
    }

    public var firstName: String? { me.split(separator: " ").first.map(String.init) }

    public func toggle(language code: String) {
        let changed = languages.contains(code) ? languages.filter { $0 != code } : languages + [code]
        if !changed.isEmpty { languages = changed }
    }

    /// Where the pill was let go.
    public func drop(at side: Side, height: Double) {
        self.side = side
        self.height = min(max(height, 0), 1)
    }

    public func choose(_ writer: Writer?) {
        self.writer = writer
        hasChosenWriter = true
        keep(writer?.rawValue ?? Self.nobody, .brain)
    }

    public func connect(_ provider: Provider) { connected.insert(provider) }
    public func disconnect(_ provider: Provider) { connected.remove(provider) }

    public func remember(_ names: some Collection<String>) {
        people = (names.filter { $0 != me && !people.contains($0) }.sorted() + people)
    }

    private func keep(_ value: Any?, _ key: Key) { store.set(value, forKey: key.rawValue) }
}
