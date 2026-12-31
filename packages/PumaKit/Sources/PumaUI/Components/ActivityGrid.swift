import PumaCore
import SwiftUI

/// Weeks of days as squares, a week a column, darker on busier days; today has a ring. The months stand under it.
public struct ActivityGrid: View {
    private let weeks: [[Insights.Day]]
    private let today: Date?

    public init(days: [Insights.Day]) {
        weeks = stride(from: 0, to: days.count, by: 7).map { Array(days[$0..<min($0 + 7, days.count)]) }
        today = days.last?.day
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(spacing: Space.xs) {
                ForEach(weeks, id: \.first?.day) { week in
                    VStack(spacing: Space.xs) {
                        ForEach(week, id: \.day) { day in square(day) }
                    }
                }
            }
            HStack(spacing: 0) {
                ForEach(months, id: \.day) { month in
                    if month.day != months.first?.day { Spacer(minLength: Space.s) }
                    Text(month.name).textStyle(.small, .faint)
                }
            }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(summary)
    }

    private func square(_ day: Insights.Day) -> some View {
        RoundedRectangle(cornerRadius: Metrics.dayRadius).fill(Self.fill(day.level)).aspectRatio(1, contentMode: .fit)
            .overlay {
                if day.day == today { RoundedRectangle(cornerRadius: Metrics.dayRadius).strokeBorder(Palette.ink, lineWidth: Metrics.hairline) }
            }
    }

    private static func fill(_ level: Int) -> Color {
        switch level {
        case 0: Palette.edge
        case 1: Palette.hearing.opacity(Opacity.someNotes)
        case 2: Palette.hearing.opacity(Opacity.moreNotes)
        default: Palette.toggle
        }
    }

    /// The month of the first day of each week, once each, in order, by the first day it is named for.
    private var months: [(day: Date, name: String)] {
        weeks.compactMap(\.first).reduce(into: []) { months, week in
            let name = week.day.formatted(.dateTime.month(.abbreviated))
            if months.last?.name != name { months.append((week.day, name)) }
        }
    }

    private var summary: String {
        let days = weeks.joined()
        return "\(days.filter { $0.level > 0 }.count) of the last \(days.count) days have a note"
    }
}
