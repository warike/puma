import Foundation
import PumaCore
import PumaMocks
@testable import PumaUI
import Testing

/// The first start on the phone: where it begins, what its buttons do, and that it shows once.
@MainActor @Suite struct WelcomeTests {
    private func store() -> UserDefaults {
        let suite = "tech.warike.puma.tests.\(UUID().uuidString)", defaults = UserDefaults(suiteName: suite) ?? .standard
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    private func ask(age: TimeInterval) -> KeyboardAsk { KeyboardAsk(id: UUID(), act: .finish, isShowing: false, beat: Date().addingTimeInterval(-age)) }

    /// An ask of the keyboard's from a day ago proves nothing: Full Access may have been turned off since, so the first
    /// start does not pass its steps.
    @Test func anOldFileFromTheKeyboardProvesNoFullAccess() async {
        let bench = await Bench()
        let line = HandKeyboard()
        line.write(ask(age: 86_400))
        let phone = PhoneApp(app: bench.app, line: line, welcome: store())
        #expect(!phone.keyboard.hasHeardTheKeyboardLately())
        #expect(phone.welcome?.step == .keyboard)
        phone.wake()
        #expect(phone.welcome?.step == .keyboard)
    }

    @Test func aKeyboardHeardLatelyPassesItsSteps() async {
        let bench = await Bench()
        let line = HandKeyboard()
        let phone = PhoneApp(app: bench.app, line: line, welcome: store())
        #expect(phone.welcome?.step == .keyboard)
        line.write(ask(age: 1))
        phone.wake()
        #expect(phone.welcome?.step == .tryIt)
    }

    /// iOS may close Puma when something changes in its Settings, as the keyboard's Full Access: the first start comes
    /// back on the step it was on, not at its beginning.
    @Test func aRestartInTheMiddleComesBackOnItsStep() async {
        let bench = await Bench(microphone: .notAsked), kept = store()
        let welcome = WelcomeModel(store: kept, access: bench.access) { false }
        welcome.skip()
        welcome.skip()
        #expect(welcome.step == .fullAccess)
        let again = WelcomeModel(store: kept, access: bench.access) { false }
        #expect(again.step == .fullAccess)
        // What came true meanwhile still counts: a keyboard heard lately passes its steps.
        let heard = WelcomeModel(store: kept, access: bench.access) { true }
        #expect(heard.step == .tryIt)
    }

    /// The step alone is kept, finished too: no second key says the same thing.
    @Test func theStepAloneIsKeptFinishedToo() async {
        let bench = await Bench(microphone: .notAsked), kept = store()
        let welcome = WelcomeModel(store: kept, access: bench.access) { false }
        welcome.skip()
        welcome.skip()
        welcome.skip()
        welcome.go()
        #expect(welcome.step == .finished)
        #expect(kept.string(forKey: "welcomeStep") == "finished")
        #expect(kept.object(forKey: "welcomeFinished") == nil)
        #expect(WelcomeModel(store: kept, access: bench.access) { false }.step == .finished)
    }

    @Test func theMicrophonesStepAsksForItThenGoesOn() async {
        let bench = await Bench(microphone: .notAsked)
        let welcome = WelcomeModel(store: store(), access: bench.access) { false }
        #expect(welcome.step == .microphone)
        welcome.go()
        await welcome.asking?.value
        #expect(bench.access.askedForMicrophone == 1)
        #expect(welcome.step == .keyboard)
    }

    /// Refused before: the button opens Settings, asks nothing, and goes on.
    @Test func aRefusedMicrophoneOpensSettingsAndGoesOn() async {
        let bench = await Bench(microphone: .denied)
        let welcome = WelcomeModel(store: store(), access: bench.access) { false }
        welcome.go()
        await welcome.asking?.value
        #expect(bench.access.panes == [.microphone])
        #expect(bench.access.askedForMicrophone == 0)
        #expect(welcome.step == .keyboard)
    }

    /// Two quick presses ask once; a Skip before the answer is not followed by a second step on.
    @Test func theMicrophonesAnswerMovesOnlyFromItsOwnStep() async {
        let bench = await Bench(microphone: .notAsked)
        let welcome = WelcomeModel(store: store(), access: bench.access) { false }
        welcome.go()
        welcome.go()
        welcome.skip()
        await welcome.asking?.value
        #expect(bench.access.askedForMicrophone == 1)
        #expect(welcome.step == .keyboard)
    }

    /// Once finished, coming back to Puma reads nothing for the first start.
    @Test func aFinishedFirstStartLooksAtNothing() async {
        let bench = await Bench()
        var looked = 0
        let welcome = WelcomeModel(store: store(), access: bench.access) { looked += 1; return true }
        #expect(welcome.step == .tryIt)
        let before = looked
        welcome.go()
        welcome.look()
        #expect(welcome.step == .finished)
        #expect(looked == before)
    }

    @Test func theKeyboardsStepsOpenSettingsThenGoOn() async {
        let bench = await Bench()
        let welcome = WelcomeModel(store: store(), access: bench.access) { false }
        welcome.go()
        #expect(welcome.step == .fullAccess)
        welcome.go()
        #expect(welcome.step == .tryIt)
        #expect(bench.access.panes.count == 2)
    }

    /// Every step but the last is skipped; Done finishes, and the first start never shows again.
    @Test func skippedToTheEndItShowsOnce() async {
        let bench = await Bench(microphone: .denied), defaults = store()
        let welcome = WelcomeModel(store: defaults, access: bench.access) { false }
        for step in [Onboarding.keyboard, .fullAccess, .tryIt] {
            welcome.skip()
            #expect(welcome.step == step)
        }
        welcome.skip()
        #expect(welcome.step == .tryIt)
        welcome.type("Hello from the keyboard")
        #expect(welcome.tried == "Hello from the keyboard")
        welcome.go()
        #expect(welcome.step == .finished)
        #expect(WelcomeModel(store: defaults, access: bench.access) { false }.step == .finished)
    }

    @Test func withoutAStoreThereIsNoFirstStart() async {
        let bench = await Bench()
        #expect(PhoneApp(app: bench.app, line: HandKeyboard()).welcome == nil)
    }
}
