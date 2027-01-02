import Foundation
import PumaCore
@testable import PumaUI
import Testing

/// One move of a machine: where it starts, what happens, and where it lands; nil: the move is refused.
struct Step<State: Equatable & Sendable, Move: Sendable>: Sendable, CustomTestStringConvertible {
    let from: State, move: Move, to: State?

    init(_ from: State, _ move: Move, _ to: State?) {
        self.from = from
        self.move = move
        self.to = to
    }

    var testDescription: String { "\(from) + \(move) → \(to.map { "\($0)" } ?? "refused")" }
}

/// The question to a writer: every move it allows, and every move it refuses.
@Suite struct TalkQuestionTests {
    typealias Question = TalkModel.Question
    static let states: [Question] = [.idle, .waiting("When?"), .answering("When?", answer: "On"), .answered("When?", answer: "On Monday."),
                                     .failed("When?", answer: "On", trouble: "Claude Code stopped")]

    static let allowed: [Step<Question, Question.Move>] = states.flatMap { state in
        [Step(state, .close, .idle), Step(state, .ask("Who?", hasWriter: false), .waiting("Who?")),
         Step(state, .ask("Who?", hasWriter: true), .answering("Who?", answer: ""))]
    } + [Step(.answering("When?", answer: "On"), .write("On Mon"), .answering("When?", answer: "On Mon")),
         Step(.answering("When?", answer: "On"), .finish("On Monday."), .answered("When?", answer: "On Monday.")),
         Step(.answering("When?", answer: "On"), .fail("Claude Code stopped"), .failed("When?", answer: "On", trouble: "Claude Code stopped"))]

    /// Words, an answer or a trouble come only while a question is being answered: a late one changes nothing.
    static let refused: [Step<Question, Question.Move>] = states.filter { if case .answering = $0 { false } else { true } }.flatMap { state in
        [Step(state, .write("late"), nil), Step(state, .finish("late"), nil), Step(state, .fail("late"), nil)]
    }

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Question, Question.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Question, Question.Move>) { #expect(step.from.after(step.move) == nil) }
}

/// The fields of the sheet of shortcuts: every move they allow, and every move they refuse.
@Suite struct ShortcutFieldTests {
    typealias Field = ShortcutsModel.Field
    static let slot = ShortcutsModel.Slot(.pasteLast, nil), other = ShortcutsModel.Slot(.notetaker, .fn)
    static let refusal = ShortcutsModel.Refusal(slot: slot, words: "Start Notetaker has it")
    static let states: [Field] = [.idle, .listening(slot), .refused(refusal)]

    static let allowed: [Step<Field, Field.Move>] = states.map { Step($0, .listen(other), .listening(other)) }
        + [Step(.listening(slot), .stop, .idle), Step(.listening(slot), .refuse(refusal), .refused(refusal)), Step(.refused(refusal), .clear, .idle)]

    /// Only a field that listens stops or is refused, and only a refusal is cleared.
    static let refused: [Step<Field, Field.Move>] = [Field.idle, .refused(refusal)].flatMap { [Step($0, .stop, nil), Step($0, .refuse(refusal), nil)] }
        + [Field.idle, .listening(slot)].map { Step($0, .clear, nil) }

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Field, Field.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Field, Field.Move>) { #expect(step.from.after(step.move) == nil) }
}

/// What follows a finished note: every move it allows, and every move it refuses.
@Suite struct NoteEndingTests {
    typealias Ending = NotetakerModel.Ending

    static let allowed: [Step<Ending, Ending.Move>] = [Step(.handOver, .askResume, .resume), Step(.handOver, .quit, .quit),
                                                       Step(.resume, .quit, .quit), Step(.resume, .resumed, .handOver)]

    /// Quitting wins over a resume asked before it, and over one asked after; a resume is taken only once.
    static let refused: [Step<Ending, Ending.Move>] = [Step(.resume, .askResume, nil), Step(.quit, .askResume, nil), Step(.quit, .quit, nil),
                                                       Step(.handOver, .resumed, nil), Step(.quit, .resumed, nil)]

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Ending, Ending.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Ending, Ending.Move>) { #expect(step.from.after(step.move) == nil) }
}

