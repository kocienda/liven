// The frame rates the Document pane's Frame Rate pop-up offers: the standard rates of film, PAL and NTSC video, each
// with its title and the number it writes to `fps`, and the file's own rate as one more item when it is none of
// them, so that opening a file never changes its rate.

import Foundation

/// One item of the Frame Rate pop-up.
public struct FrameRate: Equatable, Sendable {
    /// What the pop-up shows: "29.97 fps", or "12.5 fps (this file's)".
    public let title: String
    /// The rate, frames a second.
    public let fps: Double
    /// Whether the rate is the file's own, one of none of the standard rates: choosing it writes nothing.
    public let isFiles: Bool

    public init(title: String, fps: Double, isFiles: Bool) {
        self.title = title
        self.fps = fps
        self.isFiles = isFiles
    }

    /// The number written to `fps`: a whole number for a whole rate, and the three-place decimal for NTSC's.
    public var written: Any {
        fps == fps.rounded() ? Int(fps) as Any : fps as Any
    }
}

public enum FrameRates {
    /// The standard rates, slowest first.
    public static let standard: [FrameRate] = [23.976, 24, 25, 29.97, 30, 50, 59.94, 60].map {
        FrameRate(title: "\(TimeText.seconds($0)) fps", fps: $0, isFiles: false)
    }

    /// 30 fps: what a new scene is made at until Settings says otherwise.
    public static let thirty = standard.first { $0.fps == 30 }!

    /// The items a file at `fps` shows: the standard rates, and the file's own after them when it is none of them.
    public static func items(for fps: Double) -> [FrameRate] {
        guard index(of: fps, in: standard) == nil else { return standard }
        return standard + [FrameRate(title: "\(TimeText.seconds(fps)) fps (this file's)", fps: fps, isFiles: true)]
    }

    /// Which of `items` a file at `fps` shows as chosen.
    public static func chosen(for fps: Double, in items: [FrameRate]) -> Int {
        index(of: fps, in: items) ?? items.count - 1
    }

    /// The item of `items` whose rate is `fps`, read as a file writes it, to the thousandth.
    static func index(of fps: Double, in items: [FrameRate]) -> Int? {
        items.firstIndex { abs($0.fps - fps) < 0.0005 }
    }
}
