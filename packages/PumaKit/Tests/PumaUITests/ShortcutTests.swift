#if os(macOS)
import AppKit
#endif
import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The keys the person changes in Settings: kept, bound, refused, and never leaving a dictation without its keys.
@MainActor @Suite struct ShortcutTests {
    private let optP = Shortcut.code(35, "P", [.control, .option])
    private let optM = Shortcut.code(Shortcut.m, "M", [.option])

    private func store() -> UserDefaults {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    @Test func aKeyPressedWhileAFieldListensIsKeptAndBound() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        keyboard.listen(for: .init(.pasteLast, nil))
        #expect(bench.keys.isListening)
        bench.keys.press(optP)
        #expect(!bench.keys.isListening && bench.app.toasts.front?.title == "Shortcut saved" && bench.app.toasts.front?.tone == .success)
        #expect(bench.keys.bound[.pasteLast] == [optP] && bench.app.preferences.shortcuts.keys(for: .pasteLast, on: bench.keys.mac) == [optP])
    }

    @Test func theChoiceOutlivesTheAppAndAnOldStoreKeepsEverything() {
        let defaults = store()
        defaults.set(["en", "it"], forKey: "languages")
        defaults.set("dark", forKey: "theme")
        let old = Preferences(store: defaults, name: "Sam Rivera")
        #expect(old.shortcuts == ShortcutMap() && old.languages == ["en", "it"] && old.theme == .dark)
        old.shortcuts.put(optP, in: .copyLast, replacing: nil, on: .init(hasFn: true, sharesKeys: false))
        let again = Preferences(store: defaults, name: "Sam Rivera")
        #expect(again.shortcuts == old.shortcuts && again.languages == ["en", "it"] && again.theme == .dark)
        again.shortcuts.reset()
        #expect(defaults.object(forKey: "shortcuts") == nil)
    }

    @Test func aBrokenValueReadsAsTheDefaults() {
        let defaults = store()
        defaults.set("Opt+M", forKey: "shortcuts")
        #expect(Preferences(store: defaults, name: "Sam Rivera").shortcuts == ShortcutMap())
    }

