import CoreGraphics
import Foundation

extension Upgrade {
    /// The face rule: a cast member that draws its face as Liven's people once did, an `eyes` part holding one eye
    /// shape made twice, and shapes with the ids `lids`, `brows` and perhaps `mouth`, is turned into the same member
    /// wearing a face set, its `[face]` saying where the set sits and which features are the member's own.
    ///
    /// The rule reads each feature as it is placed, through the template its `like` names, so a face written
    /// larger, lower or mirrored converts as the adult's does, and it keeps what differs from the set's resting
    /// face: an outline as `[face.own]` and a paint as `[face.paint]`. A file it cannot carry exactly is left as
    /// written and nothing is said of it, since a member with a face of its own drawing is not an old file.
    ///
    /// The outlines it compares with are `legacy`, the adult's as the files wrote them, and never a set's file: a
    /// set redrawn later does not change what an old file converts to.
    enum Faces {
        /// One style's face as its adult drew it before the sets, moved into a set's space (a 240 px box, the point
        /// between the eyes at its center).
        struct Legacy {
            let set: String
            /// The distance between the two eyes, and an eye's size.
            let eyeSpan: Double
            let eyeSize: Double
            let eye: [String: Any]
            let lids: [String]
            let brows: [String]
            let mouth: String
            /// What each of the three features was painted with.
            let paint: [String: [String: Any]]
            /// The key a color alone paints: the line of a face of lines, else the fill.
            let ink: String
        }

        static let legacy: [Legacy] = [
            Legacy(set: "neomod", eyeSpan: 24, eyeSize: 9, eye: ["color": "black", "shadow": false],
                   lids: ["M 102.5 120 H 113.5 V 115 H 102.5 Z", "M 126.5 120 H 137.5 V 115 H 126.5 Z"],
                   brows: ["M 101 113 L 115 112 L 115 109 L 101 110 Z", "M 125 109 L 139 106 L 139 103 L 125 106 Z"],
                   mouth: "M 110 135 H 126 Q 130 135 132 131 L 134 132 Q 132 138 126 138 H 110 Z",
                   paint: ["lids": ["color": "$skin", "shadow": false], "brows": ["color": "black", "shadow": false],
                           "mouth": ["color": "black", "shadow": false]],
                   ink: "color"),
            Legacy(set: "tooled", eyeSpan: 40, eyeSize: 7, eye: ["color": "line"],
                   lids: ["M 89 115 H 110", "M 130 115 H 151"],
                   brows: ["M 87 105 L 109 103", "M 129 99 L 153 95"],
                   mouth: "M 103 154 H 125 Q 134 154 138 145",
                   paint: Dictionary(uniqueKeysWithValues: ["lids", "brows", "mouth"].map {
                       ($0, ["stroke": "line", "stroke_width": "detail", "fill": false, "cap": "round"] as [String: Any])
                   }),
                   ink: "stroke"),
        ]

        /// The ids a member's features went by.
        static let features = ["lids", "brows", "mouth"]
        /// What a feature's shape may hold beside its paint for the rule to carry it.
        static let placing = ["id", "like", "in", "kind", "box", "at", "size", "d"]
        static let within = 1e-6

        /// What the rule does to one file.
        struct Plan {
            /// `[face]`'s keys in the order written, then `[face.own]`'s and `[face.paint]`'s.
            var face: [(String, Any)] = []
            var own: [(String, Any)] = []
            var paint: [(String, Any)] = []
            /// The shapes taken out, by their place in the file's `[[shape]]`, with how a report names each.
            var shapes: [(index: Int, old: String)] = []
            /// The entries taken out of each pose, and the places in its `order`.
            var entries: [(pose: String, key: String)] = []
            var orders: [(pose: String, index: Int)] = []
        }

        private static func number(_ v: Any?) -> Double? {
            if let i = v as? Int, !(v is Bool) { return Double(i) }
            return v as? Double
        }

        private static func pair(_ v: Any?) -> [Double]? {
            guard let list = v as? [Any], list.count == 2, let x = number(list[0]), let y = number(list[1]) else { return nil }
            return [x, y]
        }

