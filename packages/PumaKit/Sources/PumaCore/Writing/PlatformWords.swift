import Foundation

/// The words that differ between the Mac and the phone, in one place: what Apple's model is called, where it is turned on,
/// what the device is called, and whether another writer can be chosen instead.
public enum PlatformWords {
    #if os(macOS)
    public static let appleModel = "This Mac"
    public static let here = "this Mac"
    public static let appleSettings = "System Settings, Apple Intelligence & Siri"
    /// Said after a trouble of Apple's model, starting with a space; empty where there is no other writer.
    public static let otherWriter = " Or choose Claude or ChatGPT in Settings, Agents."
    #else
    public static let appleModel = "Apple's model"
    public static let here = "this device"
    public static let appleSettings = "Settings, Apple Intelligence & Siri"
    public static let otherWriter = ""
    #endif
}
