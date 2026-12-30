import AppKit
import Carbon.HIToolbox

/// A system-wide shortcut. Needs no permission.
@MainActor final class Hotkey {
    private static let signature = OSType(0x5055_4D41)
    private static var live: [UInt32: Hotkey] = [:]
    private static var nextID: UInt32 = 1
    private static let installHandler: Void = {
        var kinds = [kEventHotKeyPressed, kEventHotKeyReleased].map { EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0)) }
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                              MemoryLayout<EventHotKeyID>.size, nil, &id)
            let number = id.id, isPress = GetEventKind(event) == UInt32(kEventHotKeyPressed)
            MainActor.assumeIsolated { Hotkey.fire(number, isPress: isPress) }
            return noErr
        }, kinds.count, &kinds, nil, nil)
    }()

    private let id: UInt32
    private let down: () -> Void
    private let up: () -> Void
    private var reference: EventHotKeyRef?

    init(_ keyCode: Int, _ modifiers: Int = 0, down: @escaping () -> Void, up: @escaping () -> Void = {}) {
        _ = Self.installHandler
        id = Self.nextID
        Self.nextID += 1
        self.down = down
        self.up = up
        let status = RegisterEventHotKey(UInt32(keyCode), UInt32(modifiers), EventHotKeyID(signature: Self.signature, id: id),
                                         GetApplicationEventTarget(), 0, &reference)
        if status != noErr { NSLog("shortcut \(keyCode) not registered: \(status)") }
        Self.live[id] = self
    }

    private static func fire(_ id: UInt32, isPress: Bool) {
        guard let key = live[id] else { return }
        if isPress { key.down() } else { key.up() }
    }

    func remove() {
        if let reference { UnregisterEventHotKey(reference) }
        reference = nil
        Self.live[id] = nil
    }
}
