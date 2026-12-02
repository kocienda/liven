import AppKit

/// The one pen a diagram's or a chart's parts are drawn with. A form says only where: it lays out rectangles, points
/// and strings in the diagram's own space (the origin at the box's center, y running down) and hands each to the pen
/// as a `Part`; the pen writes it as the table of an ordinary `rect`, `text`, `line` or `path` shape in the look's
/// manner, read from the style's `[pen]` and `[drawing]`. It is the only code that writes a part's paint keys, so a
/// later form adds a layout and never a second painter.
struct Pen {
    /// A text's paint, by what it says: a band's name or the title, a band's secondary text, a cell's name or a
    /// chip's label, and a cell's secondary text.
    enum Role { case name, sub, text, cellSub }

    /// The way a head points.
    enum Direction { case up, down }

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
        /// line `width` the arrow's.
        case head(tip: CGPoint, direction: Direction, length: Double, half: Double, width: Double)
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
        case let .head(tip, direction, length, half, width):
            let w = 2 * half
            // The triangle in a box its own size, the origin at the top left and y down, as a path's `d` is written.
            let d = direction == .up
                ? "M \(number(half)) 0 L \(number(w)) \(number(length)) L 0 \(number(length)) Z"
                : "M 0 0 L \(number(w)) 0 L \(number(half)) \(number(length)) Z"
            let centerY = Double(tip.y) + (direction == .up ? length / 2 : -length / 2)
            t["kind"] = "path"
            t["d"] = d
            t["at"] = [Double(tip.x), centerY]
            t["size"] = [w, length]
            t["color"] = pen.connector
            // A tube's head is closed in its own color, so its core does not end in an open mouth.
            if pen.core != nil {
                t["stroke"] = pen.connector
                t["stroke_width"] = width
            }
        }
        return t
    }

    /// The tables of every part that draws in this look, in the order given.
    func tables(_ parts: [Part]) -> [[String: Any]] { parts.compactMap(table) }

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

    private func number(_ v: Double) -> String { "\(v)" }
}
