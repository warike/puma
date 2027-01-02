import PumaCore
import Testing

/// Each move of the phone's input, allowed and refused (ADR 0005).
@Suite struct InputMachineTests {
    /// A machine brought to `input` by the moves a phone makes.
    private func brought(to input: PhoneInput) -> InputMachine {
        var machine = InputMachine()
        switch input {
        case .off: break
        case .opening: _ = machine.take(.open)
        case .on: _ = (machine.take(.open), machine.take(.opened(attempt: 1)))
        case .failed(let trouble):
            if trouble == .notAllowed { _ = machine.take(.notAllowed) } else { _ = (machine.take(.open), machine.take(.failed(attempt: 1, trouble))) }
        }
        #expect(machine.input == input)
        return machine
    }

    // Allowed moves.

    @Test func offOpens() {
        var machine = brought(to: .off)
        #expect(machine.take(.open) == [.open(attempt: 1)])
        #expect(machine.input == .opening)
    }

    @Test func aFailedInputOpensAgain() {
        var machine = brought(to: .failed(.refused))
        #expect(machine.take(.open) == [.open(attempt: 2)])
        #expect(machine.input == .opening)
    }

    @Test func openingIsOnWhenItsOpenAnswers() {
        var machine = brought(to: .opening)
        #expect(machine.take(.opened(attempt: 1)) == [])
        #expect(machine.input == .on)
    }

    @Test func aRefusalFailsAndLosesTheRecording() {
        var machine = brought(to: .opening)
        #expect(machine.take(.failed(attempt: 1, .refused)) == [.lose, .close])
        #expect(machine.input == .failed(.refused))
    }

    @Test func noAnswerFailsAndLosesTheRecording() {
        var machine = brought(to: .opening)
        #expect(machine.take(.failed(attempt: 1, .noAnswer)) == [.lose, .close])
        #expect(machine.input == .failed(.noAnswer))
    }

    @Test func aRecordingWithoutTheMicrophoneAllowedFails() {
        var machine = brought(to: .off)
        #expect(machine.take(.notAllowed) == [])
        #expect(machine.input == .failed(.notAllowed))
    }

    @Test func aRecordingWithoutTheMicrophoneAllowedFailsAfterAnotherFailure() {
        for trouble in [PhoneInput.Trouble.refused, .noAnswer] {
            var machine = brought(to: .failed(trouble))
            #expect(machine.take(.notAllowed) == [])
            #expect(machine.input == .failed(.notAllowed))
        }
    }

    @Test func theEndOfTheReadyTimeTurnsItOff() {
        for input in [PhoneInput.on, .opening, .failed(.noAnswer)] {
            var machine = brought(to: input)
            #expect(machine.take(.end) == [.close])
            #expect(machine.input == .off)
        }
    }

    @Test func anInterruptionLosesTheRecordingAndTurnsItOff() {
        for input in [PhoneInput.on, .opening, .failed(.refused)] {
            var machine = brought(to: input)
            #expect(machine.take(.interrupted) == [.lose, .close])
            #expect(machine.input == .off)
        }
        var off = brought(to: .off)
        #expect(off.take(.interrupted) == [.lose])
        #expect(off.input == .off)
    }

    @Test func aHeadsetChangeTurnsItOff() {
        var machine = brought(to: .on)
        #expect(machine.take(.changed(isListening: false)) == [.close])
        #expect(machine.input == .off)
    }

    @Test func aHeadsetChangeDuringARecordingOpensItAgain() {
        var machine = brought(to: .on)
        #expect(machine.take(.changed(isListening: true)) == [.close, .open(attempt: 2)])
        #expect(machine.input == .opening)
    }

    @Test func aRecordingOnAFailedInputIsLost() {
        var machine = brought(to: .failed(.noAnswer))
        #expect(machine.take(.recordingStarts) == [.lose])
        #expect(machine.input == .failed(.noAnswer))
    }

    // Refused moves.

    @Test func aSecondOpenDoesNothing() {
        for input in [PhoneInput.opening, .on] {
            var machine = brought(to: input)
            #expect(machine.take(.open) == [])
            #expect(machine.input == input)
            #expect(machine.attempt == 1)
        }
    }

    @Test func notAllowedLeavesAnInputThatOpensOrIsOn() {
        for input in [PhoneInput.opening, .on] {
            var machine = brought(to: input)
            #expect(machine.take(.notAllowed) == [])
            #expect(machine.input == input)
        }
    }

