#if os(macOS)
import AppKit
import AVFoundation
import PumaCore

/// What the person allows this app, and the pages of System Settings where they do.
public final class SystemAccess: MacAccess {
    private static let asked = "askedForMacSound"
    private let store: UserDefaults
    private var typing: Task<Void, Never>?

    public init(store: UserDefaults) { self.store = store }

    public var microphone: Permission {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized: .granted
        case .notDetermined: .notAsked
        default: .denied
        }
    }

    public var canPaste: Bool { AXIsProcessTrusted() }

    public func askForMicrophone() async -> Bool { await AVCaptureDevice.requestAccess(for: .audio) }

    public func askEarly(onTyping: @escaping @MainActor () -> Void) {
        typing = Task { [weak self] in
            _ = await self?.askForMicrophone()
            await self?.askForMacSound()
            guard !AXIsProcessTrusted() else { return }
            Self.askForTyping()
            while !AXIsProcessTrusted() {
                try? await Task.sleep(for: .seconds(2))
                if Task.isCancelled { return }
            }
            onTyping()
        }
    }

    /// macOS has no way to ask for the Mac's sound but to listen for a moment. Once per build: that is what it remembers.
    private func askForMacSound() async {
        let path = Bundle.main.executablePath ?? ""
        let built = (try? FileManager.default.attributesOfItem(atPath: path)[.modificationDate] as? Date)?.description
        guard built != store.string(forKey: Self.asked) else { return }
        store.set(built, forKey: Self.asked)
        let sound = SystemSound()
        try? sound.start(onSound: { _, _ in }, onLost: {})
        try? await Task.sleep(for: .seconds(1))
        sound.stop()
    }

    private static func askForTyping() {
        // The value of `kAXTrustedCheckOptionPrompt`, which Swift sees as shared state that can change.
        AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    public func open(_ pane: SettingsPane) {
        let address = switch pane {
        case .microphone: "com.apple.preference.security?Privacy_Microphone"
        case .calendars: "com.apple.preference.security?Privacy_Calendars"
        case .accounts: "com.apple.Internet-Accounts-Settings.extension"
        case .appleIntelligence: "com.apple.Siri-Settings.extension"
        case .accessibility: "com.apple.preference.security?Privacy_Accessibility"
        case .systemAudio: "com.apple.preference.security?Privacy_AudioCapture"
        }
        if let url = URL(string: "x-apple.systempreferences:" + address) { open(url) }
    }

    public func open(_ url: URL) { NSWorkspace.shared.open(url) }
}
#endif
