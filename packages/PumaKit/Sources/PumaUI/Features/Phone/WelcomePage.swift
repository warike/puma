import PumaCore
import SwiftUI

/// The first start: the microphone, the Puma keyboard, its Full Access, then a try, each a step of its own. Every step
/// but the last has Skip.
struct WelcomePage: View {
    let welcome: WelcomeModel

    var body: some View {
        switch welcome.step {
        case .microphone:
            WelcomeStep(symbol: "mic", title: "Puma listens when you ask",
                        words: "It needs the microphone for that. What it hears is written down on this phone, and nowhere else.",
                        button: "Allow the microphone", page: 1, of: Onboarding.steps, go: welcome.go, skip: welcome.skip)
        case .keyboard:
            WelcomeStep(symbol: "keyboard", title: "Add the Puma keyboard",
                        words: "In Settings, open Keyboards and turn on Puma. Then you can dictate into any app.",
                        button: "Open Settings", page: 2, of: Onboarding.steps, go: welcome.go, skip: welcome.skip) {
                SwitchPicture(place: "Keyboards", title: "Puma")
            }
        case .fullAccess:
            WelcomeStep(symbol: "lock.shield", title: "Allow Full Access",
                        words: "Full Access lets the keyboard talk to Puma. Nothing leaves this phone.",
                        button: "Open Settings", page: 3, of: Onboarding.steps, go: welcome.go, skip: welcome.skip) {
                SwitchPicture(place: "Puma", title: "Allow Full Access")
            }
        case .tryIt, .finished:
            WelcomeStep(symbol: "mic.badge.plus", title: "Try it", words: "Hold the globe, choose Puma, and tap the microphone.",
                        button: "Done", page: 4, of: Onboarding.steps, go: welcome.go) {
                LongTextField("Say something", text: welcome.tried, edit: welcome.type).frame(minHeight: Metrics.Phone.noteRow).surface(.card)
            }
        }
    }
}
