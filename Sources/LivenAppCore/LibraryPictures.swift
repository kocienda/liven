// The pictures the library panel shows beside each name, every one drawn by the engine: a prop with its params'
// defaults in the scene's style, a style as its ground with its palette's colours, a template as its `poster` still
// where it names one and otherwise its last frame. Each is fitted whole into one small frame, clear round it.

import CoreGraphics
import Foundation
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

    /// A style: its ground as the engine draws it, with a dot of each of its palette's colours along the bottom,
    /// in the palette's order, as many as fit. `name` is looked up in `styles`, and is the built-in look where
    /// nothing there has the name `tug`.
    public static func style(named name: String, styles: URL?) -> CGImage? {
        let quoted = name.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        let text = SceneText.new(width: width, height: height) + "\n[style]\nname = \"\(quoted)\"\n"
        let at = (styles ?? FileManager.default.temporaryDirectory).appendingPathComponent("style-picture.toml")
        guard let drawing = try? loadDrawing(text: text, at: at, styles: styles, lenient: true),
              let ground = try? drawing.image(at: 0, panels: []),
              let context = context() else { return nil }
        context.draw(ground, in: CGRect(x: 0, y: 0, width: width, height: height))
        let rows = Styling.palette(of: drawing.env.style)
        let dot = 12.0, gap = 3.0
        let shown = rows.prefix(Int((Double(width) - 2 * gap + gap) / (dot + gap)))
        var x = (Double(width) - Double(shown.count) * dot - Double(max(shown.count - 1, 0)) * gap) / 2
        for row in shown {
            let circle = CGRect(x: x, y: 10, width: dot, height: dot)
            context.setFillColor(rgb(row.hex))
            context.fillEllipse(in: circle)
            context.setStrokeColor(CGColor(gray: 0, alpha: 0.35))
            context.setLineWidth(0.5)
            context.strokeEllipse(in: circle)
            x += dot + gap
        }
        return context.makeImage()
    }

    /// A template of the library: its still named `poster` where it has one, else its last frame, drawn with the
    /// library's styles and the library's `props/` as its props folder.
    public static func template(_ file: URL, library: Library) -> CGImage? {
        guard let drawing = try? loadDrawing(scene: file, styles: library.folder(.styles), props: library.folder(.props), lenient: true) else { return nil }
        let poster = Exporting.stills(of: drawing).first { $0.name == "poster" }
        return picture(of: drawing, at: poster?.time ?? drawing.until)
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
