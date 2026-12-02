import AppKit

/// The `states` form laid out, after Tug's: the main line's states in a row, each side state on the far side of the
/// state it hangs beside, and every transition placed by where its two ends stand (`StatesForm.Move`):
///
/// - a step, to the next state on the line, is a straight arrow between them;
/// - an over, between any other two states on the line, runs past the line's near side in a lane of its own, the
///   shorter spans in the lanes nearer the line so the lanes nest;
/// - a drop, to the side state beside a state, and a rise, back from it, cross the gap between the rows;
/// - a back, from a side state to another state on the line, runs along the side row and into the target's far edge,
///   going round beyond the side row where a side state stands in its way.
///
/// The placement is written in two coordinates, along the main line and across it (`Axis`), so one routine serves a
/// line that runs across the frame and one that runs down it. Every size is a multiple of one measure `s`, the state
/// name's type size: the figure is laid out once in units of `s`, its text measured in them, and then drawn at the
/// largest `s` that fits the box, held between a floor and a cap that are shares of the frame's shorter side.
extension StatesForm {
    // The multiples of `s`, Tug's px over its 13 px name type.
    static let padX = 1.38              // 18, inside a state either side of its text
    static let padY = 0.92              // 12, above and below it
    static let radius = 1.38            // 18, the radius a state's ends turn on
    static let subWrap = 10.0           // 130, the width a state's sub wraps at unless its name is wider
    static let overWrap = 12.3          // 160, a lane's label across the frame, where a lane runs long
    static let labelWrap = 8.46         // 110, every other label
    /// The most states the main line reads well with, across the frame and down it.
    static let mainAcross = 5
    static let mainDown = 7
    /// The most side states beside one state, and the most lanes over the line, Tug's in both directions.
    static let sidesBeside = 1
    static let laneBudget = 3
    static let startReach = 2.15        // 28, how far the start's dot stands from its state
    static let startDot = 0.38          // 5, its radius
    static let startRoom = 2.6          // 34, the room it takes before the main line
    static let gapMin = 4.3             // 56, the least gap between two states on the line
    static let stepSpare = 3.54         // 46, the room a step's label takes past its chip
    static let colGap = 1.54            // 20, the least room between two columns' widest states
    static let backSpare = 3.08         // 40, the room a back along the side row takes past its chip
    static let rowGap = 5.08            // 66, the least gap between the main line and the side row
    static let rowSpare = 2.3           // 30, the room past the labels on the arrows between them
    static let stackGap = 0.62          // 8, between labels standing one after another in that gap
    static let sideGap = 1.23           // 16, between two side states beside one state
    static let roundClear = 1.23        // 16, how far beyond the side row a back that goes round runs
    static let roundIn = 0.92           // 12, how far past its target's far edge it turns in
    static let beside = 0.46            // 6, how far a label beside its arrow stands from it
    static let lane0 = 2.3              // 30, the first lane's height over the main line
    static let lane = 2.77              // 36, the pitch between lanes
    static let laneClear = 0.77         // 10
    static let portStep = 1.85          // 24, how far apart transitions meet a state's near or far edge
    static let portInset = 1.54         // 20, and no nearer its ends than this
    static let flankStep = 1.23         // 16, how far apart they leave a side state's flank
    static let endInset = 0.31          // 4, how far an end state's second outline stands inside its first
    static let headLength = 0.85        // 11
    static let headHalf = 0.42          // 5.5
    static let lineWidth = 0.16         // 2
    static let headOverlap = 0.08       // 1, how far a head covers its line's end, so no seam shows
    static let originDot = 0.27         // 3.5, the dot a transition leaves its state from
    static let elbow = 0.62             // 8, the radius a line turns on
    static let titleType = 1.3          // 17
    static let subType = 0.75           // 10, a sub and a label
    static let lineGap = 0.15           // 2
    static let titleGap = 0.92          // 12, under the title
    static let chipPadX = 0.7           // 9
    static let chipPadY = 0.3           // 4
    /// The least and greatest `s`, as shares of the frame's shorter side, as `layers` holds them.
    static let floorShare = Layers.floorShare
    static let capShare = Layers.capShare

    /// The way the main line runs, and the map from the two coordinates the placement is written in, along the line
    /// and across it, to the diagram's.
    struct Axis {
        /// The line runs down the frame rather than across it.
        var down: Bool

        /// The line runs left to right; lanes above it, side states beneath.
        static let across = Axis(down: false)
        /// The line runs top to bottom; lanes to its left, side states to its right.
        static let downward = Axis(down: true)

