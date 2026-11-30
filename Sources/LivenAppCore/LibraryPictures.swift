// The pictures the Cast panel shows beside each member's name: a cast member drawn by the engine with its params' defaults
// in the scene's style, a picture member as its image file reads, and a font member as its face's name set in that
// face. Each is fitted whole into one frame, clear round it: the size asked for, in pixels, or else the standard
// 192 by 120, which the prompt's completion and its attachments draw at.

import AppKit
import CoreGraphics
import Foundation
import ImageIO
import LivenKit

public enum LibraryPictures {
    /// The standard picture's size in pixels, which a caller that asks for no size is given.
    public static let width = 192, height = 120

    /// A picture's size in pixels. Every picture is 8 wide to 5 tall.
    public struct Size: Hashable, Sendable {
        public let width: Int, height: Int

        /// The standard picture's, 192 by 120.
        public static let standard = Size(width: LibraryPictures.width, height: LibraryPictures.height)

        /// The size of a picture `width` px wide, held to at least 8 px.
        public init(width: Int) {
            self.width = max(8, width)
            self.height = max(5, Int((Double(self.width) * 5 / 8).rounded()))
        }

        /// The size a picture shown `points` wide is drawn at on a screen of `scale` pixels a point.
        public init(points: Double, scale: Double) {
            self.init(width: Int((points * max(scale, 1)).rounded()))
        }

        private init(width: Int, height: Int) {
            self.width = width
            self.height = height
        }
    }

    /// A cast member standing alone with its params' defaults, on a frame fitted to its shapes, as it stands once its
    /// acts are over. `style` is the style the open scene names; a cast member that does not draw in it (a style named
    /// by a path, which only the scene's folder finds) is drawn in the built-in look. Nil where it does not draw.
    public static func castMember(_ file: URL, style: String? = nil, styles: URL? = nil, behaviors: URL? = nil, bingo: URL? = nil, size: Size = .standard) -> CGImage? {
        let named = style.flatMap { try? loadDrawing(castMember: file, style: $0, styles: styles, behaviors: behaviors, bingo: bingo) }
        guard let drawing = named ?? (try? loadDrawing(castMember: file, behaviors: behaviors, bingo: bingo)) else { return nil }
        return picture(of: drawing, at: drawing.until, size: size)
    }

    /// A picture member: its image file as ImageIO reads it, its first image where it holds several. Nil where it
    /// does not read.
    public static func picture(_ file: URL, size: Size = .standard) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(file as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return nil }
        return fit(image, size: size)
    }

    /// A font member: the name of its file's first face, set in that face in `ink`, as large as fits the frame with
    /// a margin. Nil where the file holds no face.
    public static func font(_ file: URL, ink: CGColor = CGColor(gray: 0.56, alpha: 1), size: Size = .standard) -> CGImage? {
        guard let face = FontCatalog.faces(in: file).first else { return nil }
        return name(of: face, ink: ink, size: size)
    }

    /// A face's readable name set in the face itself, fitted; or `words` in its place, where the whole name would
    /// be too small to read.
    public static func name(of face: FontCatalog.Face, words: String? = nil, ink: CGColor = CGColor(gray: 0.56, alpha: 1), size frame: Size = .standard) -> CGImage? {
        guard let context = context(frame) else { return nil }
        let width = frame.width, height = frame.height
        let size = 48.0
        let font = face.font(size)
        let color = NSColor(cgColor: ink) ?? .gray
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: words ?? face.display, attributes: [.font: font, .foregroundColor: color]))
        let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        guard bounds.width > 0, bounds.height > 0 else { return nil }
        // The margin keeps its share of the frame at every size.
        let margin = 10.0 * Double(width) / Double(LibraryPictures.width)
        let scale = min((Double(width) - 2 * margin) / bounds.width, (Double(height) - 2 * margin) / bounds.height)
        context.translateBy(x: Double(width) / 2, y: Double(height) / 2)
        context.scaleBy(x: scale, y: scale)
        context.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
        CTLineDraw(line, context)
        return context.makeImage()
    }

    /// The frame of `drawing` at `t`, fitted.
    static func picture(of drawing: Drawing, at t: Double, size: Size = .standard) -> CGImage? {
        (try? drawing.image(at: t, panels: [])).flatMap { fit($0, size: size) }
    }

    /// `image` drawn whole at the middle of a picture's frame, as large as fits, clear round it.
    static func fit(_ image: CGImage, size: Size = .standard) -> CGImage? {
        guard image.width > 0, image.height > 0, let context = context(size) else { return nil }
        let width = size.width, height = size.height
        let scale = min(Double(width) / Double(image.width), Double(height) / Double(image.height))
        let w = Double(image.width) * scale, h = Double(image.height) * scale
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (Double(width) - w) / 2, y: (Double(height) - h) / 2, width: w, height: h))
        return context.makeImage()
    }

    private static func context(_ size: Size) -> CGContext? {
        CGContext(data: nil, width: size.width, height: size.height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    }
}
