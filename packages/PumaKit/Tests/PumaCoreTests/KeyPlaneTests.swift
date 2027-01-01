import PumaCore
import Testing

/// The letter keyboard's keys: every move the plane may make, and every press that leaves it where it is.
@Suite struct KeyPlaneTests {
    @Test func aCapitalIsForOneLetter() {
        #expect(KeyPlane.capitals.after(.letter) == .small)
    }

    @Test func shiftTurnsCapitalsAndSmallLettersIntoEachOther() {
        #expect(KeyPlane.small.after(.shift) == .capitals)
        #expect(KeyPlane.capitals.after(.shift) == .small)
    }

    @Test func shiftAmongTheFiguresShowsTheSymbolsAndBack() {
        #expect(KeyPlane.figures.after(.shift) == .symbols)
        #expect(KeyPlane.symbols.after(.shift) == .figures)
    }

    @Test func oneTwoThreeShowsTheFiguresAndABCBringsBackSmallLetters() {
        #expect(KeyPlane.capitals.after(.flip) == .figures)
        #expect(KeyPlane.small.after(.flip) == .figures)
        #expect(KeyPlane.figures.after(.flip) == .small)
        #expect(KeyPlane.symbols.after(.flip) == .small)
    }

    @Test func aSmallLetterOrAFigureTypedMovesNothing() {
        for plane: KeyPlane in [.small, .figures, .symbols] { #expect(plane.after(.letter) == plane) }
    }

    @Test func theRowsAreTheSystemKeyboardsAndTheCapitalsAreTheSmallLettersUppercased() {
        #expect(KeyPlane.small.rows.map { $0.joined() } == ["qwertyuiop", "asdfghjkl", "zxcvbnm"])
        #expect(KeyPlane.capitals.rows == KeyPlane.small.rows.map { $0.map { $0.uppercased() } })
        for plane: KeyPlane in [.capitals, .small, .figures, .symbols] {
            #expect(plane.rows.map(\.count).prefix(1) == [10], "\(plane)")
            #expect(plane.rows.flatMap { $0 }.allSatisfy { $0.count == 1 }, "\(plane)")
        }
        #expect(KeyPlane.capitals.isLetters && KeyPlane.small.isLetters && !KeyPlane.figures.isLetters && !KeyPlane.symbols.isLetters)
    }
}
