import AppKit
import Carbon.HIToolbox
import PumaCore

/// Types text where the cursor is, by paste, and puts the old clipboard back.
public final class CursorTyper: TextTyper {
    private typealias Clipboard = [[(NSPasteboard.PasteboardType, Data)]]
    private struct Loan { let count: Int, old: Clipboard }

    private static let passing = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    private let board: NSPasteboard
    private let canType: () -> Bool
    /// The clipboard to give back after a paste.
    private var loan: Loan?
    private var giving: Task<Void, Never>?

    public init(board: NSPasteboard = .general, canType: @escaping () -> Bool = AXIsProcessTrusted) {
        self.board = board
        self.canType = canType
    }

    public func type(_ text: String) -> Bool {
        // Right after another paste the clipboard still holds that text: keep the one from before it.
        let old = loan.flatMap { $0.count == board.changeCount ? $0.old : nil } ?? contents()
        loan = nil
        let isPasting = canType()
        // Not offered to the person's other devices, and clipboard managers leave alone what is only passing through.
        board.prepareForNewContents(with: .currentHostOnly)
        board.setString(text, forType: .string)
        guard isPasting else { return false }
        board.setData(Data(), forType: Self.passing)
        loan = Loan(count: board.changeCount, old: old)
        Self.pressPaste()
        giving = Task { [weak self] in
            try? await Task.sleep(for: .seconds(0.7))
            self?.giveBack()
        }
        return true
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

    private static func pressPaste() {
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            let key = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ANSI_V), keyDown: isDown)
            key?.flags = .maskCommand
            key?.post(tap: .cghidEventTap)
        }
    }
}
