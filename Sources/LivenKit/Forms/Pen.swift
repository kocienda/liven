import AppKit

/// The one pen a diagram's or a chart's parts are drawn with. A form says only where: it lays out rectangles, points
/// and strings in the diagram's own space (the origin at the box's center, y running down) and hands each to the pen
/// as a `Part`; the pen writes it as the table of an ordinary `rect`, `disc`, `text`, `line` or `path` shape in the look's
/// manner, read from the style's `[pen]` and `[drawing]`. It is the only code that writes a part's paint keys, so a
/// later form adds a layout and never a second painter.
struct Pen {
    /// A text's paint, by what it says: a band's name or the title, a band's secondary text, a cell's name or a
    /// chip's label, and a cell's secondary text.
    enum Role { case name, sub, text, cellSub }

    /// The way a head points.
    enum Direction { case up, down, left, right }

    /// What a mark's tone says: an outcome, the path that succeeds, the one that fails and the one between, or a
    /// place beyond the system the figure explains. Each is painted in the `[pen]` role of its name.
    enum Tone: String, CaseIterable { case good, bad, caution, outside }

    /// What a part is, in the diagram's own space.
    enum Mark {
        /// A layer's band; `outside` wears the outside tone.
        case band(CGRect, radius: Double, outside: Bool)
        case cell(CGRect, radius: Double)
        /// A label's chip, its radius half its height.
        case chip(CGRect)
        /// A line of text, `at` the middle of its x-height at its start, center or end as `align` is left, center
        /// or right, `size` its type's size.
        case text(String, at: CGPoint, size: Double, align: WordAlign, role: Role, mono: Bool)
        case rule(from: CGPoint, to: CGPoint, width: Double)
        case arrow(from: CGPoint, to: CGPoint, width: Double)
        /// An arrow's head, its `tip` the point, `length` along the arrow and `half` its half width across, its
        /// line `width` the arrow's, in its line's `tone` or the connector's.
        case head(tip: CGPoint, direction: Direction, length: Double, half: Double, width: Double, tone: Tone? = nil)
        /// A line through `points`, each run straight and each turn rounded by `radius`, in its `tone` or the
        /// connector's, dashed or whole. It ends where its last point is; a head is a part of its own.
        case route([CGPoint], radius: Double, width: Double, tone: Tone?, dashed: Bool)
        /// A filled dot, as where a figure starts, in its `tone` or the connector's.
        case dot(center: CGPoint, radius: Double, tone: Tone?)
        /// A state's box, standing on the ground as a band does: the cell's paint, and with a `tone` washed in it
        /// and outlined in it.
        case state(CGRect, radius: Double, tone: Tone?)
        /// A second outline inside a state's box, for a state the thing ends in, in its `tone` or the connector's.
        case ring(CGRect, radius: Double, tone: Tone?)
    }

    /// One part a form hands the pen: its `id`, the group it is `in`, where in the spec it comes from (for an error),
    /// and what it is.
    struct Part {
        var id: String
        var group: String
        var path: String
        var mark: Mark
    }

    let env: Env
    var style: Style { env.style }
    var pen: Style.Pen { env.style.pen }

    init(env: Env) { self.env = env }

