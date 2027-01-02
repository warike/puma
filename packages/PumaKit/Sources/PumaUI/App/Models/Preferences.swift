import Foundation
import Observation
import PumaCore

/// Everything the person can choose. The one owner of these facts; kept in the store it is given.
@MainActor @Observable public final class Preferences {
    public enum Theme: String, CaseIterable, Sendable { case system, light, dark }
    /// Where the controls float: a pill at the side of the screen, or the black around the camera.
    public enum Place: String, CaseIterable, Sendable { case side, notch }
    public enum Side: String, Sendable { case left, right }
    /// Who writes summaries: not chosen yet, nobody, or one writer. Once chosen, it is never not chosen again.
    public enum Summarizer: Equatable, Sendable {
        case notChosen, nobody, writer(Writer)

        /// What every version kept: nothing before the choice, `off` for nobody, or the writer's name. A name this
        /// version does not know reads as nobody.
        init(stored: String?) {
            guard let stored else { self = .notChosen; return }
            self = Writer(rawValue: stored).map(Self.writer) ?? .nobody
        }

        var stored: String? {
            switch self {
            case .notChosen: nil
            case .nobody: "off"
            case .writer(let writer): writer.rawValue
            }
        }

        /// After the person chose `writer`, or nobody with nil.
        func after(choosing writer: Writer?) -> Self { writer.map(Self.writer) ?? .nobody }
    }

    private enum Key: String {
        case languages, liveText, hearsMac, noticesCalls, microphone, theme, brain, connected, me, people, lastLanguage, place, side, height, shortcuts
        case readyTime, builtInMicrophone, foldsCalendar, knowsTheRoom
    }

    @ObservationIgnored private let store: UserDefaults

    /// The languages to listen for, at least one.
    public private(set) var languages: [String] { didSet { keep(languages, .languages) } }
    public private(set) var summarizer: Summarizer { didSet { keep(summarizer.stored, .brain) } }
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
    /// The phone's calendar card is folded to one slim row.
    public var foldsCalendar: Bool { didSet { keep(foldsCalendar, .foldsCalendar) } }
    /// The recording sheet's word on what Puma hears was closed: it does not come back.
    public var knowsTheRoom: Bool { didSet { keep(knowsTheRoom, .knowsTheRoom) } }
    /// The keys the person chose; the defaults for the rest. Kept only for the actions they changed.
    public var shortcuts: ShortcutMap { didSet { keep(shortcuts.stored.isEmpty ? nil : shortcuts.stored, .shortcuts) } }
    /// On the iPhone and the iPad: how long Puma stays ready in the background for the Puma keyboard.
    public var readyTime: ReadyTime { didSet { keep(readyTime.rawValue, .readyTime) } }
    /// On the iPhone and the iPad: a recording keeps to the phone's own microphone, even with a headset in.
    public var builtInMicrophone: Bool { didSet { keep(builtInMicrophone, .builtInMicrophone) } }

    public var writer: Writer? { if case .writer(let writer) = summarizer { writer } else { nil } }
    /// False: nobody writes until the person said who may.
    public var hasChosenWriter: Bool { summarizer != .notChosen }

    public init(store: UserDefaults, name: String = NSFullUserName()) {
        self.store = store
        let text = { (key: Key) in store.string(forKey: key.rawValue) }
        let isOn = { (key: Key, usual: Bool) in store.object(forKey: key.rawValue) as? Bool ?? usual }
        let list = { (key: Key) in store.stringArray(forKey: key.rawValue) }
        languages = list(.languages) ?? Language.usual
        people = list(.people) ?? []
        summarizer = Summarizer(stored: text(.brain))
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
        foldsCalendar = isOn(.foldsCalendar, false)
        knowsTheRoom = isOn(.knowsTheRoom, false)
        shortcuts = ShortcutMap(stored: store.dictionary(forKey: Key.shortcuts.rawValue))
        readyTime = text(.readyTime).flatMap(ReadyTime.init) ?? .fiveMinutes
        builtInMicrophone = isOn(.builtInMicrophone, true)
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

    /// The one place who writes summaries moves.
    public func choose(_ writer: Writer?) { summarizer = summarizer.after(choosing: writer) }

    public func connect(_ provider: Provider) { connected.insert(provider) }
    public func disconnect(_ provider: Provider) { connected.remove(provider) }

    public func remember(_ names: some Collection<String>) {
        people = (names.filter { $0 != me && !people.contains($0) }.sorted() + people)
    }

    private func keep(_ value: Any?, _ key: Key) { store.set(value, forKey: key.rawValue) }
}
