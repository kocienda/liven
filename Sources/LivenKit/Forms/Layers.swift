import AppKit

/// The `layers` form, after Tug's: full-width strata top to bottom, and what crosses each boundary. Each layer is a
/// band with its name (and a wrapped sub) in a label column at the left, a rule dividing the column from its cells,
/// and its cells in a row across the rest, every cell of a layer the same width and every cell of the diagram the same
/// height. Between a layer whose `below` says what crosses and the next is a gap with the crossing on the box's center
/// line: a string is one two-headed arrow with its label in a chip; a table says what goes `down` (an arrow left of
/// center, its label left of it) and comes `up` (right of center, its label right of it), with the channel between,
/// `via`, in the code face in a chip; one direction alone is one arrow with its label beside it.
///
/// Every size is a multiple of one unit `s`, the layer name's type size, fitted to the box: the largest `s` at which
/// the stack fits the box's height and every name its place across its width, held between a floor and a cap that
/// are shares of the frame's shorter side. The layout works in the diagram's own space, the origin at the box's
/// center and y running down, and hands each part to the pen.
struct Layers {
    struct Cell {
        var name: String
        var sub: String?
        var mono: Bool
        var path: String
    }

    /// What crosses below a layer: one label both ways, or what goes each way and the channel between.
    enum Below {
        case both(String)
        case ways(via: String?, down: String?, up: String?)
    }

    struct Layer {
        var name: String
        var sub: String?
        var outside: Bool
        var below: Below?
        var cells: [Cell]
        var path: String
    }

    var layers: [Layer]

    /// At most this many layers, and cells in a layer, for a frame watched as video; past either all are drawn and a
    /// note says so.
    static let budget = (layers: 6, cells: 4)

    // The multiples of `s`, Tug's px over its 13 px name type.
    static let titleType = 1.3          // 17
    static let cellType = 0.9           // 12
    static let subType = 0.75           // 10 (sub, chip and crossing label)
    static let bandPad = 0.8            // 10
    static let cellGap = 0.6            // 8
    static let cellPadX = 0.9           // 12
    static let cellPadY = 0.6           // 8
    static let labelInset = 1.1         // 14
    static let labelSpare = 3.4         // 44
    static let ruleBack = 1.15          // 15
    static let quietGap = 0.9           // 12
    static let crossingGap = 4.5        // 58
    static let pairHalf = 0.9           // 12
    static let viaSpare = 1.4           // 18
    static let arrowLabel = 0.92        // 12
    static let viaBeside = 0.62         // 8
    static let arrowInset = 0.3         // 4
    static let headLength = 0.85        // 11
    static let headHalf = 0.42          // 5.5
    static let connector = 0.16         // 2
    static let lineGap = 0.15           // 2
    static let headGap = 0.23           // 3, between a layer's name and its sub
    static let subWrap = 12.3           // 160, the width a layer's sub wraps at unless its name is wider
    static let bandRadius = 0.6         // 8
    static let cellRadius = 0.4         // 5
    static let chipPadX = 0.7           // 9
    static let chipPadY = 0.3           // 4
    static let ruleWidth = 0.08         // 1
    /// The least and greatest `s`, as shares of the frame's shorter side.
    static let floorShare = 0.022
    static let capShare = 0.05

    static let layerKeys = ["name", "sub", "tone", "below", "cells"]
    static let cellKeys = ["name", "sub", "mono"]
    static let belowKeys = ["via", "down", "up"]

    // MARK: Reading

