import PumaCore
import Testing

@Suite struct ShortcutTests {
    private let optD = Shortcut.code(Shortcut.d, "D", [.option])
    private let optM = Shortcut.code(Shortcut.m, "M", [.option])
    private let optK = Shortcut.code(40, "K", [.option])
    private let here = ShortcutMap.Mac(hasFn: true, sharesKeys: false)
    private let shared = ShortcutMap.Mac(hasFn: true, sharesKeys: true)
    private let noAccess = ShortcutMap.Mac(hasFn: false, sharesKeys: false)

    @Test func theKeysOfTodayAreTheDefaults() {
        let map = ShortcutMap()
        #expect(map.keys(for: .pushToTalk, on: here) == [.fn, optD])
        #expect(map.keys(for: .notetaker, on: here).map(\.text) == ["Opt+M"])
        #expect(map.keys(for: .cancel, on: here).map(\.text) == ["Esc"])
        #expect([ShortcutAction.handsFree, .pasteLast, .copyLast].allSatisfy { map.keys(for: $0, on: here).isEmpty })
    }

    @Test func anotherDictationAppTakesFnAndOptM() {
        let names = ShortcutMap().names(on: shared)
        #expect(names.dictate == "Opt+D" && names.notetaker == "Opt+Shift+M" && names.isShared)
        #expect(ShortcutMap().names(on: here) == ShortcutNames(dictate: "fn", notetaker: "Opt+M"))
        #expect(ShortcutMap().names(on: noAccess).dictate == "Opt+D")
    }

    /// Settings, Home and Insights say it in one short line, with the key of now.
    @Test func theLineNamesTheKeyOfNow() {
        #expect(ShortcutMap().names(on: here).holdAndSpeak == "Hold fn and speak")
        #expect(ShortcutMap().names(on: shared).holdAndSpeak == "Hold Opt+D and speak")
    }

    @Test func thePersonsPickWinsOverTheFallback() {
        var map = ShortcutMap()
        map.put(optK, in: .notetaker, replacing: optM, on: here)
        #expect(map.live(on: shared)[.notetaker] == [optK])
        #expect(map.names(on: here).notetaker == "Opt+K")
    }

    @Test func aChosenFnThatCannotWorkFallsBackToTheDefaultsLiveKey() {
        var map = ShortcutMap()
        map.remove(optD, from: .pushToTalk, on: here)
        #expect(map.live(on: here)[.pushToTalk] == [.fn])
        #expect(map.live(on: noAccess)[.pushToTalk] == [optD])
        #expect(map.names(on: shared).dictate == "Opt+D")
    }

    /// Push to talk left with fn alone keeps its defaults to fall back on: they go to no other action.
    @Test func pushToTalkAlwaysKeepsAKeyThatWorks() {
        var map = ShortcutMap()
        map.remove(optD, from: .pushToTalk, on: here)
        #expect(map.problem(adding: optD, to: .pasteLast, replacing: nil, on: here) == .usedBy(.pushToTalk))
        var other = ShortcutMap(), f5 = Shortcut.code(96, "F5")
        other.put(f5, in: .pushToTalk, replacing: optD, on: here)
        other.put(optD, in: .pasteLast, replacing: nil, on: here)
        #expect(!other.canRemove(f5, from: .pushToTalk, on: here) && other.canRemove(.fn, from: .pushToTalk, on: here))
        other.remove(f5, from: .pushToTalk, on: here)
        #expect(other.live(on: noAccess)[.pushToTalk] == [f5])
    }

    @Test func aKeyOfAnotherActionIsRefused() {
        #expect(ShortcutMap().problem(adding: optM, to: .pasteLast, replacing: nil, on: here) == .usedBy(.notetaker))
        #expect(ShortcutMap().problem(adding: optD, to: .pushToTalk, replacing: nil, on: here) == .alreadyThere)
        #expect(ShortcutMap().problem(adding: optD, to: .pushToTalk, replacing: optD, on: here) == nil)
        #expect(ShortcutMap.Problem.usedBy(.notetaker).words == "Start Notetaker has it")
    }

    /// Start Notetaker's default moves to Opt+Shift+M while another dictation app runs: neither may go to another action.
    @Test func theNotetakersKeyInBothCasesIsRefused() {
        let optShiftM = Shortcut.code(Shortcut.m, "M", [.option, .shift])
        #expect(ShortcutMap().problem(adding: optShiftM, to: .copyLast, replacing: nil, on: here) == .usedBy(.notetaker))
        #expect(ShortcutMap().problem(adding: optM, to: .copyLast, replacing: nil, on: shared) == .usedBy(.notetaker))
    }

