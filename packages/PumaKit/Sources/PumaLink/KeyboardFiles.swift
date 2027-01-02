import Foundation
import PumaCore

/// The folder the app and the keyboard share (ADR 0005). Each writes its own file in it.
public enum SharedFolder {
    public static let group = "group.tech.warike.puma"

    /// Without the App Group, as in a test, a folder of this process's own.
    public static var url: URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) ?? FileManager.default.temporaryDirectory
    }
}

/// The shared folder of the Puma keyboard and the app (ADR 0005): `keyboard.json` has one writer, the keyboard;
/// `app.json` has one writer, the app. After each write the writer rings the other side with a Darwin notification.
struct KeyboardFolder {
    let url: URL
    /// The first part of the notifications' names, one for each file.
    let name: String

    static let keyboardFile = "keyboard.json", appFile = "app.json"

    func read<Value: Decodable>(_ file: String) -> Value? {
        guard let data = try? Data(contentsOf: url.appending(path: file)) else { return nil }
        return try? JSONDecoder().decode(Value.self, from: data)
    }

    func write(_ value: some Encodable, to file: String) throws {
        try JSONEncoder().encode(value).write(to: url.appending(path: file), options: .atomic)
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(), CFNotificationName("\(name).\(file)" as CFString), nil, nil, true)
    }
}

/// Calls back on the main thread when the other side rang for `file`; stops when it goes.
@MainActor final class DarwinBell {
    private let name: CFNotificationName
    private let ring: @MainActor () -> Void

    init(_ folder: KeyboardFolder, file: String, ring: @escaping @MainActor () -> Void) {
        name = CFNotificationName("\(folder.name).\(file)" as CFString)
        self.ring = ring
        let me = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), me, { _, observer, _, _, _ in
            guard let observer else { return }
            let bell = Unmanaged<DarwinBell>.fromOpaque(observer).takeUnretainedValue()
            // Darwin notifications arrive on the main run loop, where the observer was added.
            MainActor.assumeIsolated { bell.ring() }
        }, name.rawValue, nil, .deliverImmediately)
    }

    isolated deinit {
        CFNotificationCenterRemoveObserver(CFNotificationCenterGetDarwinNotifyCenter(), Unmanaged.passUnretained(self).toOpaque(), name, nil)
    }
}

/// The app's end of the line: it reads the keyboard's file and writes its own.
@MainActor public final class FileKeyboardLine: KeyboardLine {
    private let folder: KeyboardFolder
    private var bell: DarwinBell?
    public var finishing: UUID?

    /// `folder`: the App Group's folder, which both sides can reach.
    public init(folder: URL, name: String = "puma") { self.folder = KeyboardFolder(url: folder, name: name) }

    public var lastAsk: KeyboardAsk? { folder.read(KeyboardFolder.keyboardFile) }

    public func listen(_ onAsk: @escaping @MainActor (KeyboardAsk) -> Void) {
        bell = DarwinBell(folder, file: KeyboardFolder.keyboardFile) { [weak self] in if let ask = self?.lastAsk { onAsk(ask) } }
    }

    public func answer(_ answer: AppAnswer) {
        lastAnswer = answer
        try? folder.write(AppLine(answer: answer, beat: Date()), to: KeyboardFolder.appFile)
    }

    /// What the app last wrote.
    public func readAnswer() -> AppLine? { folder.read(KeyboardFolder.appFile) }

    /// What this app last said, kept here: the app is the file's one writer.
    public private(set) var lastAnswer: AppAnswer?

    /// What the keyboard writes, in its own file: for `FileAppLink` and for tests.
    public func write(_ ask: KeyboardAsk) throws { try folder.write(ask, to: KeyboardFolder.keyboardFile) }
}

/// The keyboard's end of the line: it reads the app's file and writes its own. `open` opens Puma; only the keyboard's
/// view can, through SwiftUI.
@MainActor public final class FileAppLink: AppLink {
    private let folder: KeyboardFolder
    private let opener: @MainActor () -> Void
    private var bell: DarwinBell?

    public init(folder: URL, name: String = "puma", open: @escaping @MainActor () -> Void) {
        self.folder = KeyboardFolder(url: folder, name: name)
        opener = open
    }

    public var line: AppLine? { folder.read(KeyboardFolder.appFile) }

    public func listen(_ onLine: @escaping @MainActor (AppLine) -> Void) {
        bell = DarwinBell(folder, file: KeyboardFolder.appFile) { [weak self] in if let line = self?.line { onLine(line) } }
    }

    public func ask(_ ask: KeyboardAsk) { try? folder.write(ask, to: KeyboardFolder.keyboardFile) }
    public func open() { opener() }
    public func stopListening() { bell = nil }
}
