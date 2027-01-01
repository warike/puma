import AppKit
import Observation
@testable import PumaUI
import SwiftUI
import Testing

/// The name beside the pill, filmed unseen from its own window while the pointer goes from one button to the next: its words
/// stay inside its black label on every frame, there is one label, and it ends on the button the pointer is on.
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

    private let pointer = Pointer()
    private let window: FloatingPanel

    init() {
        let choices = [SideChoice("mic.fill", "Dictate", key: "⌥D", height: Self.heights[0]) {},
                       SideChoice("record.circle", "Start Notetaker", key: "⌥⇧N") {},
                       SideChoice("note.text", "Notes") {}]
        let pointer = pointer
        window = FloatingPanel(size: Self.room, isUnseen: true, content: Stage(choices: choices, pointer: pointer))
        window.orderFrontRegardless()
    }

    private struct Stage: View {
        let choices: [SideChoice]
        let pointer: Pointer

        var body: some View {
            SideChoiceNames(choices: choices, pointed: pointer.place).padding(Space.l)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading).background(Color(nsColor: SideNameTests.ground))
        }
    }

    /// The first name comes out from behind its button. Words and label come as one see-through layer there, whose words
    /// over the ground show through it: so only that it moves and where it ends are read.
    @Test func outFromBehindDictate() async { await film("out-from-behind", from: nil, through: [0], readsWords: false) }

    @Test func fromDictateToTheNotetaker() async { await film("dictate-to-notetaker", from: 0, through: [1]) }

    @Test func fromTheNotetakerToDictate() async { await film("notetaker-to-dictate", from: 1, through: [0]) }

    /// Over all three buttons and back, faster than any of it can finish: it ends on the last one, with nothing queued.
    @Test func quicklyOverAllThreeAndBack() async { await film("fast-pass", from: 0, through: [1, 2, 1, 0, 1, 2], every: 0.03) }

    /// Points at `from`, lets it settle, then at each of `through`, `every` seconds apart, and films from the first move.
    private func film(_ name: String, from: Int?, through: [Int], every: Double = 0, readsWords: Bool = true) async {
        pointer.place = from
        try? await Task.sleep(for: .seconds(1))
        let start = ContinuousClock.now, moves = through.enumerated().map { (at: Double($0.offset) * every, place: $0.element) }
        let end = (moves.last?.at ?? 0) + Self.length
        var frames: [(at: Double, picture: NSBitmapImageRep)] = [], moved = 0
        for time in stride(from: 0, through: end, by: Self.frame) {
            while moved < moves.count, moves[moved].at <= time {
                try? await Task.sleep(until: start + .seconds(moves[moved].at), clock: .continuous)
                pointer.place = moves[moved].place
                moved += 1
            }
            try? await Task.sleep(until: start + .seconds(time), clock: .continuous)
            if let picture = snap() { frames.append((time, picture)) }
        }
        Self.keep(frames, as: name)
        let read = frames.map { (at: $0.at, kinds: Kinds($0.picture)) }
        for frame in read where readsWords {
            let ms = Int(frame.at * 1000)
            #expect(frame.kinds.wordsOutside == 0, "\(name) at \(ms) ms: words outside their label")
            #expect(frame.kinds.labels <= 1, "\(name) at \(ms) ms: more than one label")
        }
        window.close()
        guard let last = read.last?.kinds else { Issue.record("\(name): no frames"); return }
        let middle = SideChoices.middle(of: through.last ?? 0, heights: Self.heights) + Space.l
        #expect(abs(last.labelMiddle - middle) < 2, "\(name): it ends beside the wrong button")
        // It moves: a frame of it on its way, neither where it was nor where it ends.
        let between = read.dropFirst().contains { $0.kinds.labels == 1 && ($0.kinds.labelMiddle, $0.kinds.labelLeft) != (last.labelMiddle, last.labelLeft) }
        #expect(between, "\(name): it jumps instead of moving")
        // How long the move took, for the eye: up to the last frame that is not the end.
        let moving = read.last { $0.kinds.rows != last.rows }
        print("\(name): still after \(Int(((moving?.at ?? 0) + Self.frame) * 1000)) ms")
    }

    private func snap() -> NSBitmapImageRep? {
        guard let view = window.contentView, let picture = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: picture)
        return picture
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
