@testable import PumaUI
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The parts Settings, the welcome steps and the pages are built from: rows a finger can press, the system's menu with its
/// arrows once, the dots of the steps, the picture of a switch, and the bars a page hides.
@MainActor @Suite struct SettingsPartsTests {
    private func fit(_ view: some View, width: CGFloat, height: CGFloat = 1_000) -> CGSize {
        let room = CGSize(width: width, height: height)
        #if os(macOS)
        return NSHostingController(rootView: view).sizeThatFits(in: room)
        #else
        return UIHostingController(rootView: view).sizeThatFits(in: room)
        #endif
    }

    @Test func aSettingRowIsNeverShorterThanAFingerOnTouchAndGrowsWithTheText() {
        let row = SettingRow("Key feedback", isLast: true) { SettingSwitch("Key feedback", isOn: .constant(true)) }
        let usual = fit(row, width: 360).height
        let largest = fit(row.environment(\.dynamicTypeSize, .accessibility5), width: 360).height
        #if !os(macOS)
        #expect(usual >= Metrics.touch)
        #endif
        #if os(macOS)
        // The Mac's text has one size.
        #expect(largest == usual)
        #else
        #expect(largest > usual)
        let leading = fit(SettingRow("Calendar", about: "Names your notes after the meeting", value: "Allowed", isLast: true) {}, width: 360).height
        #expect(leading >= Metrics.touch)
        #endif
    }

    @Test func theMenuDrawsItsArrowsOnceAndSaysWhatIsChosen() {
        #if !os(macOS)
        // The label draws the up and down arrows; the system must add none of its own.
        #expect(Dropdown<Int>.systemArrows == .hidden)
        #endif
        #expect(SettingValue.Arrow.menu.symbol == "chevron.up.chevron.down")
        #expect(SettingValue.Arrow.next.symbol == "chevron.right")
        #expect(Dropdown<Int>.shown(["5 minutes"], isMany: false) == "5 minutes")
        #expect(Dropdown<Int>.shown(["English", "Spanish"], isMany: true) == "English, Spanish")
        #expect(Dropdown<Int>.shown([], isMany: false) == "Choose…")
        #expect(Dropdown<Int>.shown([], isMany: true) == "None")
    }

    @Test func aGroupOfSettingsStandsOnTheCardWithItsEdgeOnTouch() {
        #if os(macOS)
        #expect(SettingsCard<EmptyView>.ground == .side)
        #else
        #expect(SettingsCard<EmptyView>.ground == .card)
        #expect(Surface.card.line != .clear)
        #endif
    }

    @Test func theDotsMarkTheCurrentPageAndStayWithinThePages() {
        #expect(PageDots.dots(page: 2, of: 4).map(\.isCurrent) == [false, true, false, false])
        #expect(PageDots.dots(page: 1, of: 4).map(\.id) == [1, 2, 3, 4])
        #expect(PageDots.dots(page: 9, of: 3).map(\.isCurrent) == [false, false, true])
        #expect(PageDots.dots(page: 0, of: 3).map(\.isCurrent) == [true, false, false])
        #expect(PageDots.dots(page: 1, of: 0).isEmpty)
    }

    @Test func theSwitchPictureTakesNoTouchAndSaysWhatItShows() {
        #expect(SwitchPicture(place: "Keyboards", title: "Puma").spoken == "Picture of Settings: under Keyboards, Puma is on")
        #expect(fit(SwitchPicture(place: "Puma", title: "Allow Full Access"), width: 360).height > 0)
    }

    @Test func aPageHidesABarOnlyWhenItAsks() {
        #expect(Bars.visibility(isHidden: true) == .hidden)
        #expect(Bars.visibility(isHidden: false) == .automatic)
    }

    @Test func aSheetIsSwipedAwayOnlyWhenItsOwnerCanCloseIt() {
        #expect(SheetLayer<EmptyView>.swipesAway(close: {}))
        #expect(!SheetLayer<EmptyView>.swipesAway(close: nil))
    }

    @Test func aFilledOrCapsuleButtonGrowsWithItsWordsOnTouchAndKeepsItsHeightOnTheMac() {
        // Words that wrap at the largest text in a narrow room: the button must hold them, not keep its usual height.
        let words = "Open the keyboard settings of this phone"
        let filled = SwiftUI.Button(words) {}.buttonStyle(.filled(isMain: true, height: Metrics.bar))
        let capsule = SwiftUI.Button(words) {}.buttonStyle(.capsule())
        for button in [AnyView(filled), AnyView(capsule)] {
            #expect(fit(button, width: 900).height == Metrics.bar)
            let largest = fit(button.environment(\.dynamicTypeSize, .accessibility5), width: 200).height
            #if os(macOS)
            // The Mac's text has one size.
            #expect(largest == Metrics.bar)
            #else
            #expect(largest > Metrics.bar)
            #endif
        }
    }

    @Test func aWelcomeStepFitsANarrowPhoneAtTheLargestText() {
        let step = WelcomeStep(symbol: "keyboard", title: "Add the Puma keyboard", words: "In Settings, open Keyboards and turn on Puma.",
                               button: "Open Settings", page: 2, of: 4, go: {}, skip: {}) { SwitchPicture(place: "Keyboards", title: "Puma") }
        let size = fit(step.environment(\.dynamicTypeSize, .accessibility5), width: 320, height: 640)
        #expect(size.width <= 320)
        #expect(size.height <= 640)
    }

    /// Only that each of the system's parts is made and drawn without trouble: what they look like is shown by the pictures.
    @Test func theSystemsPartsDrawWithoutTrouble() {
        let tabs = PartTabs("Part", selection: .constant(2), parts: [(1, "My thoughts"), (2, "Transcript"), (3, "Summary")])
        #expect(fit(tabs, width: 360).width <= 360)
        #expect(fit(tabs, width: 360).height > 0)
        let items = [PageTabs<Int, Text>.Item(1, "Notetaker", symbol: "waveform"), .init(2, "Dictation", symbol: "mic")]
        #expect(items.map(\.id) == [1, 2])
        #expect(fit(PageTabs(selection: .constant(1), items: items) { Text(verbatim: "Page \($0)") }, width: 360, height: 640).width <= 360)
        #expect(fit(SplitPages { Text(verbatim: "List") } detail: { Text(verbatim: "Note") }, width: 834, height: 640).width <= 834)
    }
}
