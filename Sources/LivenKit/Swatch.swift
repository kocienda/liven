import Foundation
import ImageIO

/// The swatch stage, `liven swatch`: a material drawn as a flat swatch of a known size in millimeters under the stage's
/// own studio light, once at each stop of the `real` dial asked, and beside them, given one, a picture set at the same
/// scale, so a material is judged against a photograph of the real thing.
///
/// The stage is a small movie made in memory: a lit slab a member of its own writes at `density` px a millimeter, its
/// face toward an orthographic camera, used once a stop with that stop's `real`, under a sized light, a fill, a
/// surround of panels, a light from the ground and the tone curve, on a light gray ground. The picture is read from
/// the path given and copied nowhere: the movie names it where it is.
public struct Swatch {
    /// The material drawn: a name the style or `scene` gives.
    public var material: String
    /// The swatch's width and height in millimeters.
    public var width: Double = 100, height: Double = 100
    /// Px a millimeter the swatch is drawn at.
    public var density: Double = 4
    /// The stops of the `real` dial a swatch is drawn at, left to right.
    public var reals: [Double] = [0, 0.3, 1]
    /// A picture set beside the swatches, read where it is.
    public var picture: URL?
    /// How many millimeters across the picture shows; the swatch's width where nil.
    public var pictureWidth: Double?
    /// A movie whose `[material.<name>]` tables are laid in, for a material written there rather than in a style.
    public var scene: URL?
    /// The style whose materials, colors and type the stage reads: where nil, the style `scene` names, else Neomod.
    public var style: String?

    /// The stage's room round its swatches, in px of the sheet.
    static let margin = 40.0, gap = 40.0, head = 64.0, foot = 56.0, type = 22.0
    /// How thick the swatch's slab is, in millimeters: thin enough to read as a flat sample.
    static let thickness = 3.0
    /// The stage's ground and type.
    static let ground = "#d8d8d5", ink = "#2c2c2a"
    /// The stage's own studio light: a source 25 degrees wide from the upper left and front, a soft fill from the
    /// right, the light gray ground returning a quarter, two softboxes and a ceiling panel for a polished surface to
    /// show, and the tone curve's whole shoulder so a highlight rolls into white.
    static let studio = """
    [light]
    sky = "#c9c9c6"
    from = [-0.35, 0.45, 0.82]
    amount = 0.85
    shine = 0.5
    size = 25
    bounce = 0.25
    ground = "\(ground)"
    tone = 1

    [[light.fill]]
    from = [0.55, 0.1, 0.83]
    amount = 0.25

    [[light.panel]]
    from = [-0.6, 0.5, 0.62]
    size = [40, 30]
    brightness = 1.2

    [[light.panel]]
    from = [0.65, 0.3, 0.7]
    size = [30, 40]
    brightness = 0.7

    [[light.panel]]
    from = [0, 1, 0.1]
    size = [60, 30]
    brightness = 0.8
    """

    public init(material: String) {
        self.material = material
    }

    /// Where each piece stands on the sheet: the swatches' and the picture's middles and sizes in px, and the sheet's
    /// size.
    struct Layout {
        var swatches: [(at: (Double, Double), size: (Double, Double))] = []
        var picture: (at: (Double, Double), size: (Double, Double))?
        var size: (Double, Double) = (0, 0)
        var row: (top: Double, height: Double) = (0, 0)
    }

    /// The picture's height over its width, read from its file and nothing more.
    static func aspect(of url: URL) throws -> Double {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue, w > 0, h > 0 else {
            throw LivenError("cannot read the picture \(url.path)")
        }
        return h / w
    }

    func check() throws {
        guard width > 0, height > 0, width.isFinite, height.isFinite else {
            throw LivenError("a swatch's size is millimeters more than 0, not \(width) × \(height)")
        }
        guard density > 0, density.isFinite else { throw LivenError("a swatch's density is px a millimeter more than 0, not \(density)") }
        guard width * density <= 4000, height * density <= 4000 else {
            throw LivenError("a swatch \(Self.number(width)) × \(Self.number(height)) mm at \(Self.number(density)) px a millimeter is past 4000 px a side")
        }
        guard !reals.isEmpty, reals.allSatisfy({ (0 ... 1).contains($0) }) else {
            throw LivenError("a swatch's stops of `real` are numbers from 0 to 1, at least one")
        }
        if let w = pictureWidth, !(w > 0 && w.isFinite) { throw LivenError("the picture's width is millimeters more than 0, not \(w)") }
        if pictureWidth != nil, picture == nil { throw LivenError("the picture's width is for a picture: give one") }
    }

    func layout() throws -> Layout {
        var l = Layout()
        let cell = (width * density, height * density)
        var pictureSize: (Double, Double)?
        if let picture {
            let w = (pictureWidth ?? width) * density
            pictureSize = (w, w * (try Self.aspect(of: picture)))
        }
        let rowHeight = max(cell.1, pictureSize?.1 ?? 0)
        let top = Self.head + Self.margin
        var x = Self.margin
        for _ in reals {
            l.swatches.append((at: (x + cell.0 / 2, top + cell.1 / 2), size: cell))
            x += cell.0 + Self.gap
        }
        if let p = pictureSize {
            l.picture = (at: (x + p.0 / 2, top + p.1 / 2), size: p)
            x += p.0 + Self.gap
        }
        l.size = ((x - Self.gap + Self.margin).rounded(.up), (top + rowHeight + Self.foot + Self.margin).rounded(.up))
        l.row = (top, rowHeight)
        return l
    }

