import SwiftUI

/// Corner radii and fixed sizes.
public enum Metrics {
    public static let hairline: CGFloat = 1
    public static let focusLine: CGFloat = 2

    // Corners, from the outside in.
    public static let pageRadius: CGFloat = 18
    public static let cardRadius: CGFloat = 12
    public static let fieldRadius: CGFloat = 10
    public static let controlRadius: CGFloat = 8
    public static let rowRadius: CGFloat = 6
    public static let bubbleTail: CGFloat = 4

    // Controls.
    public static let iconButton: CGFloat = 28
    public static let control: CGFloat = 32
    /// A bar that holds an icon button, `Space.edge` above and below its light.
    public static let iconBar: CGFloat = iconButton + 2 * Space.edge
    public static let largeControl: CGFloat = 36
    public static let bar: CGFloat = 48
    /// A toast in the corner of a window, wide enough for its line on one line beside a button; and how far each one behind
    /// it peeks out.
    public static let toast: CGFloat = 420
    public static let toastPeek: CGFloat = 10
    public static let nameField: CGFloat = 50
    public static let chip: CGFloat = 28
    public static let tag: CGFloat = 26
    public static let tip: CGFloat = 32
    public static let glyph: CGFloat = 17
    public static let brand: CGFloat = 16
    public static let face: CGFloat = 36
    public static let dot: CGFloat = 9
    public static let quoteLine: CGFloat = 2
    public static let settingControl: CGFloat = 190
    /// The most an open dropdown's list takes: wider than its dropdown for a long name, and about eight lines tall.
    public static let dropdownList = CGSize(width: 340, height: 300)
    /// The card of who may write: a name, at most one line under it, and the buttons.
    public static let writerCard: CGFloat = 60
    /// An open search in a page's header: this wide where there is room, and never narrower than the least.
    public static let searchField: CGFloat = 220
    public static let leastSearchField: CGFloat = 140
    /// The least a page's title is cut to in its header: its first few letters.
    public static let leastPageTitle: CGFloat = 60

    /// The least a finger can reliably press, on the iPhone and the iPad.
    public static let touch: CGFloat = 44

    /// A round button: how wide its circle is, how large and heavy its glyph, and the mark drawn where there is no glyph.
    public struct Dot: Sendable, Equatable {
        public let circle: CGFloat
        let glyph: CGFloat
        let weight: Font.Weight
        /// The red dot of the record button.
        let mark: CGFloat

        /// On a page of the Mac: the main one, as the arrow that asks, and one that floats over a list.
        public static let main = Dot(circle: Metrics.iconButton, glyph: 13, weight: .semibold, mark: 10)
        public static let floating = Dot(circle: Metrics.largeControl, glyph: 13, weight: .semibold, mark: 12)
        /// On the keyboard's bar: the microphone, the ✕ and ✓ while it listens, and the mark that opens Puma; a phone
        /// held upright, on its side, and an iPad.
        public static let key = Dot(circle: 42, glyph: 17, weight: .semibold, mark: 14)
        public static let keyWide = Dot(circle: 34, glyph: 14, weight: .semibold, mark: 12)
        public static let keyPad = Dot(circle: 48, glyph: 19, weight: .semibold, mark: 16)
        /// The record button that floats over the list of notes.
        public static let record = Dot(circle: 64, glyph: 24, weight: .semibold, mark: 22)
        /// How far a round button on the iPhone grows with the person's text size, so that it still fits its bar.
        public static let mostGrowth: CGFloat = 1.3
    }

    // Rows.
    public static let rowIcon: CGFloat = 34
    public static let meetingRow: CGFloat = 54
    public static let transcriptBar: CGFloat = 44
    public static let timeColumn: CGFloat = 58

