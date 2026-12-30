import CoreAudio
import Foundation
import PumaCore

extension AudioObjectID {
    static let system = AudioObjectID(kAudioObjectSystemObject)
    static let none = AudioObjectID(kAudioObjectUnknown)

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: kAudioObjectPropertyScopeGlobal, mElement: kAudioObjectPropertyElementMain)
    }

    /// The values of a property, at most `max`; none when macOS does not answer.
    func values<Value: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, _ zero: Value, max: Int = 1) -> [Value] {
        var address = Self.address(selector)
        var values = [Value](repeating: zero, count: max)
        var size = UInt32(max * MemoryLayout<Value>.stride)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &values) == noErr else { return [] }
        return Array(values.prefix(Int(size) / MemoryLayout<Value>.stride))
    }

    func isOn(_ selector: AudioObjectPropertySelector) -> Bool { values(selector, UInt32(0)).first == 1 }

    /// The device with this id; nil when it is not plugged in.
    static func device(_ id: String) -> AudioDeviceID? {
        var address = address(kAudioHardwarePropertyTranslateUIDToDevice)
        var uid = id as CFString, device = none, size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = withUnsafeMutablePointer(to: &uid) {
            AudioObjectGetPropertyData(system, &address, UInt32(MemoryLayout<CFString>.size), $0, &size, &device)
        }
        return status == noErr && device != none ? device : nil
    }
}

/// The other apps using sound right now.
public struct AppSounds: CallSensor {
    public init() {}

    public func apps() -> [AppSound] {
        AudioObjectID.system.values(kAudioHardwarePropertyProcessObjectList, AudioObjectID.none, max: 512).compactMap { process in
            guard let pid = process.values(kAudioProcessPropertyPID, pid_t(0)).first, pid != getpid() else { return nil }
            return AppSound(pid: pid, usesMicrophone: process.isOn(kAudioProcessPropertyIsRunningInput),
                            plays: process.isOn(kAudioProcessPropertyIsRunningOutput))
        }
    }
}
