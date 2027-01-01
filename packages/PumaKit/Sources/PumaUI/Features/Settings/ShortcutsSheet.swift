import PumaCore
import SwiftUI

/// The keys of each action, to change: a field for each key, a plus for a second one, and the way back to the defaults.
struct ShortcutsSheet: View {
    let keyboard: ShortcutsModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpreadRow(alignment: .top) {
                VStack(alignment: .leading, spacing: Space.s) {
                    Title("Shortcuts", .sheet)
                    Text("Choose the keys for each action.").textStyle(.body, .soft)
                }
            } trailing: {
                IconButton("xmark", "Close", isTipBelow: true, edge: .trailing) { keyboard.isShown = false }
            }
            .padding(.leading, Space.xxl).padding(.trailing, Space.l).padding(.top, Space.page).padding(.bottom, Space.m).zIndex(1)
            PageScroll {
                VStack(spacing: 0) { ForEach(ShortcutAction.allCases) { row($0) } }
                    .padding(.horizontal, Space.l).padding(.vertical, Space.xs).surface(.side).padding(.horizontal, Space.xxl)
            }
            Hairline()
            SpreadRow(spacing: Space.s) {
                Button("Reset to default") { keyboard.reset() }.buttonStyle(.filled(height: Metrics.largeControl))
            } trailing: {
                Button("Done") { keyboard.isShown = false }.buttonStyle(.filled(isMain: true, height: Metrics.largeControl)).keyboardShortcut(.defaultAction)
            }
            .padding(.horizontal, Space.xxl).padding(.vertical, Space.l)
        }
        .frame(width: Metrics.shortcutsSheet.width, height: Metrics.shortcutsSheet.height).surface(.sheet, radius: Metrics.cardRadius)
        .overlay(alignment: .bottom) { if keyboard.isSaved { DoneNote("Shortcut saved").padding(.bottom, Metrics.bar + Space.xxl).arrives(.rise) } }
        // Settings closed under it: it closes too, and stops listening, so Settings opens without it.
        .onDisappear { keyboard.isShown = false }
    }

    private func row(_ action: ShortcutAction) -> some View {
        SettingRow(action.name, about: about(action), isLast: action == ShortcutAction.allCases.last) {
            VStack(alignment: .trailing, spacing: Space.s) {
                let fields = slots(action)
                ForEach(fields) { slot in
                    let hasPlus = slot == fields.first && slot.key != nil && keyboard.canAdd(to: action)
                    HStack(spacing: Space.s) {
                        ShortcutField(keys: slot.key?.parts, isListening: keyboard.listening == slot, edit: { edit(slot) }, remove: removal(slot))
                        if hasPlus {
                            IconButton("plus", "Add shortcut", edge: .trailing, isFilled: true) { keyboard.listen(for: .init(action, nil)) }
                        }
                    }
                    .padding(.trailing, hasPlus ? 0 : Metrics.control + Space.s)
                }
                if let refusal = keyboard.refusal, refusal.slot.action == action {
                    Text(refusal.words).textStyle(.detail, .alarm).padding(.trailing, Metrics.control + Space.s)
                }
            }
        }
    }

    /// A field for each key; an empty one to fill while there is none, or while a new one is asked for.
    private func slots(_ action: ShortcutAction) -> [ShortcutsModel.Slot] {
        let keys = keyboard.keys(for: action).map { ShortcutsModel.Slot(action, $0) }, new = ShortcutsModel.Slot(action, nil)
        return keys.isEmpty || keyboard.listening == new ? keys + [new] : keys
    }

    /// What the bin of a field does; nil: no bin, as on an empty field or the one key of Push to talk.
    private func removal(_ slot: ShortcutsModel.Slot) -> (() -> Void)? {
        guard let key = slot.key, keyboard.canRemove(key, from: slot.action) else { return nil }
        return { keyboard.remove(key, from: slot.action) }
    }

    private func edit(_ slot: ShortcutsModel.Slot) {
        if keyboard.listening == slot { keyboard.stopListening() } else { keyboard.listen(for: slot) }
    }

    private func about(_ action: ShortcutAction) -> String {
        action == .handsFree ? "\(action.about). A tap of \(keyboard.names.dictate) does it too" : action.about
    }
}
