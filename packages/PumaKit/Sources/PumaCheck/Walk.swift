#if os(macOS)
import AppKit
import PumaAdapters
import PumaCore
import PumaMocks
import PumaStartup
import PumaUI

/// Walks through the real app, unseen: real models, real windows and real clicks, with files as the microphone and the
/// call. Checks what comes out and takes a picture of each step.
@MainActor final class Walk {
    private static let summary = """
        # Pricing and design
        The team moved the review to Thursday and agreed on the pricing page.
        ## Design
        - Review moves to **Thursday at three**
        - Speaker 1 thinks it is fine
        ## Next steps
        - You: send Anna the pricing page
        """

    let sounds: FileSounds
    let room: URL, call: URL, two: URL
    let calendar = ScriptedCalendar()
    let keys = HandKeys()
    /// Claude Code is signed in already; Codex shows its code and waits.
    let signIn = ScriptedSignIn(logins: [.claude: .signedIn(Account(plan: "Claude Pro", isOwnLogin: true))], script: [
        .chatgpt: [.opened(.enterCode(code: "K7QM-4DXF", page: URL(fileURLWithPath: "/"), until: Date().addingTimeInterval(900)))],
    ])
    /// A board of this walk's own, so that a test running at the same time cannot copy onto it.
    let board = NSPasteboard.withUniqueName()
    let app: AppModel
    private let shell: AppShell
    private let pictures: Pictures
    private var failed = 0

    init(room: String, call: String, two: String, out: String) {
        self.room = URL(fileURLWithPath: room)
        self.call = URL(fileURLWithPath: call)
        self.two = URL(fileURLWithPath: two)
        sounds = FileSounds(room: self.room)
        let out = URL(fileURLWithPath: out), suite = "tech.warike.puma.check.walk"
        pictures = Pictures(folder: out)
        UserDefaults.standard.removePersistentDomain(forName: suite)
        let preferences = Preferences(store: UserDefaults(suiteName: suite) ?? .standard, name: "Sam Rivera")
        preferences.theme = .light
        let services = Services(
            speech: SpeechEngine(models: Startup.models), sounds: sounds, sorter: VoiceSorting(models: Startup.models.appendingPathComponent("speakers")),
            writing: ScriptedWriting(summary: Self.summary, pause: .seconds(0.6)), store: NoteFolder(out.appendingPathComponent("notes-\(UUID().uuidString)")),
            calendar: calendar, calls: ScriptedCalls(), typer: CursorTyper(board: board, canType: { false }), keys: keys, access: OpenAccess(canPaste: false),
            signIn: signIn, meaning: MacMeaning())
        app = AppModel(services: services, preferences: preferences)
        shell = AppShell(app: app, isUnseen: true)
    }

    func run() async {
        app.start()
        await app.recorder.load()
        check("the models load", app.recorder.isReady)
        await emptyInsights()
        await emptyAskBar()
        await notch()
        await side()
        await liveWords()
        await dictation()
        // The dictations could not paste; the person has read it.
        clearToasts()
        await meeting()
        await twoVoices()
        await library()
        await shortcuts()
        await toasts()
        await loudspeaker()
        await somethingToRead()
        board.releaseGlobally()
        guard failed == 0 else { fail("\(failed) checks") }
        print("PASS")
    }

    /// Before any note: every card of Insights says plainly that there is nothing yet.
    func emptyInsights() async {
        for theme in [Preferences.Theme.light, .dark] {
            app.preferences.theme = theme
            app.openLibrary(page: .insights)
            await pause(1.2)
            picture("35-insights-empty-\(theme.rawValue)", .library)
        }
        app.preferences.theme = .light
        app.library.page = .notetaker
        app.windows.hide(.library)
    }

    // MARK: Tools

    func check(_ name: String, _ isRight: Bool) {
        print("\(isRight ? "ok  " : "FAIL") \(name)")
        if !isRight { failed += 1 }
    }

    func pause(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    func wait(_ seconds: Double, until isDone: () -> Bool) async -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while !isDone(), Date() < end { await pause(0.05) }
        return isDone()
    }

    /// When a picture is taken. Room is a rule for things at rest: on the way they grow, slide and fade through it.
    enum Moment {
        case atRest, onTheWay
    }

    func picture(_ name: String, caught moment: Moment = .atRest) {
        check("picture \(name)", pictures.take(name, of: shell.islandPanel, over: .systemIndigo))
        room(in: name, at: moment, shell.islandRoom?.breaches() ?? [])
    }

    func picture(_ name: String, _ window: WindowsModel.Window, caught moment: Moment = .atRest) {
        check("picture \(name)", pictures.take(name, of: shell.window(window)))
        let page = shell.window(window), corner = page.map(Self.corner) ?? 0
        check("the round corner of the window in \(name) is known", corner > 0)
        room(in: name, at: moment, shell.room(window)?.breaches(window: page?.frame.size, corner: corner) ?? [])
    }