        private static func same(_ a: Any, _ b: Any) -> Bool {
            if let x = number(a), let y = number(b) { return x == y }
            return (a as AnyObject).isEqual(b)
        }

        private static func close(_ a: CGPoint, _ b: CGPoint) -> Bool {
            abs(Double(a.x - b.x)) <= within && abs(Double(a.y - b.y)) <= within
        }

        /// An open subpath drawn from its other end.
        private static func reversed(_ s: PathData.Subpath) -> PathData.Subpath {
            var ends = [s.start], out: [PathData.Segment] = []
            for seg in s.segments {
                switch seg {
                case .line(let p), .quad(_, let p), .cubic(_, _, let p): ends.append(p)
                }
            }
            for (i, seg) in s.segments.enumerated().reversed() {
                switch seg {
                case .line: out.append(.line(ends[i]))
                case .quad(let c, _): out.append(.quad(c, ends[i]))
                case .cubic(let c1, let c2, _): out.append(.cubic(c2, c1, ends[i]))
                }
            }
            return PathData.Subpath(start: ends[ends.count - 1], segments: out, closed: s.closed)
        }

        private static func alike(_ a: PathData.Subpath, _ b: PathData.Subpath) -> Bool {
            guard a.closed == b.closed, a.segments.count == b.segments.count, close(a.start, b.start) else { return false }
            for (x, y) in zip(a.segments, b.segments) {
                switch (x, y) {
                case (.line(let p), .line(let q)): if !close(p, q) { return false }
                case (.quad(let c, let p), .quad(let d, let q)): if !close(c, d) || !close(p, q) { return false }
                case (.cubic(let c1, let c2, let p), .cubic(let d1, let d2, let q)):
                    if !close(c1, d1) || !close(c2, d2) || !close(p, q) { return false }
                default: return false
                }
            }
            return true
        }

        /// Whether two outlines are one line: point for point, or, for an open one, drawn from the other end.
        private static func matches(_ a: PathData.Subpath, _ b: PathData.Subpath) -> Bool {
            alike(a, b) || (!a.closed && alike(reversed(a), b))
        }

        private static func mirrored(_ s: PathData.Subpath) -> PathData.Subpath {
            FaceSet.mirrored(PathData(subpaths: [s])).subpaths[0]
        }

