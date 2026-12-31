import PumaCore
import SwiftUI

/// What the notes add up to, compared only with the person themselves and with typing. Worked out from the notes on
/// this Mac each time the page opens; nothing of it is stored.
struct InsightsPage: View {
    let app: AppModel

    private static let fastest = 180

    var body: some View {
        let insights = app.library.insights
        PageScroll {
            VStack(alignment: .leading, spacing: Space.l) {
                Title("Insights", .page)
                StatGrid {
                    streak(insights)
                } top: {
                    words(insights)
                } bottom: {
                    notetaker(insights)
                } side: {
                    pace(insights.wordsPerMinute)
                }
            }
            .padding(Space.page)
        }
    }

    private func streak(_ insights: Insights) -> some View {
        StatCard("Streak") {
            CountingNumber(insights.streak) { Self.days($0) }
            Text(insights.longest == 0 ? "Dictate or take a note to start one." : "Longest: \(Self.days(insights.longest))").textStyle(.body, .soft)
            ActivityGrid(days: insights.days).padding(.top, Space.l)
        }
    }

    private func words(_ insights: Insights) -> some View {
        StatCard("Words dictated") {
            CountingNumber(insights.dictatedWords)
            Text(Insights.likeness(of: insights.dictatedWords) ?? "Hold \(app.shortcuts.dictate) and speak.").textStyle(.body, .soft)
        } drawing: {
            LineDrawing(.pages)
        }
    }

    private func notetaker(_ insights: Insights) -> some View {
        let time = insights.notetakerTime, notes = insights.notetakerNotes
        return StatCard(time.isHours ? "Hours of Notetaker" : "Minutes of Notetaker", aside: notes == 1 ? "1 note" : "\(notes) notes") {
            CountingNumber(time.amount)
            if notes == 0 { Text("Start Notetaker in a meeting.").textStyle(.body, .soft) }
        } drawing: {
            LineDrawing(.mountain)
        }
    }

    private func pace(_ wordsPerMinute: Int?) -> some View {
        StatCard("Dictation speed", isGreen: true) {
            if let wordsPerMinute {
                Text(Self.compared(wordsPerMinute)).textStyle(.body, .onGreenSoft)
                SpeedGauge(wordsPerMinute, of: Self.fastest, unit: "words a minute").padding(.top, Space.xl)
            } else {
                Text("Not known yet: no dictation has its length.").textStyle(.body, .onGreenSoft)
            }
            Text("typing is about \(Insights.typing)").textStyle(.body, .onGreenSoft).frame(maxWidth: .infinity).padding(.top, Space.s)
        }
    }

    private static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }

    private static func compared(_ wordsPerMinute: Int) -> String {
        switch Insights.timesTyping(wordsPerMinute) {
        case 0: "Slower than typing, so far"
        case 1: "About as fast as typing"
        case let times: "\(times)× your typing"
        }
    }
}
