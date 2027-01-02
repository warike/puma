import PumaCore
@testable import PumaUI
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The parts the Notetaker's pages are built from: note rows a finger can press, the record button, the calendar's
/// cards, the soft notice, the black bar, and rows that slide open on touch.
@MainActor @Suite struct NotetakerPartsTests {
    private func fit(_ view: some View, width: CGFloat, height: CGFloat = 1_000) -> CGSize {
        let room = CGSize(width: width, height: height)
        #if os(macOS)
        return NSHostingController(rootView: view).sizeThatFits(in: room)
        #else
        return UIHostingController(rootView: view).sizeThatFits(in: room)
        #endif
    }

    @Test func aNoteRowSaysWhatStageItsNoteIsIn() {
        #expect(NoteRow.Stage.saved(time: "16:40").words == "16:40")
        #expect(NoteRow.Stage.recording.words == "Recording")
        #expect(NoteRow.Stage.writing.words == "Writing the summary…")
        #expect(NoteRow.Stage.saved(time: "16:40").symbol == "doc.text")
        #expect(NoteRow.Stage.recording.symbol == "waveform")
        #expect(NoteRow.Stage.writing.symbol == "waveform")
    }

    @Test func aNoteRowIsNeverShorterThanAFingerAndGrowsWithTheText() {
        let row = NoteRow("Pricing page review", stage: .saved(time: "16:40"), isOpen: true) {}
        let usual = fit(row, width: 360).height
        let largest = fit(row.environment(\.dynamicTypeSize, .accessibility5), width: 360).height
        #expect(usual >= Metrics.touch)
        #expect(usual >= Metrics.Phone.noteRow)
        #if os(macOS)
        // The Mac's text has one size.
        #expect(largest == usual)
        #else
        #expect(largest > usual)
        #endif
    }

    @Test func aSmallButtonTakesAFingersRoomOnTouchAndKeepsItsSizeOnTheMac() {
        let size = fit(IconButton("xmark", "Close") {}, width: 300)
        #if os(macOS)
        #expect(size == CGSize(width: Metrics.iconButton, height: Metrics.iconButton))
        #else
        #expect(size.width >= Metrics.touch)
        #expect(size.height >= Metrics.touch)
        #endif
    }

    @Test func theNotetakerStartIsTheRoundRecordButtonOnTouchAndWordsOnTheMac() {
        #expect(NotetakerStart.name(isRecording: false) == "Start Notetaker")
        #expect(NotetakerStart.name(isRecording: true) == "Recording…")
        #if !os(macOS)
        let side = RoundButton.side(.record, 1)
        #expect(fit(NotetakerStart(isRecording: false) {}, width: 300) == CGSize(width: side, height: side))
        #endif
    }

    @Test func aRowSlidesOpenOnlyPastHalfItsActionsAndShutsTheSameWay() {
        // Shut, a drag to the left: open past half of the actions' 100 points.
        #expect(!SlideOpen<EmptyView>.opens(after: -30, width: 100, wasOpen: false))
        #expect(SlideOpen<EmptyView>.opens(after: -60, width: 100, wasOpen: false))
        // Shut, a drag to the right: stays shut.
        #expect(!SlideOpen<EmptyView>.opens(after: 80, width: 100, wasOpen: false))
        // Open, drawn back a little: stays open; past half: shuts.
        #expect(SlideOpen<EmptyView>.opens(after: 20, width: 100, wasOpen: true))
        #expect(!SlideOpen<EmptyView>.opens(after: 60, width: 100, wasOpen: true))
        // It never stands to the right, and never further left than its actions and a little more.
        #expect(SlideOpen<EmptyView>.shift(across: 50, width: 100, isOpen: false) == 0)
        #expect(SlideOpen<EmptyView>.shift(across: -40, width: 100, isOpen: false) == -40)
        #expect(SlideOpen<EmptyView>.shift(across: -300, width: 100, isOpen: false) == -(100 + Space.l))
        #expect(SlideOpen<EmptyView>.shift(across: 0, width: 100, isOpen: true) == -100)
    }

