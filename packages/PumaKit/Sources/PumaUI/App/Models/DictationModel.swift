import Foundation
import PumaCore

/// Turns speech into text where the cursor is.
@MainActor public final class DictationModel {
    private var key = DictationKey()
    private let recorder: Recorder
    private let notes: NotesModel
    private let island: IslandModel
    private let toasts: Toasts
    private let access: any MacAccess
    private let preferences: Preferences
    private let typer: any TextTyper
    private let keys: any ShortcutKeys

    init(recorder: Recorder, notes: NotesModel, island: IslandModel, toasts: Toasts, access: any MacAccess, preferences: Preferences, typer: any TextTyper,
         keys: any ShortcutKeys) {
        self.recorder = recorder
        self.notes = notes
        self.island = island
        self.toasts = toasts
        self.access = access
        self.preferences = preferences
        self.typer = typer
        self.keys = keys
    }

    private var isDictating: Bool { recorder.mode == .dictating }

    public func keyDown() { act(key.down(isDictating: isDictating)) }
    public func keyUp() { act(key.up(isDictating: isDictating)) }
    public func keyChord() { act(key.chord()) }

    private func act(_ act: DictationKey.Act?) {
        switch act {
        case .start: begin()
        case .finish: finish()
        case .cancel: cancel()
        case nil: break
        }
    }

    public func begin() {
        let onLost: @MainActor () -> Void = { [weak self] in
            self?.finish()
            self?.toasts.show(.microphoneLost)
        }
        guard recorder.start(.dictating, onLost: onLost) else { return }
        island.closeCard()
        keys.catchEscape { [weak self] in self?.cancel() }
    }

    public func cancel() {
        guard isDictating else { return }
        keys.catchEscape(nil)
        recorder.cancel()
    }

    public func finish() {
        guard isDictating else { return }
        keys.catchEscape(nil)
        recorder.stop { [weak self] in self?.write($0) }
    }

    /// Quitting mid-dictation first writes down what was said.
    func finishNow() async {
        finish()
        await recorder.finished()
    }

    private func write(_ recording: Recorder.Recording) {
        guard let heard = recording.main else { return }
        var note = Note(kind: .dictation, date: recorder.startedAt)
        // Should the accurate pass come back empty, what was heard live is still the text.
        note.text = heard.words.isEmpty ? Word.join(recording.live[.room] ?? []) : Word.join(heard.words)
        note.seconds = heard.seconds
        note.lang = heard.language
        guard !note.isEmpty else { return toasts.show(.noSpeech) }
        notes.save(note)
        if heard.otherLanguage == nil { preferences.lastLanguage = heard.language }
        if !typer.type(note.text) {
            // The phone's keyboard was not there: its words say where the text went.
            if let words = typer.copiedWords { toasts.show(.copied(saying: words)) } else { askToPaste() }
        }
        if let other = heard.otherLanguage { island.show(.question(.add(language: other))) }
    }

    /// Where Puma may not paste, the words stay on the clipboard, and the toast turns pasting on.
    func askToPaste() { toasts.show(.cantPaste { [weak self] in self?.access.open(.accessibility) }) }

    // MARK: The last dictation

    private var last: String? { notes.saved.filter { $0.kind == .dictation && !$0.text.isEmpty }.max { $0.date < $1.date }?.text }

    /// Pasted as a dictation is: where Puma may not paste, the words stay on the clipboard and the toast turns it on.
    func pasteLast() {
        guard let last else { return toasts.show(.noDictation) }
        if !typer.type(last) { askToPaste() }
    }

    func copyLast() {
        guard let last else { return toasts.show(.noDictation) }
        typer.copy(last)
        toasts.show(.copied)
    }
}
