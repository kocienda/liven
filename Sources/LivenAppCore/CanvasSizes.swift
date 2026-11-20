// The canvas sizes the app offers: the standard video sizes, and beside each its half width, so two scenes of the
// half size stand side by side in the full one with nothing to trim. And the text the two commands that choose a
// size write: File ▸ New's scene, and Format ▸ Canvas Size's change to an open one.

import Foundation
import LivenKit

/// One size from the table: its name, whether it is the half width of that name's size, and its pixels.
public struct CanvasSize: Equatable {
    public let name: String
    public let half: Bool
    public let width: Int, height: Int

    /// As the menus show it: "HD · 1920 × 1080", "HD, half width · 960 × 1080".
    public var label: String { "\(name)\(half ? ", half width" : "") · \(width) × \(height)" }
}

public enum CanvasSizes {
    /// Each standard size, followed by its half width.
    public static let all: [CanvasSize] = [
        ("4K UHD", 3840, 2160), ("HD", 1920, 1080), ("720p", 1280, 720),
        ("Vertical 4K", 2160, 3840), ("Vertical HD", 1080, 1920), ("Square", 1080, 1080),
    ].flatMap { name, w, h in
        [CanvasSize(name: name, half: false, width: w, height: h), CanvasSize(name: name, half: true, width: w / 2, height: h)]
    }

    /// What a new scene starts at when nothing else was chosen: the engine's own default, vertical HD.
    public static let standard = all.first { $0.width == 1080 && $0.height == 1920 }!

    /// The most pixels a side may have: what a frame can be drawn at.
    public static let largest = 16384

    /// The size of the table these pixels are, or nil for a custom size.
    public static func named(width: Int, height: Int) -> CanvasSize? {
        all.first { $0.width == width && $0.height == height }
    }

    /// Why a width and height are not a canvas, or nil when they are.
    public static func refusal(width: Int, height: Int) -> String? {
        for (side, n) in [("width", width), ("height", height)] where n < 1 || n > largest {
            return "The \(side) is a whole number of pixels from 1 to \(largest)."
        }
        return nil
    }
}

public enum SceneText {
    /// File ▸ New's scene: its size and rate and nothing else, which the engine draws as its ground alone.
    public static func new(width: Int, height: Int) -> String {
        "size = [\(width), \(height)]\nfps = 30\n"
    }

    /// Format ▸ Canvas Size: `size` set to the new pixels, or added where the file relied on the default. The
    /// shapes are not moved: their places are frame pixels, which a new frame does not change.
    public static func setSize(_ file: inout SceneFile, width: Int, height: Int) throws {
        try file.set([width, height], at: "size")
    }
}
