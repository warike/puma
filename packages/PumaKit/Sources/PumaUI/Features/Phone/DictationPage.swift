import PumaCore
import SwiftUI

/// Every dictation, a day at a time, under the same header as the Notetaker's, and one round button where the
/// Notetaker has its record button: it makes Puma ready for the keyboard, and the black bar that says so then stands in
/// its place. Nothing covers the list. On the iPad it is one column in the middle.
struct DictationPage: View {
    let phone: PhoneApp

    var body: some View {
        SpreadColumn(spacing: Space.l) {
            PageScroll {
                LazyVStack(alignment: .leading, spacing: Space.l) {
                    let days = phone.dictationDays
                    if days.isEmpty {
                        Text((phone.dictationSearch ?? "").isEmpty ? "No dictations yet. Tap the microphone, then dictate from the Puma keyboard in any app." : "No dictation has these words.")
                            .textStyle(.body, .soft)
                    }
                    ForEach(days) { day in DictationDay(day) { phone.app.delete($0.id) } }
                }
                .padding(Space.page).frame(maxWidth: Metrics.Phone.page).frame(maxWidth: .infinity)
            }
        } bottom: {
            VStack(spacing: 0) {
                if let until = phone.readyUntil {
                    ReadyBar(until: until) { phone.endReady() }
                } else {
                    RoundButton(.symbol("mic.fill"), "Make Puma ready", tone: .dark, size: .record) { phone.makeReady() }
                }
            }
            .padding(.bottom, Space.xl)
        }
        .pageBar("Dictation", leading: BarButton("gearshape", "Settings") { phone.showSettings(true, over: .dictation) },
                 trailing: BarButton("magnifyingglass", "Search") { phone.searchDictations(true) })
        .pageSearch("Search dictations", text: phone.dictationSearch ?? "", isShown: phone.dictationSearch != nil) { phone.searchDictations($0) } edit: { phone.typeSearch($0) }
    }
}