/// The pointer on the pill: every move it allows, and every move it refuses.
@Suite struct IslandPointerTests {
    typealias Pointer = IslandModel.Pointer

    static let allowed: [Step<Pointer, Pointer.Move>] = [Step(.away, .come(hasToast: false), .on(holdsToast: false)),
                                                         Step(.away, .come(hasToast: true), .on(holdsToast: true)),
                                                         Step(.on(holdsToast: false), .leave, .away), Step(.on(holdsToast: true), .leave, .away)]

    /// It comes only when away, so a toast that arrives while it is on is not held; and it leaves only when on.
    static let refused: [Step<Pointer, Pointer.Move>] = [Step(.on(holdsToast: false), .come(hasToast: true), nil),
                                                         Step(.on(holdsToast: true), .come(hasToast: false), nil), Step(.away, .leave, nil)]

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Pointer, Pointer.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Pointer, Pointer.Move>) { #expect(step.from.after(step.move) == nil) }
}

/// The note on screen and how it is looked at: every move it allows, and every move it refuses.
@Suite struct MeetingScreenTests {
    typealias Screen = MeetingModel.Screen
    static let one = UUID(), two = UUID()
    static let fresh = MeetingModel.Look()
    /// Looked at already: the hint closed, a search with its third hit.
    static let used = look()
    static func look(showsHint: Bool = false, search: String? = "pricing", hitIndex: Int = 2) -> MeetingModel.Look {
        MeetingModel.Look(showsHint: showsHint, search: search, hitIndex: hitIndex)
    }
    static func note(_ id: UUID, _ look: MeetingModel.Look = used) -> Screen { Screen(shown: .note(id), look: look) }
    static func assigning(_ id: UUID, _ look: MeetingModel.Look = used) -> Screen { Screen(shown: .assigning(id), look: look) }

    static let allowed: [Step<Screen, Screen.Move>] = [
        Step(Screen(), .show(one), note(one, fresh)),
        Step(note(one), .show(one), note(one)),
        Step(note(one), .show(two), note(two, fresh)),
        Step(assigning(one), .show(one), assigning(one)),
        Step(assigning(one), .show(two), note(two, fresh)),
        Step(note(one), .assign(true), assigning(one)),
        Step(assigning(one), .assign(false), note(one)),
        Step(note(one), .hint(true), note(one, look(showsHint: true))),
        Step(assigning(one), .hint(true), assigning(one, look(showsHint: true))),
        Step(note(one), .search("price"), note(one, look(search: "price", hitIndex: 0))),
        Step(note(one), .search("pricing"), note(one)),
        Step(note(one), .search(nil), note(one, look(search: nil, hitIndex: 0))),
        Step(assigning(one), .search(nil), assigning(one, look(search: nil, hitIndex: 0))),
        Step(note(one), .nextHit, note(one, look(hitIndex: 3))),
        Step(assigning(one), .nextHit, assigning(one, look(hitIndex: 3))),
    ]

    /// With no note on screen only showing one moves; Assign speakers opens only when closed and closes only when open.
    static let refused: [Step<Screen, Screen.Move>] = [Screen.Move.hint(false), .assign(true), .assign(false), .search("pricing"), .nextHit].map { Step(Screen(), $0, nil) }
        + [Step(assigning(one), .assign(true), nil), Step(note(one), .assign(false), nil)]

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Screen, Screen.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Screen, Screen.Move>) { #expect(step.from.after(step.move) == nil) }
}

/// Who writes summaries: every choice lands, none goes back to not chosen, and what earlier versions kept reads the same.
@Suite struct SummarizerTests {
    typealias Summarizer = Preferences.Summarizer
    static let states: [Summarizer] = [.notChosen, .nobody, .writer(.mac), .writer(.claude)]
    static let choices: [Writer?] = [nil] + Writer.allCases

    static let allowed: [Step<Summarizer, Writer?>] = states.flatMap { state in choices.map { Step(state, $0, $0.map(Summarizer.writer) ?? .nobody) } }

