import Foundation
import PumaCore
import Testing

/// Which keys a field gets and where they stand: every row ten keys wide, and a touch anywhere presses the nearest key.
@Suite struct KeyLayoutTests {
    static let kinds: [Field.Kind] = [.letters, .figures, .email, .web, .search, .digits, .decimal]

    private func end(_ line: KeyLine) -> Double { line.inset + line.keys.map(\.units).reduce(0, +) }
    private func keys(_ kind: Field.Kind, globe: Bool = false) -> [Key] {
        KeyLayout.lines(.small, kind: kind, showsGlobe: globe).last!.keys.map(\.key)
    }

    @Test(arguments: KeyLayoutTests.kinds) func everyRowIsTenKeysWideAndStandsInTheMiddle(_ kind: Field.Kind) {
        for globe in [false, true] {
            for plane: KeyPlane in [.capitals, .small, .figures, .symbols] {
                let lines = KeyLayout.lines(plane, kind: kind, showsGlobe: globe)
                #expect(lines.count == 4, "\(kind) \(plane)")
                for line in lines {
                    // A row ends at the right edge, or stands in the middle, as far from both edges.
                    let isCentered = abs(line.inset - (KeyLayout.row - end(line))) < 0.001
                    #expect(abs(end(line) - KeyLayout.row) < 0.001 || isCentered, "\(kind) \(plane) \(line)")
                    #expect(end(line) <= KeyLayout.row + 0.001, "\(kind) \(plane) \(line)")
                }
            }
        }
    }

    @Test func theLastRowIsWhatTheFieldNeeds() {
        #expect(keys(.letters) == [.flip, .space, .newLine])
        #expect(keys(.letters, globe: true) == [.flip, .globe, .space, .newLine])
        #expect(keys(.email) == [.flip, .space, .text("@"), .text("."), .newLine])
        #expect(keys(.web) == [.flip, .text("."), .text("/"), .text(".com"), .newLine])
        #expect(keys(.search) == [.flip, .space, .text("."), .newLine])
        #expect(keys(.digits) == [.text("0"), .delete])
        #expect(keys(.decimal) == [.text("."), .text("0"), .delete])
        // Where iOS draws no globe, a number field keeps a way to another keyboard: the globe at the pad's bottom left.
        #expect(keys(.digits, globe: true) == [.globe, .text("0"), .delete])
        #expect(keys(.decimal, globe: true) == [.globe, .text("."), .text("0"), .delete])
        #expect(KeyLayout.lines(.small, kind: .digits, showsGlobe: true).flatMap(\.keys).map(\.key).prefix(3) == [.text("1"), .text("2"), .text("3")])
    }

    @Test func theLettersAreTheSystemsWithShiftAndDelete() {
        let lines = KeyLayout.lines(.small, kind: .letters, showsGlobe: false)
        #expect(lines[1].inset == 0.5 && lines[0].inset == 0)
        #expect(lines[2].keys.first?.key == .shift && lines[2].keys.last?.key == .delete)
        #expect(lines[2].keys.map(\.units).reduce(0, +) == KeyLayout.row)
    }

    @Test func aTouchPressesTheKeyUnderItOrTheNearest() {
        let frames = KeyLayout.spots(KeyLayout.lines(.small, kind: .letters, showsGlobe: false), width: 400, rowHeight: 50)
        // On Q, between Q and W, in the half key left of A and right of L, under the last row, and above the first.
        #expect(KeyLayout.nearest(x: 20, y: 25, in: frames) == .text("q"))
        #expect(KeyLayout.nearest(x: 41, y: 25, in: frames) == .text("w"))
        #expect(KeyLayout.nearest(x: 5, y: 75, in: frames) == .text("a"))
        #expect(KeyLayout.nearest(x: 395, y: 75, in: frames) == .text("l"))
        #expect(KeyLayout.nearest(x: 200, y: 260, in: frames) == .space)
        #expect(KeyLayout.nearest(x: 395, y: -20, in: frames) == .text("p"))
        #expect(KeyLayout.nearest(x: 0, y: 0, in: []) == nil)
    }

    /// Each key has an identity of its own, its row and place, and keeps it when shift shows the capitals.
    @Test func eachSpotHasItsOwnIdentity() {
        let spots = KeyLayout.spots(KeyLayout.lines(.small, kind: .email, showsGlobe: true), width: 400, rowHeight: 50)
        #expect(Set(spots.map(\.id)).count == spots.count)
        #expect(spots.map(\.id) == KeyLayout.spots(KeyLayout.lines(.capitals, kind: .email, showsGlobe: true), width: 400, rowHeight: 50).map(\.id))
    }

    @Test func theRowsAreLaidWithoutHoles() {
        for line in KeyLayout.lines(.small, kind: .email, showsGlobe: true) {
            let places = line.places(in: 380)
            #expect(zip(places, places.dropFirst()).allSatisfy { abs($0.x + $0.width - $1.x) < 0.01 }, "\(line)")
        }
        #expect(KeyLine(inset: 0.5, [KeyPlace(.text("a"))]).places(in: 380).first?.x == 19)
    }
}