        /// What the rule would do to a file's values; nil for a file it leaves as written.
        static func plan(_ file: [String: Any]) -> Plan? {
            guard file["face"] == nil, file.keys.allSatisfy(CastMemberFile.keys.contains),
                  let groups = file["group"] as? [String: Any], let eyes = groups["eyes"] as? [String: Any],
                  eyes.keys.allSatisfy(["joint", "in"].contains),
                  let shapes = (file["shape"] as? [Any])?.map({ $0 as? [String: Any] ?? [:] }) else { return nil }
            let templates = file["template"] as? [String: Any] ?? [:]
            func resolved(_ shape: [String: Any]) -> [String: Any]? {
                guard let like = shape["like"] else { return shape }
                guard let name = like as? String, let template = templates[name] as? [String: Any], template["like"] == nil else { return nil }
                return template.merging(shape) { _, mine in mine }
            }
            func only(_ id: String) -> [Int]? {
                let found = shapes.indices.filter { shapes[$0]["id"] as? String == id }
                return found.count > 1 ? nil : found
            }
            guard let lidsAt = only("lids")?.first, let browsAt = only("brows")?.first, let mouths = only("mouth") else { return nil }
            let mouthAt = mouths.first
            let eyeShapes = shapes.indices.filter { shapes[$0]["in"] as? String == "eyes" }
            guard eyeShapes.count == 1, let eye = resolved(shapes[eyeShapes[0]]), number(eye["each"]) == 2, eye["kind"] as? String == "disc" else { return nil }
            let eyeAt = eyeShapes[0], eyeID = eye["id"] as? String
            let taken = Set([eyeAt, lidsAt, browsAt] + (mouthAt.map { [$0] } ?? []))
            let names = Set(["eyes", "lids", "brows", "mouth"] + (eyeID.map { [$0] } ?? []))

            // Nothing else may hold on to what is taken out.
            for (i, shape) in shapes.enumerated() where !taken.contains(i) {
                for key in ["in", "on", "clip", "trace"] { if let name = shape[key] as? String, names.contains(name) { return nil } }
            }
            for (name, group) in groups where name != "eyes" { if (group as? [String: Any])?["in"] as? String == "eyes" { return nil } }
            for slot in (file["slot"] as? [String: Any] ?? [:]).values {
                for key in ["after", "before", "in"] { if let name = (slot as? [String: Any])?[key] as? String, names.contains(name) { return nil } }
            }

            // The face's place is the eye's: the point between its two copies, at the scale their distance gives.
            guard let places = eyePlaces(eye["at"]), abs(places[0].y - places[1].y) <= within, places[1].x > places[0].x else { return nil }
            let at = [Double(places[0].x + places[1].x) / 2, Double(places[0].y + places[1].y) / 2]
            let span = Double(places[1].x - places[0].x)

            struct Feature {
                var sides: [PathData.Subpath]
                var paint: [String: Any]
                var part: String?
                var ratio: Double
            }
            var read: [String: Feature] = [:]
            for (id, index) in [("lids", lidsAt), ("brows", browsAt), ("mouth", mouthAt)] {
                guard let index else { continue }
                guard let shape = resolved(shapes[index]), shape["kind"] as? String == "path",
                      shape.keys.allSatisfy({ placing.contains($0) || $0 == "shadow" || Paint.keys.contains($0) }),
                      let box = pair(shape["box"]), let place = pair(shape["at"]), let size = pair(shape["size"]), box[0] > 0, box[1] > 0,
                      let text = shape["d"] as? String, let d = try? PathData(parsing: text) else { return nil }
                let ratio = size[0] / box[0]
                guard ratio > 0, abs(size[1] / box[1] - ratio) <= within else { return nil }
                guard d.subpaths.count == (id == "mouth" ? 1 : 2) else { return nil }
                read[id] = Feature(sides: d.subpaths.map { s in
                    func member(_ p: CGPoint) -> CGPoint {
                        CGPoint(x: place[0] + (Double(p.x) - box[0] / 2) * ratio, y: place[1] + (Double(p.y) - box[1] / 2) * ratio)
                    }
                    return PathData.Subpath(start: member(s.start), segments: s.segments.map { seg in
                        switch seg {
                        case .line(let p): return .line(member(p))
                        case .quad(let c, let p): return .quad(member(c), member(p))
                        case .cubic(let c1, let c2, let p): return .cubic(member(c1), member(c2), member(p))
                        }
                    }, closed: s.closed)
                }, paint: shape.filter { !placing.contains($0.key) }, part: shape["in"] as? String, ratio: ratio)
            }

            // A face of filled outlines is Neomod's and one of lines Tooled's.
            let all = read.values.flatMap(\.sides)
            guard let old = all.allSatisfy(\.closed) ? legacy[0] : all.allSatisfy({ !$0.closed }) ? legacy[1] : nil else { return nil }
            let scale = span / old.eyeSpan
            guard let size = number(eye["size"]), abs(size - old.eyeSize * scale) <= within,
                  read.values.allSatisfy({ abs($0.ratio - scale) <= within }) else { return nil }
            let part = eyes["in"] as? String
            guard read.values.allSatisfy({ $0.part == part }), part != nil || groups["head"] == nil else { return nil }

            // Each feature in the set's space, its left side first.
            func clean(_ v: Double) -> Double {
                let rounded = (v * 1e6).rounded() / 1e6
                return abs(v - rounded) < 1e-9 ? rounded : v
            }
            func inSet(_ s: PathData.Subpath) -> PathData.Subpath {
                func m(_ p: CGPoint) -> CGPoint {
                    CGPoint(x: clean((Double(p.x) - at[0]) / scale + FaceSet.box / 2), y: clean((Double(p.y) - at[1]) / scale + FaceSet.box / 2))
                }
                return PathData.Subpath(start: m(s.start), segments: s.segments.map { seg in
                    switch seg {
                    case .line(let p): return .line(m(p))
                    case .quad(let c, let p): return .quad(m(c), m(p))
                    case .cubic(let c1, let c2, let p): return .cubic(m(c1), m(c2), m(p))
                    }
                }, closed: s.closed)
            }
            func middle(_ s: PathData.Subpath) -> Double {
                var xs = [Double(s.start.x)]
                for seg in s.segments {
                    switch seg {
                    case .line(let p), .quad(_, let p), .cubic(_, _, let p): xs.append(Double(p.x))
                    }
                }
                return (xs.min()! + xs.max()!) / 2
            }
            var mine: [String: PathData.Subpath] = [:]
            for (id, names) in [("lids", ["lid-left", "lid-right"]), ("brows", ["brow-left", "brow-right"]), ("mouth", ["mouth"])] {
                guard let feature = read[id] else { continue }
                let sides = feature.sides.map(inSet)
                if sides.count == 2, middle(sides[0]) >= middle(sides[1]) { return nil }
                for (name, side) in zip(names, sides) { mine[name] = side }
            }
            func first(_ d: String) -> PathData.Subpath? { (try? PathData(parsing: d))?.subpaths.first }
            guard let lidL = first(old.lids[0]), let lidR = first(old.lids[1]), let browL = first(old.brows[0]), let browR = first(old.brows[1]),
                  let mouth = first(old.mouth) else { return nil }
            let theirs = ["lid-left": lidL, "lid-right": lidR, "brow-left": browL, "brow-right": browR, "mouth": mouth]
            let order = ["lid-left", "lid-right", "brow-left", "brow-right", "mouth"]
            // The member's face as written, and as it would be written were it the set's mirrored whole.
            let other = ["lid-left": "lid-right", "lid-right": "lid-left", "brow-left": "brow-right", "brow-right": "brow-left", "mouth": "mouth"]
            var turned: [String: PathData.Subpath] = [:]
            for (name, side) in mine { turned[other[name]!] = mirrored(side) }
            func count(_ sides: [String: PathData.Subpath]) -> Int { sides.filter { matches($0.value, theirs[$0.key]!) }.count }
            let flip = count(turned) > count(mine)
            let worn = flip ? turned : mine

            var plan = Plan()
            plan.face = [("set", old.set), ("at", at.map(clean))]
            if abs(scale - 1) > within { plan.face.append(("scale", clean(scale))) }
            if let part { plan.face.append(("in", part)) }
            for name in order {
                guard let side = worn[name], !matches(side, theirs[name]!) else { continue }
                // An outline of its own stands for a state of the set's, so it is closed or open as they are.
                plan.own.append((name, PathData(subpaths: [side]).text))
            }

            // Paint: what differs from the set's is laid over it, part by part.
            var skin: Any?
            for (id, was) in [("eyes", old.eye), ("lids", old.paint["lids"]!), ("brows", old.paint["brows"]!), ("mouth", old.paint["mouth"]!)] {
                let now: [String: Any]
                if id == "eyes" {
                    guard eye.keys.allSatisfy({ ["id", "like", "in", "kind", "each", "at", "size", "shadow"].contains($0) || Paint.keys.contains($0) }) else { return nil }
                    now = eye.filter { !["id", "like", "in", "kind", "each", "at", "size"].contains($0.key) }
                } else if let feature = read[id] {
                    now = feature.paint
                } else {
                    continue
                }
                var differs: [String: Any] = [:]
                for (key, value) in was {
                    guard let mine = now[key] else { return nil }
                    if same(mine, value) { continue }
                    if value as? String == "$skin" { skin = mine } else { differs[key] = mine }
                }
                for (key, value) in now where was[key] == nil { differs[key] = value }
                guard differs.keys.allSatisfy(Paint.keys.contains) else { return nil }
                if differs.isEmpty { continue }
                if differs.count == 1, let color = differs[old.ink] as? String {
                    plan.paint.append((id, color))
                } else {
                    plan.paint.append((id, differs.keys.sorted().map { ($0, differs[$0]!) }))
                }
            }

            // Its place among the shapes: each run of features that stood together, said by a neighbor's `id`, so
            // a shape the member draws between two features is still drawn between them.
            let stood: [(family: String, index: Int)] = [("eyes", eyeAt), ("lids", lidsAt), ("brows", browsAt)] + (mouthAt.map { [("mouth", $0)] } ?? [])
            guard zip(stood, stood.dropFirst()).allSatisfy({ $0.index < $1.index }) else { return nil }
            var runs: [[(family: String, index: Int)]] = []
            for part in stood {
                if let before = runs.last?.last, before.index + 1 == part.index { runs[runs.count - 1].append(part) } else { runs.append([part]) }
            }
            var stand: [CastMembers.Face.Place] = []
            for run in runs {
                let first = run[0].index, last = run[run.count - 1].index
                let ends = last == shapes.count - 1
                // The run the full form ends on needs no place, unless the parts before it would draw it along.
                if ends, runs.count == 1 || stand.last?.after != true { continue }
                if first > 0, let id = shapes[first - 1]["id"] as? String {
                    stand.append(CastMembers.Face.Place(family: run[0].family, after: true, id: id))
                } else if !ends, let id = shapes[last + 1]["id"] as? String {
                    stand.append(CastMembers.Face.Place(family: run[run.count - 1].family, after: false, id: id))
                } else {
                    return nil
                }
            }
            // What is written must read back as the runs that stood, each at its place.
            let back = CastMembers.Face.runs(worn: stood.map { $0.family }, places: stand)
            guard back.count == runs.count else { return nil }
            for (read, run) in zip(back, runs) {
                let families: [String] = run.map { $0.family }
                if read.families != families { return nil }
                if read.id == nil, run[run.count - 1].index != shapes.count - 1 { return nil }
            }
            for (key, after) in [("after", true), ("before", false)] {
                let named = stand.filter { $0.after == after }
                if named.isEmpty { continue }
                if runs.count == 1 {
                    plan.face.append((key, named[0].id))
                } else {
                    plan.face.append((key, named.map { ($0.family, $0.id as Any) }))
                }
            }
            if let skin { plan.face.append(("skin", skin)) }
            if flip { plan.face.append(("flip", true)) }
            if mouthAt == nil { plan.face.append(("lacks", ["mouth"])) }

            plan.shapes = [(eyeAt, eyeID.map { "id = \"\($0)\"" } ?? "in = \"eyes\""), (lidsAt, "id = \"lids\""), (browsAt, "id = \"brows\"")]
            if let mouthAt { plan.shapes.append((mouthAt, "id = \"mouth\"")) }
            plan.shapes.sort { $0.index < $1.index }

            // A pose leaves the face, so its entries for the features go; one that moved the eyes cannot be carried.
            let poses = file["pose"] as? [String: Any] ?? [:]
            for name in poses.keys.sorted() {
                guard let pose = poses[name] as? [String: Any] else { continue }
                if pose["eyes"] != nil || eyeID.map({ pose[$0] != nil }) == true { return nil }
                for key in features where pose[key] != nil { plan.entries.append((name, key)) }
                for (i, entry) in (pose["order"] as? [Any] ?? []).enumerated() {
                    guard let entry = entry as? String else { continue }
                    if entry == "eyes" || entry == eyeID { return nil }
                    if features.contains(entry) { plan.orders.append((name, i)) }
                }
            }
            // A gesture plays on the face's things by their names, `eyes`, `lids`, `brows` and `mouth`, which stand;
            // one that plays on the eye by the `id` it had would name nothing.
            if let eyeID {
                for gesture in (file["gesture"] as? [String: Any] ?? [:]).values where (gesture as? [String: Any])?[eyeID] != nil { return nil }
            }
            return plan
        }

