import Foundation

/// The order a movie's shapes are drawn in, by their `z` and the `z` of the groups they are in: one algorithm for the
/// load, which orders the shapes by what is written, and for each frame, which orders the loaded shapes again by
/// what a `frame.z` gives, so that the two agree wherever a frame gives what was written.
///
/// A *stack* is a context things are ordered in: the top level, every movie group (a movie's own, a shot's, a take's,
/// a diagram's), every use of a cast member, and every part of a use that gives a `z`. A slot, and a part that gives
/// none, are transparent: what is in them belongs to the stack above. A stack's members are the shapes whose nearest
/// stack it is and the stacks whose nearest stack it is, each of those a *unit* standing for every shape under it.
/// In a use or a part every member takes part in the sort, one that gives no `z` counting as 0; at the top level and
/// in a movie group every shape takes part and a unit only when it gives a `z`, a unit that gives none keeping the
/// places its shapes hold. A stack's places, the positions its taking-part members' shapes hold, are filled in order
/// with its members' shapes sorted by `z` and then by file rank, deepest stack first, so a unit's own order is
/// settled before it is moved whole.
struct DrawOrder {
    enum Role { case movie, use, part, slot }

    struct GroupInput {
        /// The group it is in, an index into the groups.
        var parent: Int?
        var role: Role
        var writtenZ: Double?
        /// Whether its `frame` holds a `z`.
        var framed: Bool
    }

    struct ShapeInput {
        /// The group it is in, an index into the groups.
        var group: Int?
        var writtenZ: Double?
        var framed: Bool
        /// Its place in the file, before any `z` sorted it.
        var rank: Int
    }

    /// The thing a member is: one shape, or a group standing for every shape under it.
    enum Thing: Equatable { case shape(Int), group(Int) }

    /// A member of a stack: the shapes it stands for, its rank, its written `z` and whether a `frame.z` gives it one.
    struct Member {
        var thing: Thing
        var shapes: [Int]
        var rank: Int
        var writtenZ: Double?
        var framed: Bool
    }

    struct Stack {
        var depth: Int
        /// The members that take part in its sort.
        var members: [Member]
        /// Some member has a `frame.z`, so the stack is sorted again in each frame.
        var live: Bool
        /// Some member writes a `z` or has a `frame.z`, so the load sorts it.
        var sortsAtLoad: Bool
    }

    let count: Int
    /// Deepest first: only those that sort at load or in a frame.
    let stacks: [Stack]
    var isLive: Bool { stacks.contains(where: \.live) }

    init(shapes: [ShapeInput], groups: [GroupInput]) {
        count = shapes.count
        func gives(_ g: GroupInput) -> Bool { g.role != .slot && (g.writtenZ != nil || g.framed) }
        let isStack: [Bool] = groups.map { g in
            switch g.role {
            case .movie, .use: return true
            case .part: return gives(g)
            case .slot: return false
            }
        }
        /// The nearest stack from `start` up, the group itself counted; nil for the top level.
        var nearestMemo = [Int??](repeating: nil, count: groups.count)
        func nearest(from start: Int?) -> Int? {
            guard let start else { return nil }
            if let known = nearestMemo[start] { return known }
            var g: Int? = start, seen: Set<Int> = []
            while let i = g, seen.insert(i).inserted {
                if isStack[i] { nearestMemo[start] = .some(i); return i }
                g = groups[i].parent
            }
            nearestMemo[start] = .some(nil)
            return nil
        }
        // A stack's key: -1 the top level, else the group's index.
        func key(_ g: Int?) -> Int { g ?? -1 }
        var depth: [Int: Int] = [:]
        func depthOf(_ k: Int) -> Int {
            if k < 0 { return 0 }
            if let d = depth[k] { return d }
            depth[k] = 0    // a circle, refused elsewhere, counts as none
            let d = depthOf(key(nearest(from: groups[k].parent))) + 1
            depth[k] = d
            return d
        }
        // Each shape belongs to its nearest stack and to every unit above that, up to the top level.
        var direct: [Int: [Int]] = [:]          // stack → its own shapes
        var under = [[Int]](repeating: [], count: groups.count)     // stack group → every shape under it
        for (n, s) in shapes.enumerated() {
            let own = nearest(from: s.group)
            direct[key(own), default: []].append(n)
            // Up the stacks to the top level; a circle, refused elsewhere, is walked no further than every group once.
            var g = own, steps = 0
            while let i = g, steps < groups.count {
                under[i].append(n)
                g = nearest(from: groups[i].parent)
                steps += 1
            }
        }
        // The units of each stack: the stack groups whose nearest stack it is.
        var units: [Int: [Int]] = [:]
        for i in groups.indices where isStack[i] && !under[i].isEmpty {
            units[key(nearest(from: groups[i].parent)), default: []].append(i)
        }
        var out: [Stack] = []
        for k in Set(direct.keys).union(units.keys) {
            let whole = k >= 0 && (groups[k].role == .use || groups[k].role == .part)
            var members: [Member] = (direct[k] ?? []).map { n in
                Member(thing: .shape(n), shapes: [n], rank: shapes[n].rank, writtenZ: shapes[n].writtenZ, framed: shapes[n].framed)
            }
            for i in units[k] ?? [] where whole || gives(groups[i]) {
                let held = under[i]
                members.append(Member(thing: .group(i), shapes: held, rank: held.map { shapes[$0].rank }.min()!,
                                      writtenZ: groups[i].writtenZ, framed: groups[i].role != .slot && groups[i].framed))
            }
            let live = members.contains(where: \.framed)
            let sorts = live || members.contains { $0.writtenZ != nil }
            guard sorts, members.count > 1 else { continue }
            out.append(Stack(depth: depthOf(k), members: members, live: live, sortsAtLoad: sorts))
        }
        // Deepest first; within a depth the places are disjoint, so any order gives the same, and the first member's
        // rank makes it the same every time.
        stacks = out.sorted { a, b in a.depth != b.depth ? a.depth > b.depth : a.members[0].rank < b.members[0].rank }
    }

