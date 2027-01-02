import Foundation

/// A key of the Puma keyboard: one that types itself, or one that does something.
public enum Key: Hashable, Sendable {
    /// A letter, a figure, a symbol, or `.com`: it types what it shows.
    case text(String)
    case shift, delete, space, newLine
    /// `123` and `ABC`: letters for figures and back.
    case flip
    /// The next keyboard, where iOS draws no globe of its own.
    case globe
}

/// A key and how many keys of the top row it is as wide as.
public struct KeyPlace: Equatable, Sendable {
    public let key: Key
    public let units: Double

    public init(_ key: Key, _ units: Double = 1) {
        self.key = key
        self.units = units
    }
}

/// A row of keys: how far in it starts, in keys of the top row, and its keys.
public struct KeyLine: Equatable, Sendable {
    public let inset: Double
    public let keys: [KeyPlace]

    public init(inset: Double = 0, _ keys: [KeyPlace]) {
        self.inset = inset
        self.keys = keys
    }

    /// Where each key starts and how wide its place is, from the left of a row `width` wide. Each key gets its whole
    /// place; it draws itself inside it, so the room between two keys still counts as a press.
    public func places(in width: Double) -> [(x: Double, width: Double)] {
        let pitch = width / KeyLayout.row
        var x = inset * pitch
        return keys.map { place in
            defer { x += place.units * pitch }
            return (x, place.units * pitch)
        }
    }
}

/// A key and its place on the keyboard, in points from its top left: where it is drawn, and where a touch finds it.
public struct KeySpot: Identifiable, Equatable, Sendable {
    /// Its row and its place in the row: the same key keeps it while the keys show another plane.
    public let id: Int
    public let key: Key
    public let frame: Frame

    /// Where a key stands, without the geometry of a framework of screens.
    public struct Frame: Equatable, Sendable {
        public let x, y, width, height: Double

        public init(x: Double, y: Double, width: Double, height: Double) {
            self.x = x
            self.y = y
            self.width = width
            self.height = height
        }

        /// How far a point is from it, squared: 0 inside.
        func distance(x pointX: Double, y pointY: Double) -> Double {
            let dx = max(x - pointX, 0, pointX - x - width), dy = max(y - pointY, 0, pointY - y - height)
            return dx * dx + dy * dy
        }
    }

    public init(id: Int, key: Key, frame: Frame) {
        self.id = id
        self.key = key
        self.frame = frame
    }
}

/// Which keys stand where, as on the system's keyboard of iOS 26: ten keys wide, four rows, the last one as the field
/// asks. The one place the rows are made, for the keys that draw them and the touches that find them.
public enum KeyLayout {
    /// How many keys of the top row the keyboard is wide: the unit every other key is measured in.
    public static let row: Double = 10
    /// How many keys of the top row wide: shift and delete, `123` and return, the two beside the globe, the space.
    public static let shift: Double = 1.5
    public static let wideKey: Double = 2.5
    public static let globe: Double = 1.25
    public static let space: Double = 5

    /// How far a row of `keys` keys starts, so that it stands in the middle.
    public static func inset(keys: Int) -> Double { max(0, row - Double(keys)) / 2 }

    /// The rows for `plane` in a field of `kind`; `showsGlobe`: iOS draws no globe under the keyboard, so it has one.
    public static func lines(_ plane: KeyPlane, kind: Field.Kind, showsGlobe: Bool) -> [KeyLine] {
        switch kind {
        case .digits, .decimal: return digits(decimal: kind == .decimal, showsGlobe: showsGlobe)
        case .letters, .figures, .email, .web, .search:
            let rows = plane.rows, third = rows[2]
            let between = (row - 2 * shift) / Double(third.count)
            return [
                line(rows[0]),
                line(rows[1]),
                KeyLine([KeyPlace(.shift, shift)] + third.map { KeyPlace(.text($0), between) } + [KeyPlace(.delete, shift)]),
                KeyLine(bottom(kind, showsGlobe: showsGlobe)),
            ]
        }
    }

    private static func line(_ keys: [String]) -> KeyLine { KeyLine(inset: inset(keys: keys.count), keys.map { KeyPlace(.text($0)) }) }

    /// `123`, the globe where it shows, what the field needs around the space, and return: ten keys wide.
    private static func bottom(_ kind: Field.Kind, showsGlobe: Bool) -> [KeyPlace] {
        let start = showsGlobe ? [KeyPlace(.flip, globe), KeyPlace(.globe, globe)] : [KeyPlace(.flip, wideKey)]
        let middle: [KeyPlace] = switch kind {
        case .email: [KeyPlace(.space, space - 2), KeyPlace(.text("@")), KeyPlace(.text("."))]
        case .web: [KeyPlace(.text("."), 1.5), KeyPlace(.text("/"), 1.5), KeyPlace(.text(".com"), 2)]
        case .search: [KeyPlace(.space, space - 1), KeyPlace(.text("."))]
        case .letters, .figures, .digits, .decimal: [KeyPlace(.space, space)]
        }
        return start + middle + [KeyPlace(.newLine, wideKey)]
    }

    /// The pad of digits: three in a row, and 0 with delete under them, beside the decimal point where the field wants
    /// one. Where iOS draws no globe, the globe stands at the bottom left, so a number field can go to another keyboard.
    private static func digits(decimal: Bool, showsGlobe: Bool) -> [KeyLine] {
        let third = row / 3
        let lines = ["123", "456", "789"].map { figures in KeyLine(figures.map { KeyPlace(.text(String($0)), third) }) }
        let zero = [KeyPlace(.text("0"), third), KeyPlace(.delete, third)]
        let last = switch (decimal, showsGlobe) {
        case (true, true): KeyLine([KeyPlace(.globe, third / 2), KeyPlace(.text("."), third / 2)] + zero)
        case (true, false): KeyLine([KeyPlace(.text("."), third)] + zero)
        case (false, true): KeyLine([KeyPlace(.globe, third)] + zero)
        case (false, false): KeyLine(inset: third, zero)
        }
        return lines + [last]
    }

    /// The key a touch at `point` presses: the one under it, or else the nearest, so a touch between keys or beside the
    /// edge keys still types, as on the system's keyboard. `spots`: each key's place, row by row, read where they are.
    public static func nearest(x: Double, y: Double, in spots: [KeySpot]) -> Key? {
        spots.min { $0.frame.distance(x: x, y: y) < $1.frame.distance(x: x, y: y) }?.key
    }

    /// Each key's place in a keyboard `width` wide whose rows are `rowHeight` tall, row by row from the top: worked out
    /// once for a width and a plane, and read at every move of a finger.
    public static func spots(_ lines: [KeyLine], width: Double, rowHeight: Double) -> [KeySpot] {
        let perRow = (lines.map(\.keys.count).max() ?? 0) + 1
        return lines.enumerated().flatMap { index, line in
            zip(line.keys, line.places(in: width)).enumerated().map { column, pair in
                KeySpot(id: index * perRow + column, key: pair.0.key,
                        frame: KeySpot.Frame(x: pair.1.x, y: Double(index) * rowHeight, width: pair.1.width, height: rowHeight))
            }
        }
    }
}
