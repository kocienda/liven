// How the Cast panel's grid is laid out: the thumbnail size its slider sets, kept in the defaults for every window,
// how many cells of that size fit a row and how wide each is drawn so the row ends flush at the panel's right margin,
// how tall a cell's picture is, and whether a cell is wide enough to show its note under its name.

import Foundation

public enum CastGrid {
    /// The widths a cell may be asked for, in points: the slider's two ends.
    public static let range: ClosedRange<Double> = 64...192
    /// The width a cell is asked for where none was chosen.
    public static let standard: Double = 112
    /// The width under which a cell shows its name alone: a note would be cut to a few letters.
    public static let noteWidth: Double = 88

    /// `size` held to the slider's range.
    public static func held(_ size: Double) -> Double {
        size.isFinite ? min(max(size, range.lowerBound), range.upperBound) : standard
    }

    /// The thumbnail size the panel was last left at, kept in the defaults beside the arrangement, one value for
    /// every window; the standard size where none was chosen.
    public static var thumbnail: Double {
        get { thumbnail(in: .standard) }
        set { setThumbnail(newValue, in: .standard) }
    }

    static let key = "CastThumbnail"

    public static func thumbnail(in defaults: UserDefaults) -> Double {
        defaults.object(forKey: key) == nil ? standard : held(defaults.double(forKey: key))
    }

    public static func setThumbnail(_ size: Double, in defaults: UserDefaults) {
        defaults.set(held(size), forKey: key)
    }

    /// A row of the grid: how many cells it holds and how wide each is.
    public struct Row: Equatable, Sendable {
        public let columns: Int
        public let cell: Double

        public init(columns: Int, cell: Double) {
            self.columns = columns
            self.cell = cell
        }
    }

    /// The row a panel `width` wide holds at a thumbnail size: as many cells of that size as fit between the
    /// margins a gap apart, at least one, each then stretched by a whole number of points so the row ends at the
    /// right margin or within a point of it. A panel narrower than one cell holds one, as wide as there is room for.
    public static func row(width: Double, thumbnail: Double, margin: Double, gap: Double) -> Row {
        let room = max(0, width - 2 * margin)
        let size = held(thumbnail)
        let columns = max(1, Int(((room + gap) / (size + gap)).rounded(.down)))
        let cell = ((room - gap * Double(columns - 1)) / Double(columns)).rounded(.down)
        return Row(columns: columns, cell: max(cell, 1))
    }

    /// The height of the picture in a cell `cell` wide: 8 to 5, to the whole point.
    public static func pictureHeight(cell: Double) -> Double {
        (cell * 5 / 8).rounded()
    }

    /// Whether a cell at this thumbnail size shows its note under its name. The size chosen decides, not the
    /// stretched width, so every cell of a panel agrees as the panel is dragged.
    public static func showsNote(thumbnail: Double) -> Bool {
        held(thumbnail) >= noteWidth
    }
}