        /// Where an eye's two copies stand, from its `at` worked out for `i` of 0 and 1; nil where it reads any other
        /// name or is not a point.
        private static func eyePlaces(_ at: Any?) -> [CGPoint]? {
            var out: [CGPoint] = []
            for i in 0..<2 {
                let scope = Bingo.Scope(each: (i, 2))
                func worked(_ v: Any) -> Bingo.Value? {
                    if let n = number(v) { return .number(n) }
                    guard let text = v as? String, text.hasPrefix("=") else { return nil }
                    return try? Bingo.evaluate(text, in: scope)
                }
                if let list = at as? [Any] {
                    guard list.count == 2, case .number(let x)? = worked(list[0]), case .number(let y)? = worked(list[1]) else { return nil }
                    out.append(CGPoint(x: x, y: y))
                } else if let at, case .point(let x, let y)? = worked(at) {
                    out.append(CGPoint(x: x, y: y))
                } else {
                    return nil
                }
            }
            return out
        }

        /// `[face]` as a table of values, its `own` and `paint` inside it.
        private static func table(_ plan: Plan) -> [String: Any] {
            func values(_ pairs: [(String, Any)]) -> [String: Any] {
                Dictionary(uniqueKeysWithValues: pairs.map { ($0.0, ($0.1 as? [(String, Any)]).map(values) ?? $0.1) })
            }
            var face = values(plan.face)
            if !plan.own.isEmpty { face["own"] = values(plan.own) }
            if !plan.paint.isEmpty { face["paint"] = values(plan.paint) }
            return face
        }