    /// The move out of opening already closed the engine behind the open: a late answer changes nothing.
    @Test func aLateAnswerChangesNothing() {
        var machine = brought(to: .opening)
        _ = machine.take(.failed(attempt: 1, .noAnswer))
        #expect(machine.take(.opened(attempt: 1)) == [])
        #expect(machine.input == .failed(.noAnswer))
        _ = machine.take(.end)
        #expect(machine.take(.opened(attempt: 1)) == [])
        #expect(machine.input == .off)
    }

    @Test func anOlderAnswerLeavesTheNewerOpen() {
        var machine = brought(to: .opening)
        _ = machine.take(.failed(attempt: 1, .noAnswer))
        _ = machine.take(.open)
        #expect(machine.take(.opened(attempt: 1)) == [])
        #expect(machine.take(.failed(attempt: 1, .refused)) == [])
        #expect(machine.input == .opening)
        #expect(machine.take(.opened(attempt: 2)) == [])
        #expect(machine.input == .on)
        #expect(machine.take(.failed(attempt: 1, .noAnswer)) == [])
        #expect(machine.input == .on)
    }

    @Test func aFailureOnceOnChangesNothing() {
        var machine = brought(to: .on)
        #expect(machine.take(.failed(attempt: 1, .noAnswer)) == [])
        #expect(machine.input == .on)
    }

    @Test func theEndOfAnInputThatIsOffDoesNothing() {
        var machine = brought(to: .off)
        #expect(machine.take(.end) == [])
        #expect(machine.input == .off)
    }

    @Test func aChangeOfAnInputThatIsNotOnDoesNothing() {
        for input in [PhoneInput.off, .opening, .failed(.refused)] {
            var machine = brought(to: input)
            #expect(machine.take(.changed(isListening: true)) == [])
            #expect(machine.input == input)
        }
    }

    @Test func aRecordingOnAnInputThatOpensOrIsOnLosesNothing() {
        for input in [PhoneInput.off, .opening, .on] {
            var machine = brought(to: input)
            #expect(machine.take(.recordingStarts) == [])
            #expect(machine.input == input)
        }
    }

    // The change of session Puma asks for, as a recording starts or ends (it moved here from PhoneSound).

    @Test func aSessionChangeAskedOnAnOpenInputAwaitsTheNewRoute() {
        for input in [PhoneInput.on, .opening] {
            var machine = brought(to: input)
            #expect(machine.take(.sessionChange) == [.changeSession])
            #expect(machine.awaitsNewRoute && machine.input == input)
        }
    }

    @Test func theNewRouteOpensTheInputAgainWithNoRecording() {
        var machine = brought(to: .on)
        _ = machine.take(.sessionChange)
        #expect(machine.take(.changed(isListening: false)) == [.close, .open(attempt: 2)])
        #expect(!machine.awaitsNewRoute && machine.input == .opening)
    }

    @Test func aSessionChangeAskedOnAnInputThatIsNotOpenDoesNothing() {
        for input in [PhoneInput.off, .failed(.refused), .failed(.notAllowed)] {
            var machine = brought(to: input)
            #expect(machine.take(.sessionChange) == [])
            #expect(!machine.awaitsNewRoute && machine.input == input)
        }
    }

    @Test func aChangeAskedIsForgottenOnceTheInputGoes() {
        for event in [InputMachine.Event.end, .interrupted] {
            var machine = brought(to: .on)
            _ = machine.take(.sessionChange)
            _ = machine.take(event)
            #expect(!machine.awaitsNewRoute, "\(event)")
            _ = machine.take(.open)
            _ = machine.take(.opened(attempt: 2))
            #expect(machine.take(.changed(isListening: false)) == [.close], "\(event)")
        }
        var opening = brought(to: .opening)
        _ = opening.take(.sessionChange)
        _ = opening.take(.failed(attempt: 1, .noAnswer))
        #expect(!opening.awaitsNewRoute)
    }

    @Test func aChangeAskedWhileOpeningWaitsThroughTheOpenForItsRoute() {
        var machine = brought(to: .opening)
        _ = machine.take(.sessionChange)
        _ = machine.take(.opened(attempt: 1))
        #expect(machine.awaitsNewRoute && machine.input == .on)
        #expect(machine.take(.changed(isListening: false)) == [.close, .open(attempt: 2)])
        #expect(!machine.awaitsNewRoute)
    }

    @Test func aChangeWhileOpeningIsRefusedAndSpendsTheAsk() {
        var machine = brought(to: .opening)
        _ = machine.take(.sessionChange)
        #expect(machine.take(.changed(isListening: false)) == [])
        #expect(!machine.awaitsNewRoute && machine.input == .opening)
    }
}
