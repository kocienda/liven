// The pictures the Cast panel shows beside each member's name: a prop drawn by the engine with its params' defaults
// in the scene's style, and a picture member as its image file reads. Each is fitted whole into one small frame,
// clear round it.

import CoreGraphics
import Foundation
import ImageIO
import LivenKit

public enum LibraryPictures {
    /// A picture's size in pixels; the panel shows it at half that in points.
    public static let width = 192, height = 120

    /// A prop standing alone with its params' defaults, on a frame fitted to its shapes, as it stands once its
    /// acts are over. `style` is the style the open scene names; a prop that does not draw in it (a style named
    /// by a path, which only the scene's folder finds) is drawn in the built-in look. Nil where it does not draw.
    public static func prop(_ file: URL, style: String? = nil, styles: URL? = nil) -> CGImage? {
        let named = style.flatMap { try? loadDrawing(prop: file, style: $0, styles: styles) }
        guard let drawing = named ?? (try? loadDrawing(prop: file)) else { return nil }
        return picture(of: drawing, at: drawing.until)
    }

    /// A picture member: its image file as ImageIO reads it, its first image where it holds several. Nil where it
    /// does not read.
    public static func picture(_ file: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return nil }
        return fit(image)
    }

    /// The frame of `drawing` at `t`, fitted.
    static func picture(of drawing: Drawing, at t: Double) -> CGImage? {
        (try? drawing.image(at: t, panels: [])).flatMap(fit)
    }

    /// `image` drawn whole at the middle of a picture's frame, as large as fits, clear round it.
    static func fit(_ image: CGImage) -> CGImage? {
        guard image.width > 0, image.height > 0, let context = context() else { return nil }
        let scale = min(Double(width) / Double(image.width), Double(height) / Double(image.height))
        let w = Double(image.width) * scale, h = Double(image.height) * scale
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (Double(width) - w) / 2, y: (Double(height) - h) / 2, width: w, height: h))
        return context.makeImage()
    }

    private static func context() -> CGContext? {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }
}
