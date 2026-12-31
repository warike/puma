import Foundation
import PumaCore

/// One dictation: key down, the clip as the microphone, key up, the text typed.
struct Dictated: Codable {
    let clip: String
    let seconds: Double
    /// Key down until the recorder records.
    let keyToRecording: Double
    /// From the first voice in the clip to the first live word. Nil: no live word came.
    let firstLiveWord: Double?
    /// How long after its sound each live word was shown, on average, and at worst.
    let liveLagMean: Double?
    let liveLagMax: Double?
    let liveWords: Int
    /// Key up until the text is typed.
    let keyUpToTyped: Double
    /// That time for each second of sound.
    let finalRealTime: Double
    let footprintPeakMB: Double
    let language: String
    let text: String
}

/// Two voices told apart, the first time with loading the models.
struct Sorted: Codable {
    let seconds: Double
    let coldTime: Double
    let warmTime: Double
    let warmRealTime: Double
    let speakers: Int
}

/// A long call written down, with the voices told apart.
struct Called: Codable {
    let seconds: Double
    let footprintAtEndMB: Double
    let footprintPeakMB: Double
    /// Stop until the accurate pass is done, and that for each second of sound.
    let stopToRead: Double
    let readRealTime: Double
    /// Stop until the note is done: read, voices told apart, written.
    let stopToNote: Double
    let text: String
}

extension Benchmark {
    func dictate(_ clip: Clip) async -> Dictated {
        _ = await wait(30) { app.recorder.mode == .idle }
        sounds.files = [.room: clip.url]
        let count = typer.typed.count, down = clock.now
        keys.actions?.dictateDown()
        let recording = await wait(2, every: 0.000_5) { app.recorder.mode == .dictating } ?? down
        // The sound starts with the recording.
        var seen = 0, firstWord: Double?, lags: [Double] = [], peak = 0.0
        let onset = Self.voiceStarts(in: clip.sound), end = recording + .seconds(clip.seconds + 0.6)
        _ = await wait(clip.seconds + 5, every: 0.02, meanwhile: {
            peak = max(peak, Usage.footprint())
            let words = app.recorder.live[.room] ?? [], now = (clock.now - recording).seconds
            guard words.count > seen else { return }
            if firstWord == nil { firstWord = now - onset }
            lags += words[seen...].map { now - $0.end }
            seen = words.count
        }, until: { clock.now >= end })
        let up = clock.now
        keys.actions?.dictateUp()
        _ = await wait(120, every: 0.002, meanwhile: { peak = max(peak, Usage.footprint()) }) { typer.typed.count > count }
        let typed = typer.typed.count > count ? typer.typed[count] : (text: "", at: up), finish = (typed.at - up).seconds
        let mean = lags.isEmpty ? nil : lags.reduce(0, +) / Double(lags.count)
        print(String(format: "  %@: first live word %.2f s after the voice, typed %.2f s after the key", clip.name, firstWord ?? -1, finish))
        return Dictated(clip: clip.name, seconds: clip.seconds, keyToRecording: (recording - down).seconds, firstLiveWord: firstWord, liveLagMean: mean,
                        liveLagMax: lags.max(), liveWords: seen, keyUpToTyped: finish, finalRealTime: finish / clip.seconds, footprintPeakMB: peak,
                        language: app.notes.saved.first?.lang ?? "", text: typed.text)
    }

    func sort(_ clip: Clip) async throws -> Sorted {
        let samples = Sound.samples(clip.sound)
        let cold = clock.now
        _ = try await sorter.stretches(in: samples)
        let warm = clock.now
        let stretches = try await sorter.stretches(in: samples)
        let warmTime = (clock.now - warm).seconds
        print(String(format: "  voices told apart in %.2f s, %.2f s with loading", warmTime, (warm - cold).seconds))
        return Sorted(seconds: clip.seconds, coldTime: (warm - cold).seconds, warmTime: warmTime, warmRealTime: warmTime / clip.seconds,
                      speakers: Set(stretches.map(\.id)).count)
    }

    /// `call`: what the Mac plays meanwhile; nil: silence.
    func take(_ clip: Clip, call: URL? = nil) async -> Called {
        _ = await wait(30) { app.recorder.mode == .idle }
        sounds.files = [.room: clip.url]
        sounds.files[.call] = call
        app.notetaker.begin()
        var peak = 0.0
        let began = clock.now
        _ = await wait(clip.seconds + 30, every: 0.25, meanwhile: { peak = max(peak, Usage.footprint()) }) { clock.now >= began + .seconds(clip.seconds + 1) }
        let atEnd = Usage.footprint(), stop = clock.now
        app.notetaker.stop()
        let read = await wait(600, every: 0.01, meanwhile: { peak = max(peak, Usage.footprint()) }) { app.recorder.mode == .idle } ?? stop
        let done = await wait(600, every: 0.01, meanwhile: { peak = max(peak, Usage.footprint()) }) {
            app.meeting.phase == .done && app.meeting.step == nil
        } ?? read
        let note = app.notes.saved.first { $0.kind == .notetaker }
        print(String(format: "  call of %.0f s read in %.2f s, note done in %.2f s, %.0f MB at the end", clip.seconds, (read - stop).seconds, (done - stop).seconds, atEnd))
        return Called(seconds: clip.seconds, footprintAtEndMB: atEnd, footprintPeakMB: max(peak, atEnd), stopToRead: (read - stop).seconds,
                      readRealTime: (read - stop).seconds / clip.seconds, stopToNote: (done - stop).seconds, text: note?.text ?? "")
    }

    /// Seconds into the sound where a voice is first heard: the first hundredth of a second that is not quiet.
    static func voiceStarts(in sound: [Float]) -> Double {
        let step = Sound.rate / 100
        let first = stride(from: 0, to: sound.count, by: step).first { Sound.loudness(Array(sound[$0..<min($0 + step, sound.count)])) > Sound.voice }
        return Double(first ?? 0) / Double(Sound.rate)
    }
}
