#if os(macOS)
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

    /// Calls `block` on `queue` each time the property changes. False: macOS would not.
    func listen(_ selector: AudioObjectPropertySelector, on queue: DispatchQueue, _ block: @escaping AudioObjectPropertyListenerBlock) -> Bool {
        var address = Self.address(selector)
        return AudioObjectAddPropertyListenerBlock(self, &address, queue, block) == noErr
    }

    func stopListening(_ selector: AudioObjectPropertySelector, on queue: DispatchQueue, _ block: @escaping AudioObjectPropertyListenerBlock) {
        var address = Self.address(selector)
        AudioObjectRemovePropertyListenerBlock(self, &address, queue, block)
    }

    /// The device with this id; nil when it is not plugged in.
    static func device(_ id: String) -> AudioDeviceID? {
        var address = address(kAudioHardwarePropertyTranslateUIDToDevice)
        var uid = id as CFString, device = none, size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = withUnsafeMutablePointer(to: &uid) {
            AudioObjectGetPropertyData(system, &address, UInt32(MemoryLayout<CFString>.size), $0, &size, &device)
        }
        return status == noErr && device != none ? device : nil
    }

    /// A Core Foundation value of a property, as `Value`; nil when macOS does not answer.
    func object<Value>(_ selector: AudioObjectPropertySelector, as _: Value.Type) -> Value? {
        var address = Self.address(selector)
        var value: Unmanaged<CFTypeRef>?, size = UInt32(MemoryLayout<Unmanaged<CFTypeRef>?>.size)
        guard AudioObjectGetPropertyData(self, &address, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as? Value
    }

    /// The id of the microphone macOS uses.
    static var usedMicrophone: String? {
        guard let device = system.values(kAudioHardwarePropertyDefaultInputDevice, none).first, device != none else { return nil }
        return device.object(kAudioDevicePropertyDeviceUID, as: String.self)
    }

    /// What Core Audio says of the input with this id. A private aggregate is seen only by the app that made it, so it is
    /// never one a person made.
    static func kind(of id: String) -> SoundInput.Kind {
        guard let device = device(id) else { return .gone }
        let composition = device.object(kAudioAggregateDevicePropertyComposition, as: [String: Any].self)
        return composition?[kAudioAggregateDeviceIsPrivateKey] as? Bool == true ? .privateAggregate : .device
    }
}

/// Calls `told` at once, and then each time one of some properties of the Mac's sound changes, until it is stopped. All
/// of it happens on `queue`.
final class SystemWatch: @unchecked Sendable {
    private let queue = DispatchQueue(label: "sound of the Mac", qos: .utility)
    private let selectors: [AudioObjectPropertySelector]
    private let changed: AudioObjectPropertyListenerBlock

    init(_ selectors: [AudioObjectPropertySelector], told: @escaping @Sendable () -> Void) {
        self.selectors = selectors
        changed = { _, _ in told() }
        queue.async { [self] in
            for selector in selectors { _ = AudioObjectID.system.listen(selector, on: queue, changed) }
            told()
        }
    }

    func stop() { queue.async { [self] in for selector in selectors { AudioObjectID.system.stopListening(selector, on: queue, changed) } } }
}

/// The other apps using sound.
public struct AppSounds: CallSensor {
    public init() {}

    public func apps() -> [AppSound] { Self.apps(in: Self.processes().compactMap { process in Self.pid(of: process).map { (process, $0) } }) }

    /// Core Audio tells of each change: of the apps known to it, and of each one starting or stopping sound. Nothing is
    /// asked in between.
    public func changes() -> AsyncStream<[AppSound]> {
        AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
            let watch = SoundWatch { continuation.yield($0) }
            continuation.onTermination = { _ in watch.stop() }
        }
    }

    static func processes() -> [AudioObjectID] { AudioObjectID.system.values(kAudioHardwarePropertyProcessObjectList, AudioObjectID.none, max: 512) }

    /// Nil for this app itself, and for one that is gone.
    static func pid(of process: AudioObjectID) -> pid_t? {
        process.values(kAudioProcessPropertyPID, pid_t(0)).first.flatMap { $0 == getpid() ? nil : $0 }
    }

    static func apps(in processes: [(AudioObjectID, pid_t)]) -> [AppSound] {
        processes.map { process, pid in
            AppSound(pid: pid, usesMicrophone: process.isOn(kAudioProcessPropertyIsRunningInput), plays: process.isOn(kAudioProcessPropertyIsRunningOutput))
        }
    }
}

/// Listens to Core Audio for as long as a stream of changes is read. Everything it holds is touched on `queue` only.
private final class SoundWatch: @unchecked Sendable {
    private static let running = [kAudioProcessPropertyIsRunningInput, kAudioProcessPropertyIsRunningOutput]

    private let queue = DispatchQueue(label: "app sounds", qos: .utility)
    private let send: @Sendable ([AppSound]) -> Void
    /// Each other app's process, with its id.
    private var watched: [AudioObjectID: pid_t] = [:]
    private var isStopped = false
    private lazy var changed: AudioObjectPropertyListenerBlock = { [weak self] _, _ in self?.look() }

    init(send: @escaping @Sendable ([AppSound]) -> Void) {
        self.send = send
        queue.async { self.start() }
    }

    private func start() {
        _ = AudioObjectID.system.listen(kAudioHardwarePropertyProcessObjectList, on: queue, changed)
        look()
    }

    private func look() {
        guard !isStopped else { return }
        let now = Set(AppSounds.processes())
        for (process, _) in watched where !now.contains(process) { forget(process) }
        for process in now where watched[process] == nil {
            guard let pid = AppSounds.pid(of: process) else { continue }
            watched[process] = pid
            for selector in Self.running { _ = process.listen(selector, on: queue, changed) }
        }
        send(AppSounds.apps(in: watched.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }))
    }

    private func forget(_ process: AudioObjectID) {
        for selector in Self.running { process.stopListening(selector, on: queue, changed) }
        watched[process] = nil
    }

    func stop() {
        queue.async { [self] in
            guard !isStopped else { return }
            isStopped = true
            AudioObjectID.system.stopListening(kAudioHardwarePropertyProcessObjectList, on: queue, changed)
            watched.keys.forEach(forget)
        }
    }
}
#endif
