@testable import PumaUI
import SwiftUI
import Testing

/// How things come and go: the notch's feel everywhere, and a fade alone for someone who asked for less motion.
@MainActor @Suite struct MotionTests {
    private let every: [Arrival] = [.veil, .rise, .grow(place: 0), .grow(place: 2), .swell, .behind, .fade]

    @Test func lessMotionLeavesOnlyTheFade() {
        for arrival in every {
            #expect(arrival.look(isIn: false, isStill: true) == .gone, "\(arrival)")
            #expect(arrival.look(isIn: true, isStill: true) == .shown, "\(arrival)")
        }
    }

    @Test func everythingEndsInPlace() {
        for arrival in every { #expect(arrival.look(isIn: true, isStill: false) == .shown, "\(arrival)") }
    }

    @Test func theVeilIsTheNotchs() {
        let away = Arrival.veil.look(isIn: false, isStill: false)
        #expect(away.opacity == 0)
        #expect(away.blur == Space.xs)
        #expect(away.down == -Space.xs)
        #expect(Arrival.veil.delay == Motion.wait)
    }

    @Test func aSheetRisesFromALittleSmallerAndLower() {
        let away = Arrival.rise.look(isIn: false, isStill: false)
        #expect(away.scale == CGSize(width: 0.965, height: 0.965))
        #expect(away.down == 14)
        #expect(Arrival.rise.delay == 0)
    }

    @Test func theButtonsGrowOutOfTheMarkOneAfterTheOther() {
        #expect([0, 1, 2].map { Arrival.grow(place: $0).delay } == [0, Motion.stagger, 2 * Motion.stagger])
        #expect(Motion.stagger == 0.03)
        let away = Arrival.grow(place: 1).look(isIn: false, isStill: false)
        #expect(away.scale.width < away.scale.height && away.scale.height < 1)
    }

    @Test func theLabelComesFromBehindItsButton() {
        let away = Arrival.behind.look(isIn: false, isStill: false)
        #expect(away.along < 0)
        #expect(away.blur > 0)
        #expect(Arrival.behind.delay == Motion.wait)
    }

    @Test func whatShutsShutsAtOnce() {
        for arrival in every { #expect(arrival.leaves == Motion.leave, "\(arrival)") }
    }

    @Test func aNameOfThePillHopsToTheNextButtonQuickly() {
        #expect(Motion.hop < Motion.appear)
        #expect(Motion.step(isStill: false) == .easeOut(duration: Motion.hop))
        #expect(Motion.step(isStill: true) == nil)
    }

    @Test func theSelectionSlidesUnlessMotionIsLess() {
        #expect(Motion.slide(isStill: false) == Motion.swing)
        #expect(Motion.slide(isStill: true) == nil)
    }

    @Test func theLabelTravelsToTheMiddleOfEachButton() {
        let heights: [CGFloat] = [50, 30, 30]
        #expect(SideChoices.middle(of: 0, heights: heights) == 25)
        #expect(SideChoices.middle(of: 1, heights: heights) == 50 + Metrics.Side.gap + 15)
        #expect(SideChoices.middle(of: 2, heights: heights) == 50 + 30 + 2 * Metrics.Side.gap + 15)
    }
}
