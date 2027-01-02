import Foundation
import PumaCore

/// Writes down a meeting: starts, keeps the note up to date, stops, and goes on with it when asked.
@MainActor public final class NotetakerModel {
    /// What follows a finished note: it is handed over, the person asked to go on with it while it was being finished,
    /// or the app quits. Quitting wins over a resume asked before it.
    enum Ending: Equatable, Sendable {
        case handOver, resume, quit

        enum Move: Equatable, Sendable { case askResume, quit, resumed }

        /// Where `move` takes the ending; nil: it is refused and nothing changes.
        func after(_ move: Move) -> Self? {
            switch (self, move) {
            case (.handOver, .askResume): .resume
            case (.handOver, .quit), (.resume, .quit): .quit
            case (.resume, .resumed): .handOver
            default: nil
            }
        }
    }

    /// What became of a note, for whoever shows it. The phone's sheet follows every step; the Mac asks about a short note
    /// on the island, and needs nothing else.
    public enum News: Equatable, Sendable {
        /// It records this note.
        case began(UUID)
        /// It stopped, by Stop or by itself, and reads the last of it.
        case stopped(UUID)
        /// The note is saved and handed over.
        case done(UUID)
        /// Nothing was heard: there is no note.
        case empty(UUID)
        /// Only a few words were heard: was it started by mistake?
        case short(UUID)
    }

    /// How long Resume goes on with the last meeting's words and voices; its sound was never kept.
    private static let timeToResume = Duration.seconds(600)
    private static let secondsUntilDeaf = 8

    /// What a resumed note already had.
    private var before: [Turn] = []
    private var secondsBefore = 0.0
    /// The last meeting's words and sound.
    private var sitting: Sitting?
    private var forgetting: Task<Void, Never>?
    private var ending = Ending.handOver
    private var deafSeconds = 0
    /// The live turns, made again from the last settled place only.
    private var live = LiveTurns()
    private var ticks = 0
    private var loops: [Task<Void, Never>] = []

    private let recorder: Recorder
    private let notes: NotesModel
    private let meeting: MeetingModel
    private let after: AfterCallModel
    private let agenda: AgendaModel
    private let island: IslandModel
    private let windows: WindowsModel
    private let toasts: Toasts
    private let access: any MacAccess
    private let preferences: Preferences
    private let calls: any CallSensor
    /// Hears what became of each note; the Mac's asks about a short one on the island.
    var onNews: @MainActor (News) -> Void

    init(recorder: Recorder, notes: NotesModel, meeting: MeetingModel, after: AfterCallModel, agenda: AgendaModel, island: IslandModel,
         windows: WindowsModel, toasts: Toasts, access: any MacAccess, preferences: Preferences, calls: any CallSensor) {
        self.recorder = recorder
        self.notes = notes
        self.meeting = meeting
        self.after = after
        self.agenda = agenda
        self.island = island
        self.windows = windows
        self.toasts = toasts
        self.access = access
        self.preferences = preferences
        self.calls = calls
        onNews = { [weak island] in if case .short(let id) = $0 { island?.show(.question(.keep(id))) } }
    }

    // MARK: Starting

    public func toggle() { if recorder.mode == .noting { stop() } else { begin() } }

    /// A note, named after `event` when one is given, else after the meeting on now.
    public func begin(_ event: MeetingEvent? = nil) {
        var note = Note(kind: .notetaker)
        if let event = event ?? agenda.current {
            note.title = event.title
            note.guests = event.guests
        }
        start(note, resuming: false)
    }

    /// Goes on with the note on screen.
    public func resume() {
        island.closeCard()
        if recorder.mode == .finishing { move(.askResume) } else if recorder.mode != .noting { start(meeting.note, resuming: true) }
    }

    private func start(_ note: Note, resuming: Bool) {
        guard recorder.start(.noting, onLost: { [weak self] in self?.lost() }) else { return }
        island.closeCard()
        after.cancel(note.id)
        before = resuming ? note.shownTurns : []
        secondsBefore = resuming ? note.seconds : 0
        if sitting?.id != note.id { sitting = nil }
        forgetting?.cancel()
        deafSeconds = 0
        ticks = 0
        live = LiveTurns()
        meeting.live = before
        notes.begin(note)
        meeting.show(note.id, tab: .transcript)
        loops = [every(.seconds(0.4)) { [weak self] in self?.refresh() }, every(.seconds(1)) { [weak self] in self?.tick() }]
        windows.show(.meeting)
        onNews(.began(note.id))
    }

