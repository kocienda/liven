import AppKit

/// A window silhouette: a flat round rect with a title bar and its three dots, all a window needs to be a window.
/// The `pile` choreography draws its windows with `Window.paint`; a scene can use one as a plain shape.
struct Window: Shape {
    let fill: CGColor
    let radius: Double
    let numeral: String?
    let ink: CGColor

    init(_ t: Table, _ env: Env) throws {
        fill = try env.style.color(try t.string("color") ?? "blue")
        radius = try t.number("radius", or: 30)
        numeral = try t.string("numeral")
        ink = try env.style.color(try t.string("ink") ?? "ink")
    }

    /// The window below its title bar.
    func parts(w: Double, h: Double) -> [String: CGRect] {
        let bar = min(h * 0.12, 66)
        return ["body": CGRect(x: -w / 2, y: -h / 2 + bar, width: w, height: h - bar)]
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let bar = min(f.h * 0.12, 66)
        Window.paint(ctx, w: f.w, h: f.h, radius: radius, bar: bar, fill: fill, shadow: false)
        if let numeral {
            let size = min(f.w, f.h - bar) * 0.5
            let font = NSFont.systemFont(ofSize: size, weight: .black)
            let rounded = font.fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: size) } ?? font
            ctx.saveGState()
            ctx.translateBy(x: 0, y: bar / 2)
            drawWord(ctx, numeral, font: rounded, color: NSColor(cgColor: ink) ?? .black, left: 0, right: 0, size: size)
            ctx.restoreGState()
        }
    }

    /// The window about the origin, clipped to its outline on return (the caller restores the state). `scale` is
    /// how many times its size the frame is drawn, which the shadow is multiplied by.
    static func paint(_ ctx: CGContext, w: Double, h: Double, radius: Double, bar: Double, fill: CGColor, shadow: Bool, scale: Double = 1) {
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        let path = CGPath(roundedRect: rect, cornerWidth: min(radius, w / 2), cornerHeight: min(radius, h / 2), transform: nil)
        ctx.saveGState()
        // A soft shadow so one flat reads apart from the flat under it.
        if shadow { ctx.setShadow(offset: CGSize(width: 0, height: 14 * scale), blur: 36 * scale, color: CGColor(gray: 0, alpha: 0.5)) }
        ctx.addPath(path)
        ctx.setFillColor(fill)
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.17))
        ctx.fill(CGRect(x: rect.minX, y: rect.minY, width: w, height: bar))
        ctx.setFillColor(CGColor(gray: 0, alpha: 0.34))
        let r = bar * 0.19
        for k in 0..<3 {
            ctx.fillEllipse(in: CGRect(x: rect.minX + bar * 0.42 + Double(k) * r * 3.1 - r, y: rect.minY + bar / 2 - r, width: 2 * r, height: 2 * r))
        }
    }
}

/// A round rect, or an ellipse, filled and stroked by the shared paint keys. With none of them it is filled in its
/// `color` and has no stroke, as it always was.
struct Block: Shape, Outlined {
    let paint: Paint
    let radius: Double
    let disc: Bool

    init(_ t: Table, _ env: Env, disc: Bool) throws {
        paint = try Paint(t, env, color: "blue")
        radius = try t.number("radius", or: 24)
        self.disc = disc
    }

    func outline(w: Double, h: Double) -> CGPath {
        let rect = CGRect(x: -w / 2, y: -h / 2, width: w, height: h)
        if disc { return CGPath(ellipseIn: rect, transform: nil) }
        let r = min(radius, w / 2, h / 2)
        return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        if case .color(let fill) = paint.fill {
            // A colour is drawn exactly as it was before a rect or a disc had a stroke, so no frame of one moves.
            let rect = CGRect(x: -f.w / 2, y: -f.h / 2, width: f.w, height: f.h)
            ctx.setFillColor(fill)
            if disc {
                ctx.fillEllipse(in: rect)
            } else {
                let r = min(radius, f.w / 2, f.h / 2)
                ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil))
                ctx.fillPath()
            }
        } else {
            paint.fill(ctx, outline(w: f.w, h: f.h), w: f.w, h: f.h)
        }
        paint.stroke(ctx, outline(w: f.w, h: f.h), w: f.w, h: f.h, drawn: f.drawn)
    }
}

/// An SF Symbol in one flat colour, fitted inside the box.
struct Symbol: Shape {
    let image: CGImage
    let fill: CGColor

    init(_ t: Table, _ env: Env) throws {
        let name = try t.require("name", try t.string("name"))
        let weights: [String: NSFont.Weight] = ["regular": .regular, "medium": .medium, "semibold": .semibold, "bold": .bold, "heavy": .heavy, "black": .black]
        let weightName = try t.string("weight") ?? "bold"
        guard let weight = weights[weightName] else { throw LivenError("a symbol's `weight` is one of \(weights.keys.sorted().joined(separator: ", "))") }
        let config = NSImage.SymbolConfiguration(pointSize: 512, weight: weight)
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) else {
            throw LivenError("no SF Symbol named `\(name)`")
        }
        var rect = CGRect(origin: .zero, size: symbol.size)
        guard let cg = symbol.cgImage(forProposedRect: &rect, context: nil, hints: nil) else { throw LivenError("could not draw the SF Symbol `\(name)`") }
        image = cg
        fill = try env.style.color(try t.string("color") ?? "white")
    }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        let k = min(f.w / Double(image.width), f.h / Double(image.height))
        let w = Double(image.width) * k, h = Double(image.height) * k
        // The symbol is a template: draw it, then keep the colour only where it drew.
        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        ctx.saveGState()
        ctx.translateBy(x: -w / 2, y: h / 2)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        ctx.restoreGState()
        ctx.setBlendMode(.sourceIn)
        ctx.setFillColor(fill)
        ctx.fill(CGRect(x: -w / 2, y: -h / 2, width: w, height: h))
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }
}

/// A word or a numeral in the style's face, its letters as tall as the box.
struct Word: Shape {
    let text: String
    let color: NSColor

    init(_ t: Table, _ env: Env) throws {
        text = try t.require("text", try t.string("text"))
        color = NSColor(cgColor: try env.style.color(try t.string("color") ?? "white")) ?? .white
    }

    var characters: Int? { text.count }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        if let typed = f.typed {
            drawWordStart(ctx, text, shown: typed, font: env.style.type(f.h), color: color, left: 0, right: 0, size: f.h)
        } else {
            drawWord(ctx, text, font: env.style.type(f.h), color: color, left: 0, right: 0, size: f.h)
        }
    }
}

/// A PNG beside the scene file (or anywhere, by an absolute path). One a prop file names is beside the prop:
/// `Props.expand` writes its path out in full before the shape is made.
struct Picture: Shape {
    let image: CGImage

    init(_ t: Table, _ env: Env) throws {
        let path = try t.require("path", try t.string("path"))
        let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : env.folder.appendingPathComponent(path)
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil), let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
            throw LivenError("cannot read the picture \(url.path)")
        }
        image = img
        env.sources.append(url)
    }

    var aspect: Double? { Double(image.height) / Double(image.width) }

    func draw(_ ctx: CGContext, _ f: ShapeFrame, _ env: Env) throws {
        ctx.saveGState()
        ctx.translateBy(x: -f.w / 2, y: f.h / 2)
        ctx.scaleBy(x: 1, y: -1)
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: f.w, height: f.h))
        ctx.restoreGState()
    }
}
