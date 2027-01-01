#if os(macOS)
import Foundation
import PumaCore
import PumaUI

extension Walk {
    private static let hint = "Ask anything about your meetings"

    /// Before any note: the ask bar is there, its arrow grey, also once a question is typed, since nothing can be read.
    func emptyAskBar() async {
        app.openLibrary(page: .notetaker)
        for theme in [Preferences.Theme.light, .dark] {
            app.preferences.theme = theme
            await pause(0.6)
            check("with no note nothing can be asked (\(theme.rawValue))", !app.libraryTalk.hasSomethingToRead)
            picture("37-ask-empty-\(theme.rawValue)", .library)
            check("a question is typed", type("What did I promise?", into: Self.hint, in: .library))
            await pause(0.4)
            picture("37-ask-typed-nothing-to-read-\(theme.rawValue)", .library)
            _ = type("", into: Self.hint, in: .library)
        }
        app.preferences.theme = .light
        app.windows.hide(.library)
    }

    /// At the end, with the walk's meetings: a typed question lights the arrow, and a note of three words offers a grey
    /// Write the summary and writes nothing.
    func somethingToRead() async {
        app.openLibrary(page: .notetaker)
        var short = Note(kind: .notetaker)
        short.title = "Hallway chat"
        short.write([Turn(who: "You", sentences: ["See you Friday."])])
        for theme in [Preferences.Theme.light, .dark] {
            app.preferences.theme = theme
            check("with the walk's meetings a question can be asked", app.libraryTalk.hasSomethingToRead)
            check("a question is typed", type("What did I promise?", into: Self.hint, in: .library))
            await pause(0.6)
            picture("37-ask-typed-\(theme.rawValue)", .library)
            _ = type("", into: Self.hint, in: .library)
            app.notes.save(short)
            app.open(short, summarize: true)
            await pause(0.6)
            check("a note of three words is not summed up", app.meeting.step == nil && app.meeting.note.summary == nil && app.meeting.tab == .summary)
            picture("38-short-note-\(theme.rawValue)", .meeting)
            app.notes.delete(short.id, toTrash: false)
        }
        app.preferences.theme = .light
        app.windows.hide(.meeting)
        app.windows.hide(.library)
    }
}
#endif