        /// The point `along` the line and `across` it.
        func pt(_ along: Double, _ across: Double) -> CGPoint { down ? CGPoint(x: across, y: along) : CGPoint(x: along, y: across) }
        func along(_ p: CGPoint) -> Double { Double(down ? p.y : p.x) }
        func across(_ p: CGPoint) -> Double { Double(down ? p.x : p.y) }
        /// A box `len` long along the line and `depth` deep across it.
        func rect(_ along: Double, _ across: Double, _ len: Double, _ depth: Double) -> CGRect {
            let o = pt(along, across), size = pt(len, depth)
            return CGRect(x: o.x, y: o.y, width: size.x, height: size.y)
        }
        /// A box read along the line and across it.
        func span(_ r: CGRect) -> Span {
            Span(a0: along(r.origin), len: along(CGPoint(x: r.width, y: r.height)),
                 c0: across(r.origin), depth: across(CGPoint(x: r.width, y: r.height)))
        }
        /// `p` moved `by` along the line.
        func shifted(_ p: CGPoint, _ by: Double) -> CGPoint { down ? CGPoint(x: p.x, y: p.y + by) : CGPoint(x: p.x + by, y: p.y) }
    }

    /// A box read along the main line and across it: where it starts along the line and how long it is, where it
    /// starts across it and how deep.
    struct Span {
        var a0, len, c0, depth: Double
        var a1: Double { a0 + len }
        var c1: Double { c0 + depth }
        var aMid: Double { a0 + len / 2 }
        var cMid: Double { c0 + depth / 2 }
    }

    /// What stands at one end of a transition on a state's edge, waiting for its place.
    enum PortOf: Equatable {
        case from(Int), to(Int), start
    }

    /// One end on an edge of `state`, in the order `rank` gives along it.
    struct Port {
        var state: Int
        var rank: (Int, Int)
        var of: PortOf
    }

    /// `n` places about `mid`, `step` apart, inside `lo...hi`.
    static func spread(_ n: Int, mid: Double, step: Double, lo: Double, hi: Double) -> [Double] {
        guard n > 0 else { return [] }
        let room = max(hi - lo, 0)
        let step = n > 1 ? min(step, room / Double(n - 1)) : step
        var first = max(mid - step * Double(n - 1) / 2, lo)
        first = max(min(first, hi - step * Double(n - 1)), lo)
        return (0..<n).map { first + step * Double($0) }
    }

    /// Each state's ends along its edge, in rank order; `edge` gives an edge's middle and its range.
    static func place(_ ports: [Port], step: Double, edge: (Int) -> (mid: Double, lo: Double, hi: Double)) -> [(PortOf, Double)] {
        let sorted = ports.sorted { ($0.state, $0.rank.0, $0.rank.1) < ($1.state, $1.rank.0, $1.rank.1) }
        var out: [(PortOf, Double)] = []
        var i = 0
        while i < sorted.count {
            let state = sorted[i].state
            var j = i
            while j < sorted.count, sorted[j].state == state { j += 1 }
            let e = edge(state)
            for (p, at) in zip(sorted[i..<j], spread(j - i, mid: e.mid, step: step, lo: e.lo, hi: e.hi)) { out.append((p.of, at)) }
            i = j
        }
        return out
    }

    static func at(_ placed: [(PortOf, Double)], _ of: PortOf) -> Double? { placed.first { $0.0 == of }?.1 }

    /// The figure laid out in units of `s`, its origin at its top left.
    struct Figure {
        var axis: Axis
        /// Each state's box.
        var rects: [CGRect]
        /// Each state's sub, wrapped, and the type its name is drawn at.
        var subs: [[String]]
        /// Each transition's line from its start to the tip of its head.
        var paths: [[CGPoint]]
        /// Each transition's label, wrapped, its chip's center and its chip's size; nil where it has none.
        var labels: [[String]]
        var chips: [CGPoint?]
        var chipSizes: [CGSize]
        /// The start's dot and the tip of its arrow.
        var start: [CGPoint]
        /// Whether the start's arrow comes into its state's near edge, across the line, rather than along it.
        var startsAcross: Bool
        /// How wide and how deep the whole figure is, its title included.
        var width: Double
        /// The figure's width without its title, which may be cut to its box.
        var body: Double
        var height: Double
    }

