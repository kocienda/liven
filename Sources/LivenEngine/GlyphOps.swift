import AppKit
import CoreText

/// One glyph of a set line: the run's font, the glyph, and where it stands, a transform from the glyph's own
/// space, y up about its origin on the baseline, into the line's, which is top-down.
package struct PlacedGlyph {
    package let font: CTFont
    package let glyph: CGGlyph
    package let place: CGAffineTransform

    package init(font: CTFont, glyph: CGGlyph, place: CGAffineTransform) {
        self.font = font
        self.glyph = glyph
        self.place = place
    }
}

/// The outlines of `glyphs` as one path, each where its place puts it; a glyph with no contours, a space or a
/// color glyph, adds nothing.
package func glyphOutline(_ glyphs: [PlacedGlyph]) -> CGPath {
    let whole = CGMutablePath()
    for g in glyphs {
        var place = g.place
        if let path = CTFontCreatePathForGlyph(g.font, g.glyph, &place), !path.isEmpty { whole.addPath(path) }
    }
    return whole
}

/// A picture for each of `glyphs` that Core Text draws in color and that has no outline, an emoji, where its
/// place puts it: what a line of type shows of it and its outlines do not.
package func colorGlyphOps(_ glyphs: [PlacedGlyph]) -> [PaintOp] {
    glyphs.compactMap { g in
        guard ColorGlyphs.isColor(g.font) else { return nil }
        if let path = CTFontCreatePathForGlyph(g.font, g.glyph, nil), !path.isEmpty { return nil }
        guard let picture = ColorGlyphs.picture(g.font, g.glyph) else { return nil }
        let size = Double(CTFontGetSize(g.font))
        let box = CGRect(x: picture.box.minX * size, y: picture.box.minY * size, width: picture.box.width * size, height: picture.box.height * size)
        return .image(picture.image, in: box.applying(g.place), tint: nil, opacity: 1)
    }
}

/// The glyphs Core Text draws in color, each drawn once as a picture: by its font, the glyph and the font's size
/// rounded up to a power of two. This is the one place Core Graphics rasterizes under the GPU painter.
package enum ColorGlyphs {
    package struct Picture {
        package let image: CGImage
        /// What the picture holds of the glyph's own space, y up about its origin on the baseline, for a font
        /// of size 1.
        package let box: CGRect
    }

    private struct Key: Hashable {
        var font: String
        var glyph: CGGlyph
        var size: Int
    }

    private static let lock = NSLock()
    /// Nil for a glyph that draws nothing.
    private static var kept: [Key: Picture?] = [:]

    /// The largest size a glyph is drawn at; a larger one is this picture enlarged.
    package static let most = 1024

    package static func isColor(_ font: CTFont) -> Bool {
        CTFontGetSymbolicTraits(font).contains(.traitColorGlyphs)
    }

    package static func picture(_ font: CTFont, _ glyph: CGGlyph) -> Picture? {
        let size = Double(CTFontGetSize(font))
        guard size > 0, size.isFinite else { return nil }
        var bucket = 16
        while Double(bucket) < size, bucket < most { bucket *= 2 }
        let key = Key(font: CTFontCopyPostScriptName(font) as String, glyph: glyph, size: bucket)
        lock.lock()
        defer { lock.unlock() }
        if let known = kept[key] { return known }
        let made = draw(CTFontCreateCopyWithAttributes(font, CGFloat(bucket), nil, nil), glyph, bucket: Double(bucket))
        kept[key] = made
        return made
    }

    private static func draw(_ font: CTFont, _ glyph: CGGlyph, bucket: Double) -> Picture? {
        var glyph = glyph
        var bounds = CGRect.zero
        CTFontGetBoundingRectsForGlyphs(font, .default, &glyph, &bounds, 1)
        guard !bounds.isNull, !bounds.isInfinite, bounds.width > 0, bounds.height > 0 else { return nil }
        // Whole pixels, with one clear about the glyph.
        let box = bounds.integral.insetBy(dx: -1, dy: -1)
        let w = Int(box.width), h = Int(box.height)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.translateBy(x: -box.minX, y: -box.minY)
        var at = CGPoint.zero
        CTFontDrawGlyphs(font, &glyph, &at, 1, ctx)
        guard let image = ctx.makeImage() else { return nil }
        return Picture(image: image, box: CGRect(x: box.minX / bucket, y: box.minY / bucket, width: box.width / bucket, height: box.height / bucket))
    }
}
