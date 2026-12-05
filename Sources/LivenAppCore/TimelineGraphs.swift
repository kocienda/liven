// The timeline's graph lanes: under the row of a thing a `frame` formula or a simulation moves, opened from the
// names' column, one lane a key, each drawing that key's value over the whole scene as the engine's run holds it. A
// number is one line and a point two, its x and its y, each scaled to its own range, with its least and its greatest
// marked; the pointer reads the value at its time. A lane is read-only: it is a graph, not a keyframe editor, so no
// press on it selects or drags anything.

import Foundation
import LivenKit

/// One lane: a key of one thing, its value at every frame, as lines to draw.
public struct TimelineGraph: Equatable {
    /// One line of a lane: a number's, or one element of a point's.
    public struct Line: Equatable {
        /// `x` or `y` for a point's element; empty for a number.
        public let name: String
        /// Its value at each frame, nil where the thing has none.
        public let values: [Double?]
        /// The frame and value of its least and its greatest, the first where several tie; nil for a line with no
        /// value at all.
        public let least: (frame: Int, value: Double)?
        public let greatest: (frame: Int, value: Double)?

        init(name: String, values: [Double?]) {
            self.name = name
            self.values = values
            var lo: (Int, Double)?, hi: (Int, Double)?
            for (k, v) in values.enumerated() {
                guard let v else { continue }
                if lo == nil || v < lo!.1 { lo = (k, v) }
                if hi == nil || v > hi!.1 { hi = (k, v) }
            }
            least = lo.map { (frame: $0.0, value: $0.1) }
            greatest = hi.map { (frame: $0.0, value: $0.1) }
        }

        public static func == (a: Line, b: Line) -> Bool {
            a.name == b.name && a.values == b.values && a.least?.frame == b.least?.frame && a.greatest?.frame == b.greatest?.frame
        }

        /// How far up the lane `value` stands, from 0 at its least to 1 at its greatest; a line that never changes
        /// stands at the middle.
        public func level(_ value: Double) -> Double {
            guard let lo = least?.value, let hi = greatest?.value, hi - lo > 1e-12 else { return 0.5 }
            return (value - lo) / (hi - lo)
        }
    }

    /// The key: `at`, `size`, `tilt`, `opacity`, `place`, `velocity` or a state's name.
    public let key: String
    /// Its words at the lane's left: the inspector's for a formula's key, `Place` and `Velocity`, a state as named.
    public let label: String
    public let fps: Double
    /// The run's values, frame `k` at `k / fps`.
    public let values: [Bingo.Value?]
    /// One line for a number, two for a point.
    public let lines: [Line]

    public init(key: String, run: ValueRun) {
        self.key = key
        label = TimelineGraphs.label(key)
        fps = run.fps
        values = run.values
        // A scale is two lines, its x and its y, even where a formula gives it as one number for both.
        let point = key == "scale" || run.values.contains { if case .point? = $0 { return true } else { return false } }
        if key == "scale" {
            let pair = run.values.map { v -> (Double, Double)? in
                switch v {
                case .point(let x, let y)?: return (x, y)
                case .number(let k)?: return (k, k)
                default: return nil
                }
            }
            lines = [Line(name: "x", values: pair.map { $0?.0 }), Line(name: "y", values: pair.map { $0?.1 })]
        } else if point {
            lines = [
                Line(name: "x", values: run.values.map { if case .point(let x, _)? = $0 { return x } else { return nil } }),
                Line(name: "y", values: run.values.map { if case .point(_, let y)? = $0 { return y } else { return nil } }),
            ]
        } else {
            lines = [Line(name: "", values: run.values.map { if case .number(let n)? = $0 { return n } else { return nil } })]
        }
    }

    /// The frame at or before `t`, held to the run, as the run reads it.
    public func frame(at t: Double) -> Int {
        ValueRun(key: key, fps: fps, values: values).frame(at: t)
    }

    /// What the pointer reads over the lane at `t`: the frame's time and the value, `—` where there is none.
    public func reading(at t: Double) -> String {
        guard !values.isEmpty else { return "" }
        let k = frame(at: t)
        let value = values[k].map(ValueText.short) ?? "—"
        return String(format: "%.2f s", Double(k) / fps) + "  \(label) \(value)"
    }
}

public enum TimelineGraphs {
    /// A lane's height: room for two lines to be told apart and the marks of their least and greatest.
    public static let height = 60.0
    /// The room kept clear at a lane's top and foot, so a line at its least or greatest is not on the lane's edge.
    public static let pad = 8.0

    /// Which row's lanes are open: a written row by its address, a copy's row by its address and its copy.
    public struct Key: Hashable {
        public let address: SceneFile.Address
        public let copy: Int?
        public init(_ row: TimelineRow) {
            address = row.address
            copy = row.copy
        }
    }

    /// A key's words at the lane's left.
    public static func label(_ key: String) -> String {
        switch key {
        case "place": return "Place"
        case "velocity": return "Velocity"
        default: return Scene.frameKeys.contains(key) ? Framing.label(key) : key
        }
    }