    @Test func theCapsuleStandsUprightOnTheMacAndLiesAsTheBlackBar() {
        #expect(fit(SideCapsule(height: Metrics.Side.recording) { Text(verbatim: "0:46") }, width: 300)
            == CGSize(width: Metrics.Side.width, height: Metrics.Side.recording))
        let lying = fit(SideCapsule(.lying) { Text(verbatim: "0:46") }, width: 300)
        #expect(lying.height == Metrics.Phone.pill)
        #expect(lying.width == 300)
    }

    @Test func aNarrowBlackBarStaysInItsRoomAtThePillsHeight() {
        // The bar is as wide as the screen over the tabs; at 200, narrower than a phone gives it, its 24 bars give way.
        for width: CGFloat in [361, 300, 200] {
            let bar = RecordingBar(name: "New note", time: "0:46", levels: Array(repeating: 0.5, count: 24), open: {}, stop: {})
            #expect(fit(bar, width: width).width <= width)
            #expect(fit(bar, width: width).height == Metrics.Phone.pill)
        }
    }

    @Test func theCalendarCardFoldsToOneSlimRow() {
        let folded = fit(CalendarOffer(isFolded: true, connect: {}, fold: {}), width: 360).height
        let open = fit(CalendarOffer(isFolded: false, connect: {}, fold: {}), width: 360).height
        #expect(folded >= Metrics.touch)
        #expect(folded < open)
        #expect(fit(NothingMore("All set for the day"), width: 360).height >= Metrics.touch)
    }

    @Test func aSoftNoticeThatAsksShowsItsAnswersAndNoCross() {
        let telling = fit(SoftNotice("Only a few words were heard. Keep this note anyway?", title: "Started by mistake?"), width: 360).height
        let asking = fit(SoftNotice("Only a few words were heard. Keep this note anyway?", title: "Started by mistake?") {
            SwiftUI.Button("Keep") {}.buttonStyle(.filled())
        }, width: 360).height
        #expect(asking >= telling + Metrics.control)
    }

    /// "Started by mistake?": Discard, which moves the note to the Trash, is in the colour of what cannot be undone; Keep
    /// stays the main one, and a button turned off stays grey whatever it does.
    @Test func aDestructiveFilledButtonTakesTheAlarmsColour() {
        #expect(FilledButtonStyle.ink(isMain: false, isEnabled: true, role: .destructive) == Palette.alarm)
        #expect(FilledButtonStyle.ink(isMain: false, isEnabled: true, role: nil) == Palette.ink)
        #expect(FilledButtonStyle.ink(isMain: true, isEnabled: true, role: nil) == Palette.onStrong)
        #expect(FilledButtonStyle.ink(isMain: false, isEnabled: false, role: .destructive) == Palette.faint)
    }

    /// The answers of "Started by mistake?" take the notice's whole width, on a phone and on the widest page.
    @Test func theAnswersOfANoticeAreAsWideAsIt() {
        let answers = NoticeAnswers(yes: "Keep", no: "Discard") { _ in }
        #expect(fit(answers, width: 343).width == 343)
        #expect(fit(answers, width: Metrics.Phone.page).width == Metrics.Phone.page)
    }

    @Test func aLongSoftNoticeGrowsInsteadOfBeingCut() {
        let short = fit(SoftNotice("After the meeting, the transcript gets more accurate"), width: 900).height
        let long = fit(SoftNotice("Puma hears the room around you, not the other side of a phone call. Put the phone near the people who talk.",
                                  symbol: "ear", close: {}), width: 300).height
        #expect(short == Metrics.transcriptBar)
        #expect(long > Metrics.transcriptBar)
    }

    /// A dictation shows whole on its card, however long, on the Mac and on touch: never cut to a line or an ellipsis.
    @Test func aLongDictationShowsWholeOnItsCard() {
        var note = Note(kind: .dictation)
        note.text = String(repeating: "Move the design review to Thursday at three and send the new pricing page before lunch. ", count: 6)
        let day = DictationDay(NoteDay.group([note])[0]) { _ in }
        let card = fit(day, width: 360, height: 10_000).height
        let words = fit(Text(note.text).textStyle(.body), width: 360, height: 10_000).height
        #expect(words > 100, "the words themselves take many lines")
        #expect(card >= words)
    }

    #if os(iOS)
    /// On its own page a long title takes a second line, and no more: the note's first words show, not a few of them.
    @Test func aNotesTitleTakesTwoLinesOnThePhone() {
        let words = "Move the design review to Thursday at three and send the new pricing page"
        let height = { (prompt: String) in self.fit(TitleField(prompt, text: "") { _ in }, width: 343).height }
        let one = height("Pricing"), two = height(words), more = height(words + " " + words + " " + words)
        #expect(two > one * 1.5, "a long title stays on one line: \(two) against \(one)")
        #expect(abs(more - two) < 1, "a title takes more than two lines: \(more) against \(two)")
    }

    /// Return ends the title as Done does, and leaves no new line and no space in it; other letters keep typing.
    @Test func returnEndsTheTitle() {
        #expect(TitleField.typed("Supplier call\n") == ("Supplier call", true))
        #expect(TitleField.typed("Supplier\n call") == ("Supplier call", true))
        #expect(TitleField.typed("Supplier ca") == ("Supplier ca", false))
    }

    /// A toast's button on the phone is a finger's target high.
    @Test func aToastsButtonIsAFingersTarget() {
        #expect(ToastStack.actionHeight >= Metrics.touch)
    }

    /// The search field's cursor is Puma's ink, as the tabs are, not the system's blue, in light and in dark.
    @Test func theSearchFieldsCursorIsPumasInk() {
        _ = Text("Dictation").pageSearch("Search dictations", text: "") { _ in }
        let tint = UISearchBar.appearance().tintColor
        for style in [UIUserInterfaceStyle.light, .dark] {
            let traits = UITraitCollection(userInterfaceStyle: style)
            #expect(tint?.resolvedColor(with: traits) == UIColor(Palette.ink).resolvedColor(with: traits), "\(style.rawValue)")
        }
    }
    #endif
}
