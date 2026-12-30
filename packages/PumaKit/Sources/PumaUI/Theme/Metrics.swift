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
    public static let largeControl: CGFloat = 36
    public static let bar: CGFloat = 48
    public static let nameField: CGFloat = 50
    public static let chip: CGFloat = 28
    public static let tag: CGFloat = 26
    public static let tip: CGFloat = 32
    public static let glyph: CGFloat = 17
    public static let face: CGFloat = 36
    public static let dot: CGFloat = 9
    public static let quoteLine: CGFloat = 2
    public static let settingControl: CGFloat = 190
    public static let searchField: CGFloat = 220

    // Rows.
    public static let rowIcon: CGFloat = 34
    public static let meetingRow: CGFloat = 54
    public static let transcriptBar: CGFloat = 44
    public static let timeColumn: CGFloat = 58

    // The app's own window.
    public static let library = CGSize(width: 1_020, height: 650)
    public static let libraryMinimum = CGSize(width: 860, height: 540)
    public static let titleBar: CGFloat = 38
    public static let sidebar: CGFloat = 162
    public static let settingsSidebar: CGFloat = 190
    public static let previewColumn: CGFloat = 206
    public static let numbersColumn: CGFloat = 183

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

    /// The pill at the side of the screen.
    public enum Side {
        /// The window it stands in: room for the widest and tallest thing beside it.
        public static let window = CGSize(width: 460, height: 300)
        public static let margin: CGFloat = 6
        public static let width: CGFloat = 30
        public static let rest = CGSize(width: 8, height: 40)
        public static let gap: CGFloat = 2
        public static let microphone: CGFloat = 50
        public static let recording: CGFloat = 102
        public static let noting: CGFloat = 67
        public static let dot: CGFloat = 19
        public static let radius: CGFloat = 15
        public static let label: CGFloat = 34
        public static let words: CGFloat = 300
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
        public static let dot: CGFloat = 23
        public static let stop: CGFloat = 8
        public static let action: CGFloat = 36
        public static let bar: CGFloat = 2.6
        public static let quietBar: CGFloat = 4
        public static let loudBar: CGFloat = 14
        public static let spinner: CGFloat = 15
        public static let spinnerLine: CGFloat = 2
        public static let timeLeft: CGFloat = 3
        /// How far outside its edge the pointer still counts as on it.
        public static let reach: CGFloat = 4
    }
}
