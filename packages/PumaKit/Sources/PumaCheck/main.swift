#if os(macOS)
import AppKit
import PumaAdapters
import PumaCore
import PumaMocks
import PumaStartup

// A developer's tool. Run it from the bundle that `app.sh check` puts together, where the models are.
//
// PumaCheck transcribe a.wav b.wav        what the models hear in each file, live and after
// PumaCheck voices a.wav                  who speaks when in it
// PumaCheck hear 5                        is the Mac's own sound coming in?
// PumaCheck write claude|chatgpt|mac [meeting.txt]  the summary of the meeting in it; without one, of an invented hour
// PumaCheck walk room.wav call.wav two.wav out   clicks through the real app, unseen, with a picture of each step
// PumaCheck idle 30 [unloaded]             what the real app, unseen, costs at rest; `unloaded`: without the speech models
// PumaCheck call out.json room.wav call.wav|- 3 [x4] a.wav…   a call, three times, after dictating a.wav…; - : the Mac is
//                                          silent; x4: played four times as fast
// PumaCheck bench out.json 30 long.wav two.wav a.wav b.wav…   measures the real app, unseen, once; see docs/bench.md
let arguments = Array(CommandLine.arguments.dropFirst())
let command = arguments.first ?? "", rest = Array(arguments.dropFirst())
setvbuf(stdout, nil, _IOLBF, 0)

func fail(_ message: String) -> Never {
    print("FAIL \(message)")
    exit(1)
}

func sound(_ path: String) -> [Float] {
    guard let sound = try? SoundFile.read(URL(fileURLWithPath: path)) else { fail("cannot read \(path)") }
    return sound
}

@MainActor func transcribe(_ paths: [String]) async throws {
    let engine = SpeechEngine(models: Startup.models), clock = ContinuousClock()
    try await engine.load(last: "en")
    for path in paths {
        let all = sound(path)
        var live: [Word] = []
        // Each tenth heard right after the one before, however fast it is read.
        let began = Date(), reader = engine.reader(for: Listening(languages: Language.usual, last: "en", began: began, purpose: .call), ear: nil) { live = $0 }
        for start in stride(from: 0, to: all.count, by: 1_600) {
            reader.push(Array(all[start..<min(start + 1_600, all.count)]), heardAt: began + Sound.seconds(start))
        }
        var heard: Heard?
        let time = await clock.measure { heard = await reader.finish() }
        guard let heard else { continue }
        let other = heard.otherLanguage.map { ", sounds like \($0)" } ?? "", name = URL(fileURLWithPath: path).lastPathComponent
        print("\(name) [\(heard.language)\(other)] \(Int(heard.seconds)) s read in \(time)\n  \(Word.join(heard.words))\n  live: \(Word.join(live))")
    }
}

func voices(_ path: String) async throws {
    let sorter = VoiceSorting(models: Startup.models.appendingPathComponent("speakers"))
    for part in try await sorter.stretches(in: Sound.samples(sound(path))) { print(String(format: "%6.1f - %6.1f  %@", part.start, part.end, part.id)) }
}

@MainActor func hear(_ seconds: Double) async throws {
    let mac = SystemSound(), peak = Peak()
    try mac.start(onSound: { chunk, _ in Task { await peak.take(chunk) } }, onLost: {})
    try await Task.sleep(for: .seconds(seconds))
    mac.stop()
    let loudest = await peak.value
    print("peak \(loudest), other apps playing: \(AppSounds().apps().contains(where: \.plays) ? "yes" : "no")")
    if loudest == 0 { exit(2) }
}

actor Peak {
    private(set) var value: Float = 0
    func take(_ chunk: [Float]) { value = max(value, chunk.map(abs).max() ?? 0) }
}

/// Through the real writer, with the same prompt and material the app sends. The invented hour must come back whole: its
/// summary names a subject from the start, the middle and the end.
@MainActor func write(_ writer: Writer, _ path: String?) async throws {
    let invented = InventedMeeting.note()
    let meeting = try path.map { Material.Parts(said: try String(contentsOfFile: $0, encoding: .utf8)) } ?? Material.meeting(invented, me: InventedMeeting.speakers[0])
    var parts = 0
    let text = try await MacWriting().write(.summary(of: meeting), with: writer) { _ in parts += 1 }
    let summary = WrittenSummary(text)
    print(text)
    print("\(writer.name): \(meeting.text.count) letters in, \(text.count) out, streamed in \(parts) parts")
    guard path == nil else { return }
    let missing = InventedMeeting.subjects.filter { !text.lowercased().contains($0) }
    if summary.title == nil || summary.body.isEmpty { fail("no title or no summary") }
    if !missing.isEmpty { fail("the summary leaves out \(missing.joined(separator: ", "))") }
    print("PASS a title, a summary, and the start, middle and end of the hour")
}

let work = Task { @MainActor in
    do {
        switch command {
        case "transcribe" where !rest.isEmpty: try await transcribe(rest)
        case "voices" where rest.count == 1: try await voices(rest[0])
        case "hear": try await hear(rest.first.flatMap(Double.init) ?? 5)
        case "write" where (1...2).contains(rest.count):
            guard let writer = Writer(rawValue: rest[0]) else { fail("no writer is called \(rest[0])") }
            try await write(writer, rest.count == 2 ? rest[1] : nil)
        case "walk" where rest.count == 4: await Walk(room: rest[0], call: rest[1], two: rest[2], out: rest[3]).run()
        case "idle": await Idle.run(seconds: rest.first.flatMap(Double.init) ?? 30, loaded: !rest.contains("unloaded"))
        case "call" where rest.count >= 4:
            let call = rest[2] == "-" ? nil : URL(fileURLWithPath: rest[2])
            // `x4` after the times: played four times as fast as real sound.
            let speed = rest.count > 4 && rest[4].hasPrefix("x") ? Double(rest[4].dropFirst()) : nil, clips = Array(rest.dropFirst(speed == nil ? 4 : 5))
            try await Benchmark(out: rest[0], idleSeconds: 0, long: rest[1], two: rest[1], clips: clips, speed: speed ?? 1).calls(Int(rest[3]) ?? 1, call: call)
        case "bench" where rest.count >= 5:
            try await Benchmark(out: rest[0], idleSeconds: Double(rest[1]) ?? 30, long: rest[2], two: rest[3], clips: Array(rest.dropFirst(4))).run()
        default: fail("commands: transcribe, voices, hear, write, walk, idle, call, bench")
        }
        exit(0)
    } catch { fail(error.localizedDescription) }
}
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
#endif
