import Foundation
@testable import PumaAdapters
import Testing

/// Apple's model on this Mac, with invented meetings. Without its files the Mac says nothing, and words alone choose.
@Suite struct MacMeaningTests {
    private let roof = UUID(), cake = UUID(), van = UUID(), tiles = UUID()
    private var texts: [UUID: String] {
        [roof: "Roof leak. Water drips through the roof above the kitchen after every storm; the builder comes on Monday to fix the tiles.",
         cake: "Wedding cake. The bakery proposes a lemon cake with three layers for the wedding, delivered on Saturday morning.",
         van: "Van hire. We rented a moving van for the office move; it costs too much, so we look for a cheaper truck next week.",
         tiles: "Tejas. El albañil cambia las tejas del garaje el martes."]
    }

    @Test func aQuestionInSpanishLandsOnTheMeetingInEnglish() async {
        let meaning = MacMeaning()
        let near = await meaning.closeness(of: "¿Cuándo viene el albañil a arreglar el techo que gotea?", to: texts)
        guard !near.isEmpty else { return }
        #expect(near.max { $0.value < $1.value }?.key == roof)
        #expect(near[tiles] == nil)
        #expect(await meaning.closeness(of: "¿Cuándo viene el albañil a arreglar el techo que gotea?", to: texts) == near)
    }

    @Test func aQuestionWithNoLanguageGetsNothing() async {
        #expect(await MacMeaning().closeness(of: "", to: texts).isEmpty)
    }
}