    /// The figure laid out along `axis` in units of `s`, its title, if any, at the top.
    func figure(axis: Axis, title: String?, metrics m: Fit.Units) -> Figure {
        typealias S = StatesForm
        let lhName = m.lineHeight(1), lhValue = m.lineHeight(S.subType)
        func block(_ k: Int) -> Double { k == 0 ? 0 : Double(k) * lhValue + Double(k - 1) * S.lineGap }
        let titleWidth = title.map { m.width($0, S.titleType) } ?? 0
        let top = title != nil ? m.lineHeight(S.titleType) + S.titleGap : 0
        let origin = CGPoint(x: 0, y: top)
        let along0 = axis.along(origin), across0 = axis.across(origin)

        // Each state's size: one depth for all, so the rows read as rows.
        let n = states.count
        let nameW = states.map { m.width($0.name, 1) }
        let subs: [[String]] = states.indices.map { i in
            states[i].sub.map { m.wrap($0, S.subType, within: max(nameW[i], S.subWrap)) } ?? []
        }
        let w = states.indices.map { i in max(nameW[i], subs[i].map { m.width($0, S.subType) }.max() ?? 0) + 2 * S.padX }
        let subLines = subs.map(\.count).max() ?? 0
        let sh = 2 * S.padY + lhName + (subLines > 0 ? S.lineGap + block(subLines) : 0)
        var len = (0..<n).map { axis.along(CGPoint(x: w[$0], y: sh)) }
        let depth = (0..<n).map { axis.across(CGPoint(x: w[$0], y: sh)) }

        // Each transition's move, label and chip.
        let moves = self.moves
        let labels: [[String]] = transitions.indices.map { k in
            // A lane across the frame runs long, so its label may too; a lane down the frame spends its label's
            // width across it.
            let wrap = moves[k] == .over && !axis.down ? S.overWrap : S.labelWrap
            return transitions[k].label.map { m.wrap($0, S.subType, within: wrap) } ?? []
        }
        let chip: [CGSize] = labels.map { l in
            l.isEmpty ? .zero : CGSize(width: (l.map { m.width($0, S.subType) }.max() ?? 0) + 2 * S.chipPadX, height: block(l.count) + 2 * S.chipPadY)
        }
        func chipLen(_ k: Int) -> Double { axis.along(CGPoint(x: chip[k].width, y: chip[k].height)) }
        func chipDepth(_ k: Int) -> Double { axis.across(CGPoint(x: chip[k].width, y: chip[k].height)) }
        func labelled(_ k: Int) -> Bool { chip[k].height > 0 }

        // Columns: one per state on the main line, its side states on the far side of it.
        let main = self.main
        let startsOnTop = states[start].under == nil && start != main[0]
        // A state is long enough for the ends meeting its near or its far edge to stand a port's step apart.
        var nearEnds = [Int](repeating: 0, count: n), farEnds = [Int](repeating: 0, count: n)
        if startsOnTop { nearEnds[start] += 1 }
        for (k, t) in transitions.enumerated() {
            switch moves[k] {
            case .step: break
            case .over: nearEnds[t.from] += 1; nearEnds[t.to] += 1
            // An arrow between the rows meets the far edge of the state on the line and the near edge of the side state.
            case .drop: farEnds[t.from] += 1; nearEnds[t.to] += 1
            case .rise: farEnds[t.to] += 1; nearEnds[t.from] += 1
            case .back: farEnds[t.to] += 1
            }
        }
        for i in 0..<n {
            let ends = max(nearEnds[i], farEnds[i])
            if ends > 1 { len[i] = max(len[i], 2 * S.portInset + S.portStep * Double(ends - 1)) }
        }
        func colOf(_ s: Int) -> Int { main.firstIndex(of: states[s].under ?? s) ?? 0 }
        let sides: [[Int]] = main.map { m in (0..<n).filter { states[$0].under == m } }
        func sidesLen(_ c: Int) -> Double {
            sides[c].map { len[$0] }.reduce(0, +) + S.sideGap * Double(max(sides[c].count - 1, 0))
        }
        // A back runs along the side row, which a side state in a column it crosses, or beneath its target, would
        // stand in. Such a back goes round instead: out of its source's far edge, along a channel beyond the side
        // row, in through the gap beside its target's column, and into the target's far edge from close by.
        let round: [Bool] = transitions.indices.map { k in
            let (u, j) = (colOf(transitions[k].from), colOf(transitions[k].to))
            return moves[k] == .back && (min(u, j)...max(u, j)).contains { $0 != u && !sides[$0].isEmpty }
        }
        // The transitions between the rows in each column, in the order they stand.
        let verticals: [[Int]] = main.indices.map { c in
            transitions.indices.filter { (moves[$0] == .drop || moves[$0] == .rise) && colOf(transitions[$0].from) == c }
        }
        let colLen: [Double] = main.indices.map { c in
            let chips = verticals[c].map(chipLen).max() ?? 0
            // Down the frame, two labelled arrows between a state and its side state stack: each label stands past
            // its own arrow, so the column holds both labels and the step between the arrows.
            let both = verticals[c].filter(labelled).map(chipLen)
            let stacked = axis.down && both.count == 2 ? both.reduce(0, +) + 2 * S.beside + S.portStep : 0
            return max(len[main[c]], sidesLen(c), chips, stacked)
        }
        var ca = [along0 + S.startRoom + colLen[0] / 2]
        for c in 1..<max(main.count, 1) {
            var gap = S.gapMin
            for (k, t) in transitions.enumerated() where moves[k] == .step && colOf(t.from) == c - 1 {
                gap = max(gap, chipLen(k) + S.stepSpare)
            }
            var between = max(colLen[c - 1] / 2 + colLen[c] / 2 + S.colGap, len[main[c - 1]] / 2 + len[main[c]] / 2 + gap)
            // A back along the side row between neighbors needs room for its label on the way.
            for (k, t) in transitions.enumerated() {
                let (u, j) = (colOf(t.from), colOf(t.to))
                if moves[k] == .back, min(u, j) == c - 1, max(u, j) == c, chipLen(k) > 0 {
                    between = max(between, len[t.from] / 2 + chipLen(k) + S.backSpare)
                }
            }
            ca.append(ca[c - 1] + between)
        }

        // Lanes on the near side: the shorter spans nearer the line, so they nest.
        func spanOf(_ k: Int) -> Int { abs(colOf(transitions[k].from) - colOf(transitions[k].to)) }
        let overs = transitions.indices.filter { moves[$0] == .over }.sorted { (spanOf($0), $0) < (spanOf($1), $1) }
        func laneOf(_ k: Int) -> Int { overs.firstIndex(of: k) ?? 0 }
        let overDepth = overs.map(chipDepth).max() ?? 0
        var lane0 = max(S.lane0, overDepth / 2 + S.laneClear)
        if startsOnTop { lane0 = max(lane0, S.startReach + S.startDot + S.laneClear) }
        let pitch = max(S.lane, overDepth + S.laneClear)
        // The main line's near edge, across.
        let mainC = overs.isEmpty
            ? across0 + (startsOnTop ? S.startReach + S.startDot : 0)
            : across0 + lane0 + pitch * Double(overs.count - 1) + overDepth / 2
        func laneC(_ lane: Int) -> Double { mainC - lane0 - pitch * Double(lane) }

        // The rows: the gap between them holds the labels on the arrows there.
        let rowGap = main.indices.map { c -> Double in
            let ds = verticals[c].map(chipDepth).filter { $0 > 0 }
            // Two labels stand side by side; more stand one after another.
            return ds.count == 2 ? ds.max()! + S.rowSpare : ds.reduce(0, +) + S.rowSpare + S.stackGap * Double(max(ds.count - 1, 0))
        }.reduce(S.rowGap) { max($0, $1) }
        // The main line is as deep as its deepest state; each stands on its middle.
        let mainDepth = main.map { depth[$0] }.max() ?? 0
        let sideC = mainC + mainDepth + rowGap

        var rects = [CGRect](repeating: .zero, count: n)
        for (c, s) in main.enumerated() {
            rects[s] = axis.rect(ca[c] - len[s] / 2, mainC + (mainDepth - depth[s]) / 2, len[s], depth[s])
            var a = ca[c] - sidesLen(c) / 2
            for side in sides[c] {
                rects[side] = axis.rect(a, sideC, len[side], depth[side])
                a += len[side] + S.sideGap
            }
        }
        func span(_ s: Int) -> Span { axis.span(rects[s]) }

        // Where each transition meets each edge.
        var nears: [Port] = [], fars: [Port] = [], flanks: [Port] = [], outs: [Port] = []
        if startsOnTop {
            nears.append(Port(state: start, rank: (-1, 0), of: .start))
        } else if states[start].under != nil {
            flanks.append(Port(state: start, rank: (-1, 0), of: .start))
        }
        for (k, t) in transitions.enumerated() {
            let (u, j) = (colOf(t.from), colOf(t.to))
            switch moves[k] {
            case .step: break
            case .over:
                let lane = laneOf(k)
                // Along a near edge: the ends leading back first, the inner lanes first; then those leading on, the
                // inner lanes last. Every lane then clears every other's ends.
                func rank(_ toward: Int) -> (Int, Int) { toward < 0 ? (0, lane) : (1, -lane) }
                nears.append(Port(state: t.from, rank: rank(j - u), of: .from(k)))
                nears.append(Port(state: t.to, rank: rank(u - j), of: .to(k)))
            case .drop, .rise:
                let drop = moves[k] == .drop
                let (onLine, side) = drop ? (t.from, t.to) : (t.to, t.from)
                // Ranked by where the side state stands, a rise just after a drop to the same one; whole units of a
                // hundredth keep the order Tug's whole pixels give.
                fars.append(Port(state: onLine, rank: (1, Int((span(side).a0 * 100).rounded()) * 2 + (drop ? 0 : 1)),
                                 of: drop ? .from(k) : .to(k)))
            case .back:
                // Into the target's far edge from the side it comes from; out of the source's flank, the nearer
                // targets nearer the line.
                fars.append(Port(state: t.to, rank: u < j ? (0, -u) : (2, -u), of: .to(k)))
                if round[k] {
                    outs.append(Port(state: t.from, rank: (0, j), of: .from(k)))
                } else {
                    flanks.append(Port(state: t.from, rank: (j > u ? 1 : 0, abs(j - u)), of: .from(k)))
                }
            }
        }
        func edgeAlong(_ s: Int) -> (mid: Double, lo: Double, hi: Double) {
            let r = span(s)
            return (r.aMid, r.a0 + S.portInset, r.a1 - S.portInset)
        }
        let nearAt = S.place(nears, step: S.portStep, edge: edgeAlong)
        let farAt = S.place(fars, step: S.portStep, edge: edgeAlong)
        let outAt = S.place(outs, step: S.portStep, edge: edgeAlong)
        // A flank holds the ends leaving it on one side; the two sides are spread apart.
        func edgeAcross(_ s: Int) -> (mid: Double, lo: Double, hi: Double) {
            let r = span(s)
            return (r.cMid, r.c0 + S.radius / 2, r.c1 - S.radius / 2)
        }
        let flankAt = S.place(flanks.filter { $0.rank.0 != 1 }, step: S.flankStep, edge: edgeAcross)
            + S.place(flanks.filter { $0.rank.0 == 1 }, step: S.flankStep, edge: edgeAcross)

        // Each column's reach along the line, its side states included, and the channels beyond the side row, one
        // per back that goes round.
        func colReach(_ c: Int) -> (lo: Double, hi: Double) {
            let r = span(main[c])
            return sides[c].reduce((r.a0, r.a1)) { acc, s in (min(acc.0, span(s).a0), max(acc.1, span(s).a1)) }
        }
        let sideFar = (0..<n).filter { states[$0].under != nil }.map { span($0).c1 }.reduce(sideC) { max($0, $1) }
        var channel = [Double](repeating: 0, count: transitions.count)
        var reach = sideFar + S.roundClear
        for k in transitions.indices where round[k] {
            channel[k] = reach + chipDepth(k) / 2
            reach += chipDepth(k) + S.roundClear
        }

        // Each transition's path and where its chip sits.
        var paths: [[CGPoint]] = [], chips: [CGPoint?] = []
        for (k, t) in transitions.enumerated() {
            let (a, b) = (span(t.from), span(t.to))
            var pts: [CGPoint]
            var chipAt: CGPoint
            switch moves[k] {
            case .step:
                let c = a.cMid
                let (a0, a1) = b.a0 > a.a0 ? (a.a1, b.a0) : (a.a0, b.a1)
                pts = [axis.pt(a0, c), axis.pt(a1, c)]
                chipAt = axis.pt((a0 + a1) / 2, c)
            case .over:
                let lc = laneC(laneOf(k))
                let sa = S.at(nearAt, .from(k)) ?? a.aMid, ta = S.at(nearAt, .to(k)) ?? b.aMid
                pts = [axis.pt(sa, a.c0), axis.pt(sa, lc), axis.pt(ta, lc), axis.pt(ta, b.c0)]
                chipAt = axis.pt((sa + ta) / 2, lc)
            case .drop, .rise:
                let drop = moves[k] == .drop
                let (onLine, side) = drop ? (a, b) : (b, a)
                let p = S.at(farAt, drop ? .from(k) : .to(k)) ?? onLine.aMid
                // Clamped by hand: a side state shorter than two insets has no range.
                let ps = max(min(p, side.a1 - S.portInset), side.a0 + S.portInset)
                let (c0, c1) = (onLine.c1, side.c0)
                if abs(p - ps) < 1e-9 {
                    pts = [axis.pt(p, c0), axis.pt(p, c1)]
                } else {
                    let mid = (c0 + c1) / 2
                    pts = [axis.pt(p, c0), axis.pt(p, mid), axis.pt(ps, mid), axis.pt(ps, c1)]
                }
                if !drop { pts.reverse() }
                let these = verticals[colOf(t.from)].filter(labelled)
                if these.count == 2 {
                    // Two labels in one gap stand beside their arrows, each on its outer side, so neither covers the
                    // other's arrow.
                    func port(_ v: Int) -> Double { S.at(farAt, moves[v] == .drop ? .from(v) : .to(v)) ?? 0 }
                    let other = these[0] == k ? these[1] : these[0]
                    let outward = port(k) <= port(other) ? -1.0 : 1.0
                    chipAt = axis.pt(p + outward * (chipLen(k) / 2 + S.beside), (c0 + c1) / 2)
                } else {
                    // Otherwise the labels stand one after another.
                    let total = these.map(chipDepth).reduce(0, +)
                    let space = (c1 - c0 - total) / Double(these.count + 1)
                    let before = these.prefix { $0 != k }
                    let cc = c0 + space * (Double(before.count) + 1) + before.map(chipDepth).reduce(0, +) + chipDepth(k) / 2
                    chipAt = axis.pt(p, cc)
                }
            case .back:
                if round[k] {
                    let (u, j) = (colOf(t.from), colOf(t.to))
                    let sa = S.at(outAt, .from(k)) ?? a.aMid, ta = S.at(farAt, .to(k)) ?? b.aMid
                    // The gap between the target's column and the next one toward the source.
                    let g = u > j ? (colReach(j).hi + colReach(j + 1).lo) / 2 : (colReach(j - 1).hi + colReach(j).lo) / 2
                    let (cf, ci) = (channel[k], b.c1 + S.roundIn)
                    pts = [axis.pt(sa, a.c1), axis.pt(sa, cf), axis.pt(g, cf), axis.pt(g, ci), axis.pt(ta, ci), axis.pt(ta, b.c1)]
                    chipAt = axis.pt((sa + g) / 2, cf)
                } else {
                    let sa = b.a0 > a.a0 ? a.a1 : a.a0
                    let c = S.at(flankAt, .from(k)) ?? a.cMid
                    let ta = S.at(farAt, .to(k)) ?? b.aMid
                    pts = [axis.pt(sa, c), axis.pt(ta, c), axis.pt(ta, b.c1)]
                    chipAt = axis.pt((sa + ta) / 2, c)
                }
            }
            paths.append(pts)
            chips.append(labelled(k) ? chipAt : nil)
        }

        // The start: a dot and a short arrow into its state.
        let s0 = span(start)
        var startPts: [CGPoint] = startsOnTop
            ? { let a = S.at(nearAt, .start) ?? s0.aMid; return [axis.pt(a, s0.c0 - S.startReach), axis.pt(a, s0.c0)] }()
            : { let c = S.at(flankAt, .start) ?? s0.cMid; return [axis.pt(s0.a0 - S.startReach, c), axis.pt(s0.a0, c)] }()

        // A wide chip may reach back past the first state: the figure moves on along the line to keep it in.
        func chipRect(_ k: Int, _ c: CGPoint) -> CGRect {
            CGRect(x: c.x - chip[k].width / 2, y: c.y - chip[k].height / 2, width: chip[k].width, height: chip[k].height)
        }
        var extents = rects + chips.enumerated().compactMap { k, c in c.map { chipRect(k, $0) } }
        extents += paths.flatMap { $0 }.map { CGRect(origin: $0, size: .zero) }
        let first = min(extents.map { axis.span($0).a0 }.min() ?? along0, axis.along(startPts[0]) - S.startDot)
        let by = max(along0 - first, 0)
        if by > 0 {
            rects = rects.map { $0.offsetBy(dx: axis.down ? 0 : by, dy: axis.down ? by : 0) }
            extents = extents.map { $0.offsetBy(dx: axis.down ? 0 : by, dy: axis.down ? by : 0) }
            paths = paths.map { $0.map { axis.shifted($0, by) } }
            chips = chips.map { $0.map { axis.shifted($0, by) } }
            startPts = startPts.map { axis.shifted($0, by) }
        }
        let dot = CGRect(x: startPts[0].x - S.startDot, y: startPts[0].y - S.startDot, width: 2 * S.startDot, height: 2 * S.startDot)
        extents.append(dot)
        let body = extents.map { Double($0.maxX) }.max() ?? 0
        let width = max(body, titleWidth)
        let height = extents.map { Double($0.maxY) }.max() ?? top
        return Figure(axis: axis, rects: rects, subs: subs, paths: paths, labels: labels, chips: chips, chipSizes: chip,
                      start: startPts, startsAcross: startsOnTop, width: width, body: body, height: height)
    }

