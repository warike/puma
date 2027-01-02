import PumaCore
import SwiftUI

/// The first start: the microphone, the Puma keyboard, its Full Access, then a try, each a step of its own. Every step
/// but the last has Skip.
struct WelcomePage: View {
    let welcome: WelcomeModel

    /// The step on show, counted from 1.
    private var page: Int { welcome.step.page ?? Onboarding.steps }

    var body: some View {
        switch welcome.step {
        case .microphone:
            WelcomeStep(symbol: "mic", title: "Puma listens when you ask",
                        words: "It needs the microphone for that. What it hears is written down on this phone, and nowhere else.",
                        button: "Allow the microphone", page: page, of: Onboarding.steps, go: welcome.go, skip: welcome.skip)
        case .keyboard:
            WelcomeStep(symbol: "keyboard", title: "Add the Puma keyboard",
                        words: "In Settings, open Keyboards and turn on Puma. Then you can dictate into any app.",
                        button: "Open Settings", page: page, of: Onboarding.steps, go: welcome.go, skip: welcome.skip) {
                SwitchPicture(place: "Keyboards", title: "Puma")
            }
        case .fullAccess:
            WelcomeStep(symbol: "lock.shield", title: "Allow Full Access",
                        words: "Full Access lets the keyboard talk to Puma. Nothing leaves this phone.",
                        button: "Open Settings", page: page, of: Onboarding.steps, go: welcome.go, skip: welcome.skip) {
                SwitchPicture(place: "Puma", title: "Allow Full Access")
            }
        case .tryIt, .finished:
            WelcomeStep(tile: .mark, title: "Try it", words: "Hold 🌐, choose Puma, tap the mic.",
                        button: "Done", page: page, of: Onboarding.steps, go: welcome.go) {
                LongTextField("Say something", prompt: "Say something", text: welcome.tried, edit: welcome.type).frame(minHeight: Metrics.Phone.noteRow).surface(.card)
            }
        }
    }
}
