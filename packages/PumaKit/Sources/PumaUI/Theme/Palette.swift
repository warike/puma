#if os(macOS)
import AppKit
#else
import UIKit
#endif
import SwiftUI

/// Every colour of the app, in light and in dark. The island is always black, so its colours have one form.
public enum Palette {
    public static let ink = Color(0x1A1A1A, 0xEDECEA)
    public static let soft = Color(0x5C5B57, 0xACABA6)
    public static let faint = Color(0x9A9A97, 0x7C7A77)
    public static let page = Color(0xFCFCFB, 0x1A1A1A)
    public static let side = Color(0xF5F4F1, 0x202020)
    public static let preview = Color(0xFAF9F7, 0x1D1D1D)
    /// Lines and quiet buttons.
    public static let edge = Color(0xEEEBE4, 0x30302F)
    public static let card = Color(0xFFFFFF, 0x202020)
    /// A list that floats over a page: in dark a step lighter than the page, with an edge that shows, as its shadow
    /// shows it in light.
    public static let raised = Color(0xFFFFFF, 0x2B2B2A)
    public static let raisedEdge = Color(0xEEEBE4, 0x4A4946)
    /// The one button that matters, and the text on it.
    public static let strong = Color(0x1A1A1A, 0xFFFFFF)
    public static let onStrong = Color(0xFFFFFF, 0x1A1A1A)
    public static let focus = Color(0x4D4A43, 0xACABA6)
    public static let dashed = Color(0xB3B2AE, 0x55534F)
    public static let warm = Color(0xFCEED8, 0x43351F)
    public static let alarm = Color(0x99331B, 0xE08A72)
    /// The signs of a toast: it went well, or look at this. Danger is `alarm`.
    public static let good = Color(0x2F7D5B, 0x55B685)
    public static let caution = Color(0xA66D26, 0xD9A05B)
    public static let calendar = Color(0x2B6CE0, 0x8FB4F5)
    public static let toggle = Color(0x1F4E45, 0x55B685)
    /// A switch that is on in the system's own Settings, as a picture of them shows it.
    public static let systemSwitch = Color(0x34C759, 0x30D158)
    public static let recording = Color(0x43946C)
    public static let hearing = Color(0x55B685)
    public static let marker = Color(0xFFE08A, 0x7A5F12)

    /// You, and the others in the order they first spoke.
    public static let mine = Color(0x9B70BC, 0xC3A0DF)
    public static let speakers = [
        Color(0xA66D26, 0xD9A05B), Color(0x1F6F5C, 0x6FC3AC), Color(0x99331B, 0xE08A72),
        Color(0x2B4DD0, 0x8FA6F5), Color(0x8A5A00, 0xCDB04A), Color(0xA03070, 0xE08ABF),
    ]
    public static let myBubble = Color(0xF3EAFD, 0x4A3F57)
    public static let theirBubble = Color(0xF5F4F1, 0x2B2B2A)
    public static let face = Color(0xF3D0A8)
    public static let onFace = Color(0x1A1A1A)

    /// A label that floats over a page.
    public static let tip = Color(0x1A1A1A)
    public static let tipEdge = Color(0x30302F)
    public static let onTip = Color(0xFFFFFF)
    public static let scrim = Color(0x000000)

    /// The picture of voices being sorted.
    public static let green = Color(0x1F4E45)
    public static let amber = Color(0xF3AD5A)
    public static let lilac = Color(0xE9D8FC)
    public static let unsorted = Color(0xFFFFFF, 0x55534F)
    public static let white = Color(0xFFFFFF)
    /// Text on `green`.
    public static let onGreenSoft = Color(0xC7D3D0)

    /// The letter keyboard of the iPhone and the iPad: its keys, the edge under each, and the grey of its glass, the
    /// same while it listens.
    public enum Keys {
        public static let letter = Color(0xFFFFFF, 0x6E6D69)
        public static let special = Color(0xCFCCC4, 0x474643)
        public static let edge = Color(0x8F8C84, 0x1A1A1A)
        public static let ground = Color(0xD6D5D1, 0x2A2A29)
        /// The thin line along the top of the keyboard's glass.
        public static let rim = Color(0xC4C2BC, 0x3A3A38)
    }

    public enum Island {
        public static let fill = Color(0x000000)
        public static let line = Color(0x30302F)
        public static let lineLit = Color(0x5B5B59)
        public static let ink = Color(0xFFFFFF)
        public static let soft = Color(0xD2D1CD)
        public static let faint = Color(0xB9B7B2)
        public static let button = Color(0x29292C)
        public static let buttonLit = Color(0x444448)
        public static let bright = Color(0xF2F2F2)
        public static let onBright = Color(0x17171A)
        public static let voice = Color(0x6DF0A9)
        public static let stop = Color(0xFF5D55)
    }
}

#if os(macOS)
extension Color {
    fileprivate init(_ light: Int, _ dark: Int) {
        self.init(nsColor: NSColor(name: nil) { NSColor(hex: $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light) })
    }

    fileprivate init(_ hex: Int) { self.init(nsColor: NSColor(hex: hex)) }
}

extension NSColor {
    fileprivate convenience init(hex: Int) {
        let part = { (shift: Int) in CGFloat(hex >> shift & 255) / 255 }
        self.init(srgbRed: part(16), green: part(8), blue: part(0), alpha: 1)
    }
}
#else
/// The same pairs on the iPhone and the iPad, read in the light or dark the person chose.
extension Color {
    fileprivate init(_ light: Int, _ dark: Int) {
        self.init(uiColor: UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) })
    }

    fileprivate init(_ hex: Int) { self.init(uiColor: UIColor(hex: hex)) }
}

extension UIColor {
    fileprivate convenience init(hex: Int) {
        let part = { (shift: Int) in CGFloat(hex >> shift & 255) / 255 }
        self.init(red: part(16), green: part(8), blue: part(0), alpha: 1)
    }
}
#endif