    /// The `layers` of a diagram entry `t`: refused where nothing could be drawn, noted where a slip is left out.
    static func read(_ t: Table, notes: inout [String]) throws -> Layers {
        guard t.has("layers") else { throw LivenError("\(t.here("layers")) is missing: a layers diagram is its layers, top to bottom") }
        let tables = try t.tables("layers")
        guard !tables.isEmpty else { throw LivenError("\(t.here("layers")) is empty: a layers diagram needs at least one layer") }
        if tables.count > budget.layers {
            notes.append("\(t.here("layers")) holds \(tables.count) layers, past the \(budget.layers) a frame reads well; all are drawn")
        }
        var layers: [Layer] = []
        for (i, l) in tables.enumerated() {
            unknown(l, known: layerKeys, what: "a layer", notes: &notes)
            guard let name = try l.string("name") else { throw LivenError("\(l.here("name")) is missing: every layer is named") }
            let sub = optionalString(l, "sub", notes: &notes)
            var outside = false
            if let tone = l.values["tone"] {
                if tone as? String == "outside" { outside = true } else {
                    notes.append("\(l.here("tone")) is \(written(tone)): a layer takes the tone `outside` alone, so it is left out")
                }
            }
            var below: Below?
            if let b = l.values["below"] {
                if i == tables.count - 1 {
                    notes.append("\(l.here("below")) is on the last layer, which has nothing beneath it, so it is left out")
                } else if let s = b as? String {
                    if !s.trimmingCharacters(in: .whitespaces).isEmpty { below = .both(s) }
                } else if let bt = b as? [String: Any] {
                    let table = Table(bt, path: "\(l.path).below")
                    unknown(table, known: belowKeys, what: "a crossing", notes: &notes)
                    let via = optionalString(table, "via", notes: &notes)
                    let down = optionalString(table, "down", notes: &notes)
                    let up = optionalString(table, "up", notes: &notes)
                    if via == nil, down == nil, up == nil {
                        notes.append("\(l.here("below")) names none of `via`, `down` and `up`, so it is left out")
                    } else {
                        below = .ways(via: via, down: down, up: up)
                    }
                } else {
                    notes.append("\(l.here("below")) must be a string or a table of `via`, `down` and `up`, so it is left out")
                }
            }
            guard l.has("cells") else { throw LivenError("\(l.here("cells")) is missing: every layer holds at least one cell") }
            let cellTables = try l.tables("cells")
            guard !cellTables.isEmpty else { throw LivenError("\(l.here("cells")) is empty: every layer holds at least one cell") }
            if cellTables.count > budget.cells {
                notes.append("\(l.here("cells")) holds \(cellTables.count) cells, past the \(budget.cells) a layer reads well; all are drawn")
            }
            var cells: [Cell] = []
            for c in cellTables {
                unknown(c, known: cellKeys, what: "a cell", notes: &notes)
                guard let cellName = try c.string("name") else { throw LivenError("\(c.here("name")) is missing: every cell is named") }
                var mono = false
                if let m = c.values["mono"] {
                    if let b = m as? Bool { mono = b } else {
                        notes.append("\(c.here("mono")) must be true or false, so it is left out")
                    }
                }
                cells.append(Cell(name: cellName, sub: optionalString(c, "sub", notes: &notes), mono: mono, path: c.path))
            }
            layers.append(Layer(name: name, sub: sub, outside: outside, below: below, cells: cells, path: l.path))
        }
        return Layers(layers: layers)
    }

    private static func unknown(_ t: Table, known: [String], what: String, notes: inout [String]) {
        for k in t.values.keys.sorted() where !known.contains(k) {
            notes.append("\(t.here(k)) is not a key of \(what), so it is ignored")
        }
    }

    /// An optional line of text: nil where absent or empty, and noted and left out where it is not a string.
    private static func optionalString(_ t: Table, _ key: String, notes: inout [String]) -> String? {
        guard let v = t.values[key] else { return nil }
        guard let s = v as? String else {
            notes.append("\(t.here(key)) must be a string, so it is left out")
            return nil
        }
        return s.trimmingCharacters(in: .whitespaces).isEmpty ? nil : s
    }

    private static func written(_ v: Any) -> String { v is String ? "`\(v)`" : "\(v)" }

    // MARK: Laying out

    /// Text measured in units of `s`: every width and height read at one reference size and divided by it, so a
    /// decision made in units holds at any `s`.
    private struct Metrics {
        let env: Env
        static let reference = 100.0
        /// A width measured in units and multiplied back is a hair short of the width it was measured from, so a
        /// place exactly as wide as its text is given this much more, lest the widest name be cut by rounding.
        static let slack = 1e-6

