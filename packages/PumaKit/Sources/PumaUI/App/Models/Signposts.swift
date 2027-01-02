import Foundation
import os

/// The five moments the bench times on the phone and in its keyboard (docs/bench.md), as signpost intervals: subsystem
/// `tech.warike.puma`, category `Bench`, in Instruments' os_signpost track. The one place in the app that imports `os`;
/// a signpost costs next to nothing while nobody records.
@MainActor public enum Signposts {
    public enum Interval: CaseIterable {
        /// The keyboard's model is made → its view first appears.
        case keyboardLoad
        /// UIKit hands the keys a finger's touch that types (a lift, a delete, a repeat, an accent) → the text is in the field.
        case keyPress
        /// The round mic is tapped → the app says it listens.
        case micToListening
        /// ✓ is tapped → the text is in the field.
        case finishToText
        /// The app's model is made at launch → the first page appears.
        case launchToPage

        var name: StaticString {
            switch self {
            case .keyboardLoad: "keyboard load to first appear"
            case .keyPress: "key press to insertText"
            case .micToListening: "mic tap to listening"
            case .finishToText: "finish to text inserted"
            case .launchToPage: "app launch to first page"
            }
        }
    }

    /// How an interval ended when it did not end as its name says.
    public enum Outcome {
        /// The mic's tap got no answer and Puma was opened instead: not a time to listening.
        case pumaOpened
    }

    private static let poster = OSSignposter(subsystem: "tech.warike.puma", category: "Bench")
    private static var open: [Interval: OSSignpostIntervalState] = [:]

    /// Starts `interval` again, if it had started already.
    public static func begin(_ interval: Interval) {
        open[interval] = poster.beginInterval(interval.name, id: poster.makeSignpostID())
    }

    /// Ends `interval`, if it had started: a second end does nothing.
    public static func end(_ interval: Interval) {
        guard let state = open.removeValue(forKey: interval) else { return }
        poster.endInterval(interval.name, state)
    }

    /// Ends `interval` under the name of how it ended instead (docs/bench.md): the bench counts it apart.
    public static func end(_ interval: Interval, as outcome: Outcome) {
        guard let state = open.removeValue(forKey: interval) else { return }
        switch outcome {
        case .pumaOpened: poster.endInterval(interval.name, state, "Puma opened")
        }
    }
}
