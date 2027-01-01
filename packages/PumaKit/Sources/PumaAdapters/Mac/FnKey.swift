#if os(macOS)
import AppKit
import Carbon.HIToolbox

/// The fn (globe) key on its own. Needs Accessibility. fn plus another key stays what it was: `chord` is called.
@MainActor final class FnKey {
    private var tap: CFMachPort?
    private var isHeld = false
    private let down: @MainActor () -> Void
    private let up: @MainActor () -> Void
    private let chord: @MainActor () -> Void

    init?(down: @escaping @MainActor () -> Void, up: @escaping @MainActor () -> Void, chord: @escaping @MainActor () -> Void) {
        self.down = down
        self.up = up
        self.chord = chord
        let mask = 1 << CGEventType.flagsChanged.rawValue | 1 << CGEventType.keyDown.rawValue
        // The tap is read on the main run loop, so its callback is on the main actor.
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: CGEventMask(mask), callback: { _, type, event, owner in
            guard let owner else { return Unmanaged.passUnretained(event) }
            let address = UInt(bitPattern: owner), code = event.getIntegerValueField(.keyboardEventKeycode), flags = event.flags
            let isOurs = MainActor.assumeIsolated {
                guard let pointer = UnsafeRawPointer(bitPattern: address) else { return false }
                return Unmanaged<FnKey>.fromOpaque(pointer).takeUnretainedValue().handle(type, code: code, flags: flags)
            }
            return isOurs ? nil : Unmanaged.passUnretained(event)
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return nil }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    /// True: the event was fn alone, so the emoji picker must not see it.
    private func handle(_ type: CGEventType, code: Int64, flags: CGEventFlags) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            // The release may have happened while macOS had the tap off.
            release()
            return false
        case .keyDown:
            if isHeld { later(chord) }
            return false
        default:
            guard code == Int64(kVK_Function) else { return false }
            if flags.contains(.maskSecondaryFn) {
                isHeld = true
                later(down)
            } else { release() }
            return true
        }
    }

    private func release() {
        guard isHeld else { return }
        isHeld = false
        later(up)
    }

    /// The tap must answer at once, so the work waits until it has.
    private func later(_ work: @escaping @MainActor () -> Void) { RunLoop.main.perform { MainActor.assumeIsolated(work) } }

    func remove() {
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
    }
}
#endif
