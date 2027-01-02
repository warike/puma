import PumaCore
import Testing

/// The letter keyboard's keys: every move the plane may make, and every press that leaves it where it is.
@Suite struct KeyPlaneTests {
    static let planes: [String: KeyPlane] = ["capitals": .capitals, "small": .small, "locked": .locked, "figures": .figures, "symbols": .symbols]
    static let presses: [String: KeyPlane.Press] = [
        "letter": .letter, "shift": .shift, "lock": .lock, "flip": .flip, "space": .space, "capital": .field(capital: true), "small": .field(capital: false),
    ]

    /// Where each press leads; every other one leaves the plane as it is.
    static let moves: [String: KeyPlane] = [
        // A capital is for one letter; locked capitals stay until shift.
        "capitals + letter": .small,
        // Shift turns capitals and small letters into each other, and figures and symbols; twice quickly, it locks.
        "capitals + shift": .small, "small + shift": .capitals, "locked + shift": .small,
        "figures + shift": .symbols, "symbols + shift": .figures,
        "capitals + lock": .locked, "small + lock": .locked, "locked + lock": .small,
        // 123 shows the figures, ABC and a space after figures bring back small letters.
        "capitals + flip": .figures, "small + flip": .figures, "locked + flip": .figures, "figures + flip": .small, "symbols + flip": .small,
        "figures + space": .small, "symbols + space": .small,
        // The field asks for a capital, or not, where the plane is capitals or small letters.
        "small + capital": .capitals, "capitals + small": .small,
    ]

    static let all = planes.keys.sorted().flatMap { plane in presses.keys.sorted().map { "\(plane) + \($0)" } }

    private func after(_ move: String) -> (from: KeyPlane, to: KeyPlane) {
        let parts = move.components(separatedBy: " + "), from = Self.planes[parts[0]]!
        return (from, from.after(Self.presses[parts[1]]!))
    }

    @Test(arguments: KeyPlaneTests.all.filter { KeyPlaneTests.moves[$0] != nil }) func aPressThatMovesThePlane(_ move: String) {
        #expect(after(move).to == Self.moves[move], "\(move)")
    }

    @Test(arguments: KeyPlaneTests.all.filter { KeyPlaneTests.moves[$0] == nil }) func aPressThatLeavesThePlane(_ move: String) {
        let (from, to) = after(move)
        #expect(to == from, "\(move)")
    }

    @Test func theRowsAreTheSystemKeyboardsAndTheCapitalsAreTheSmallLettersUppercased() {
        #expect(KeyPlane.small.rows.map { $0.joined() } == ["qwertyuiop", "asdfghjkl", "zxcvbnm"])
        #expect(KeyPlane.capitals.rows == KeyPlane.small.rows.map { $0.map { $0.uppercased() } })
        #expect(KeyPlane.locked.rows == KeyPlane.capitals.rows)
        for plane in Self.planes.values {
            #expect(plane.rows.map(\.count).prefix(1) == [10], "\(plane)")
            #expect(plane.rows.flatMap { $0 }.allSatisfy { $0.count == 1 }, "\(plane)")
        }
        #expect(KeyPlane.capitals.isLetters && KeyPlane.small.isLetters && KeyPlane.locked.isLetters && !KeyPlane.figures.isLetters && !KeyPlane.symbols.isLetters)
    }
}
