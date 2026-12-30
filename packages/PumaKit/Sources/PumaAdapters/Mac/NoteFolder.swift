import Foundation
import PumaCore

/// Every dictation and meeting: one JSON file each, in a folder only its owner can open.
public final class NoteFolder: NoteStore {
    public let folder: URL
    private let files = FileManager.default

    public init(_ folder: URL) {
        self.folder = folder
        let onlyTheOwner: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        try? files.createDirectory(at: folder, withIntermediateDirectories: true, attributes: onlyTheOwner)
        try? files.setAttributes(onlyTheOwner, ofItemAtPath: folder.path)
    }

    public func all() -> [Note] {
        let found = (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return found.filter { $0.pathExtension == "json" }
            .compactMap { try? JSONDecoder().decode(Note.self, from: Data(contentsOf: $0)) }
            .sorted { $0.date > $1.date }
    }

    public func save(_ note: Note) {
        do { try JSONEncoder().encode(note).write(to: file(note.id), options: .atomic) } catch { NSLog("note not saved: \(error)") }
    }

    public func delete(_ id: UUID, toTrash: Bool) {
        do {
            if toTrash { try files.trashItem(at: file(id), resultingItemURL: nil) } else { try files.removeItem(at: file(id)) }
        } catch CocoaError.fileNoSuchFile {
            // A draft that was never saved.
        } catch { NSLog("note not deleted: \(error)") }
    }

    private func file(_ id: UUID) -> URL { folder.appendingPathComponent("\(id.uuidString).json") }
}
