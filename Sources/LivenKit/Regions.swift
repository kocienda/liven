import CoreGraphics
import Foundation

/// A shell's or a relief's region as written, flat about its address as art is (x px around, y px down the axis), in
/// one of three ways: a path `d`; `through` points, joined by `joins` and closed unless `closed = false`, read by the
/// reader a path's are read by, so each point may be a formula of its member's params; or the outlines of art laid on
/// its host at its address, `of` naming one piece of art, whose outline it is, or two or more combined by `op`.
struct WrittenRegion {
    /// The region as `d` or `through` write it; empty where it is built from art until the scene builds it.
    let path: CGPath
    let evenOdd: Bool
    /// For a region built from art: how its outlines are combined, nil for one piece, and the art's `id`s in order.
    let op: PathShape.Op?
    let of: [String]
    /// Whether `through` left its last point unjoined to its first: a line, which a relief with `width` alone takes.
    let open: Bool

    /// Whether the region is built from art laid on its host.
    var fromArt: Bool { !of.isEmpty }

    /// The keys a region is written by.
    static let keys = ["d", "through", "joins", "closed", "rule", "of", "op"]

    /// Reads the region of a `what` ("shell" or "relief") from its table, with its refusals. `line` is whether the
    /// table writes a line by `width`, where `through` is open unless `closed` is written.
    static func read(_ t: Table, what: String, line: Bool = false) throws -> WrittenRegion {
        let ways = ["d", "through", "of"].filter(t.has)
        if ways.count > 1 {
            throw LivenError("\(t.here(ways[1])): a \(what)'s region is its path `d`, its points `through` or built from art by `of`, one of the three")
        }
        for key in ["joins", "closed"] where t.has(key) && !t.has("through") {
            throw LivenError("\(t.here(key)): `\(key)` says how a region written `through` points is joined, and this \(what) writes none")
        }
        if t.has("op"), !t.has("of") {
            throw LivenError("\(t.here("op")) needs `of`: the `id`s of the art whose outlines it combines into the \(what)'s region; a region written as `d` or `through` takes no `op`")
        }
        if t.has("of") {
            let names: [String]
            if let one = t.values["of"] as? String {
                names = [one]
            } else if let list = t.values["of"] as? [Any], !list.isEmpty, list.allSatisfy({ $0 is String }) {
                names = list.map { $0 as! String }
            } else {
                throw LivenError("\(t.here("of")) is the `id` of the art laid on the mesh the \(what) is \(what == "shell" ? "on" : "part of") whose outline is its region, or a list of two or more combined by `op`")
            }
            if t.has("rule") {
                throw LivenError("\(t.here("rule")): a region built from art is filled as its art is, and takes no `rule`")
            }
            var op: PathShape.Op?
            if names.count == 1 {
                if t.has("op") {
                    throw LivenError("\(t.here("op")): `of` names one piece of art, whose outline is the region; `op` combines two or more")
                }
            } else {
                guard let word = try t.string("op") else {
                    throw LivenError("\(t.here("of")) needs `op`: \(PathShape.Op.allCases.map(\.rawValue).joined(separator: ", ")), how the art it names is combined into the \(what)'s region")
                }
                guard let how = PathShape.Op(rawValue: word) else {
                    throw LivenError("\(t.here("op")) is one of \(PathShape.Op.allCases.map(\.rawValue).joined(separator: ", ")), not `\(word)`")
                }
                op = how
            }
            return WrittenRegion(path: CGMutablePath(), evenOdd: false, op: op, of: names, open: false)
        }
        let evenOdd: Bool
        switch try t.string("rule") ?? "nonzero" {
        case "nonzero": evenOdd = false
        case "evenodd": evenOdd = true
        case let other: throw LivenError("\(t.here("rule")) is nonzero or evenodd, not `\(other)`")
        }
        if t.has("through") {
            let through = try PathShape.Through(t, closedUnlessWritten: !line)
            if !through.closed, !line {
                throw LivenError("\(t.here("closed")): a \(what)'s region is closed; " + (what == "relief" ? "a relief along an open line takes `width`, how wide it is" : "a line by `width` is a relief's"))
            }
            return WrittenRegion(path: through.data(through.points).cgPath(.identity), evenOdd: evenOdd, op: nil, of: [], open: !through.closed)
        }
        guard t.has("d") else {
            throw LivenError("`\(t.path)` needs its region: a path `d`, points `through`, or the art `of` names")
        }
        let region: CGPath
        do { region = try PathData(parsing: try t.require("d", try t.string("d"))).cgPath(.identity) } catch let e as PathData.ParseError {
            throw LivenError("\(t.here("d")): \(e)")
        }
        return WrittenRegion(path: region, evenOdd: evenOdd, op: nil, of: [], open: false)
    }

    /// The key a refusal of the region names: the one it is written by.
    static func key(_ t: Table) -> String { t.has("of") ? "of" : t.has("through") ? "through" : "d" }
}