        /// A file's values with `plan` carried out.
        static func applied(_ plan: Plan, to file: [String: Any]) -> [String: Any] {
            var out = file
            let taken = Set(plan.shapes.map(\.index))
            out["shape"] = (file["shape"] as? [Any] ?? []).enumerated().filter { !taken.contains($0.offset) }.map(\.element)
            var groups = file["group"] as? [String: Any] ?? [:]
            groups["eyes"] = nil
            out["group"] = groups.isEmpty ? nil : groups
            if var poses = file["pose"] as? [String: Any] {
                for name in Set(plan.entries.map(\.pose)).union(plan.orders.map(\.pose)) {
                    guard var pose = poses[name] as? [String: Any] else { continue }
                    for entry in plan.entries where entry.pose == name { pose[entry.key] = nil }
                    let gone = Set(plan.orders.filter { $0.pose == name }.map(\.index))
                    if !gone.isEmpty, let order = pose["order"] as? [Any] {
                        pose["order"] = order.enumerated().filter { !gone.contains($0.offset) }.map(\.element)
                    }
                    poses[name] = pose
                }
                out["pose"] = poses
            }
            out["face"] = table(plan)
            return out
        }

        /// `plan` carried out in a file, only the lines it names changing: the pose entries and the shapes taken
        /// out, and `[face]` written where `[group.eyes]` stood.
        static func apply(_ plan: Plan, to file: inout SceneFile) throws {
            for entry in plan.entries { try file.remove(at: SceneFile.Address([.key("pose"), .key(entry.pose), .key(entry.key)])) }
            for order in plan.orders.sorted(by: { $0.index > $1.index }) {
                try file.remove(at: SceneFile.Address([.key("pose"), .key(order.pose), .key("order"), .index(order.index)]))
            }
            for shape in plan.shapes.reversed() { try file.delete(at: SceneFile.Address([.key("shape"), .index(shape.index)])) }
            let eyes = SceneFile.Address([.key("group"), .key("eyes")]), face = SceneFile.Address([.key("face")])
            try file.insertTable(face, pairs: plan.face, after: eyes)
            var after = face
            for (name, pairs) in [("own", plan.own), ("paint", plan.paint)] where !pairs.isEmpty {
                let address = SceneFile.Address([.key("face"), .key(name)])
                try file.insertTable(address, pairs: pairs, after: after)
                after = address
            }
            try file.removeTable(at: eyes)
        }

        /// The rows a report gives a plan: one a shape taken out.
        static func rows(_ plan: Plan) -> [Report.Renamed] {
            plan.shapes.map { Report.Renamed(address: "shape[\($0.index)]", old: $0.old, new: "[face]") }
        }
    }
}
