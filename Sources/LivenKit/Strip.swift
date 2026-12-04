import CoreGraphics
import CoreText
import Foundation

/// A strip: a stretch of a drawing's time as one picture, so motion can be looked at the way a still is. `count`
/// frames are drawn evenly from `from` to `to`, both ends included, each with the longer side 360 px, in a grid of
/// up to six columns for a frame that is tall or square and up to three for a wide one, each over a band that says
/// its time, with 8 px gutters on a mid-gray sheet. With `guides`, each frame has its guides over it.
public extension Drawing {
    /// The longer side of each frame in a strip, in pixels.
    static var stripCell: Double { StripSheet.side }

    func strip(from: Double, to: Double, count: Int = 8, guides: Bool = false) throws -> CGImage {
        guard (2...24).contains(count) else { throw LivenError("a strip is 2 to 24 frames, not \(count)") }
        guard to > from else { throw LivenError("a strip runs from an earlier time to a later one, not \(from) to \(to)") }
        let times = (0..<count).map { k in from + (to - from) * Double(k) / Double(count - 1) }
        return try StripSheet.draw(width: env.width, height: env.height, times: times) { k, scale in
            try image(at: times[k], scale: scale, ground: true, guides: guides)
        }
    }
}

/// The sheet a strip is laid out on, shared by a drawing's strip and by anything else that shows frames of a stretch
/// of time with their times: one cell a frame, each with the longer side `side`, in a grid of up to six
/// columns for a frame that is tall or square and up to three for a wide one, each over a band that says its time,
/// with 8 px gutters on a mid-gray sheet.
public enum StripSheet {
    /// The longer side of each frame on a sheet, in pixels.
    public static let side: Double = 360

    /// The size of one cell for frames `width` × `height`, and the scale a frame is drawn at to fill it.
    public static func cell(width: Double, height: Double) -> (width: Int, height: Int, scale: Double) {
        let long = max(width, height), short = min(width, height)
        let scale = side / long
        let other = Int((side * short / long).rounded(.up))
        let cellW = width >= height ? Int(side) : other
        let cellH = width >= height ? other : Int(side)
        return (cellW, cellH, scale)
    }

    /// A sheet of `times.count` frames, at least one, of a picture `width` × `height`. `frame(k, scale)` gives the
    /// frame at `times[k]` drawn at `scale`, which is centered in its cell at its own size, and its time is written
    /// under it.
    public static func draw(width: Double, height: Double, times: [Double], frame: (Int, Double) throws -> CGImage) throws -> CGImage {
        try draw(width: width, height: height, labels: times.map(Strip.label), frame: frame)
    }

    /// A sheet of `labels.count` pictures, at least one, of a picture `width` × `height`, each with its label written
    /// under it: a strip's times, or the names of a movie's stills. `frame(k, scale)` gives picture `k` drawn at
    /// `scale`, which is centered in its cell at its own size.
    public static func draw(width: Double, height: Double, labels: [String], frame: (Int, Double) throws -> CGImage) throws -> CGImage {
        let count = labels.count
        guard count > 0 else { throw LivenError("a strip needs at least one frame") }
        let (cellW, cellH, scale) = cell(width: width, height: height)
        let columns = min(count, width > height ? 3 : 6)
        let rows = (count + columns - 1) / columns
        let gutter = 8, band = 24
        let sheetW = columns * cellW + (columns + 1) * gutter
        let sheetH = rows * (cellH + band) + (rows + 1) * gutter

        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: sheetW, height: sheetH, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw LivenError("could not make a \(sheetW) × \(sheetH) strip")
        }
        ctx.setFillColor(CGColor(srgbRed: 0.5, green: 0.5, blue: 0.5, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: sheetW, height: sheetH))
        // Labels are content, drawn into the picture, so they are set in the built-in Plex Sans, not the Mac's UI face.
        let font = FontCatalog.builtIn(postScript: "IBMPlexSans")?.font(13) as CTFont? ?? FontCatalog.fallback(13) as CTFont
        let ink = CGColor(srgbRed: 0.08, green: 0.08, blue: 0.08, alpha: 1)

        for k in 0..<count {
            let column = k % columns, row = k / columns
            // Core Graphics counts up from the bottom; rows are laid from the top.
            let left = gutter + column * (cellW + gutter)
            let top = sheetH - gutter - row * (cellH + band + gutter)
            let picture = try frame(k, scale)
            let fx = Double(left) + (Double(cellW) - Double(picture.width)) / 2
            let fy = Double(top - cellH) + (Double(cellH) - Double(picture.height)) / 2
            ctx.draw(picture, in: CGRect(x: fx, y: fy, width: Double(picture.width), height: Double(picture.height)))

            let label = NSAttributedString(string: labels[k], attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink,
            ])
            let line = CTLineCreateWithAttributedString(label)
            let width = CTLineGetTypographicBounds(line, nil, nil, nil)
            ctx.textPosition = CGPoint(x: Double(left) + (Double(cellW) - width) / 2, y: Double(top - cellH - band) + 7)
            CTLineDraw(line, ctx)
        }
        guard let sheet = ctx.makeImage() else { throw LivenError("could not make the strip") }
        return sheet
    }
}

public enum Strip {
    /// A frame's time as the strip writes it under the frame: `1.25 s`, `2 s`.
    public static func label(_ t: Double) -> String {
        let hundredths = (t * 100).rounded() / 100
        return "\(CastMembers.written(hundredths)) s"
    }
}
