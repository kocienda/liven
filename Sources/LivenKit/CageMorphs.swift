import Foundation
import LivenEngine
import simd

/// Whether a load blends a cage whose `frame.points` moves its points by its use's params on the GPU, from shapes
/// baked once (`Scene.cageMorphs`), where those points are a straight blend of the params. On by default; a test and
/// `liven timing --rebuild-cages` withhold it for the length of a body, so every moving cage is smoothed again from
/// its points in each frame, the exact path the blend is held against. Read on the loading thread when a `Scene` is
/// made and kept as `Scene.morphsCages`. Nothing in the app sets it.
public enum CageMorphing {
    private static let slot = "liven.cage-morphing-off"

    /// Whether morphing is on for a load made on this thread now.
    public static var isOn: Bool { Thread.current.threadDictionary[slot] == nil }

    /// Runs `body` with morphing off for every load it makes on this thread.
    public static func withheld<T>(_ body: () throws -> T) rethrows -> T {
        let dictionary = Thread.current.threadDictionary
        let outer = dictionary[slot]
        dictionary[slot] = true
        defer { if outer == nil { dictionary.removeObject(forKey: slot) } }
        return try body()
    }
}

extension Scene {
    /// One amount a cage's shapes are blended by: a component of one of its use's moving params, 0 for a number's
    /// value and 0 or 1 for a point's x or y.
    struct MorphAmount: Equatable {
        var param: String
        var component: Int
    }

    /// A moving cage's shapes, found when the movie is read: each amount's value at the movie's start, the control
    /// points there, landed, and how far each amount moves each control point for a unit of it, with the key the
    /// engine keeps their baked surface by.
    struct CageMorph {
        var names: [MorphAmount]
        var base: [Double]
        var points: [Point3]
        var shapes: [[SIMD3<Double>]]
        var key: SurfaceCache.MorphKey
    }

    /// Why a cage whose `frame.points` moves it is smoothed again in each frame rather than blended.
    enum CageMorphReason: Error, Equatable {
        case time, things, noParam, notStraight
        case tooMany(Int)

        var text: String {
            switch self {
            case .time: "it reads t or the clock"
            case .things: "it reads another thing"
            case .noParam: "it reads no moving param"
            case .notStraight: "its points are not a straight blend of its params"
            case .tooMany(let k): "it reads \(k) amounts, more than \(SurfaceMorph.most)"
            }
        }
    }

    /// Every cage that a `frame.points` moves, each found blendable with its shapes, kept in `cageMorphs`, or kept in
    /// `cageMorphReasons` with why not. Worked once, at the end of the load, from the cages as `rootedMeshes` made them.
    func findCageMorphs() {
        var morphs: [Int: CageMorph] = [:], reasons: [Int: CageMorphReason] = [:]
        for n in rootedMeshes.keys.sorted() {
            guard let made = rootedMeshes[n]?.cage, let chain = actors[n].frame["points"], !chain.isEmpty else { continue }
            switch cageMorph(n, made: made, chain: chain) {
            case .success(let morph): morphs[n] = morph
            case .failure(let reason): reasons[n] = reason
            }
        }
        cageMorphs = morphs
        cageMorphReasons = reasons
    }

    /// What `liven check` says of each cage a `frame.points` moves, a line each in the order the cages are written:
    /// blended on the GPU with its count of shapes, or rebuilt in each frame and why.
    var cageMorphNotes: [String] {
        let cages = Set(cageMorphs.keys).union(cageMorphReasons.keys)
        guard !cages.isEmpty else { return [] }
        // Each cage by its `id` as the movie knows it, scoped by its use.
        var ids: [Int: String] = [:]
        for (name, target) in named { if case .shape(let n) = target, cages.contains(n), ids[n].map({ name < $0 }) ?? true { ids[n] = name } }
        return cages.sorted().map { n in
            let name = ids[n] ?? actors[n].name
            if let morph = cageMorphs[n] { return "morph: \(name) blended on the GPU, \(morph.shapes.count) \(morph.shapes.count == 1 ? "shape" : "shapes")" }
            return "morph: \(name) rebuilt in each frame: \(cageMorphReasons[n]!.text)"
        }
    }

    /// What `liven check` says of each cage whose chart strays from its cage's lengths past `CageChart.strayNoted`, a
    /// line each in the order the cages are written.
    var cageChartNotes: [String] {
        var ids: [Int: String] = [:]
        for (name, target) in named { if case .shape(let n) = target, ids[n].map({ name < $0 }) ?? true { ids[n] = name } }
        return rootedMeshes.keys.sorted().compactMap { n in
            guard let made = rootedMeshes[n]?.cage, let chart = made.chart else { return nil }
            let stray = chart.lengthStray(over: made.cage.points)
            guard stray > CageChart.strayNoted else { return nil }
            return "chart: \(ids[n] ?? actors[n].name) strays \(Int((stray * 100).rounded()))% from its cage's lengths, past \(Int(CageChart.strayNoted * 100))%: a weave or a mark on it is drawn wider or narrower than written; give it more `seams` or pin its points with `chart`"
        }
    }

