#if os(macOS)
import AppKit
typealias Pasteboard = NSPasteboard
#else
import UIKit
typealias Pasteboard = UIPasteboard
#endif
import SwiftUI

@MainActor public enum Clipboard {
    /// A test has one of its own, so it leaves the person's alone.
    static var board = Pasteboard.general

    public static func copy(_ text: String) {
        #if os(macOS)
        board.clearContents()
        board.setString(text, forType: .string)
        #else
        board.string = text
        #endif
    }

    /// Read only while a sign-in waits for a code the person copied.
    public static var text: String? { read(board) }

    private static func read(_ board: Pasteboard) -> String? {
        #if os(macOS)
        board.string(forType: .string)
        #else
        board.string
        #endif
    }

    /// How many times anything was copied: a mark to read only what comes after it.
    static var changes: Int { board.changeCount }

    /// What was copied after the mark `seen`, which then moves on; nil: nothing new. What was there before is never read, and
    /// nothing is read twice.
    static func copied(since seen: inout Int, on board: Pasteboard = board) -> String? {
        guard board.changeCount != seen else { return nil }
        seen = board.changeCount
        return read(board)
    }
}

/// Copies, and shows for a moment that it did.
public struct CopyButton: View {
    private let name: String
    private let edge: HorizontalAlignment
    private let text: () -> String
    @State private var copied = 0
    @State private var showsCheck = false

    public init(_ name: String, edge: HorizontalAlignment = .center, text: @escaping () -> String) {
        self.name = name
        self.edge = edge
        self.text = text
    }

    public var body: some View {
        IconButton(showsCheck ? "checkmark" : "square.on.square", showsCheck ? "Copied" : name, edge: edge) {
            Clipboard.copy(text())
            copied += 1
        }
        .task(id: copied) {
            showsCheck = copied > 0
            try? await Task.sleep(for: .seconds(1.2))
            showsCheck = false
        }
    }
}
