import Foundation
import LivenEngine

extension Scene {
    /// The rest transform that sets a mesh placed at `m` down in the part space of a mesh placed at `n`, each a part of
    /// a use in depth, every turn none: through the rest skeleton of each use, and between uses through the chain of
    /// `UseRig.holder`, each held use standing at its holder's part by its group as written (`UseRig.heldRoot`). Two
    /// meshes of one use read their use's rest skeleton alone, as they always have. `uniform` is false where a held
    /// use between them is scaled differently across and down, where a loft's smooth surface is not read through the
    /// place. Nil where the two uses share no holder.
    static func restBetween(_ m: FormPlace, into n: FormPlace, useRigs: [Int: UseRig]) -> (place: Transform3, uniform: Bool)? {
        // Each use from `n`'s up its holders, the first a use `m`'s chain also reaches.
        let upFromN = holderChain(n.use, useRigs: useRigs), upFromM = holderChain(m.use, useRigs: useRigs)
        guard let top = upFromN.first(where: upFromM.contains) else { return nil }
        guard let into = restWithin(n.use, part: n.part, upTo: top, useRigs: useRigs),
              let from = restWithin(m.use, part: m.part, upTo: top, useRigs: useRigs) else { return nil }
        return ((into.place.inverse ?? .identity) * from.place, into.uniform && from.uniform)
    }

    /// `use` and each use that holds it, nearest first.
    static func holderChain(_ use: Int, useRigs: [Int: UseRig]) -> [Int] {
        var out = [use], at = use
        while let up = useRigs[at]?.holder?.use, !out.contains(up) {
            out.append(up)
            at = up
        }
        return out
    }

    /// Part `part` of `use` at rest in the space of `top`'s root, `use` itself or a use that holds it. A use with no
    /// rig, or a part past its skeleton, stands at its root, as `restPlaced` has always read one.
    private static func restWithin(_ use: Int, part: Int, upTo top: Int, useRigs: [Int: UseRig]) -> (place: Transform3, uniform: Bool)? {
        var place = restPart(use, part: part, useRigs: useRigs), uniform = true, at = use
        while at != top {
            guard let rig = useRigs[at], let holder = rig.holder, let up = useRigs[holder.use],
                  let holding = up.parts.firstIndex(of: holder.part) else { return nil }
            place = restPart(holder.use, part: holding, useRigs: useRigs) * rig.heldRoot * place
            uniform = uniform && rig.heldUniform
            at = holder.use
        }
        return (place, uniform)
    }

    /// Part `part` of `use`'s rest skeleton in the use's own space, every turn none.
    private static func restPart(_ use: Int, part: Int, useRigs: [Int: UseRig]) -> Transform3 {
        guard let rig = useRigs[use] else { return .identity }
        let rest = rig.skeleton.worlds(root: .identity, turns: [])
        return part < rest.count ? rest[part] : .identity
    }

    /// What a name starts with to name a mesh of a member that holds the one it is written in.
    static let holderWord = "holder/"

    /// The uses that hold `use`, nearest first, each by its group index; empty for a use held by no member in depth.
    static func holders(of use: Int, useRigs: [Int: UseRig]) -> [Int] { Array(holderChain(use, useRigs: useRigs).dropFirst()) }

    /// The mesh whose `id` is `id` in the nearest use that holds `use` and has one, with that use; nil where none does.
    /// `art` counts a shape laid `over` a mesh, which a cage's `into` reads and a point's `land` does not.
    static func holderFind(_ id: String, above use: Int, places: [Int: FormPlace], useRigs: [Int: UseRig], table: (Int) -> Table,
                           art: Bool) -> Int? {
        for up in holders(of: use, useRigs: useRigs) {
            let found = places.keys.sorted().first { m in
                guard let at = places[m], at.use == up, art || at.over == nil, let mine = table(m).values["id"] as? String else { return false }
                return mine == id || mine.hasSuffix("/" + id)
            }
            if let found { return found }
        }
        return nil
    }

    /// The mesh `name`, written `holder/<id>` in shape `n`'s member, names: the mesh whose `id` is `<id>` in the
    /// nearest use up `n`'s holder chain that has one, a member in the middle shadowing one further out. Nil where
    /// `n`'s use is held by no member in depth. A holder that has the mesh only as one a `hide` left out is refused
    /// with `only`, why the reader needs meshes the movie holds; one that has no such mesh, with the holders named
    /// nearest first.
    static func holderMesh(_ name: String, at: String, of n: Int, places: [Int: FormPlace], useRigs: [Int: UseRig], table: (Int) -> Table,
                           leftOut: [String: String], art: Bool, only: String) throws -> Int? {
        let id = String(name.dropFirst(holderWord.count)), use = places[n]!.use
        let ups = holders(of: use, useRigs: useRigs)
        guard !ups.isEmpty else { return nil }
        if let m = holderFind(id, above: use, places: places, useRigs: useRigs, table: table, art: art) { return m }
        for up in ups {
            if let why = useRigs[up].flatMap({ leftOut["\($0.name)/\(id)"] }) {
                throw LivenError("\(at) names `\(name)`, which is left out of the movie (\(why)): \(only)")
            }
        }
        let named = ups.compactMap { useRigs[$0].map { "`\($0.name)`" } }.joined(separator: ", ")
        throw LivenError("\(at) names `\(name)`, which is no mesh's `id` in a member that holds this one (\(named))")
    }
}

extension CastMembers {
    /// Refuses a member's own shape whose `id` starts `holder/`, which names a mesh of a member that holds it.
    static func refuseHolderIds(_ made: [Made]) throws {
        if let held = made.first(where: { ($0.values["id"] as? String)?.hasPrefix(Scene.holderWord) == true }) {
            throw LivenError("`\(held.place).id` is `\(held.values["id"] as! String)`: a name that starts `\(Scene.holderWord)` names a mesh of a member that holds this one, and is no shape's own `id`")
        }
    }
}
