import Foundation
import Observation
import PumaCore

/// After a call: who said what, then the summary. The note is saved before this begins, so nothing here can lose it.
@MainActor @Observable public final class AfterCallModel {
    public enum Step: Int, Sendable {
        case transcript = 1, speakers, summary

        /// What the step card says while it is made, on the Mac and on the phone.
        public var doing: String {
            switch self {
            case .transcript: "Making it accurate…"
            case .speakers: "Identifying who said what…"
            case .summary: "Writing the summary…"
            }
        }
    }

    /// What is being made of one note.
    public struct Work: Equatable, Sendable {
        public var step: Step
        /// The summary as it is written.
        public var draft = ""
    }

    /// Fewer words than this are not worth telling voices apart.
    private static let fewestWords = 5

    public private(set) var work: [UUID: Work] = [:]
    /// Why a note has no summary.
    public private(set) var troubles: [UUID: String] = [:]
    @ObservationIgnored private var jobs: [UUID: Task<Void, Never>] = [:]
    /// The time limit of each summary being written.
    @ObservationIgnored private var limits: [UUID: Task<Void, Never>] = [:]
    /// How long a writer may take over one summary before it is stopped.
    @ObservationIgnored var patience = Patience.summary

    private let notes: NotesModel
    private let preferences: Preferences
    private let sorter: any VoiceSorter
    private let service: any WritingService

    init(notes: NotesModel, preferences: Preferences, sorter: any VoiceSorter, service: any WritingService) {
        self.notes = notes
        self.preferences = preferences
        self.sorter = sorter
        self.service = service
    }

    /// With nothing to read the voices are still told apart, for the transcript, without the steps of a summary.
    func finish(_ sitting: Sitting) {
        guard notes.note(sitting.id)?.hasSomethingToRead == true else {
            cancel(sitting.id)
            jobs[sitting.id] = Task { await sortVoices(sitting) }
            return
        }
        begin(sitting.id, .speakers) { [self] in
            await sortVoices(sitting)
            if !Task.isCancelled { await writeSummary(sitting.id) }
        }
    }

    /// Under the fewest words to read nothing starts: no step, and no writer is called.
    public func summarize(_ id: UUID) {
        guard notes.note(id)?.hasSomethingToRead == true else { return }
        begin(id, .summary) { [self] in await writeSummary(id) }
    }

    func cancel(_ id: UUID) {
        jobs[id]?.cancel()
        jobs[id] = nil
        limits.removeValue(forKey: id)?.cancel()
        work[id] = nil
        troubles[id] = nil
    }

    private func begin(_ id: UUID, _ step: Step, _ job: @escaping @MainActor () async -> Void) {
        cancel(id)
        work[id] = Work(step: step)
        jobs[id] = Task {
            await job()
            if !Task.isCancelled { work[id] = nil }
        }
    }

    private func sortVoices(_ sitting: Sitting) async {
        do {
            let room = try await stretches(sitting.room), call = try await stretches(sitting.call)
            let turns = sitting.labelled(room: room, call: call).turns
            guard !Task.isCancelled, !turns.isEmpty else { return }
            notes.edit(sitting.id) { note in
                Names.guess(&note, turns: turns)
                note.write(turns)
            }
        } catch { NSLog("speakers not told apart: \(error)") }  // the note keeps You and Them
    }

    /// Only joins what the ears heard while it recorded, also over a resumed meeting.
    private func stretches(_ part: Sitting.Part) async throws -> [VoiceStretch] {
        guard part.words.count >= Self.fewestWords, !part.voices.isEmpty else { return [] }
        return try await sorter.stretches(heard: part.voices)
    }

    private func writeSummary(_ id: UUID) async {
        guard !Task.isCancelled, let writer = preferences.writer, let note = notes.note(id), note.hasSomethingToRead else { return }
        work[id] = Work(step: .summary)
        limits[id]?.cancel()
        limits[id] = later(patience) { [weak self] in self?.tookTooLong(id, writer) }
        defer { if !Task.isCancelled { limits.removeValue(forKey: id)?.cancel() } }
        do {
            let task = WritingTask.summary(of: Material.meeting(note, me: preferences.me))
            let full = try await service.write(task, with: writer) { text in
                if !Task.isCancelled { self.work[id]?.draft = WrittenSummary(text).body }
            }
            guard !Task.isCancelled else { return }
            let summary = WrittenSummary(full)
            notes.edit(id) { note in
                note.summary = summary.body
                if (note.title ?? "").isEmpty { note.title = summary.title }
            }
        } catch { if !Task.isCancelled { troubles[id] = error.localizedDescription } }
    }

    /// The writer is stopped; the note stays as it was, and Write the summary tries again.
    private func tookTooLong(_ id: UUID, _ writer: Writer) {
        cancel(id)
        troubles[id] = "\(writer.name) took too long to write the summary. Try again."
    }
}