    /// The member each swatch is a use of: a lit slab of the swatch's size, its face toward the viewer, at `density`
    /// px a millimeter.
    func memberText() -> String {
        let w = width * density / 2, h = height * density / 2
        return """
        about = "The swatch stage's sample: a lit slab \(Self.number(width)) × \(Self.number(height)) mm at \(Self.number(density)) px a millimeter"
        mm = \(Self.number(density))

        [group.body]
        joint = [0, 0, 0]

        [[shape]]
        in = "body"
        id = "swatch"
        kind = "mesh"
        d = "M \(Self.number(-w)) \(Self.number(-h)) L \(Self.number(w)) \(Self.number(-h)) L \(Self.number(w)) \(Self.number(h)) L \(Self.number(-w)) \(Self.number(h)) Z"
        thick = \(Self.number(Self.thickness * density))
        finish = "lit"

        """
    }

    /// The stage as a movie: its frame, style, ground, light, the movie's materials laid in, each swatch and its
    /// label, and the picture with its own.
    public func movieText() throws -> String {
        try check()
        let l = try layout()
        var text = """
        # The swatch stage: `\(material)` at \(Self.number(width)) × \(Self.number(height)) mm, \(Self.number(density)) px a millimeter.

        size = [\(Self.number(l.size.0)), \(Self.number(l.size.1))]
        fps = 1
        end = 1

        [style]
        name = \(Self.quoted(style ?? scene.flatMap { Refer.styleName(ofScene: $0) } ?? "neomod"))

        [style.ground]
        color = "\(Self.ground)"
        pattern = "plain"

        [camera]
        kind = "orthographic"

        \(Self.studio)

        """
        if let scene {
            let source = try String(contentsOf: scene, encoding: .utf8)
            let tables = Self.materialTables(in: source)
            if !tables.isEmpty { text += "\n" + tables + "\n" }
        }
        let below = l.row.top + l.row.height + Self.foot / 2
        text += label(Self.quoted("\(material), \(Self.number(width)) × \(Self.number(height)) mm"), at: (l.size.0 / 2, Self.margin + Self.type / 2), size: Self.type * 1.2)
        for (stop, swatch) in zip(reals, l.swatches) {
            text += """

            [[shape]]
            cast-member = "swatch"
            at = [\(Self.number(swatch.at.0)), \(Self.number(swatch.at.1))]
            material = \(Self.quoted(material))
            real = \(Self.number(stop))

            """
            text += label(Self.quoted("real \(Self.number(stop))"), at: (swatch.at.0, below), size: Self.type)
        }
        if let picture, let p = l.picture {
            text += """

            [[shape]]
            kind = "picture"
            path = \(Self.quoted(picture.path))
            at = [\(Self.number(p.at.0)), \(Self.number(p.at.1))]
            size = [\(Self.number(p.size.0)), \(Self.number(p.size.1))]

            """
            let across = (pictureWidth ?? width)
            text += label(Self.quoted("\(picture.lastPathComponent), \(Self.number(across)) mm across"), at: (p.at.0, below), size: Self.type)
        }
        return text
    }

    func label(_ text: String, at: (Double, Double), size: Double) -> String {
        """

        [[shape]]
        kind = "text"
        text = \(text)
        color = "\(Self.ink)"
        at = [\(Self.number(at.0)), \(Self.number(at.1))]
        size = \(Self.number(size))

        """
    }

    /// The sheet: the stage drawn once, in a folder of its own made for the drawing and removed after it.
    public func image(styles: URL? = nil) throws -> CGImage {
        let text = try movieText()
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-swatch-\(UUID().uuidString)", isDirectory: true)
        let props = folder.appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        try memberText().write(to: props.appendingPathComponent("swatch.toml"), atomically: true, encoding: .utf8)
        let movie = folder.appendingPathComponent("swatch.liven")
        let drawing = try loadDrawing(text: text, at: movie, styles: styles)
        return try drawing.image(at: 0, scale: 1, ground: true)
    }

    /// The `[material.<name>]` tables of a movie's text, each with every line up to the next table, as written: a
    /// table runs to the next header, so its keys and its `.real` end come whole.
    static func materialTables(in text: String) -> String {
        var kept: [String] = []
        var inside = false
        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("[") {
                inside = !trimmed.hasPrefix("[[") && trimmed.hasPrefix("[material.")
            }
            if inside { kept.append(line) }
        }
        return kept.joined(separator: "\n")
    }

    static func number(_ x: Double) -> String {
        x == x.rounded() && abs(x) < 1e15 ? String(Int(x)) : String(format: "%g", x)
    }

    static func quoted(_ s: String) -> String {
        "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
    }
}
