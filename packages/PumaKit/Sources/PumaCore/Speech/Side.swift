import Foundation

/// Where sound comes from: the microphone, or what the Mac plays.
public enum Side: String, Sendable, CaseIterable {
    case room = "You"
    case call = "Them"
}
