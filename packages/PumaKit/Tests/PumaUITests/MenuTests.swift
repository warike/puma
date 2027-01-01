#if os(macOS)
import AppKit
import PumaCore
import PumaMocks
import SwiftUI
@testable import PumaUI
import Testing

/// The ••• is the menu of macOS. What it holds is read from the menu AppKit is handed, as it is when someone opens it.
@MainActor @Suite struct MenuTests {
    /// Every line has its sign, and Move to Trash stands last, below a line, in red.
    @Test func everyLineOfTheMoreMenuHasItsSign() async throws {
        let note = Self.note, bench = await Bench(notes: [note])
        bench.app.library.pointed = note.id
        bench.app.open(note)
        for (place, menu) in [("the list", AnyView(MeetingRow(app: bench.app, note: note))), ("the meeting", AnyView(MeetingBar(app: bench.app)))] {
            let lines = try #require(await Self.opened(menu), "\(place) has no ••• menu").items
            let named = lines.filter { !$0.isSeparatorItem }
            #expect(!named.isEmpty, "\(place)")
            for line in named { #expect(line.image != nil, "\(place): \(line.title) has no sign") }
            #expect(named.last?.title == "Move to Trash" && Self.isRed(named.last), "\(place): Move to Trash is not last, or not red")
            #expect(named.dropLast().allSatisfy { !Self.isRed($0) }, "\(place): only Move to Trash is red")
            #expect(lines.firstIndex { $0.title == "Move to Trash" }.map { $0 > 0 && lines[$0 - 1].isSeparatorItem } == true, "\(place): no line above Move to Trash")
        }
    }

    /// While the meeting is being written down, Move to Trash is turned off, and drawn as the others.
    @Test func moveToTrashIsGreyWhileItCannotBeChosen() async throws {
        let bench = await Bench()
        bench.app.notetaker.begin()
        bench.app.openMeeting()
        #expect(bench.app.meeting.phase != .done)
        let trash = await Self.opened(AnyView(MeetingBar(app: bench.app)))?.items.first { $0.title == "Move to Trash" }
        let isOff = trash.map { !$0.isEnabled && !Self.isRed($0) }
        // The recording ends here, so nothing of it runs on into the next test.
        bench.app.notetaker.stop()
        _ = await bench.settle { bench.app.meeting.phase == .done && bench.app.meeting.step == nil }
        #expect(try #require(isOff, "the meeting has no ••• menu"))
    }

    private static var note: Note {
        var note = Note(kind: .notetaker)
        note.title = "Weekly design call"
        note.summary = "The page is ready."
        note.write([Turn(who: "You", sentences: ["Send the pricing page to Anna."])])
        return note
    }

    /// SwiftUI keeps `role: .destructive` from AppKit, which draws a line in the colour of its title.
    private static func isRed(_ line: NSMenuItem?) -> Bool {
        guard let title = line?.attributedTitle, title.length > 0 else { return false }
        guard let colour = (title.attribute(.foregroundColor, at: 0, effectiveRange: nil) as? NSColor)?.usingColorSpace(.sRGB) else { return false }
        return colour.redComponent - max(colour.greenComponent, colour.blueComponent) > 0.3
    }

    /// The menu of the ••• in a view, filled as AppKit fills it right before it shows it. Nothing is shown.
    private static func opened(_ content: AnyView) async -> NSMenu? {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 600, height: 200), styleMask: .borderless, backing: .buffered, defer: false)
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.contentView = NSHostingView(rootView: content)
        window.orderFrontRegardless()
        defer { window.orderOut(nil) }
        func popUps(in view: NSView) -> [NSPopUpButton] { ((view as? NSPopUpButton).map { [$0] } ?? []) + view.subviews.flatMap(popUps) }
        func filled() -> NSMenu? {
            for button in popUps(in: window.contentView ?? NSView()) {
                guard let menu = button.menu else { continue }
                _ = (menu.delegate as AnyObject?)?.perform(NSSelectorFromString("popUpButtonCell:willShowMenu:"), with: button.cell, with: menu)
                if menu.items.contains(where: { $0.title == "Move to Trash" }) { return menu }
            }
            return nil
        }
        // SwiftUI puts the button in on a later pass; a busy Mac takes longer.
        var menu: NSMenu?
        _ = await settle { menu = filled(); return menu != nil }
        return menu
    }
}
#endif