        func font(_ mult: Double, mono: Bool) -> NSFont { Fit.font(env, size: mult * Self.reference, mono: mono) }
        func width(_ text: String, _ mult: Double, mono: Bool = false) -> Double {
            Fit.width(text, font: font(mult, mono: mono)) / Self.reference
        }
        func lineHeight(_ mult: Double, mono: Bool = false) -> Double { Fit.lineHeight(font: font(mult, mono: mono)) / Self.reference }
        func ascender(_ mult: Double, mono: Bool) -> Double { Double(font(mult, mono: mono).ascender) / Self.reference }
        func xHeight(_ mult: Double, mono: Bool) -> Double { Double(font(mult, mono: mono).xHeight) / Self.reference }
        func cut(_ text: String, _ mult: Double, mono: Bool = false, within: Double) -> (text: String, cut: Bool) {
            Fit.cut(text, font: font(mult, mono: mono), within: (within + Self.slack) * Self.reference)
        }
        func wrap(_ text: String, _ mult: Double, within: Double) -> [String] {
            Fit.wrap(text, font: font(mult, mono: false), within: (within + Self.slack) * Self.reference).lines
        }
    }

    /// The parts of this diagram laid out in a box `size` wide and high, centered on the origin, in draw order: the
    /// title; then each layer's band, rule, name, subs and cells, each cell's box, name and subs, then the crossing
    /// below it. `limits` holds `s` (nil: the frame's floor and cap); a binding floor, a cut name and a stack past the
    /// box are noted under `path`.
    func layout(in size: (w: Double, h: Double), title: String?, id: String, path: String, env: Env,
                limits: ClosedRange<Double>? = nil, notes: inout [String]) -> [Pen.Part] {
        typealias L = Layers
        let m = Metrics(env: env)
        let (W, H) = size
        let lhName = m.lineHeight(1), lhTitle = m.lineHeight(L.titleType), lhSub = m.lineHeight(L.subType)
        let lhCell = max(m.lineHeight(L.cellType), m.lineHeight(L.cellType, mono: true))
        let lhVia = m.lineHeight(L.subType, mono: true)
        func block(_ n: Int) -> Double { n == 0 ? 0 : Double(n) * lhSub + Double(n - 1) * L.lineGap }

        // Each layer's head, in units: its text's width and its sub's lines, which wrap at a width in units and so
        // the same at every `s`.
        let heads: [(width: Double, sub: [String])] = layers.map { l in
            let nameW = m.width(l.name, 1)
            guard let sub = l.sub else { return (nameW, []) }
            let lines = m.wrap(sub, L.subType, within: max(nameW, L.subWrap))
            return (max(nameW, lines.map { m.width($0, L.subType) }.max() ?? 0), lines)
        }
        let headHeight = heads.map { lhName + ($0.sub.isEmpty ? 0 : L.headGap + block($0.sub.count)) }.max() ?? lhName
        let labelUnits = (heads.map(\.width).max() ?? 0) + L.labelSpare

        // The width bound: each row of cells at its widest name, and the title.
        var need = 0.0
        for l in layers {
            let c = Double(l.cells.count)
            let widest = l.cells.map { m.width($0.name, L.cellType, mono: $0.mono) }.max() ?? 0
            need = max(need, labelUnits + L.bandPad + c * (widest + 2 * L.cellPadX) + L.cellGap * (c - 1))
        }
        if let title { need = max(need, m.width(title, L.titleType)) }
        let sW = W / need

        // The height bound, by the line count of the cells' subs.
        let anyCellSub = layers.contains { $0.cells.contains { $0.sub != nil } }
        func cellHeight(_ lines: Int) -> Double { 2 * L.cellPadY + lhCell + (anyCellSub ? L.lineGap + block(lines) : 0) }
        func bandHeight(_ lines: Int) -> Double { max(cellHeight(lines), headHeight) + 2 * L.bandPad }
        func stack(_ lines: Int) -> Double {
            var total = title != nil ? lhTitle + L.quietGap : 0
            for (i, l) in layers.enumerated() {
                total += bandHeight(lines)
                if i < layers.count - 1 { total += l.below != nil ? L.crossingGap : L.quietGap }
            }
            return total
        }
        // The label column in units at `s`, never more than half the box.
        func labelColumn(_ s: Double) -> Double { min(labelUnits, W / (2 * s)) }
        func cellWidth(_ s: Double, count: Int) -> Double {
            let c = Double(count)
            return (W / s - labelColumn(s) - L.bandPad - L.cellGap * (c - 1)) / c
        }
        func cellSubs(_ s: Double) -> [[[String]]] {
            layers.map { l in
                let inner = cellWidth(s, count: l.cells.count) - 2 * L.cellPadX
                return l.cells.map { c in c.sub.map { Array(m.wrap($0, L.subType, within: max(inner, 0)).prefix(2)) } ?? [] }
            }
        }
        func lineCount(_ subs: [[[String]]]) -> Int { subs.flatMap { $0.map(\.count) }.max() ?? 0 }

        var lines = anyCellSub ? 1 : 0
        var s = min(sW, H / stack(lines))
        let counted = lineCount(cellSubs(s))
        if counted != lines {
            lines = counted
            s = min(sW, H / stack(lines))
        }
        let F = min(env.width, env.height)
        let range = limits ?? (L.floorShare * F)...(L.capShare * F)
        let atFloor = s < range.lowerBound
        s = min(max(s, range.lowerBound), range.upperBound)
        let subs = cellSubs(s)
        lines = lineCount(subs)

        var parts: [Pen.Part] = []
        var cuts: [String] = []
        func textPart(_ string: String, _ x: Double, _ top: Double, _ mult: Double, _ align: WordAlign, _ role: Pen.Role,
                      _ mono: Bool, _ id: String, _ group: String, _ path: String) -> Pen.Part {
            // `at` is the middle of the x-height, as the `text` shape sets its baseline from it.
            let y = top + (m.ascender(mult, mono: mono) - m.xHeight(mult, mono: mono) / 2 - 0.02 * mult) * s
            return .init(id: id, group: group, path: path,
                         mark: .text(string, at: CGPoint(x: x, y: y), size: mult * s, align: align, role: role, mono: mono))
        }
        func text(_ string: String, x: Double, top: Double, mult: Double, align: WordAlign, role: Pen.Role, mono: Bool = false,
                  id: String, group: String, path: String) {
            parts.append(textPart(string, x, top, mult, align, role, mono, id, group, path))
        }
        func fitted(_ string: String, _ mult: Double, mono: Bool = false, within: Double) -> String {
            let (shown, wasCut) = m.cut(string, mult, mono: mono, within: max(within, 0))
            if wasCut { cuts.append(string) }
            return shown
        }

        let left = -W / 2
        let stackHeight = stack(lines) * s
        var y = -stackHeight / 2
        if let title {
            text(fitted(title, L.titleType, within: W / s), x: left, top: y, mult: L.titleType, align: .left, role: .name,
                 id: "\(id)/title", group: id, path: "\(path).title")
            y += (lhTitle + L.quietGap) * s
        }

        let labelPx = labelColumn(s) * s
        let bandH = bandHeight(lines) * s
        let cellH = cellHeight(lines) * s
        for (i, layer) in layers.enumerated() {
            let n = i + 1
            let group = "\(id)/layer-\(n)"
            let lp = layer.path
            parts.append(.init(id: "\(group)/band", group: group, path: lp,
                               mark: .band(CGRect(x: left, y: y, width: W, height: bandH), radius: L.bandRadius * s, outside: layer.outside)))
            let rx = left + labelPx - L.ruleBack * s
            parts.append(.init(id: "\(group)/rule", group: group, path: lp,
                               mark: .rule(from: CGPoint(x: rx, y: y + L.bandPad * s), to: CGPoint(x: rx, y: y + bandH - L.bandPad * s),
                                           width: L.ruleWidth * s)))
            // The head, centered down the band.
            let head = heads[i]
            let headH = lhName + (head.sub.isEmpty ? 0 : L.headGap + block(head.sub.count))
            let headTop = y + (bandH / s - headH) / 2 * s
            let headWithin = labelColumn(s) - L.labelSpare
            let tx = left + L.labelInset * s
            text(fitted(layer.name, 1, within: headWithin), x: tx, top: headTop, mult: 1, align: .left, role: .name,
                 id: "\(group)/name", group: group, path: "\(lp).name")
            for (j, line) in head.sub.enumerated() {
                let shown = m.cut(line, L.subType, within: max(headWithin, 0)).text
                text(shown, x: tx, top: headTop + (lhName + L.headGap + Double(j) * (lhSub + L.lineGap)) * s, mult: L.subType,
                     align: .left, role: .sub, id: "\(group)/sub-\(j + 1)", group: group, path: "\(lp).sub")
            }

            // The cells, sharing the width after the label column.
            let cw = cellWidth(s, count: layer.cells.count) * s
            let cellTop = y + (bandH - cellH) / 2
            for (k, cell) in layer.cells.enumerated() {
                let cid = "\(group)/cell-\(k + 1)"
                let rect = CGRect(x: left + labelPx + Double(k) * (cw + L.cellGap * s), y: cellTop, width: cw, height: cellH)
                parts.append(.init(id: cid, group: group, path: cell.path, mark: .cell(rect, radius: L.cellRadius * s)))
                let cellSub = subs[i][k]
                let textH = lhCell + (cellSub.isEmpty ? 0 : L.lineGap + block(cellSub.count))
                let textTop = cellTop + (cellH / s - textH) / 2 * s
                let cx = Double(rect.minX) + L.cellPadX * s
                let inner = cw / s - 2 * L.cellPadX
                text(fitted(cell.name, L.cellType, mono: cell.mono, within: inner), x: cx, top: textTop, mult: L.cellType,
                     align: .left, role: .text, mono: cell.mono, id: "\(cid)/name", group: group, path: "\(cell.path).name")
                for (j, line) in cellSub.enumerated() {
                    text(line, x: cx, top: textTop + (lhCell + L.lineGap + Double(j) * (lhSub + L.lineGap)) * s, mult: L.subType,
                         align: .left, role: .cellSub, id: "\(cid)/sub-\(j + 1)", group: group, path: "\(cell.path).sub")
                }
            }

            y += bandH
            if i == layers.count - 1 { break }
            guard let below = layer.below else {
                y += L.quietGap * s
                continue
            }
            parts += crossing(below, top: y, s: s, W: W, labelColumn: labelColumn(s), group: group, path: "\(lp).below",
                              metrics: m, lhSub: lhSub, lhVia: lhVia, text: textPart)
            y += L.crossingGap * s
        }

        if atFloor {
            let least = String(format: "%.1f", range.lowerBound)
            notes.append("`\(path)` is drawn at its least type, \(least) px" + (cuts.isEmpty ? "" : "; cut to fit: \(cuts.joined(separator: ", "))"))
        } else if !cuts.isEmpty {
            notes.append("`\(path)`: cut to fit: \(cuts.joined(separator: ", "))")
        }
        if stackHeight > H + 0.5 {
            notes.append("`\(path)` runs past its box's height" + (atFloor ? " at its least type" : ""))
        }
        return parts
    }

