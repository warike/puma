import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The phone's notetaker: every move its one machine allows, and every move it refuses.
@Suite struct PhoneRecordingMachineTests {
    typealias Recording = PhoneApp.Recording
    static let note = UUID(uuidString: "00000000-0000-0000-0000-00000000000A") ?? UUID()
    static let other = UUID(uuidString: "00000000-0000-0000-0000-00000000000B") ?? UUID()
    static let states: [Recording] = [.none, .recording(note, .up), .recording(note, .bar), .writing(note), .mistaken(note)]
    static let moves: [Recording.Move] = [.pull, .open, .answered] + [note, other].flatMap { id in
        [.news(.began(id)), .news(.stopped(id)), .news(.done(id)), .news(.empty(id)), .news(.short(id))]
    }

    static let allowed: [Step<Recording, Recording.Move>] = [
        Step(.none, .news(.began(note)), .recording(note, .up)), Step(.none, .news(.began(other)), .recording(other, .up)),
        Step(.recording(note, .up), .pull, .recording(note, .bar)), Step(.recording(note, .bar), .open, .recording(note, .up)),
        Step(.recording(note, .up), .news(.stopped(note)), .writing(note)), Step(.recording(note, .bar), .news(.stopped(note)), .writing(note)),
        Step(.writing(note), .news(.done(note)), Recording.none), Step(.writing(note), .news(.empty(note)), Recording.none),
        Step(.writing(note), .news(.short(note)), .mistaken(note)),
        // A note resumed after it was written, and a new one started under "Started by mistake?", which keeps the short one.
        Step(.writing(note), .news(.began(note)), .recording(note, .up)), Step(.writing(note), .news(.began(other)), .recording(other, .up)),
        Step(.mistaken(note), .news(.began(note)), .recording(note, .up)), Step(.mistaken(note), .news(.began(other)), .recording(other, .up)),
        Step(.mistaken(note), .answered, Recording.none),
    ]

    /// Everything else: a sheet that is not there is not pulled or opened, a note's news counts only for that note, and
    /// nothing begins while a note records.
    static let refused: [Step<Recording, Recording.Move>] = states.flatMap { state in
        moves.filter { move in !allowed.contains { $0.from == state && $0.move == move } }.map { Step(state, $0, nil) }
    }

    /// Each step of the sheet, and what the Notetaker's foot shows for it: the record button once the note is written or
    /// asked about, the bar only where the sheet was pulled into it, nothing under the sheet that is up.
    @Test func theFootFollowsEveryStepOfTheSheet() {
        let feet: [PhoneApp.Foot] = [.start, .hidden, .bar(Self.note), .start, .start]
        #expect(Self.states.map(PhoneApp.Foot.init) == feet)
    }

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Recording, Recording.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Recording, Recording.Move>) { #expect(step.from.after(step.move) == nil) }

    @Test func everyStateAndMoveIsAllowedOrRefused() {
        #expect(Self.allowed.count + Self.refused.count == Self.states.count * Self.moves.count)
        #expect(Self.refused.contains { $0.from == .recording(Self.note, .up) && $0.move == .news(.began(Self.other)) })
        #expect(Self.refused.contains { $0.from == .writing(Self.note) && $0.move == .news(.done(Self.other)) })
    }
}

