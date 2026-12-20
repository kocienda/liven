import Foundation

/// A cast member use's param that moves in time: how its value is had at any moment of the movie. Its formulas are the
/// member's `frame` formulas and the `let`s and `fn`s of its block, which read it as the hole `$name`; the scene gives
/// each its value in the frame through `Scene.paramResolver`, by the thing being drawn and so its use.
struct ParamTrack {
    /// The value it rests at, from the use's `with` or the member's default; nil for one given a formula.
    var rest: Bingo.Value?
    /// The `with` formula that gives it, worked out in each frame in the movie's scope at the use's own time.
    var formula: Bingo.Kept?
    /// For a formula: whether the member's default is a point, so the formula gives one; else a number.
    var point = false
    /// The gos that ease it, in the order they run, each from the value it has at the go's start.
    var segments: [Segment] = []

    /// One go's ease of the param: in the use's own time from `start` for `dur`, from `from` to `to` by `ease`
    /// (in-out cubic where the go gives none), and the stretch of the movie's time it runs over, `scene`.
    struct Segment {
        var start: Double, dur: Double
        var from: Bingo.Value, to: Bingo.Value
        var ease: Curve?
        var scene: ClosedRange<Double>
    }

    /// A go's ease as the go reader gives it, before the value it starts from is known.
    struct Go {
        var start: Double, dur: Double
        var to: Bingo.Value
        var ease: Curve?
        var scene: ClosedRange<Double>
    }

    init(_ live: CastMembers.LiveParam, gos: [Go] = []) {
        switch live {
        case .formula(let kept, let point):
            formula = kept
            self.point = point
        case .rest(let value):
            rest = value
            if case .point = value { point = true }
        }
        // Each go starts from the value the param has at its start, mid-ease or not.
        for go in gos {
            let from = value(at: go.start)
            segments.append(Segment(start: go.start, dur: go.dur, from: from, to: go.to, ease: go.ease, scene: go.scene))
        }
    }

    /// Its value at `u` in the use's own time, where no formula gives it: the last go started by then, eased or
    /// past its end; before any, its rest value.
    func value(at u: Double) -> Bingo.Value {
        guard let s = segments.last(where: { $0.start <= u }) else { return rest ?? .number(0) }
        let raw = s.dur > 0 ? (u - s.start) / s.dur : 1
        guard raw < 1 else { return s.to }
        let k = s.ease?.value(raw) ?? inOutCubic(raw)
        switch (s.from, s.to) {
        case (.number(let a), .number(let b)): return .number(a + (b - a) * k)
        case (.point(let ax, let ay), .point(let bx, let by)): return .point(ax + (bx - ax) * k, ay + (by - ay) * k)
        default: return s.to
        }
    }
}

extension MomentMemo {
    /// A moving param's value in a pass: by its use's group, its name as a formula reads it, the symbol `$name`,
    /// the exact time and strictness.
    struct ParamKey: Hashable {
        let use: Int
        let name: Bingo.Symbol
        let t: UInt64
        let strict: Bool
    }
}

extension Scene {
    /// The value of the param `name` that the use `groups[use]` moves in time, at scene time `t`: its formula worked
    /// out at the time things directly inside the use run on, its readers reading as the use stands. Kept for the
    /// pass, so a param read by every shape of a use is worked out once a frame; outside a pass nothing is kept.
    func paramValue(use: Int, _ name: String, at t: Double, strict: Bool) throws -> Bingo.Value {
        try paramValue(use: use, symbol: Bingo.Symbol("$" + name), at: t, strict: strict)
    }

    /// `paramValue` by the symbol a formula reads the param as, `$name`: what is kept is asked before anything of
    /// the param is looked up, so a read after the pass's first makes no text and copies no track.
    func paramValue(use: Int, symbol: Bingo.Symbol, at t: Double, strict: Bool) throws -> Bingo.Value {
        let memo = MomentMemo.current
        let key = MomentMemo.ParamKey(use: use, name: symbol, t: t.bitPattern, strict: strict)
        if let known = memo?.params[key] { return known }
        // A scene that reads no other moment has no `MomentMemo`; its frame's own memo keeps the value instead.
        let frame = memo == nil ? FrameLetMemo.current : nil
        let frameKey = FrameLetMemo.ParamKey(scene: ObjectIdentifier(self), key: key)
        if let known = frame?.params[frameKey] { return known }
        let name = String(symbol.text.dropFirst())
        guard let track = paramTracks[use]?[name] else {
            throw LivenError("`$\(name)` is no param `\(groups[use].name)` moves in time")
        }
        let value: Bingo.Value
        if let kept = track.formula {
            let parent = groupAt(use).pointee.parent
            // A param's formula is its use's own, so `material('key')` reads the use.
            let got = try kept.evaluate(t: innerTime(use, t), pose: nil, read: { Scene.isFixed($0.what) ? try self.readFixed($0, for: kept, own: .group(use)) : try self.read($0, for: kept, parent: parent, at: t) }, strict: strict)
            switch (got, track.point) {
            case (.number, false), (.point, true):
                value = got
            default:
                guard !strict else {
                    throw LivenError("`\(kept.path)`: the cast member's `\(name)` is \(track.point ? "a point" : "a number"), and this gives \(got.kind)")
                }
                value = track.point ? .point(0, 0) : .number(0)
            }
        } else {
            value = track.value(at: innerTime(use, t))
        }
        memo?.params[key] = value
        frame?.params[frameKey] = value
        return value
    }

    /// What a formula of `a` reads `$name` through at scene time `t`: the params of the use `a` is in; nil for a
    /// thing in no use whose params move.
    func paramResolver(for a: Actor, at t: Double, strict: Bool) -> ((Bingo.Symbol) throws -> Bingo.Value)? {
        guard let use = a.paramUse else { return nil }
        return { symbol in try self.paramValue(use: use, symbol: symbol, at: t, strict: strict) }
    }

    public func paramReading(_ name: String, of use: String, at t: Double) -> [Double]? {
        guard let i = paramTracks.keys.first(where: { groups[$0].name == use }), paramTracks[i]?[name] != nil,
              let value = try? paramValue(use: i, name, at: t, strict: false) else { return nil }
        switch value {
        case .number(let x): return [x]
        case .point(let x, let y): return [x, y]
        default: return nil
        }
    }
}
