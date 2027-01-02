import SwiftUI

extension Metrics {
    /// The letter keyboard of iOS 26 with Puma's bar on top: as tall as the system's own, each key as big as its own.
    public enum Keys {
        /// The whole keyboard on an iPhone held upright, on an iPhone on its side, and on an iPad. It keeps this height
        /// while it listens, so nothing under the text moves.
        public static let keyboard: CGFloat = 268
        public static let keyboardWide: CGFloat = 196
        public static let keyboardPad: CGFloat = 344
        /// The bar over the letters: Puma's mark on the left, the microphone on the right. With four rows of keys, each a
        /// key and the room around it, it fills the keyboard.
        public static let bar: CGFloat = 52
        public static let barWide: CGFloat = 36
        public static let barPad: CGFloat = 64
        /// How tall a key is.
        public static let letter: CGFloat = 42
        public static let letterWide: CGFloat = 32
        public static let letterPad: CGFloat = 58
        public static let letterRadius: CGFloat = 9
        /// The round top corners of the keyboard's glass, as iOS 26 draws its own.
        public static let groundRadius: CGFloat = 28
        /// How many keys of the top row the keyboard is wide: the unit every other key is measured in.
        public static let row: Double = 10
        /// How many keys of the top row wide: shift and delete, `123` and return, the two beside the globe, the space.
        public static let shift: Double = 1.5
        public static let wideKey: Double = 2.5
        public static let globe: Double = 1.25
        public static let space: Double = 5

        /// The bars that are heard while the keyboard listens: the middle of what it shows, larger than the island's.
        public static let soundBar: CGFloat = 4
        public static let quietBar: CGFloat = 6
        public static let loudBar: CGFloat = 34
        /// How many of the latest levels show.
        public static let soundBars = 24
    }
}
