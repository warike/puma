import PumaCore
import Testing

@Suite struct SoundTapeTests {
    /// Each sample is where it is in the recording, in a whole number that wraps.
    private func counting(_ range: Range<Int>) -> [Int16] { range.map { Int16(truncatingIfNeeded: $0) } }

    @Test func aLongRecordingKeepsOnlyItsLastMinutes() {
        var tape = SoundTape(), heard = 0
        let chunk = Sound.rate / 10
        while heard < 12 * SoundTape.block {
            tape.append(counting(heard..<heard + chunk))
            heard += chunk
        }
        #expect(tape.count == heard)
        #expect(heard - tape.start >= SoundTape.kept, "at least the last minutes are kept")
        #expect(heard - tape.start < SoundTape.kept + SoundTape.block, "and less than a block more")
        #expect(tape.start.isMultiple(of: SoundTape.block))
        // Read across the edge of a block, counted from the start of the recording.
        let across = tape.start + SoundTape.block - 10..<tape.start + SoundTape.block + 10
        #expect(tape[across] == counting(across))
        #expect(tape.kept(0..<heard) == tape.start..<heard)
    }

    @Test func aShortRecordingIsKeptWhole() {
        let tape = SoundTape(counting(0..<3 * Sound.rate))
        #expect(tape.start == 0)
        #expect(tape[0..<tape.count] == counting(0..<3 * Sound.rate))
    }
}