    // The app's own window.
    /// Opens as tall as Settings' tallest page (General) needs, with a line to spare; a taller page grows the window.
    public static let library = CGSize(width: 1_020, height: 720)
    public static let libraryMinimum = CGSize(width: 860, height: 540)
    public static let titleBar: CGFloat = 38
    /// The window's own three buttons: how far in from its side, and how far down their middle is.
    public static let windowButtonsInset: CGFloat = 19
    public static let windowButtonsMiddle: CGFloat = 26
    /// A button in the title bar, small enough that its light keeps `Space.edge` from the window's round corner.
    public static let titleBarButton: CGFloat = 24
    public static let sidebar: CGFloat = 162
    public static let settingsSidebar: CGFloat = 190
    public static let previewColumn: CGFloat = 206
    public static let numbersColumn: CGFloat = 183
    // Insights.
    public static let dayRadius: CGFloat = 3
    public static let gauge: CGFloat = 110
    public static let gaugeLine: CGFloat = 14
    public static let drawingLine: CGFloat = 1.5
    public static let drawing = CGSize(width: 84, height: 60)

    // The window of a meeting.
    public static let meeting = CGSize(width: 500, height: 850)
    public static let meetingMinimum = CGSize(width: 460, height: 520)
    public static let screenMargin: CGFloat = 40
    public static let assignSheet = CGSize(width: 452, height: 680)
    public static let answer: CGFloat = 260
    public static let fade: CGFloat = 22
    public static let stepCard: CGFloat = 120
    public static let stepPicture = CGSize(width: 136, height: 76)
    public static let awayFromEnd: CGFloat = 60
    /// A field that shows the keys of a shortcut, and the sheet of them.
    public static let shortcutField: CGFloat = 240
    public static let shortcutsSheet = CGSize(width: 680, height: 640)

    /// The iPhone and the iPad.
    public enum Phone {
        /// The Puma keyboard is as tall in every state: room for the words over the pill is always kept.
        public static let keyboard: CGFloat = 268
        public static let words: CGFloat = 76
        public static let mic: CGFloat = 76
        public static let key: CGFloat = 46
        public static let keyWidth: CGFloat = 64
        public static let keys: CGFloat = 900
        public static let pill: CGFloat = 56
        public static let pillWidth: CGFloat = 340
        public static let bars: CGFloat = 130
        /// The pill's round buttons: a 44-point target, the least a finger needs.
        public static let dot: CGFloat = 44
        /// A note's line in the list is never shorter than a finger's target.
        public static let row: CGFloat = 44
        /// A note's card in the Notetaker's list, and the calendar's slim rows beside it.
        public static let noteRow: CGFloat = 64
        /// The share of the recording sheet's height, at each end, where its ground thins to the system's glass.
        public static let sheetRim: CGFloat = 0.06
        public static let page: CGFloat = 640
        public static let start: CGFloat = 420
        /// The round tile of a welcome step, and the glyph on it.
        public static let tile: CGFloat = 96
        public static let tileSymbol: CGFloat = 40
        /// The list at the side of the iPad's two columns.
        public static let splitSide: CGFloat = 320
    }

    /// The pill at the side of the screen.
    public enum Side {
        /// The window it stands in: room for the widest and tallest thing beside it.
        public static let window = CGSize(width: 460, height: 300)
        public static let margin: CGFloat = 6
        public static let width: CGFloat = 30
        public static let rest = CGSize(width: 8, height: 40)
        /// Between buttons, between a button and its name, and between the pill and what stands beside it.
        public static let gap: CGFloat = 4
        public static let microphone: CGFloat = 50
        /// Room for the bars and a round button at each end, `Space.edge` from them.
        public static let recording: CGFloat = 104
        public static let noting: CGFloat = 67
        /// A round button in the capsule, `Space.edge` from its sides.
        public static let dot: CGFloat = width - 2 * Space.edge
        public static let radius: CGFloat = 15
        /// The size of a glyph on a button of the pill: as large as keeps `Space.edge` inside a button `width` wide.
        public static let glyph: CGFloat = 11
        /// One line of a name is as tall as its button.
        public static let label = width
        public static let labelInset: CGFloat = 6
        public static let words: CGFloat = 300
        /// What is being said, beside the pill.
        public static let talk = CGSize(width: 340, height: 250)
        // The cards in its place.
        public static let callCard = CGSize(width: 404, height: 76)
        public static let stoppedCard = CGSize(width: 330, height: 78)
        public static let questionCard = CGSize(width: 372, height: 126)
        public static let microphoneCard = CGSize(width: 372, height: 170)
        /// A toast with its line; one with only a title is a `callCard`.
        public static let toastCard = CGSize(width: 404, height: 100)
    }