    /// The shape table `part` is drawn as; nil for a part this look does not draw, a rule where it has none.
    func table(_ part: Part) -> [String: Any]? {
        var t: [String: Any] = ["id": part.id, "in": part.group, "shadow": pen.shadow]
        switch part.mark {
        case let .band(rect, radius, outside):
            t.merge(box(rect, kind: "rect")) { $1 }
            t["color"] = outside ? pen.outside : pen.band
            t["radius"] = radius
            if let outline = pen.outline {
                t["stroke"] = outline
                t["stroke_width"] = style.drawing.line(at: Double(rect.height))
            }
            if pen.edge { t["edge"] = true }
        case let .cell(rect, radius):
            t.merge(box(rect, kind: "rect")) { $1 }
            t["color"] = pen.cell
            t["radius"] = radius
            outlineAsDetail(&t, height: Double(rect.height))
        case let .chip(rect):
            t.merge(box(rect, kind: "rect")) { $1 }
            t["color"] = pen.chip
            t["radius"] = Double(rect.height) / 2
            outlineAsDetail(&t, height: Double(rect.height))
        case let .text(string, at, size, align, role, mono):
            t["kind"] = "text"
            t["text"] = string
            t["at"] = [Double(at.x), Double(at.y)]
            let font = Fit.font(env, size: size, mono: mono)
            t["size"] = [max(Fit.width(string, font: font), 1), size]
            t["align"] = align.rawValue
            t["color"] = color(role)
            if mono { t["font"] = Fit.mono }
            // Type casts no shadow: a hard shadow under a letter doubles it.
            t["shadow"] = false
        case let .rule(from, to, width):
            guard let rule = pen.rule else { return nil }
            t["kind"] = "line"
            t["from"] = [Double(from.x), Double(from.y)]
            t["to"] = [Double(to.x), Double(to.y)]
            t["stroke"] = rule
            t["stroke_width"] = width
        case let .arrow(from, to, width):
            t["kind"] = "line"
            t["from"] = [Double(from.x), Double(from.y)]
            t["to"] = [Double(to.x), Double(to.y)]
            t["stroke"] = pen.connector
            t["stroke_width"] = width
            t["cap"] = "round"
            if let core = pen.core {
                t["core"] = core
                t["core_width"] = width / 2
            }
            if pen.edge { t["edge"] = true }
        case let .head(tip, direction, length, half, width, tone):
            let w = 2 * half
            let (x, y) = (Double(tip.x), Double(tip.y))
            // The triangle in a box its own size, the origin at the top left and y down, as a path's `d` is written,
            // the box ending at the tip.
            let (l, h, f) = (number(length), number(half), number(w))
            switch direction {
            case .up:
                t["d"] = "M \(h) 0 L \(f) \(l) L 0 \(l) Z"
                t["at"] = [x, y + length / 2]
                t["size"] = [w, length]
            case .down:
                t["d"] = "M 0 0 L \(f) 0 L \(h) \(l) Z"
                t["at"] = [x, y - length / 2]
                t["size"] = [w, length]
            case .left:
                t["d"] = "M 0 \(h) L \(l) 0 L \(l) \(f) Z"
                t["at"] = [x + length / 2, y]
                t["size"] = [length, w]
            case .right:
                t["d"] = "M 0 0 L \(l) \(h) L 0 \(f) Z"
                t["at"] = [x - length / 2, y]
                t["size"] = [length, w]
            }
            t["kind"] = "path"
            let ink = color(tone)
            t["color"] = ink
            // A tube's head is closed in its own color, so its core does not end in an open mouth.
            if pen.core != nil {
                t["stroke"] = ink
                t["stroke_width"] = width
            }
        case let .route(points, radius, width, tone, dashed):
            guard let first = points.first, points.count >= 2 else { return nil }
            // The line in a box of its points' bounds, at least a pixel each way so a straight run has a box, its `d`
            // written from the box's top left.
            let xs = points.map { Double($0.x) }, ys = points.map { Double($0.y) }
            let (minX, maxX, minY, maxY) = (xs.min()!, xs.max()!, ys.min()!, ys.max()!)
            let w = max(maxX - minX, 1), h = max(maxY - minY, 1)
            let ox = (minX + maxX) / 2 - w / 2, oy = (minY + maxY) / 2 - h / 2
            var d = "M \(number(Double(first.x) - ox)) \(number(Double(first.y) - oy))"
            for p in points.dropFirst() { d += " L \(number(Double(p.x) - ox)) \(number(Double(p.y) - oy))" }
            t["kind"] = "path"
            t["d"] = d
            t["at"] = [ox + w / 2, oy + h / 2]
            t["size"] = [w, h]
            t["radius"] = radius
            t["fill"] = false
            t["stroke"] = color(tone)
            t["stroke_width"] = width
            // A head covers the line's end, so the end is cut square under it.
            t["cap"] = "butt"
            if dashed {
                t["dash"] = [Pen.dash.0 * width, Pen.dash.1 * width]
            } else if let core = pen.core {
                // A dashed tube would break its core into beads, so only a whole line is drawn as one.
                t["core"] = core
                t["core_width"] = width / 2
            }
            if pen.edge { t["edge"] = true }
        case let .dot(center, radius, tone):
            t["kind"] = "disc"
            t["at"] = [Double(center.x), Double(center.y)]
            t["size"] = [2 * radius, 2 * radius]
            t["color"] = color(tone)
        case let .state(rect, radius, tone):
            t.merge(box(rect, kind: "rect")) { $1 }
            t["radius"] = radius
            t["color"] = pen.cell
            if let tone {
                // Where the look has no outline the tone is carried by the fill alone, so it is washed deeper.
                let share = pen.outline == nil ? Pen.deepWash : Pen.wash
                if let cell = try? style.color(pen.cell), let ink = try? style.color(color(tone)) {
                    t["color"] = Bingo.hexWord(Ink.mix(cell, ink, share))
                }
            }
            if pen.outline != nil {
                t["stroke"] = tone.map { color($0) } ?? pen.outline
                t["stroke_width"] = style.drawing.line(at: Double(rect.height))
            }
            if pen.edge { t["edge"] = true }
        case let .ring(rect, radius, tone):
            t.merge(box(rect, kind: "rect")) { $1 }
            t["radius"] = radius
            t["fill"] = false
            t["stroke"] = color(tone)
            t["stroke_width"] = style.drawing.detail(at: Double(rect.height))
            // A line drawn on a box's face, which casts no shadow onto it.
            t["shadow"] = false
        }
        return t
    }

    /// The tables of every part that draws in this look, in the order given.
    func tables(_ parts: [Part]) -> [[String: Any]] { parts.compactMap(table) }

    /// How much of its tone a toned state's box is washed with, over the cell's paint: where the look outlines it in
    /// the tone, and where it has no outline and the wash says the tone alone.
    static let wash = 0.16
    static let deepWash = 0.4
    /// A dashed line's dash and gap, in multiples of its width, Tug's 6 and 4 over its 2 px line.
    static let dash = (3.0, 2.0)

    private func box(_ rect: CGRect, kind: String) -> [String: Any] {
        ["kind": kind, "at": [Double(rect.midX), Double(rect.midY)], "size": [Double(rect.width), Double(rect.height)]]
    }

    /// A cell or a chip cut in the outline's color at the detail line its height takes, and never with the light edge,
    /// which belongs to a thing's outer outline alone.
    private func outlineAsDetail(_ t: inout [String: Any], height: Double) {
        guard let outline = pen.outline else { return }
        t["stroke"] = outline
        t["stroke_width"] = style.drawing.detail(at: height)
    }

    private func color(_ role: Role) -> String {
        switch role {
        case .name: return pen.name
        case .sub: return pen.sub
        case .text: return pen.text
        case .cellSub: return pen.cellSub
        }
    }

    /// The `[pen]` role a tone is painted in, or the connector's where there is none.
    private func color(_ tone: Tone?) -> String {
        switch tone {
        case .good?: return pen.good
        case .bad?: return pen.bad
        case .caution?: return pen.caution
        case .outside?: return pen.outside
        case nil: return pen.connector
        }
    }

    private func number(_ v: Double) -> String { "\(v)" }
}