    /// Every icon in the picture keeps `Space.edge` from the border of the shape it sits in.
    private func room(in picture: String, at moment: Moment, _ breaches: [EdgeProbe.Breach]) {
        guard moment == .atRest else { return print("     room around the icons in \(picture): not measured, caught on the way") }
        let named = breaches.map { "\($0.icon) \(String(format: "%.1f", $0.gap)) pt from its border (at \(Int($0.frame.minX)), \(Int($0.frame.minY)), \(Int($0.frame.width.rounded())) × \(Int($0.frame.height.rounded())))" }
            .joined(separator: ", ")
        check("room around the icons in \(picture)\(named.isEmpty ? "" : ": " + named)", breaches.isEmpty)
    }

    /// The button in the corner of the title bar stands as the window's own three do: as far in, and on their line.
    func linesUpWithTheWindowButtons(_ window: WindowsModel.Window) {
        let room = shell.room(window)
        guard let page = shell.window(window), let close = page.standardWindowButton(.closeButton), let bar = close.superview,
              let button = room?.frame(of: "Light") ?? room?.frame(of: "Dark") else { return check("the title bar button is found", false) }
        let own = bar.convert(close.frame, to: nil), ownMiddle = page.frame.height - own.midY, inset = page.frame.width - button.maxX
        print("  title bar: the button \(inset) in, its middle \(button.midY) down; the window's own \(own.minX) in, \(ownMiddle) down")
        check("the title bar button lines up with the window's own buttons", abs(inset - own.minX) < 0.5 && abs(button.midY - ownMiddle) < 0.5)
    }

    /// How round macOS makes the corners of a window. It does not say so in public.
    static func corner(of window: NSWindow) -> CGFloat {
        let key = "_cornerRadius"
        return window.responds(to: NSSelectorFromString(key)) ? window.value(forKey: key) as? CGFloat ?? 0 : 0
    }

    /// Whether the scroll view at the middle of the window, on top, holds no more than it shows.
    func showsWhole(_ window: WindowsModel.Window) -> Bool {
        guard let view = shell.window(window)?.contentView, let front = view.hitTest(NSPoint(x: view.bounds.midX, y: view.bounds.midY))?.enclosingScrollView,
              let held = front.documentView else { return false }
        return held.frame.height <= front.contentView.bounds.height
    }

    /// As the person may have made it.
    func resize(_ window: WindowsModel.Window, to size: CGSize) { shell.window(window)?.setContentSize(size) }

    func fitsScreen(_ window: WindowsModel.Window) -> Bool {
        guard let window = shell.window(window), let room = window.screen?.visibleFrame else { return false }
        return room.contains(window.frame)
    }

    var pillFrame: NSRect { shell.islandPanel.frame }

    /// Points at each icon of the open row in turn.
    func pointAtEach(_ name: String) async {
        app.island.point(isInside: true)
        for icon in 0..<4 {
            app.island.point(at: icon)
            await pause(1)
            picture("\(name)-\(icon)")
        }
    }

    enum Spot { case microphone, cancel, stop }

    func click(_ spot: Spot) {
        let at = place(of: spot)
        send(.leftMouseDown, at)
        send(.leftMouseUp, at)
    }

    /// Takes the pill by its microphone and lets it go so much further. The window follows, so each step is as large.
    func drag(across: Double, up: Double, steps: Int = 10) async {
        let at = place(of: .microphone), next = NSPoint(x: at.x + across / Double(steps), y: at.y + up / Double(steps))
        send(.leftMouseDown, at)
        for _ in 0..<steps {
            send(.leftMouseDragged, next)
            await pause(0.02)
        }
        send(.leftMouseUp, at)
    }

    /// Where it is in the window: around the camera from the top and the middle, at the side from the edge and the middle.
    private func place(of spot: Spot) -> NSPoint {
        let size = shell.islandPanel.frame.size
        let notch: Double = switch spot { case .microphone: -101; case .cancel, .stop: 126 }
        let below: Double = switch spot { case .microphone: -32; case .cancel: -35; case .stop: 2 }
        guard app.preferences.place == .side else { return NSPoint(x: size.width / 2 + notch, y: size.height - 18) }
        return NSPoint(x: app.side == .left ? 21 : size.width - 21, y: size.height / 2 - below)
    }

    /// Types into the field with this hint, as a person would, or takes back all that is typed in it. Whether it was found.
    func type(_ text: String, into hint: String, in window: WindowsModel.Window) -> Bool {
        func field(in view: NSView) -> NSTextField? {
            if let field = view as? NSTextField, field.isEditable, (field.placeholderString ?? field.placeholderAttributedString?.string) == hint { return field }
            return view.subviews.lazy.compactMap(field).first
        }
        guard let page = shell.window(window), let content = page.contentView, let found = field(in: content), page.makeFirstResponder(found),
              let editor = found.currentEditor() as? NSTextView else { return false }
        editor.selectAll(nil)
        if text.isEmpty { editor.deleteBackward(nil) } else { editor.insertText(text, replacementRange: editor.selectedRange()) }
        return true
    }

    /// The open dropdown of a window.
    func dropdowns(_ window: WindowsModel.Window) -> Dropdowns? { shell.dropdowns(window) }

    private func send(_ type: NSEvent.EventType, _ at: NSPoint) {
        let panel = shell.islandPanel
        let event = NSEvent.mouseEvent(with: type, location: at, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                                       windowNumber: panel.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
        if let event { panel.sendEvent(event) }
    }
}
#endif
