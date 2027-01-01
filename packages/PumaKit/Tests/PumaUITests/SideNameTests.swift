#if os(macOS)
import AppKit
import Observation
@testable import PumaUI
import SwiftUI
import Synchronization
import Testing

/// The name beside the pill, filmed unseen from its own window while the pointer goes from one button to the next: its words
/// stay inside its black label on every frame, there is one label, and it ends on the button the pointer is on. The film
/// turns its own clock: the name travels in its own animation, asked where it stands 0, 16, 32 ms … after the pointer
/// moved, so what a frame shows does not hang on how fast the Mac is. How the first name comes out from behind its
/// button is its arrival's, on the screen's time, which no clock of a test turns: it is not filmed here.
@MainActor @Suite(.serialized) struct SideNameTests {
    @Observable final class Pointer {
        var place: Int?
    }

    /// What the names stand over in the film: a colour that is neither the label nor its words.
    private static let ground = NSColor(red: 1, green: 0, blue: 0, alpha: 1)
    private static let heights = [Metrics.Side.microphone, Metrics.Side.width, Metrics.Side.width]
    private static let room = CGSize(width: 360, height: 160)
    /// A frame every 16 ms, for longer than the slowest move takes.
    private static let frame = 0.016
    private static let length = 0.8

    private let choices = [SideChoice("mic.fill", "Dictate", key: "⌥D", height: Self.heights[0]) {},
                           SideChoice("record.circle", "Start Notetaker", key: "⌥⇧N") {},
                           SideChoice("note.text", "Notes") {}]

    private struct Stage: View {
        let choices: [SideChoice]
        let pointer: Pointer
        let moves: (Bool) -> Animation?

