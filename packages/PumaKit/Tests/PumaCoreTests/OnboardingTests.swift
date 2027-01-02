import Foundation
import PumaCore
import Testing

/// The first start's one machine: a test for every move it allows and every move it refuses.
@Suite struct OnboardingTests {
    typealias Step = Onboarding
    typealias Move = Onboarding.Move

    static let allowed: [(Step, Move, Step)] = [
        (.microphone, .next, .keyboard), (.microphone, .skip, .keyboard),
        (.keyboard, .next, .fullAccess), (.keyboard, .skip, .fullAccess), (.keyboard, .keyboardHeard, .tryIt),
        (.fullAccess, .next, .tryIt), (.fullAccess, .skip, .tryIt), (.fullAccess, .keyboardHeard, .tryIt),
        (.tryIt, .finish, .finished),
    ]

    static let steps: [Step] = [.microphone, .keyboard, .fullAccess, .tryIt, .finished]
    static let moves: [Move] = [.next, .skip, .keyboardHeard, .finish]

    /// Every pair the table above does not name: the last step has no Skip and no next, the keyboard is not heard before
    /// the microphone's step is passed, Done is only on the last step, and nothing moves once finished.
    static var refused: [(Step, Move)] {
        steps.flatMap { step in moves.map { (step, $0) } }.filter { pair in !allowed.contains { $0.0 == pair.0 && $0.1 == pair.1 } }
    }

    @Test(arguments: allowed.indices) func anAllowedMoveLands(_ index: Int) {
        let (step, move, next) = Self.allowed[index]
        #expect(step.after(move) == next, "\(step) + \(move)")
    }

    @Test(arguments: refused.indices) func aRefusedMoveGoesNowhere(_ index: Int) {
        let (step, move) = Self.refused[index]
        #expect(step.after(move) == nil, "\(step) + \(move)")
    }

    @Test func everyPairIsAllowedOrRefused() {
        #expect(Self.allowed.count + Self.refused.count == Self.steps.count * Self.moves.count)
        #expect(Self.refused.count == 11)
        #expect(Self.refused.contains { $0 == (.tryIt, .skip) })
    }

    @Test func itBeginsAtWhatIsNotAllowedYet() {
        #expect(Step.start(microphone: .notAsked, keyboardHeardLately: true) == .microphone)
        #expect(Step.start(microphone: .denied, keyboardHeardLately: false) == .microphone)
        #expect(Step.start(microphone: .notAsked, keyboardHeardLately: false) == .microphone)
        #expect(Step.start(microphone: .denied, keyboardHeardLately: true) == .microphone)
        #expect(Step.start(microphone: .granted, keyboardHeardLately: false) == .keyboard)
        #expect(Step.start(microphone: .granted, keyboardHeardLately: true) == .tryIt)
    }

    /// After a restart it comes back on the step it was on, further on when that came true meanwhile, never back.
    @Test func aRestartComesBackOnItsStep() {
        #expect(Step.resume(nil, microphone: .notAsked, keyboardHeardLately: false) == .microphone)
        #expect(Step.resume(.fullAccess, microphone: .notAsked, keyboardHeardLately: false) == .fullAccess)
        #expect(Step.resume(.keyboard, microphone: .granted, keyboardHeardLately: true) == .tryIt)
        #expect(Step.resume(.microphone, microphone: .granted, keyboardHeardLately: false) == .keyboard)
        #expect(Step.resume(.tryIt, microphone: .denied, keyboardHeardLately: false) == .tryIt)
        #expect(Step.resume(.finished, microphone: .notAsked, keyboardHeardLately: false) == .finished)
    }

    @Test func eachStepHasItsPage() {
        #expect(Self.steps.map(\.page) == [1, 2, 3, 4, nil])
        #expect(Step.steps == 4)
    }
}