    /// The black shape that holds the camera.
    public enum Island {
        /// The window the shape moves in: room for its widest and tallest form, and for the drop below it.
        public static let window = CGSize(width: 680, height: 320)
        /// The camera area of a screen without one, so the shape looks the same there.
        public static let notch: CGFloat = 185
        public static let wingHeight: CGFloat = 36
        public static let wing: CGFloat = 62
        public static let wingInset: CGFloat = 8
        /// Where a panel begins: under the camera.
        public static let panelTop: CGFloat = 38
        // The icons: how far apart in the open row, how far from the camera at rest, and how deep the one pointed at sinks.
        public static let iconGap: CGFloat = 50
        public static let iconRest: CGFloat = 101
        public static let iconTop: CGFloat = 33
        public static let iconHeight: CGFloat = 32
        public static let iconRise: CGFloat = 31
        public static let iconDrop: CGFloat = 19
        /// The room of the widest glyph of the row, which keeps `Space.edge` from the border of the shape.
        public static let iconBox = CGSize(width: 24, height: 22)
        /// A round button beside the camera, `Space.edge` from the top of the screen and the bottom of the shape.
        public static let dot: CGFloat = wingHeight - 2 * Space.edge
        public static let stop: CGFloat = 8
        public static let action: CGFloat = 36
        public static let bar: CGFloat = 2.6
        public static let quietBar: CGFloat = 4
        public static let loudBar: CGFloat = 14
        public static let spinner: CGFloat = 15
        public static let spinnerLine: CGFloat = 2
        /// The round cross of a card, with the time left around it.
        public static let close: CGFloat = 28
        public static let timeLeft: CGFloat = 3
        /// How far outside its edge the pointer still counts as on it.
        public static let reach: CGFloat = 4

        /// A form of the shape: how wide, how deep, how gently its sides run out, and how wide the things in it may be.
        public struct Form: Sendable {
            public let width, depth, softness, content: Double
        }

        // Its forms. Those beside the camera count their widths past the camera area.
        /// Deep enough for `Space.edge` under the icons beside the camera.
        public static let rest = Form(width: 73, depth: 36, softness: 6, content: 80)
        /// Deep enough for `Space.edge` under the round buttons beside the camera.
        public static let recording = Form(width: 171, depth: 38, softness: 6, content: 176)
        public static let hint = Form(width: 175, depth: 62, softness: 10, content: 176)
        /// The open row: at least `width` wide, and `choicesPast` past the camera area, with a bump under the icon pointed at.
        /// As wide and deep as keeps `Space.edge` around each icon, wherever the bump is.
        public static let choices = Form(width: 260, depth: 71, softness: 12, content: 300)
        public static let choicesPast: Double = 51
        public static let choicesBump: Double = 30
        /// The words as they are heard: `lineDepth` deeper for each line.
        public static let words = Form(width: 416, depth: 56, softness: 11, content: 404)
        public static let lineDepth: Double = 18
        public static let talk = Form(width: 424, depth: 238, softness: 13, content: 404)
        public static let callCard = Form(width: 416, depth: 100, softness: 11, content: 404)
        public static let stoppedCard = Form(width: 380, depth: 98, softness: 11, content: 360)
        public static let questionCard = Form(width: 392, depth: 152, softness: 12, content: 372)
        public static let microphoneCard = Form(width: 412, depth: 210, softness: 12, content: 372)
        /// A toast: under the notch its cross keeps `Space.edge` from the soft corners only this deep, also with a title alone.
        public static let toastCard = Form(width: 416, depth: 126, softness: 11, content: 404)
    }
}