    @Test func aKeyOfAnotherActionIsSaidAndNothingChanges() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        keyboard.listen(for: .init(.pasteLast, nil))
        bench.keys.press(optM)
        #expect(keyboard.refusal?.words == "Start Notetaker has it" && bench.app.toasts.all.isEmpty)
        #expect(bench.app.preferences.shortcuts == ShortcutMap())
    }

    @Test func resetWhenNothingWasChangedSaysNothing() async {
        let bench = await Bench()
        bench.app.keyboard.reset()
        #expect(bench.app.toasts.all.isEmpty)
        bench.app.keyboard.listen(for: .init(.pasteLast, nil))
        bench.keys.press(optP)
        bench.app.toasts.dismiss(bench.app.toasts.front?.id ?? UUID())
        bench.app.keyboard.reset()
        #expect(bench.app.toasts.front?.title == "Shortcut saved")
    }

    @Test func aKeyMacOSRefusesIsUndone() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        bench.keys.refuses = [optP]
        keyboard.listen(for: .init(.copyLast, nil))
        bench.keys.press(optP)
        #expect(keyboard.refusal?.words == ShortcutMap.Problem.refused.words)
        #expect(bench.app.preferences.shortcuts == ShortcutMap() && bench.keys.bound[.copyLast] == [])
    }

    @Test func fnWithoutAccessibilityIsRefused() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        bench.keys.mac = .init(hasFn: false, sharesKeys: false)
        keyboard.listen(for: .init(.handsFree, nil))
        bench.keys.press(.fn)
        #expect(keyboard.refusal?.words == ShortcutMap.Problem.fnNeedsAccess.words)
    }

    @Test func escapeWhileListeningChangesNothing() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        keyboard.listen(for: .init(.pushToTalk, .fn))
        bench.keys.press(nil)
        #expect(keyboard.listening == nil && keyboard.refusal == nil && bench.app.toasts.all.isEmpty)
        #expect(bench.app.preferences.shortcuts == ShortcutMap() && !bench.keys.isListening)
    }

    @Test func aCancelKeyMacOSRefusesIsUndone() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        bench.keys.refuses = [optP]
        keyboard.listen(for: .init(.cancel, nil))
        bench.keys.press(optP)
        #expect(keyboard.refusal?.words == ShortcutMap.Problem.refused.words && bench.app.preferences.shortcuts == ShortcutMap())
    }

    @Test func closingTheSheetStopsListening() async {
        let bench = await Bench(), keyboard = bench.app.keyboard
        keyboard.isShown = true
        keyboard.listen(for: .init(.notetaker, optM))
        keyboard.isShown = false
        #expect(!bench.keys.isListening && keyboard.listening == nil)
    }

    /// A key held down, or a tap that left it dictating, while a key changes: the dictation finishes and keeps its words.
    @Test func listeningWhileDictatingFinishesTheDictation() async {
        let bench = await Bench()
        bench.keys.actions?.dictateDown()
        #expect(bench.app.recorder.mode == .dictating)
        bench.app.keyboard.listen(for: .init(.pushToTalk, .fn))
        #expect(bench.app.recorder.mode != .dictating)
        #expect(await bench.settle { bench.store.all().contains { $0.kind == .dictation } })
        bench.keys.press(nil)
    }

    @Test func theNamesFollowAnotherDictationAppComingAndAKeyChanging() async {
        let bench = await Bench()
        #expect(bench.app.shortcuts == ShortcutNames(dictate: "fn", notetaker: "Opt+M"))
        bench.keys.mac = .init(hasFn: true, sharesKeys: true)
        bench.keys.actions?.changed()
        #expect(bench.app.shortcuts.notetaker == "Opt+Shift+M" && bench.app.shortcuts.dictate == "Opt+D")
        #expect(bench.keys.bound[.pushToTalk] == [.code(Shortcut.d, "D", [.option])])
        bench.app.keyboard.listen(for: .init(.notetaker, .code(Shortcut.m, "M", [.option, .shift])))
        bench.keys.press(optP)
        #expect(bench.app.shortcuts.notetaker == "Ctrl+Opt+P")
    }

    @Test func theKeysDoWhatTheyAreFor() async {
        let bench = await Bench(notes: [Self.dictation])
        bench.keys.actions?.down(.pasteLast)
        bench.keys.actions?.down(.copyLast)
        #expect(bench.typer.typed == [Self.dictation.text] && bench.typer.copied == [Self.dictation.text])
        bench.keys.actions?.down(.handsFree)
        #expect(bench.app.recorder.mode == .dictating)
        bench.keys.actions?.up(.handsFree)
        #expect(bench.app.recorder.mode == .dictating, "hands-free goes on when the key is let go")
        bench.keys.actions?.down(.cancel)
        #expect(bench.app.recorder.mode == .idle)
    }

    /// As after a dictation: the warning that turns pasting on, not a line to press Cmd+V.
    @Test func theLastDictationWhereItCannotPasteOffersToTurnPastingOn() async {
        let bench = await Bench(notes: [Self.dictation], canType: false)
        bench.keys.actions?.down(.pasteLast)
        #expect(bench.typer.typed == [Self.dictation.text])
        #expect(bench.app.toasts.front?.tone == .warning && bench.app.toasts.front?.title == "Puma can't paste yet" && bench.app.island.card == nil)
    }

    @Test func theLastDictationWhereItPastesSaysNothing() async {
        let bench = await Bench(notes: [Self.dictation])
        bench.keys.actions?.down(.pasteLast)
        #expect(bench.typer.typed == [Self.dictation.text])
        #expect(bench.app.island.card == nil && bench.app.toasts.all.isEmpty)
    }

    @Test func withNoDictationThereIsNothingToPaste() async {
        let bench = await Bench()
        bench.keys.actions?.down(.pasteLast)
        #expect(bench.typer.typed.isEmpty && bench.app.toasts.front?.title == "No dictation yet")
    }

    #if os(macOS)
    /// A key of Puma's own menus taken everywhere would stop working in Puma.
    @Test func everyKeyOfTheMenusIsRefused() async {
        let bench = await Bench()
        let items = MainMenu.make(app: bench.app).items.compactMap(\.submenu).flatMap(\.items).filter { !$0.keyEquivalent.isEmpty && $0.representedObject == nil }
        #expect(items.count >= 10)
        for item in items {
            let key = item.keyEquivalent, isUpper = key != key.lowercased()
            let modifiers = Shortcut.Modifiers(macFlags: item.keyEquivalentModifierMask.rawValue).union(isUpper ? .shift : [])
            #expect(Shortcut.isReserved(name: key, modifiers: modifiers), "\(item.title) \(key)")
        }
    }
    #endif

    private static var dictation: Note {
        var note = Note(kind: .dictation)
        note.text = "Book the room for Friday."
        return note
    }
}