    @Test(arguments: allowed) func aChoiceLands(_ step: Step<Summarizer, Writer?>) { #expect(step.from.after(choosing: step.move) == step.to) }

    /// The refused move: once chosen, nothing leads back to not chosen.
    @Test(arguments: states) func noChoiceLeadsBackToNotChosen(_ state: Summarizer) {
        #expect(Self.choices.allSatisfy { state.after(choosing: $0) != .notChosen })
    }

    /// What every earlier version kept under `brain`, and how it read it: the writer by its name, chosen once anything
    /// is kept. A person's choice comes through the update as it was.
    @MainActor @Test(arguments: [nil, "off", "mac", "claude", "chatgpt", "a writer gone"] as [String?])
    func aChoiceKeptByAnEarlierVersionReadsTheSame(_ kept: String?) {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", store = UserDefaults(suiteName: suite) ?? .standard
        defer { store.removePersistentDomain(forName: suite) }
        store.set(kept, forKey: "brain")
        let preferences = Preferences(store: store, name: "Sam")
        #expect(preferences.writer == kept.flatMap(Writer.init) && preferences.hasChosenWriter == (kept != nil))
    }

    /// And what this version keeps, an earlier one reads: the writer's name, or `off` for nobody.
    @MainActor @Test(arguments: choices) func aChoiceIsKeptAsEarlierVersionsReadIt(_ writer: Writer?) {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", store = UserDefaults(suiteName: suite) ?? .standard
        defer { store.removePersistentDomain(forName: suite) }
        Preferences(store: store, name: "Sam").choose(writer)
        #expect(store.string(forKey: "brain") == writer?.rawValue ?? "off")
        #expect(Preferences(store: store, name: "Sam").summarizer == writer.map(Summarizer.writer) ?? .nobody)
    }
}

/// The phone's one sheet on the screen: every move it allows, and every move it refuses.
@Suite struct PhoneSheetStageTests {
    typealias Stage = PhoneShell.Stage

    static let allowed: [Step<Stage, Stage.Move>] = [
        Step(.gone, .raise(.recording), .up(.recording)), Step(.gone, .raise(.search), .up(.search)),
        // A recording started from the search takes the search's place.
        Step(.up(.search), .raise(.recording), .up(.recording)), Step(.up(.recording), .raise(.search), .up(.search)),
        Step(.up(.recording), .lower, .going(.recording)), Step(.going(.recording), .isGone, .gone),
        // Put up again while it still goes down: up, and the end of the old slide comes too late to take it away.
        Step(.going(.recording), .raise(.recording), .up(.recording)), Step(.going(.search), .raise(.recording), .up(.recording)),
        Step(.up(.search), .lower, .going(.search)), Step(.going(.search), .isGone, .gone), Step(.going(.search), .raise(.search), .up(.search)),
        Step(.going(.recording), .raise(.search), .up(.search)),
    ]

    static let refused: [Step<Stage, Stage.Move>] = [
        Step(.gone, .lower, nil), Step(.gone, .isGone, nil), Step(.up(.recording), .raise(.recording), nil),
        Step(.up(.recording), .isGone, nil), Step(.going(.search), .lower, nil), Step(.up(.search), .raise(.search), nil),
        Step(.up(.search), .isGone, nil), Step(.going(.recording), .lower, nil),
    ]

    @Test(arguments: allowed) func anAllowedMoveLands(_ step: Step<Stage, Stage.Move>) { #expect(step.from.after(step.move) == step.to) }
    @Test(arguments: refused) func aRefusedMoveChangesNothing(_ step: Step<Stage, Stage.Move>) { #expect(step.from.after(step.move) == nil) }

    /// The toasts come to the foot of the page only once the sheet has gone down, never while it slides over them.
    @Test func thePageShowsTheToastsOnlyOnceTheSheetIsGone() {
        #expect(Stage.gone.letsThePageShowToasts)
        #expect(!Stage.up(.recording).letsThePageShowToasts && !Stage.going(.recording).letsThePageShowToasts)
        #expect(Stage.going(.search).sheet == .search)
    }
}