    private func lost() {
        stop()
        toasts.show(.microphoneLost)
    }

    // MARK: While it records

    private func refresh() {
        guard let id = notes.draft?.id else { return }
        notes.edit(id) { $0.seconds = secondsBefore + recorder.elapsed }
        let heard = recorder.live, turns = Transcript.join(before, live.turns(room: heard[.room] ?? [], call: heard[.call] ?? []))
        if turns != meeting.live { meeting.live = turns }
    }

    private func tick() {
        ticks += 1
        if ticks.isMultiple(of: 10), let id = notes.draft?.id {
            notes.edit(id) { $0.write(meeting.live) }
            notes.saveDraft()
        }
        guard recorder.isDeafToCall, calls.apps().contains(where: \.plays) else { return }
        deafSeconds += 1
        // macOS never says no: without the permission it just hands over silence.
        if deafSeconds == Self.secondsUntilDeaf { toasts.show(.deafToCall { [weak self] in self?.access.open(.systemAudio) }) }
    }

    // MARK: Stopping

    public func stop() {
        guard recorder.mode == .noting else { return }
        toasts.dismiss(titled: Toast.deafToCallTitle)
        refresh()
        loops.forEach { $0.cancel() }
        if preferences.writer != nil || !preferences.hasChosenWriter { meeting.tab = .summary }
        recorder.stop { [weak self] in self?.write($0) }
        if ending != .quit { island.show(.stopped) }
        if let id = notes.draft?.id { onNews(.stopped(id)) }
    }

    /// The call this was started for is over.
    func callEnded() { if preferences.noticesCalls { stop() } }

    /// Quitting mid-meeting first writes down what was said.
    func finishNow() async {
        move(.quit)
        stop()
        await recorder.finished()
    }

    /// Everything has been read: make the note, and hand it over.
    private func write(_ recording: Recorder.Recording) {
        guard let draft = notes.draft else { return }
        let id = draft.id, latest = Sitting(id: id, before: before, room: .init(recording.heard[.room], voices: recording.ears[.room]),
                                            call: .init(recording.heard[.call], voices: recording.ears[.call]), seconds: recording.main?.seconds ?? 0)
        let all = latest.isSilent ? nil : (sitting.map { $0.followed(by: latest) } ?? latest)
        // Should the accurate pass come back empty, what was heard live is still the note.
        notes.edit(id) { note in
            note.seconds = secondsBefore + latest.seconds
            note.lang = recording.main?.language ?? ""
            note.write(all?.turns ?? meeting.live)
        }
        if let main = recording.main, main.otherLanguage == nil, !main.words.isEmpty { preferences.lastLanguage = main.language }
        guard notes.finishDraft() else {
            island.closeCard()
            windows.hide(.meeting)
            toasts.show(.noSpeech)
            return onNews(.empty(id))
        }
        if ending == .quit { return }
        if let all { keep(all) }
        if ending == .resume {
            move(.resumed)
            return resume()
        }
        handOver(id, all)
    }

    private func handOver(_ id: UUID, _ sitting: Sitting?) {
        if before.isEmpty, notes.note(id)?.isShort == true {
            meeting.tab = .transcript
            return onNews(.short(id))
        }
        windows.show(.meeting)
        if let sitting { after.finish(sitting) } else { after.summarize(id) }
        onNews(.done(id))
    }

    /// The one place the ending moves.
    private func move(_ move: Ending.Move) { if let next = ending.after(move) { ending = next } }

    private func keep(_ sitting: Sitting) {
        self.sitting = sitting
        forgetting = later(Self.timeToResume) { [weak self] in self?.sitting = nil }
    }

    func forget(_ id: UUID) {
        after.cancel(id)
        if sitting?.id == id { sitting = nil }
    }
}
