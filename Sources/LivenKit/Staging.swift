import Foundation

extension Scene {
    /// How close together three landings must be to crowd: one thing should arrive at a time.
    static let crowdWindow = 0.1

    /// When an actor's enter ends, in its own time: a `fly`'s `land`, an `appear`'s end, and the end of the last act a
    /// named enter wrote. Nil for a thing with no enter.
    static func landing(_ a: Actor) -> Double? {
        let acts = actList(a)
        var land: Double?
        switch a.enter {
        case .still: break
        case .fly(let e): land = e.land
        case .appear: land = acts.first?.end
        }
        for act in acts where act.named?.key == "enter" { land = max(land ?? act.end, act.end) }
        return land
    }

    /// The crowded-staging notes: each run of three or more things the movie file writes whose landings fall within
    /// `crowdWindow` of the first, in the movie's time through every clock's first pass. A sprite counts once and its
    /// parts never, the copies of one `each` once, and a thing inside a group that itself enters as that group. A note,
    /// never a refusal: the movie draws as it is.
    func makeStagingNotes(ids: [Int: String]) -> [String] {
        /// Whether the group `p`, or one above it, is a sprite or enters, which speaks for everything inside it.
        func spokenFor(_ p: Int?) -> Bool {
            var up = p, steps = 0
            while let i = up, steps <= groups.count {
                if groups[i].castMember != nil || Scene.landing(groups[i]) != nil { return true }
                up = groups[i].parent
                steps += 1
            }
            return false
        }
        var landings: [SceneFile.Address: (time: Double, name: String)] = [:]
        func add(_ a: Actor, name: String) {
            guard let address = a.address, !spokenFor(a.parent), let own = Scene.landing(a) else { return }
            let time = timeMap(above: a.parent).map.map { $0.scene(own) } ?? own
            if let was = landings[address], was.time <= time { return }
            landings[address] = (time, name)
        }
        for g in groups {
            var name = g.name
            if let member = g.castMember, name.hasPrefix(member + "#"), name.dropFirst(member.count + 1).allSatisfy(\.isNumber) { name = member }
            add(g, name: name)
        }
        for n in actors.indices where !actors[n].ofCastMember { add(actors[n], name: ids[n] ?? actors[n].name) }
        let sorted = landings.values.sorted { ($0.time, $0.name) < ($1.time, $1.name) }
        var notes: [String] = []
        var i = 0
        while i < sorted.count {
            var j = i
            while j + 1 < sorted.count, sorted[j + 1].time - sorted[i].time <= Scene.crowdWindow + 1e-9 { j += 1 }
            if j - i + 1 >= 3 {
                let names = sorted[i...j].map { "`\($0.name)`" }.sorted()
                let list = names.dropLast().joined(separator: ", ") + " and " + names.last!
                notes.append(String(format: "at %.2f s: ", sorted[i].time) + list + " land within 0.1 s of one another")
                i = j + 1
            } else {
                i += 1
            }
        }
        return notes
    }
}
