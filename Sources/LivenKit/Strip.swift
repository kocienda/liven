import CoreGraphics
import CoreText
import Foundation

/// A strip: a stretch of a drawing's time as one picture, so motion can be looked at the way a still is. `count`
/// frames are drawn evenly from `from` to `to`, both ends included, each with the longer side 360 px, in a grid of
/// up to six columns for a frame that is tall or square and up to three for a wide one, each over a band that says
/// its time, with 8 px gutters on a mid-gray sheet. With `guides`, each frame has its guides over it.
public extension Drawing {
    /// The longer side of each frame in a strip, in pixels.
    static var stripCell: Double { 360 }

    func strip(from: Double, to: Double, count: Int = 8, guides: Bool = false) throws -> CGImage {
        guard (2...24).contains(count) else { throw LivenError("a strip is 2 to 24 frames, not \(count)") }
        guard to > from else { throw LivenError("a strip runs from an earlier time to a later one, not \(from) to \(to)") }
        let long = max(env.width, env.height), short = min(env.width, env.height)
        let scale = Self.stripCell / long
        let other = Int((Self.stripCell * short / long).rounded(.up))
        let cellW = env.width >= env.height ? Int(Self.stripCell) : other
        let cellH = env.width >= env.height ? other : Int(Self.stripCell)
        let columns = min(count, env.width > env.height ? 3 : 6)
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
            let t = from + (to - from) * Double(k) / Double(count - 1)
            let column = k % columns, row = k / columns
            // Core Graphics counts up from the bottom; rows are laid from the top.
            let left = gutter + column * (cellW + gutter)
            let top = sheetH - gutter - row * (cellH + band + gutter)
            let frame = try image(at: t, scale: scale, ground: true, guides: guides)
            let fx = Double(left) + (Double(cellW) - Double(frame.width)) / 2
            let fy = Double(top - cellH) + (Double(cellH) - Double(frame.height)) / 2
            ctx.draw(frame, in: CGRect(x: fx, y: fy, width: Double(frame.width), height: Double(frame.height)))

            let label = NSAttributedString(string: Strip.label(t), attributes: [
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

enum Strip {
    /// A frame's time as the strip writes it under the frame: `1.25 s`, `2 s`.
    static func label(_ t: Double) -> String {
        let hundredths = (t * 100).rounded() / 100
        return "\(Props.written(hundredths)) s"
    }
}