    /// The parts of a crossing in the gap whose top is `top`, about the box's center line.
    private func crossing(_ below: Below, top: Double, s: Double, W: Double, labelColumn: Double, group: String, path: String,
                          metrics m: Metrics, lhSub: Double, lhVia: Double,
                          text: (String, Double, Double, Double, WordAlign, Pen.Role, Bool, String, String, String) -> Pen.Part) -> [Pen.Part] {
        var parts: [Pen.Part] = []
        typealias L = Layers
        let a = top + L.arrowInset * s, b = top + (L.crossingGap - L.arrowInset) * s
        let cy = top + L.crossingGap / 2 * s
        let hl = L.headLength * s, hh = L.headHalf * s, width = L.connector * s
        let base = "\(group)/below"
        func block(_ n: Int) -> Double { n == 0 ? 0 : Double(n) * lhSub + Double(n - 1) * L.lineGap }
        func add(_ name: String, _ mark: Pen.Mark) { parts.append(.init(id: "\(base)/\(name)", group: group, path: path, mark: mark)) }
        func arrow(_ name: String, x: Double, down: Bool) {
            // The line stops inside its head, which covers its end.
            let from = down ? a : b, to = down ? b - hl / 2 : a + hl / 2
            add(name, .arrow(from: CGPoint(x: x, y: from), to: CGPoint(x: x, y: to), width: width))
        }
        func both(x: Double) {
            add("arrow", .arrow(from: CGPoint(x: x, y: a + hl / 2), to: CGPoint(x: x, y: b - hl / 2), width: width))
            add("head-down", .head(tip: CGPoint(x: x, y: b), direction: .down, length: hl, half: hh, width: width))
            add("head-up", .head(tip: CGPoint(x: x, y: a), direction: .up, length: hl, half: hh, width: width))
        }
        // A label beside an arrow stands on the ground, in the band's name role; one on a chip is the chip's text.
        func beside(_ lines: [String], x: Double, align: WordAlign, prefix: String, role: Pen.Role = .name) {
            let t0 = cy - block(lines.count) / 2 * s
            for (j, line) in lines.enumerated() {
                parts.append(text(line, x, t0 + Double(j) * (lhSub + L.lineGap) * s, L.subType, align, role, false,
                                  "\(base)/\(prefix)-\(j + 1)", group, path))
            }
        }

        switch below {
        case let .both(label):
            both(x: 0)
            let lines = m.wrap(label, L.subType, within: max(W / s - labelColumn - 2 * L.chipPadX, 0))
            let shown = Array(lines.prefix(2))
            let lw = shown.map { m.width($0, L.subType) }.max() ?? 0
            let cw = (lw + 2 * L.chipPadX) * s, ch = (block(shown.count) + 2 * L.chipPadY) * s
            add("chip", .chip(CGRect(x: -cw / 2, y: cy - ch / 2, width: cw, height: ch)))
            beside(shown, x: 0, align: .center, prefix: "label", role: .text)
        case let .ways(via, down, up):
            let viaShown = via.map { m.cut($0, L.subType, mono: true, within: max(W / (2 * s) - 2 * L.chipPadX, 0)).text }
            let viaW = viaShown.map { m.width($0, L.subType, mono: true) + 2 * L.chipPadX } ?? 0
            func wrapped(_ s2: String, within: Double) -> [String] { Array(m.wrap(s2, L.subType, within: max(within, 0)).prefix(2)) }
            if let down, let up {
                let half = via != nil ? viaW / 2 + L.viaSpare : L.pairHalf
                let within = W / (2 * s) - half - L.arrowLabel - L.bandPad
                let l = -half * s, r = half * s
                arrow("down", x: l, down: true)
                add("down-head", .head(tip: CGPoint(x: l, y: b), direction: .down, length: hl, half: hh, width: width))
                arrow("up", x: r, down: false)
                add("up-head", .head(tip: CGPoint(x: r, y: a), direction: .up, length: hl, half: hh, width: width))
                beside(wrapped(down, within: within), x: l - L.arrowLabel * s, align: .right, prefix: "down-label")
                beside(wrapped(up, within: within), x: r + L.arrowLabel * s, align: .left, prefix: "up-label")
            } else if let one = down ?? up {
                let isDown = down != nil
                let name = isDown ? "down" : "up"
                arrow(name, x: 0, down: isDown)
                add("\(name)-head", .head(tip: CGPoint(x: 0, y: isDown ? b : a), direction: isDown ? .down : .up,
                                          length: hl, half: hh, width: width))
                let off = via != nil ? viaW / 2 + L.viaBeside : L.arrowLabel
                beside(wrapped(one, within: W / (2 * s) - off - L.bandPad), x: off * s, align: .left, prefix: "\(name)-label")
            } else {
                both(x: 0)
            }
            if let viaShown {
                let cw = viaW * s, ch = (lhVia + 2 * L.chipPadY) * s
                add("via-chip", .chip(CGRect(x: -cw / 2, y: cy - ch / 2, width: cw, height: ch)))
                parts.append(text(viaShown, 0, cy - lhVia / 2 * s, L.subType, .center, .text, true, "\(base)/via", group, path))
            }
        }
        return parts
    }
}