    /// What `liven check` says of each cage that names its holder's meshes in a use held by no member in depth, a line
    /// a cage as its member writes it, in the order the cages are written: its points stand as written.
    var cageHolderNotes: [String] {
        var out: [String] = []
        for n in cageSources.keys.sorted() {
            let sources = cageSources[n]!
            guard !sources.unheld.isEmpty else { continue }
            let line = "note: \(sources.path) names its holder's meshes (\(sources.unheld.joined(separator: ", "))), and this use is held by no member in depth; its points stand as written"
            if !out.contains(line) { out.append(line) }
        }
        return out
    }

    private struct Refused: Error { var reason: CageMorphReason }

    /// Cage `n`'s shapes, or why it has none: its `frame.points` chain must read nothing but its use's moving params,
    /// at most `SurfaceMorph.most` components of them, and give points that are a straight blend of them, tested at
    /// a unit of each, at two and a half of each and at a mix of all.
    private func cageMorph(_ n: Int, made: CageMade, chain: [Bingo.Kept]) -> Result<CageMorph, CageMorphReason> {
        var params: Set<String> = []
        for kept in chain {
            let i = kept.inputs
            if i.timed || i.clock || i.clockedCall || i.moment || kept.window != nil { return .failure(.time) }
            if i.things || i.strikes || i.speeds || i.readers || i.place || i.travel || i.routes || i.material || i.later { return .failure(.things) }
            params.formUnion(i.params)
        }
        guard let use = actors[n].paramUse, !params.isEmpty else { return .failure(.noParam) }
        var names: [MorphAmount] = [], base: [Double] = []
        for name in params.sorted() {
            guard let value = try? paramValue(use: use, name, at: 0, strict: true) else { return .failure(.notStraight) }
            switch value {
            case .number(let x):
                names.append(MorphAmount(param: name, component: 0)); base.append(x)
            case .point(let x, let y):
                names.append(MorphAmount(param: name, component: 0)); base.append(x)
                names.append(MorphAmount(param: name, component: 1)); base.append(y)
            default:
                return .failure(.notStraight)
            }
        }
        if names.count > SurfaceMorph.most { return .failure(.tooMany(names.count)) }
        do {
            func at(_ values: [Double]) throws -> [SIMD3<Double>] {
                var given: [String: Bingo.Value] = [:]
                for name in params {
                    let k = names.indices.filter { names[$0].param == name }
                    given["$" + name] = k.count == 1 ? .number(values[k[0]]) : .point(values[k[0]], values[k[1]])
                }
                guard let points = try framePoints(n, params: given) else { throw Refused(reason: .notStraight) }
                return points.map(\.vector)
            }
            let p0 = try at(base)
            var shapes: [[SIMD3<Double>]] = []
            for i in names.indices {
                var v = base
                v[i] += 1
                shapes.append(zip(try at(v), p0).map { $0 - $1 })
            }
            func blended(_ amounts: [Double]) -> [SIMD3<Double>] {
                p0.indices.map { k in amounts.indices.reduce(p0[k]) { $0 + amounts[$1] * shapes[$1][k] } }
            }
            func holds(_ amounts: [Double]) throws -> Bool {
                let got = try at(zip(base, amounts).map { $0 + $1 }), want = blended(amounts)
                for (g, w) in zip(got, want) {
                    let off = simd_abs(g - w), room = 1e-6 * (SIMD3<Double>(repeating: 1) + simd_abs(g))
                    if any(off .> room) { return false }
                }
                return true
            }
            for i in names.indices {
                var a = [Double](repeating: 0, count: names.count)
                a[i] = 2.5
                guard try holds(a) else { return .failure(.notStraight) }
            }
            guard try holds([Double](repeating: 0.7, count: names.count)) else { return .failure(.notStraight) }
            let points = p0.map(Point3.init)
            var placed = made.cage
            placed.points = points
            let key = SurfaceCache.MorphKey(cage: placed, shapes: shapes, shares: made.shares, chart: made.chart)
            return .success(CageMorph(names: names, base: base, points: points, shapes: shapes, key: key))
        } catch let refused as Refused {
            return .failure(refused.reason)
        } catch {
            return .failure(.notStraight)
        }
    }

