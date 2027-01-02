import Foundation
import PumaCore

/// What the iPhone and the iPad do not have, or Puma does not use there: no calendars, no sound of other apps, no keys
/// that work everywhere, no command lines to sign in with. Each says so and does nothing.
public final class NoCalendar: CalendarSource {
    public init() {}
    public func start(onChange: @escaping @MainActor (CalendarReading) -> Void) { onChange(CalendarReading(hasAccount: false, events: [])) }
    public func connect(onAnswer: @escaping @MainActor () -> Void) {}
    public func refresh() {}
}

public struct NoCalls: CallSensor {
    public init() {}
    public func apps() -> [AppSound] { [] }
    public func changes() -> AsyncStream<[AppSound]> { AsyncStream(bufferingPolicy: .bufferingNewest(1)) { $0.finish() } }
}

public final class NoShortcuts: ShortcutKeys {
    public let mac = ShortcutMap.Mac(hasFn: false, sharesKeys: false)
    public init() {}
    public func bind(_ keys: [ShortcutAction: [Shortcut]], to actions: ShortcutActions) -> Set<Shortcut> { [] }
    public func catchEscape(_ action: (@MainActor () -> Void)?) {}
    /// No key comes: as if Escape were pressed at once.
    public func listen(_ heard: @escaping @MainActor (Shortcut?) -> Void) { heard(nil) }
    public func stopListening() {}
}

public final class NoSignIn: SignInTool {
    public init() {}
    public func status(of provider: Provider) async -> Login { .missingTool }
    public func start(_ provider: Provider, onEvent: @escaping @MainActor (SignInEvent) -> Void) {}
    public func send(code: String, to provider: Provider) {}
    public func cancel(_ provider: Provider) {}
}
