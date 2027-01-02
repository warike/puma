import Foundation

extension Date {
    /// "Today", "Yesterday", or the day.
    public var dayTitle: String {
        if Calendar.current.isDateInToday(self) { return "Today" }
        if Calendar.current.isDateInYesterday(self) { return "Yesterday" }
        return formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
    }

    public var time: String { formatted(date: .omitted, time: .shortened) }
}

extension Double {
    /// Seconds as a note's line says how long it was: "24 min", and never less than "1 min".
    public var minutes: String { "\(Swift.max(1, Int((self / 60).rounded()))) min" }

    /// Seconds as a clock shows them: 1:05, or 1:02:05.
    public var clock: String {
        let seconds = Int(self), hours = seconds / 3_600
        let short = String(format: hours > 0 ? "%02d:%02d" : "%d:%02d", seconds / 60 % 60, seconds % 60)
        return hours > 0 ? "\(hours):\(short)" : short
    }
}