    @Test func aModifierAloneOrAPlainKeyIsRefused() {
        let map = ShortcutMap()
        #expect(map.problem(adding: .code(58, "Opt", [.option]), to: .pasteLast, replacing: nil, on: here) == .modifierAlone)
        #expect(map.problem(adding: .code(40, "K"), to: .pasteLast, replacing: nil, on: here) == .needsModifier)
        #expect(map.problem(adding: .code(40, "K", [.shift]), to: .pasteLast, replacing: nil, on: here) == .needsModifier)
        #expect(map.problem(adding: .code(96, "F5"), to: .pasteLast, replacing: nil, on: here) == nil)
        #expect(map.problem(adding: .code(40, "K", [.control, .shift]), to: .pasteLast, replacing: nil, on: here) == nil)
    }

    @Test func escapeAloneIsOnlyForCancel() {
        let escape = Shortcut.code(Shortcut.escape, "Esc")
        #expect(ShortcutMap().problem(adding: escape, to: .pasteLast, replacing: nil, on: here) == .needsModifier)
        var map = ShortcutMap()
        map.remove(escape, from: .cancel, on: here)
        #expect(map.problem(adding: escape, to: .cancel, replacing: nil, on: here) == nil)
    }

    @Test func theKeysOfMacOSAndOfPumasMenusAreRefused() {
        for key in [Shortcut.code(12, "Q", [.command]), .code(49, "Space", [.command]), .code(6, "Z", [.command, .shift]), .code(29, "0", [.command])] {
            #expect(ShortcutMap().problem(adding: key, to: .copyLast, replacing: nil, on: here) == .reserved, "\(key.text)")
        }
        #expect(Shortcut.isReserved(name: "q", modifiers: [.command]))
    }

    @Test func fnNeedsAccessibility() {
        var map = ShortcutMap()
        map.remove(.fn, from: .pushToTalk, on: here)
        #expect(map.problem(adding: .fn, to: .pushToTalk, replacing: nil, on: noAccess) == .fnNeedsAccess)
        #expect(map.problem(adding: .fn, to: .pushToTalk, replacing: nil, on: here) == nil)
    }

    @Test func theKeysOfTheTextsKeepOneAtLeast() {
        var map = ShortcutMap()
        map.remove(.fn, from: .pushToTalk, on: here)
        #expect(!map.canRemove(optD, from: .pushToTalk, on: here) && !map.canRemove(optM, from: .notetaker, on: here))
        #expect(map.canRemove(.code(Shortcut.escape, "Esc"), from: .cancel, on: here))
        map.remove(optD, from: .pushToTalk, on: here)
        #expect(map.keys(for: .pushToTalk, on: here) == [optD])
    }

    @Test func twoKeysAtMost() {
        #expect(!ShortcutMap().canAdd(to: .pushToTalk, on: here))
        #expect(ShortcutMap().canAdd(to: .notetaker, on: here))
    }

    @Test func keptAsTextAndReadBack() {
        var map = ShortcutMap()
        map.put(.code(42, "|", [.option, .shift]), in: .copyLast, replacing: nil, on: here)
        map.remove(.fn, from: .pushToTalk, on: here)
        let back = ShortcutMap(stored: map.stored)
        #expect(back == map && back.keys(for: .copyLast, on: here).map(\.text) == ["Opt+Shift+|"])
        #expect(map.stored["copyLast"] == ["opt,shift|42||"])
    }

    @Test func whatCannotBeReadIsTheDefault() {
        let map = ShortcutMap(stored: ["notetaker": "Opt+M", "pasteLast": ["nonsense", "cmd|x|X"], "copyLast": ["cmd|-1|X", "opt|99999|Y"], "nobody": ["fn"]])
        #expect(map == ShortcutMap() && ShortcutMap(stored: nil) == ShortcutMap())
        #expect(map.keys(for: .notetaker, on: here) == [optM])
    }

    @Test func aResetGoesBackToTheDefaults() {
        var map = ShortcutMap()
        map.put(optK, in: .notetaker, replacing: optM, on: here)
        map.reset()
        #expect(map == ShortcutMap() && map.stored.isEmpty)
    }

    @Test func keysThatPrintNothingHaveNames() {
        #expect([49, 36, 48, 51, 123, 122, 111].map { Shortcut.name(ofCode: $0) } == ["Space", "Return", "Tab", "Delete", "←", "F1", "F12"])
        #expect(Shortcut.name(ofCode: 40) == nil)
        #expect(Shortcut.code(40, "K", [.command, .shift, .option, .control]).parts == ["Ctrl", "Opt", "Shift", "Cmd", "K"])
    }
}