    // MARK: Drawing

    /// The parts of this diagram laid out in a box `size` wide and high, centered on the origin, in draw order: the
    /// title; each state's box, ring, name and sub, in a group of its own; the start's dot and arrow; each
    /// transition's line, the dot it leaves from and its head; then every label's chip and its lines, over the lines.
    /// `limits` holds `s` (nil: the frame's floor and cap); a binding floor and a figure past the box are noted under
    /// `path`.
    func layout(in size: (w: Double, h: Double), title: String?, id: String, path: String, env: Env,
                limits: ClosedRange<Double>? = nil, notes: inout [String]) -> [Pen.Part] {
        typealias S = StatesForm
        let m = Fit.Units(env: env)
        let (W, H) = size
        let F = min(env.width, env.height)
        let range = limits ?? (S.floorShare * F)...(S.capShare * F)
        func fitted(_ f: Figure) -> Double { min(W / max(f.width, 1e-9), H / max(f.height, 1e-9)) }
        // A written `orient` is drawn as written; with none, the figure is laid out both ways and drawn in the one
        // whose measure is larger, held to the cap, so where both reach it the figure is drawn across.
        let fig: Figure
        switch orient {
        case .horizontal?: fig = figure(axis: .across, title: title, metrics: m)
        case .vertical?: fig = figure(axis: .downward, title: title, metrics: m)
        case nil:
            let across = figure(axis: .across, title: title, metrics: m)
            let down = figure(axis: .downward, title: title, metrics: m)
            fig = min(fitted(down), range.upperBound) > min(fitted(across), range.upperBound) ? down : across
        }
        var s = fitted(fig)
        let atFloor = s < range.lowerBound
        s = min(max(s, range.lowerBound), range.upperBound)

        // The figure stands centered in its box.
        // A title wider than the box at the floor is cut to it, and the figure stands centered on what is drawn.
        let shown = max(fig.body, min(fig.width, W / s))
        let ox = -shown * s / 2, oy = -fig.height * s / 2
        func p(_ u: CGPoint) -> CGPoint { CGPoint(x: ox + Double(u.x) * s, y: oy + Double(u.y) * s) }
        func r(_ u: CGRect) -> CGRect { CGRect(origin: p(u.origin), size: CGSize(width: Double(u.width) * s, height: Double(u.height) * s)) }
        let lhName = m.lineHeight(1), lhValue = m.lineHeight(S.subType)

        var parts: [Pen.Part] = []
        func add(_ id: String, _ group: String, _ path: String, _ mark: Pen.Mark) { parts.append(.init(id: id, group: group, path: path, mark: mark)) }
        func text(_ string: String, x: Double, top: Double, mult: Double, role: Pen.Role, align: WordAlign = .center) -> Pen.Mark {
            .text(string, at: CGPoint(x: x, y: m.middle(top: top, mult) * s + oy), size: mult * s, align: align, role: role, mono: false)
        }

        var cut: String?
        if let title {
            let (line, wasCut) = m.cut(title, S.titleType, within: shown)
            if wasCut { cut = title }
            add("\(id)/title", id, "\(path).title", text(line, x: ox, top: 0, mult: S.titleType, role: .name, align: .left))
        }

        for (i, state) in states.enumerated() {
            let group = "\(id)/state-\(i + 1)"
            let box = fig.rects[i]
            let rad = min(S.radius, Double(box.height) / 2, Double(box.width) / 2)
            add("\(group)/box", group, state.path, .state(r(box), radius: rad * s, tone: state.tone))
            if state.end {
                let inner = box.insetBy(dx: S.endInset, dy: S.endInset)
                add("\(group)/ring", group, state.path, .ring(r(inner), radius: max(rad - S.endInset, 0) * s, tone: state.tone))
            }
            let sub = fig.subs[i]
            let textH = lhName + (sub.isEmpty ? 0 : S.lineGap + Double(sub.count) * lhValue + Double(sub.count - 1) * S.lineGap)
            let textTop = Double(box.minY) + (Double(box.height) - textH) / 2
            let cx = Double(p(CGPoint(x: box.midX, y: 0)).x)
            add("\(group)/name", group, "\(state.path).name", text(state.name, x: cx, top: textTop, mult: 1, role: .text))
            for (j, line) in sub.enumerated() {
                add("\(group)/sub-\(j + 1)", group, "\(state.path).sub",
                    text(line, x: cx, top: textTop + lhName + S.lineGap + Double(j) * (lhValue + S.lineGap), mult: S.subType, role: .cellSub))
            }
        }

        // An arrow along `pts`: its line stops inside its head, which covers its end.
        func arrow(_ base: String, _ path: String, _ pts: [CGPoint], tone: Pen.Tone?, dashed: Bool) {
            guard pts.count >= 2, let tip = pts.last else { return }
            let prev = pts[pts.count - 2]
            let (dx, dy) = (Double(tip.x - prev.x), Double(tip.y - prev.y))
            let direction: Pen.Direction = abs(dx) >= abs(dy) ? (dx >= 0 ? .right : .left) : (dy >= 0 ? .down : .up)
            let back = S.headLength - S.headOverlap
            let d = hypot(dx, dy)
            var line = pts
            if d > 0 { line[line.count - 1] = CGPoint(x: Double(tip.x) - dx / d * back, y: Double(tip.y) - dy / d * back) }
            add("\(base)/line", id, path, .route(line.map(p), radius: S.elbow * s, width: S.lineWidth * s, tone: tone, dashed: dashed))
            add("\(base)/head", id, path, .head(tip: p(tip), direction: direction, length: S.headLength * s, half: S.headHalf * s,
                                                width: S.lineWidth * s, tone: tone))
        }

        // The start: a dot and a short arrow into its state.
        let dot = fig.start[0]
        let toward = fig.axis.pt(fig.startsAcross ? 0 : 1, fig.startsAcross ? 1 : 0)
        add("\(id)/start/dot", id, "\(path).start", .dot(center: p(dot), radius: S.startDot * s, tone: nil))
        arrow("\(id)/start", "\(path).start",
              [CGPoint(x: dot.x + toward.x * S.startDot, y: dot.y + toward.y * S.startDot), fig.start[1]], tone: nil, dashed: false)

        // The transitions, then their labels over them.
        for (k, t) in transitions.enumerated() {
            let base = "\(id)/transition-\(k + 1)"
            arrow(base, t.path, fig.paths[k], tone: t.tone, dashed: t.dashed)
            add("\(base)/dot", id, t.path, .dot(center: p(fig.paths[k][0]), radius: S.originDot * s, tone: t.tone))
        }
        for (k, t) in transitions.enumerated() {
            guard let c = fig.chips[k] else { continue }
            let base = "\(id)/transition-\(k + 1)"
            let size = fig.chipSizes[k]
            add("\(base)/chip", id, "\(t.path).label", .chip(r(CGRect(x: c.x - size.width / 2, y: c.y - size.height / 2,
                                                                     width: size.width, height: size.height))))
            let x = Double(p(c).x)
            for (j, line) in fig.labels[k].enumerated() {
                let top = Double(c.y) - Double(size.height) / 2 + S.chipPadY + Double(j) * (lhValue + S.lineGap)
                add("\(base)/label-\(j + 1)", id, "\(t.path).label", text(line, x: x, top: top, mult: S.subType, role: .text))
            }
        }

        if atFloor {
            notes.append("`\(path)` is drawn at its least type, \(String(format: "%.1f", range.lowerBound)) px"
                         + (cut.map { "; cut to fit: \($0)" } ?? ""))
        } else if let cut {
            notes.append("`\(path)`: cut to fit: \(cut)")
        }
        let budget = fig.axis.down ? S.mainDown : S.mainAcross
        if main.count > budget {
            notes.append("`\(path)` has \(main.count) states on the main line; it reads well with at most \(budget) "
                         + (fig.axis.down ? "down" : "across") + " the frame, so split it into two figures")
        }
        for m in main {
            let beside = states.indices.filter { states[$0].under == m }.count
            if beside > S.sidesBeside {
                notes.append("`\(path)` has \(beside) side states beside `\(states[m].id)`; it reads well with at most \(S.sidesBeside)")
            }
        }
        let lanes = moves.filter { $0 == .over }.count
        if lanes > S.laneBudget {
            notes.append("`\(path)` has \(lanes) lanes over the main line; it reads well with at most \(S.laneBudget), so reorder its states or split it into two figures")
        }
        if shown * s > W + 0.5 || fig.height * s > H + 0.5 {
            notes.append("`\(path)` runs past its box" + (atFloor ? " at its least type" : ""))
        }
        return parts
    }
}