    /// The thing a row stands for, as a run asks for it: its address, and for a copy's row which copy.
    static func thing(_ row: TimelineRow) -> RunThing { .address(row.address, copy: row.copy) }

    /// The keys a row graphs: its `frame` formulas' keys, then a simulated thing's place, velocity and states. Empty
    /// for a thing moved only by its acts, whose row opens no lane. A color and a text are words, and a path's points a list, not a line on a
    /// scale, so they open none: In Each Frame shows their value at the playhead.
    public static func keys(of row: TimelineRow, in drawing: Drawing?) -> [String] {
        guard let keys = drawing?.runKeys(of: thing(row)), !keys.isEmpty else { return [] }
        return keys.keys.filter { !unlined.contains($0) }
    }

    /// The `frame` keys whose values are words, or a path's points, which no lane draws.
    public static let unlined: Set<String> = ["color", "stroke", "text", "through"]

    /// A row's lanes, one a key, from the drawing's runs: nothing is worked out a second time. A key whose values are
    /// lists or points in three dimensions is no line on a scale, so it opens none.
    public static func graphs(of row: TimelineRow, in drawing: Drawing?) -> [TimelineGraph] {
        guard let drawing else { return [] }
        return keys(of: row, in: drawing).compactMap { key in
            guard let run = drawing.run(of: thing(row), key: key), !run.values.contains(where: unlinedValue) else { return nil }
            return TimelineGraph(key: key, run: run)
        }
    }

    /// Whether a value is one no lane draws: a list or a point in three dimensions.
    static func unlinedValue(_ v: Bingo.Value?) -> Bool {
        switch v {
        case .list?, .point3?: return true
        default: return false
        }
    }

    /// Where a line's value stands in a lane `height` tall whose top is at 0, the greatest nearest the top.
    public static func y(_ value: Double, of line: TimelineGraph.Line, height: Double = height) -> Double {
        pad + (1 - line.level(value)) * (height - 2 * pad)
    }
}

/// The rows shown and the lanes open under them, stacked top to bottom: where each stands, and what is at a height.
/// A row is `TimelineHeights.row` tall and each of its open lanes `TimelineGraphs.height`.
public struct TimelineStack: Equatable {
    /// What is at a height: a row, or one of the lanes under a row.
    public enum Hit: Equatable {
        case row(Int)
        case lane(row: Int, lane: Int)
    }

    /// How many lanes stand under each row.
    public let lanes: [Int]
    /// Each row's top.
    private let tops: [Double]
    /// The whole height.
    public let height: Double

    /// The stack of `count` rows with `lanes(i)` lanes open under row `i`.
    public init(count: Int, lanes: (Int) -> Int = { _ in 0 }) {
        let counts = (0..<count).map(lanes)
        var tops: [Double] = []
        var y = 0.0
        for n in counts {
            tops.append(y)
            y += TimelineHeights.row + Double(n) * TimelineGraphs.height
        }
        self.lanes = counts
        self.tops = tops
        height = y
    }

    /// The rows shown, with the lanes open of those `open` names, each row's lane count its graphs'.
    public init(rows: [TimelineRow], open: Set<TimelineGraphs.Key>, graphs: (TimelineRow) -> Int) {
        self.init(count: rows.count) { open.contains(TimelineGraphs.Key(rows[$0])) ? graphs(rows[$0]) : 0 }
    }

    /// Row `i`'s top.
    public func top(of i: Int) -> Double { tops.indices.contains(i) ? tops[i] : height }

    /// Lane `k` under row `i`: its top.
    public func top(of i: Int, lane k: Int) -> Double { top(of: i) + TimelineHeights.row + Double(k) * TimelineGraphs.height }

    /// What is at `y`; nil above the first row and below the last lane.
    public func hit(at y: Double) -> Hit? {
        guard y >= 0, y < height, !tops.isEmpty else { return nil }
        var lo = 0, hi = tops.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if tops[mid] <= y { lo = mid } else { hi = mid - 1 }
        }
        let inside = y - tops[lo]
        if inside < TimelineHeights.row { return .row(lo) }
        return .lane(row: lo, lane: min(Int((inside - TimelineHeights.row) / TimelineGraphs.height), lanes[lo] - 1))
    }

    /// The row at `y`, a lane counting as its row's; nil above the first and below the last.
    public func row(at y: Double) -> Int? {
        switch hit(at: y) {
        case .row(let i)?, .lane(let i, _)?: return i
        case nil: return nil
        }
    }

    /// The gap between rows nearest `y`, from 0 above the first row to the row count below the last: where a row
    /// dragged in the names' column would be dropped. A lane goes with its row, so the gap under a row is under its
    /// lanes.
    public func gap(at y: Double) -> Int {
        guard !tops.isEmpty else { return 0 }
        let edges = tops + [height]
        return edges.indices.min { abs(edges[$0] - y) < abs(edges[$1] - y) }!
    }
}
