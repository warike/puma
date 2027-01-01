#if os(macOS)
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

/// A call written down, with the voices told apart.
struct Called: Codable {
    let seconds: Double
    /// How many times faster than real sound the files were played.
    let speed: Double
    /// Megabytes: at the stop, at most while it records, at most after the stop, and at most of both.
    let footprintAtEndMB: Double
    let footprintPeakRecordingMB: Double
    let footprintPeakAfterStopMB: Double
    let footprintPeakMB: Double
    /// Stop until the accurate pass is done, and that for each second of sound.
    let stopToRead: Double
    let readRealTime: Double
    /// Stop until the note shows its words, and until its speakers are in.
    let stopToNote: Double
    let stopToSpeakers: Double
    /// Seconds on a core in each minute of the call's sound.
    let cpuPerMinute: [Double]
    /// Share of a core over the last five minutes of the call, or all of it when it is shorter.
    let cpuPercentLate: Double
    /// How long after its sound was played each live word showed up: on average, at worst, and on average in the
    /// last five minutes.
    let liveLagMean: Double?
    let liveLagMax: Double?
    let liveLagLateMean: Double?
    let liveWords: Int
    /// The note as it first showed, and with its speakers.
    let textAtNote: String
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
        print(String(format: "  %@: first live word %.2f s after the voice, typed %.2f s after the key", clip.name, firstWord ?? -1, finish))
        return Dictated(clip: clip.name, seconds: clip.seconds, keyToRecording: (recording - down).seconds, firstLiveWord: firstWord, liveLagMean: Self.mean(lags),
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

    /// `call`: what the Mac plays meanwhile; nil: silence. The files play `sounds.speed` times as fast as real sound.
    func take(_ clip: Clip, call: URL? = nil) async -> Called {
        _ = await wait(30) { app.recorder.mode == .idle }
        sounds.files = [.room: clip.url]
        sounds.files[.call] = call
        app.notetaker.begin()
        let speed = sounds.speed, late = max(0, clip.seconds - 300), began = clock.now
        var recording = Recording(cpu: Usage.now().cpu)
        _ = await wait(clip.seconds / speed + 30, every: 0.25, meanwhile: {
            recording.look(at: (clock.now - began).seconds, speed: speed, late: late, live: app.recorder.live)
        }, until: { (clock.now - began).seconds * speed >= clip.seconds + 1 })
        let atEnd = Usage.now(), stop = clock.now
        app.notetaker.stop()
        var after = 0.0
        let measure = { after = max(after, Usage.footprint()) }
        let read = await wait(3_600, every: 0.01, meanwhile: measure) { app.recorder.mode == .idle } ?? stop
        let note = await wait(3_600, every: 0.01, meanwhile: measure) { app.meeting.phase == .done } ?? read
        let textAtNote = app.meeting.note.text
        let speakers = await wait(3_600, every: 0.01, meanwhile: measure) { app.meeting.phase == .done && app.meeting.step == nil } ?? note
        let text = app.notes.saved.first { $0.kind == .notetaker }?.text ?? ""
        let cpuLate = recording.lateCPU.map { (atEnd.cpu - $0.cpu) / (stop - $0.at).seconds * 100 } ?? 0
        let lags = recording.lags.map(\.lag), lateLags = recording.lags.filter { $0.at >= late }.map(\.lag)
        print(String(format: "  call of %.0f s played %gx: read in %.2f s, note in %.2f s, speakers in %.2f s, %.0f MB at most recording, %.0f MB after",
                     clip.seconds, speed, (read - stop).seconds, (note - stop).seconds, (speakers - stop).seconds, recording.peak, after))
        return Called(seconds: clip.seconds, speed: speed, footprintAtEndMB: atEnd.footprint, footprintPeakRecordingMB: max(recording.peak, atEnd.footprint),
                      footprintPeakAfterStopMB: after, footprintPeakMB: max(recording.peak, atEnd.footprint, after), stopToRead: (read - stop).seconds,
                      readRealTime: (read - stop).seconds / clip.seconds, stopToNote: (note - stop).seconds, stopToSpeakers: (speakers - stop).seconds,
                      cpuPerMinute: recording.minutes, cpuPercentLate: cpuLate, liveLagMean: Self.mean(lags), liveLagMax: lags.max(),
                      liveLagLateMean: Self.mean(lateLags), liveWords: lags.count, textAtNote: textAtNote, text: text)
    }

    static func mean(_ values: [Double]) -> Double? { values.isEmpty ? nil : values.reduce(0, +) / Double(values.count) }

    /// Seconds into the sound where a voice is first heard: the first hundredth of a second that is not quiet.
    static func voiceStarts(in sound: [Float]) -> Double {
        let step = Sound.rate / 100
        let first = stride(from: 0, to: sound.count, by: step).first { Sound.loudness(Array(sound[$0..<min($0 + step, sound.count)])) > Sound.voice }
        return Double(first ?? 0) / Double(Sound.rate)
    }
}

/// What a call costs while it records, looked at every quarter of a second: memory at most, the seconds on a core in
/// each minute of its sound, and how late each live word showed up.
@MainActor private struct Recording {
    private(set) var peak = 0.0
    private(set) var minutes: [Double] = []
    /// Seconds on a core when the last five minutes began, and when.
    private(set) var lateCPU: (cpu: Double, at: ContinuousClock.Instant)?
    /// Seconds into the sound, and how long after its sound the word showed up.
    private(set) var lags: [(at: Double, lag: Double)] = []
    private var lastCPU: Double
    private var seen: [Side: Int] = [:]

    init(cpu: Double) { lastCPU = cpu }

    /// `now`: seconds since the call began; `late`: seconds into the sound where its last five minutes begin.
    mutating func look(at now: Double, speed: Double, late: Double, live: [Side: [Word]]) {
        let usage = Usage.now(), heard = now * speed
        peak = max(peak, usage.footprint)
        if heard >= Double(minutes.count + 1) * 60 {
            minutes.append(usage.cpu - lastCPU)
            lastCPU = usage.cpu
            if minutes.count % 10 == 0 { print(String(format: "  %d min: %.0f MB, %.1f s on a core in the last minute", minutes.count, usage.footprint, minutes.last ?? 0)) }
        }
        if lateCPU == nil, heard >= late { lateCPU = (usage.cpu, ContinuousClock.now) }
        for side in Side.allCases {
            let words = live[side] ?? [], from = min(seen[side] ?? 0, words.count)
            lags += words[from...].map { (heard, now - $0.end / speed) }
            seen[side] = words.count
        }
    }
}
#endif