        var body: some View {
            SideChoiceNames(choices: choices, pointed: pointer.place, moves: moves).padding(Space.l)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color(nsColor: SideNameTests.ground))
        }
    }

    @Test func fromDictateToTheNotetaker() async { await film("dictate-to-notetaker", from: 0, through: [1]) }

    @Test func fromTheNotetakerToDictate() async { await film("notetaker-to-dictate", from: 1, through: [0]) }

    /// Over all three buttons and back, faster than any of it can finish: it ends on the last one, with nothing queued.
    @Test func quicklyOverAllThreeAndBack() async { await film("fast-pass", from: 0, through: [1, 2, 1, 0, 1, 2], every: 0.03) }

    /// Points at `from`, then at each of `through`, `every` seconds apart on the film's clock, and films from the first move.
    private func film(_ name: String, from: Int, through: [Int], every: Double = 0) async {
        let clock = FilmClock(), pointer = Pointer()
        pointer.place = from
        let motion = Animation(Held(base: Motion.step(isStill: false) ?? .default, clock: clock))
        let window = show(pointer) { _ in motion }
        defer { window.close() }
        _ = snap(window)
        let moves = through.enumerated().map { (at: Double($0.offset) * every, place: $0.element) }
        let end = (moves.last?.at ?? 0) + Self.length
        var frames: [(at: Double, picture: NSBitmapImageRep)] = [], moved = 0
        for time in stride(from: 0, through: end, by: Self.frame) {
            clock.set(time)
            while moved < moves.count, moves[moved].at <= time {
                let started = clock.counts.started
                pointer.place = moves[moved].place
                moved += 1
                await turn("\(name): it sets off") { clock.counts.started > started }
            }
            // Drawn at this time: every move still on its way was asked where it stands at it.
            await turn("\(name): drawn at \(Int((time * 1000).rounded())) ms") {
                redraw(window)
                return clock.counts.live == 0 || clock.counts.asked == time
            }
            // Each picture draws the window anew, at the time the clock says.
            guard let picture = snap(window) else { Issue.record("\(name) at \(Int((time * 1000).rounded())) ms: no picture"); continue }
            frames.append((time, picture))
        }
        #expect(clock.counts.started > 0, "\(name): the name never set off")
        Self.keep(frames, as: name)
        let read = frames.map { (at: $0.at, kinds: Kinds($0.picture)) }
        for frame in read {
            let ms = Int((frame.at * 1000).rounded())
            #expect(frame.kinds.wordsOutside == 0, "\(name) at \(ms) ms: words outside their label")
            #expect(frame.kinds.labels <= 1, "\(name) at \(ms) ms: more than one label")
        }
        guard let last = read.last?.kinds else { Issue.record("\(name): no frames"); return }
        let middle = SideChoices.middle(of: through.last ?? 0, heights: Self.heights) + Space.l
        #expect(abs(last.labelMiddle - middle) < 2, "\(name): it ends beside the wrong button")
        // It moves: a frame of it on its way, more than a point from both where it was first seen and where it ends.
        let places = read.filter { $0.kinds.labels == 1 }.map { (middle: $0.kinds.labelMiddle, left: $0.kinds.labelLeft) }
        let apart = { (one: (middle: CGFloat, left: CGFloat), other: (middle: CGFloat, left: CGFloat)) in
            abs(one.middle - other.middle) > 1 || abs(one.left - other.left) > 1
        }
        let between = places.first.map { first in places.contains { apart($0, first) && apart($0, places[places.count - 1]) } } ?? false
        #expect(between, "\(name): it jumps instead of moving")
        // How long the move took on the film's clock, for the eye: up to the last frame that is not the end.
        let moving = read.last { $0.kinds.rows != last.rows }
        print("\(name): still after \(Int((((moving?.at ?? 0) + Self.frame) * 1000).rounded())) ms")
    }

    private func show(_ pointer: Pointer, moves: @escaping (Bool) -> Animation?) -> FloatingPanel {
        let window = FloatingPanel(size: Self.room, isUnseen: true, content: Stage(choices: choices, pointer: pointer, moves: moves))
        window.orderFrontRegardless()
        return window
    }

    /// Hands the main thread back, with no timer, until SwiftUI has done `done`; the turns only keep a broken film from hanging.
    private func turn(_ what: String, until done: () -> Bool) async {
        for _ in 0..<10_000 {
            await Task.yield()
            if done() { return }
        }
        Issue.record("never: \(what)")
    }

    private func redraw(_ window: NSWindow) {
        window.contentView?.needsLayout = true
        window.contentView?.layoutSubtreeIfNeeded()
    }

    private func snap(_ window: NSWindow) -> NSBitmapImageRep? {
        guard let view = window.contentView, let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        redraw(window)
        view.cacheDisplay(in: view.bounds, to: picture)
        return picture
    }

    // MARK: The film's clock

    /// The time of the film, when the moves last asked it, and how many began and ended: set by the test, read by the
    /// animation as it draws.
    final class FilmClock: Sendable {
        struct Counts {
            var now = Double.infinity, asked: Double?, started = 0, ended = 0
            var live: Int { started - ended }
        }

        private let state = Mutex(Counts())
        var counts: Counts { state.withLock { $0 } }

        func set(_ now: Double) { state.withLock { $0.now = now } }
        func ask(starts: Bool) -> Double {
            state.withLock { $0.started += starts ? 1 : 0; $0.asked = $0.now; return $0.now }
        }
        func end() { state.withLock { $0.ended += 1 } }
    }

    /// `base`, where it stands at the film's time since it began instead of the screen's.
    struct Held: CustomAnimation {
        let base: Animation
        let clock: FilmClock

        private struct Start: AnimationStateKey {
            static var defaultValue: Double? { nil }
        }

        func animate<V: VectorArithmetic>(value: V, time: TimeInterval, context: inout AnimationContext<V>) -> V? {
            let first = context.state[Start.self] == nil
            let now = clock.ask(starts: first)
            if first { context.state[Start.self] = now }
            let start = context.state[Start.self] ?? now
            guard let here = base.animate(value: value, time: now - start, context: &context) else { clock.end(); return nil }
            return here
        }

        static func == (one: Held, other: Held) -> Bool { one.base == other.base && one.clock === other.clock }
        func hash(into hasher: inout Hasher) { hasher.combine(base); hasher.combine(ObjectIdentifier(clock)) }
    }

    // MARK: Reading a frame

    enum Kind { case ground, label, words, other }

    /// What each pixel of a frame is, row by row from the top.
    struct Kinds {
        let rows: [[Kind]]
        /// Pixels in a point.
        let scale: CGFloat

        init(_ picture: NSBitmapImageRep) {
            let width = picture.pixelsWide, height = picture.pixelsHigh
            var bytes = [UInt8](repeating: 0, count: width * height * 4)
            bytes.withUnsafeMutableBytes { room in
                let context = CGContext(data: room.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
                if let image = picture.cgImage { context?.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height)) }
            }
            rows = (0..<height).map { y in (0..<width).map { x in Self.kind(bytes[(y * width + x) * 4..<(y * width + x) * 4 + 3]) } }
            scale = CGFloat(width) / picture.size.width
        }

        private static func kind(_ pixel: ArraySlice<UInt8>) -> Kind {
            let (red, green, blue) = (pixel[pixel.startIndex], pixel[pixel.startIndex + 1], pixel[pixel.startIndex + 2])
            if min(red, green, blue) > 140 { return .words }
            // The ground, or anything mixed with it, such as the edge of a word that stands on it.
            if Int(red) - Int(max(green, blue)) > 40 { return .ground }
            if max(red, green, blue) < 90 { return .label }
            return .other
        }

        /// Light pixels whose run along the row ends on the ground instead of the label.
        var wordsOutside: Int {
            rows.reduce(0) { outside, row in
                var count = outside, x = 0
                while x < row.count {
                    guard row[x] == .words else { x += 1; continue }
                    let first = x
                    while x < row.count, row[x] == .words { x += 1 }
                    let before = first > 0 ? row[first - 1] : .ground, after = x < row.count ? row[x] : .ground
                    if before == .ground || after == .ground { count += x - first }
                }
                return count
            }
        }

        /// The rows that hold some of a label, in runs: one run for each label stacked above another.
        private var labelRows: [Range<Int>] {
            var runs: [Range<Int>] = [], start: Int?
            for (y, row) in (rows + [[]]).enumerated() {
                let has = row.contains(.label)
                if has, start == nil { start = y }
                if !has, let first = start { runs.append(first..<y); start = nil }
            }
            return runs
        }

        var labels: Int { labelRows.count }

        /// In points from the leading edge.
        var labelLeft: CGFloat {
            CGFloat(rows.compactMap { $0.firstIndex(of: .label) }.min() ?? -1) / scale
        }

        /// In points from the top.
        var labelMiddle: CGFloat { labelRows.first.map { CGFloat($0.lowerBound + $0.upperBound) / 2 / scale } ?? -1 }
    }

    /// Kept for the eye when `PUMA_FRAMES` names a folder: one picture a frame, named by its time.
    private static func keep(_ frames: [(at: Double, picture: NSBitmapImageRep)], as name: String) {
        guard let root = ProcessInfo.processInfo.environment["PUMA_FRAMES"] else { return }
        let folder = URL(fileURLWithPath: root).appendingPathComponent(name)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for frame in frames {
            let file = folder.appendingPathComponent(String(format: "%04d.png", Int(frame.at * 1000)))
            try? frame.picture.representation(using: .png, properties: [:])?.write(to: file)
        }
    }
}
#endif
