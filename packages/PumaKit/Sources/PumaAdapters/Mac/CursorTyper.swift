#if os(macOS)
import AppKit
import Carbon.HIToolbox
import PumaCore

/// Types text where the cursor is, by paste, and puts the old clipboard back.
public final class CursorTyper: TextTyper {
    private typealias Clipboard = [[(NSPasteboard.PasteboardType, Data)]]
    private struct Loan { let count: Int, old: Clipboard }

    /// The keys it presses, and the ones the person holds.
    public struct Keys {
        /// The modifier keys down now.
        let held: @MainActor () -> CGEventFlags
        let post: @MainActor (CGEvent) -> Void

        public init(held: @escaping @MainActor () -> CGEventFlags, post: @escaping @MainActor (CGEvent) -> Void) {
            self.held = held
            self.post = post
        }

        public static var mac: Keys { Keys(held: { CGEventSource.flagsState(.hidSystemState) }, post: { $0.post(tap: .cghidEventTap) }) }
    }

    /// The time it waits by: the Mac's own, or one a test drives, so a slow Mac cannot end a wait the test holds open.
    public struct Time {
        let now: @MainActor () -> Date
        /// Returns early when the task is cancelled.
        let pause: @MainActor (_ seconds: Double) async -> Void

        public init(now: @escaping @MainActor () -> Date, pause: @escaping @MainActor (_ seconds: Double) async -> Void) {
            self.now = now
            self.pause = pause
        }

        public static var mac: Time { Time(now: Date.init, pause: { try? await Task.sleep(for: .seconds($0)) }) }
    }

    private static let passing = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")
    /// A key still down from the shortcut, Option of Opt+D say, would join the paste: Opt+Cmd+V is another command.
    private static let modifiers: CGEventFlags = [.maskShift, .maskControl, .maskAlternate, .maskCommand, .maskSecondaryFn]
    /// How long it waits for those keys to come up before it pastes anyway.
    private static let longestWait = 1.0
    private static let look = 0.02
    /// How long the pasted text stays on the clipboard before the old one comes back.
    private static let lending = 0.7

    private let board: NSPasteboard
    private let canType: () -> Bool
    private let keys: Keys
    private let time: Time
    /// The clipboard to give back after a paste.
    private var loan: Loan?
    /// The paste under way; a test awaits it.
    private(set) var giving: Task<Void, Never>?

    public init(board: NSPasteboard = .general, canType: @escaping () -> Bool = AXIsProcessTrusted, keys: Keys = .mac, time: Time = .mac) {
        self.board = board
        self.canType = canType
        self.keys = keys
        self.time = time
    }

    public func type(_ text: String) -> Bool {
        // Right after another paste the clipboard still holds that text: keep the one from before it.
        let old = loan.flatMap { $0.count == board.changeCount ? $0.old : nil } ?? contents()
        loan = nil
        // A paste still waiting for the keys gives way: the clipboard holds the newer text now, and the loan carries the old one.
        giving?.cancel()
        let isPasting = canType()
        // Not offered to the person's other devices, and clipboard managers leave alone what is only passing through.
        board.prepareForNewContents(with: .currentHostOnly)
        board.setString(text, forType: .string)
        guard isPasting else { return false }
        board.setData(Data(), forType: Self.passing)
        loan = Loan(count: board.changeCount, old: old)
        giving = Task { [weak self] in
            await self?.waitForHandsOff()
            // Copied something else meanwhile: that is not pasted, and it stays.
            guard !Task.isCancelled, self?.board.changeCount == self?.loan?.count else { return }
            self?.pressPaste()
            await self?.time.pause(Self.lending)
            guard !Task.isCancelled else { return }
            self?.giveBack()
        }
        return true
    }

    private func waitForHandsOff() async {
        let until = time.now().addingTimeInterval(Self.longestWait)
        while !Task.isCancelled, !keys.held().intersection(Self.modifiers).isEmpty, time.now() < until {
            await time.pause(Self.look)
        }
    }

    public func copy(_ text: String) {
        loan = nil
        board.clearContents()
        board.setString(text, forType: .string)
    }

    private func contents() -> Clipboard {
        (board.pasteboardItems ?? []).map { item in
            item.types.compactMap { type in item.data(forType: type).map { (type, $0) } }
        }
    }

    private func giveBack() {
        guard let loan, board.changeCount == loan.count else { return }
        self.loan = nil
        board.clearContents()
        board.writeObjects(loan.old.map { types in
            let item = NSPasteboardItem()
            types.forEach { item.setData($0.1, forType: $0.0) }
            return item
        })
    }

    /// Cmd+V and only Cmd: the flags are set, not added to what is held.
    private func pressPaste() {
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            guard let key = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown) else { continue }
            key.flags = .maskCommand
            keys.post(key)
        }
    }
}
#endif