    /// The order at load, by written `z` alone: the shape drawn at each place. Nil when nothing moves.
    func loadOrder() -> [Int]? {
        apply(stacks.filter(\.sortsAtLoad)) { m in m.writtenZ ?? 0 }
    }

    /// The order in a frame, of shapes already in their load order: `z` gives a framed member's value in the frame, nil
    /// where it has none, which counts as its written `z`. Nil when no stack is live, or when the frame's order is the
    /// load's.
    func frameOrder(_ z: (Thing) -> Double?) -> [Int]? {
        let live = stacks.filter(\.live)
        if live.isEmpty { return nil }
        return apply(live) { m in (m.framed ? z(m.thing) : nil) ?? m.writtenZ ?? 0 }
    }

    private func apply(_ stacks: [Stack], _ z: (Member) -> Double) -> [Int]? {
        var order = Array(0..<count)
        var pos = order
        for stack in stacks {
            var places: [Int] = []
            for m in stack.members { for n in m.shapes { places.append(pos[n]) } }
            places.sort()
            let keyed = stack.members.map { (z: z($0), member: $0) }
            let sorted = keyed.sorted { a, b in a.z != b.z ? a.z < b.z : a.member.rank < b.member.rank }
            var placed: [Int] = []
            placed.reserveCapacity(places.count)
            for entry in sorted {
                placed += entry.member.shapes.count == 1 ? entry.member.shapes : entry.member.shapes.sorted { pos[$0] < pos[$1] }
            }
            for (place, n) in zip(places, placed) {
                order[place] = n
                pos[n] = place
            }
        }
        return order.indices.allSatisfy({ order[$0] == $0 }) ? nil : order
    }
}

/// A scene's draw order kept from when everything in it and its camera have stopped (`Scene.orderSettle`): past
/// then every form stands at the nearness it stood at and every `frame.z` gives what it gave, so the order worked
/// out the first time is the order of every later frame, and a warm picture of resting forms works out none of their
/// outlines to sort them. Read by frames on several threads at once, so behind a lock; two threads that ask at once
/// both work it out, and work out the same order.
final class OrderKeep {
    private let lock = NSLock()
    /// The settle, worked out once: nil where nothing is kept, outer nil before it is worked out.
    private var settle: Double??
    /// The kept order, nil kept for the array's own: outer nil before it is worked out.
    private var order: [Int]??

    /// The time past which the order is kept, worked out by `make` the first time it is asked.
    func settle(_ make: () -> Double?) -> Double? {
        lock.lock()
        if let known = settle {
            lock.unlock()
            return known
        }
        lock.unlock()
        let made = make()
        lock.lock()
        settle = .some(made)
        lock.unlock()
        return made
    }

    /// The kept order, worked out by `make` the first time it is asked.
    func answer(_ make: () -> [Int]?) -> [Int]? {
        lock.lock()
        if let known = order {
            lock.unlock()
            return known
        }
        lock.unlock()
        let made = make()
        lock.lock()
        order = .some(made)
        lock.unlock()
        return made
    }

    /// Everything kept is dropped.
    func empty() {
        lock.lock()
        settle = nil
        order = nil
        lock.unlock()
    }
}