/// The phone's notetaker over the Mac's: the same model and rules, its own sheet.
@MainActor @Suite struct PhoneNotetakerTests {
    @Test func theSheetRisesWithTheNoteAndPullsDownIntoTheBar() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        let id = bench.app.notes.draft?.id ?? UUID()
        #expect(phone.recording == .recording(id, .up) && phone.isSheetUp)
        #expect(phone.drafting == id && !phone.days.flatMap(\.notes).contains { $0.id == id }, "the note being recorded stands in its own line")
        #expect(phone.isRecording(id))
        phone.isSheetUp = false
        #expect(phone.recording == .recording(id, .bar) && !phone.isSheetUp)
        phone.openSheet()
        #expect(phone.isSheetUp)
    }

    @Test func stopWritesTheNoteAndOpensIt() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        let id = bench.app.notes.draft?.id ?? UUID()
        phone.pullDown()
        phone.stopNotetaker()
        #expect(phone.recording == .writing(id) && phone.isWriting(id))
        #expect(await bench.settle { phone.recording == .none })
        #expect(phone.reading == id)
        #expect(bench.app.island.card != .question(.keep(id)))
    }

    @Test func aFewWordsAskOnThePageAndDiscardDeletes() async {
        let bench = await Bench(speech: ScriptedSpeech("Oh wait.")), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        let id = bench.app.notes.draft?.id ?? UUID()
        phone.stopNotetaker()
        #expect(await bench.settle { phone.recording == .mistaken(id) })
        #expect(bench.app.island.card == nil || bench.app.island.card == .stopped, "the phone asks on its page, not on the island")
        #expect(phone.reading == nil)
        phone.keep(isYes: false)
        #expect(phone.recording == .none)
        #expect(bench.store.notes.isEmpty && bench.store.trash.count == 1)
    }

    @Test func keepKeepsTheShortNote() async {
        let bench = await Bench(speech: ScriptedSpeech("Oh wait.")), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        phone.stopNotetaker()
        #expect(await bench.settle { if case .mistaken = phone.recording { true } else { false } })
        phone.keep(isYes: true)
        #expect(phone.recording == .none && bench.store.notes.count == 1)
    }

    @Test func silenceLeavesNothingToOpen() async {
        let bench = await Bench(speech: ScriptedSpeech("")), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        phone.stopNotetaker()
        #expect(await bench.settle { phone.recording == .none })
        #expect(phone.reading == nil)
    }

    /// The microphone goes away: the notetaker stops by itself, and the sheet follows it.
    @Test func aLostMicrophoneEndsTheSheet() async {
        let bench = await Bench(), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        bench.sounds.sources[.room]?.lose()
        #expect(await bench.settle { phone.recording == .none })
        #expect(bench.store.notes.count == 1)
    }

    /// While a note is recorded, another note's line brings the sheet back instead of opening over the recording; while
    /// its last words are written, nothing opens.
    @Test func anotherNoteWaitsForTheRecording() async {
        var saved = Note(kind: .notetaker, date: Date().addingTimeInterval(-3_600))
        saved.title = "Lantern order"
        saved.write([Turn(who: "You", sentences: ["The lanterns come on Monday."])])
        let bench = await Bench(notes: [saved]), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        phone.pullDown()
        phone.read(saved)
        #expect(phone.isSheetUp && phone.reading == nil)
        phone.stopNotetaker()
        phone.read(saved)
        #expect(phone.reading == nil, "the note opens once the recording is written")
        #expect(await bench.settle { phone.recording == .none })
        phone.read(saved)
        #expect(phone.reading == saved.id)
    }

    /// Without the microphone nothing starts, and no sheet rises.
    @Test func noMicrophoneNoSheet() async {
        let bench = await Bench(microphone: .denied), phone = PhoneApp(app: bench.app, line: HandKeyboard())
        phone.startNotetaker()
        #expect(phone.recording == .none)
    }

    /// The Mac, which never makes a phone, still asks about a short note on the island.
    @Test func theMacStillAsksOnTheIsland() async {
        let bench = await Bench(speech: ScriptedSpeech("Oh wait."))
        let note = await bench.meet()
        #expect(bench.app.island.card == .question(.keep(note?.id ?? UUID())))
    }

    @Test func theCalendarCardFoldsAndStaysFolded() {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", store = UserDefaults(suiteName: suite) ?? .standard
        defer { store.removePersistentDomain(forName: suite) }
        let first = Preferences(store: store)
        #expect(!first.foldsCalendar && !first.knowsTheRoom)
        first.foldsCalendar = true
        first.knowsTheRoom = true
        let again = Preferences(store: store)
        #expect(again.foldsCalendar && again.knowsTheRoom)
    }
}