    /// Cage `n`'s control points, landed, as its `frame.points` chain gives them with its use's moving params at the
    /// values `params` gives, by `$name`: each link worked out on the tree at once, past every value the scene keeps,
    /// with no pass's memo installed, so nothing worked out with the real params stands in. Nil where the chain gives
    /// no list of one point in depth a control point.
    func framePoints(_ n: Int, params: [String: Bingo.Value]) throws -> [Point3]? {
        let a = actors[n]
        guard let chain = a.frame["points"], let made = rootedMeshes[n]?.cage else { return nil }
        // What its first link reads as `pose`, as `given` has it: the points as written.
        let written = (a.shape as? MeshShape)?.cage?.cage.points ?? []
        var value = Bingo.Value.list(written.map { .point3($0.x, $0.y, $0.z) })
        let use = a.paramUse ?? -1
        let param: (Bingo.Symbol) throws -> Bingo.Value = { symbol in
            guard let v = params[symbol.text] else { throw LivenError("`\(symbol.text)` is no param the cage's shapes are found by") }
            return v
        }
        try MomentMemo.during(false) {
            try FrameLetMemo.during(false) {
                for kept in chain {
                    let read: (Bingo.Read) throws -> Bingo.Value = { r in
                        guard Scene.isFixed(r.what) else { throw LivenError("a cage's shapes read no thing") }
                        return try self.readFixed(r, for: kept, own: a.target)
                    }
                    value = try kept.evaluate(t: 0, pose: value, place: nil, read: read, strict: true, param: param, use: use)
                }
            }
        }
        guard case .list(let framed) = value else { return nil }
        return made.points(framed: framed)
    }

    /// Each amount cage `n`'s shapes are blended by at `t`: its param's value then less its value at the start.
    /// Nil for a cage that is not blended.
    func morphAmounts(_ n: Int, at t: Double) -> [Float]? {
        guard let morph = cageMorphs[n], let use = actors[n].paramUse else { return nil }
        var values: [String: Bingo.Value] = [:]
        return morph.names.indices.map { i in
            let name = morph.names[i]
            if values[name.param] == nil { values[name.param] = try? paramValue(use: use, name.param, at: t, strict: false) }
            let now: Double
            switch (values[name.param], name.component) {
            case (.number(let x)?, _): now = x
            case (.point(let x, _)?, 0): now = x
            case (.point(_, let y)?, _): now = y
            default: now = morph.base[i]
            }
            return Float(now - morph.base[i])
        }
    }

    /// Cage `n`'s baked shapes at drawn step `step`, and the amounts they are blended by at `t`; nil where the load
    /// withholds morphing or the cage is not blended.
    func cageMorphDrawn(_ n: Int, made: CageMade, step: Int, at t: Double) -> (morph: SurfaceMorph, amounts: [Float])? {
        guard morphsCages, let found = cageMorphs[n], let amounts = morphAmounts(n, at: t) else { return nil }
        let levels = made.level(step: step)
        let morph = morphsKept.answer(n, step: step, levels: levels) {
            let baked = SurfaceCache.shared.morph(for: found.key, levels: levels) {
                SurfaceCache.shared.cageSurface(for: made.cage.arrangement, levels: levels, chart: made.chart).morph(base: found.points, shapes: found.shapes, shares: made.shares)
            }
            // The pull toward what the cage is joined to, worked at rest, is applied to each normal the blend makes,
            // as the rebuilt mesh is pulled.
            var kept = baked
            if let joining = made.joining, !joining.joins.isEmpty {
                kept = kept.pulled(SurfaceCache.shared.cagePull(for: made.cage.arrangement, levels: levels, joining: joining,
                                                                 chart: made.chart))
            }
            // The open shares cast at rest at this step ride each vertex as the shapes move it.
            guard let share = sized(n, step: step)?.mesh.openShare, share.count == kept.base.positions.count else { return kept }
            return kept.opened(share)
        }
        return (morph, amounts)
    }

    /// A scene's baked morphs by cage, drawn step and level. The engine's cache shares one between loads of a movie,
    /// and evicts past its cap by least recent use; a scene whose blended cages hold more than that cap draws every
    /// one of them in every frame, so it keeps its own, as `SizedKeep` keeps its sized meshes. Kept by step and not
    /// by level alone, since the open shares it carries are cast at the step (`sized`) against meshes sampled for it,
    /// so a frame takes the same shares whichever step drew the level first; the baked shapes stay shared by level.
    final class MorphKeep {
        private struct Key: Hashable {
            var shape: Int
            var step: Int
            var levels: Int
        }

        private let lock = NSLock()
        private var kept: [Key: SurfaceMorph] = [:]

        func answer(_ n: Int, step: Int, levels: Int, _ make: () -> SurfaceMorph) -> SurfaceMorph {
            let key = Key(shape: n, step: step, levels: levels)
            lock.lock()
            if let known = kept[key] {
                lock.unlock()
                return known
            }
            lock.unlock()
            let made = make()
            lock.lock()
            defer { lock.unlock() }
            if let known = kept[key] { return known }
            kept[key] = made
            return made
        }
    }

    /// A drawn surface as smoothed exactly from its points, where a blend draws it: for a reading that measures the
    /// surface as written (`surfaceReading`) rather than as painted.
    func exactSurface(_ n: Int, _ p: Pose, _ surface: FormDrawn.Surface) -> FormDrawn.Surface {
        guard surface.morph != nil, let made = rootedMeshes[n]?.cage, let points = framedCagePoints(n, p) else { return surface }
        var exact = surface
        exact.mesh = made.mesh(step: surface.step, points: points)
        exact.morph = nil
        exact.amounts = []
        return exact
    }
}
