import Foundation

/// A region's map as its tables say it (`parts/MAP-TEMPLATE.md`): its parts in the order they are made, its joints and
/// its motions, each a row.
public struct RegionMap {
    public struct Part: Equatable {
        public var number: Int
        public var name: String
        public var layer: String
        public var sitsOn: [String]
    }

    public struct Motion: Equatable {
        public var name: String
        public var mover: String
    }

    public var parts: [Part] = []
    public var joints: [[String]] = []
    public var motions: [Motion] = []
    /// What is wrong with the tables' shape, a line each.
    public var faults: [String] = []

    /// The layers a part may be, by the order they are made in: bone first, then what lies on it, then the skin.
    public static let layers = ["bone": 0, "cartilage": 1, "muscle": 1, "fat": 1, "skin": 2]

    public init(baton: Baton) {
        let rows = Self.rows(baton.section(titled: "The parts, inside out"))
        for (index, cells) in rows.enumerated() {
            let place = "the parts, row \(index + 1)"
            guard cells.count >= 4 else { faults.append("\(place): wants the cells #, Part, Layer, Sits on and the rest"); continue }
            let names = Baton.split(cells[1]).ticked
            guard let name = names.first, names.count == 1, name.allSatisfy({ $0.isLowercase || $0.isNumber || $0 == "-" }), !name.isEmpty else {
                faults.append("\(place): its part is one name in backticks, as `/part` takes it, of small letters, numbers and `-`")
                continue
            }
            if Int(cells[0]) != index + 1 { faults.append("\(place): is numbered `\(cells[0])`; the rows are numbered 1, 2, 3 … in the order the parts are made") }
            let layer = cells[2].lowercased()
            if Self.layers[layer] == nil { faults.append("\(place): `\(name)`'s layer `\(cells[2])` is none of \(Self.layers.keys.sorted().joined(separator: ", "))") }
            if parts.contains(where: { $0.name == name }) { faults.append("\(place): `\(name)` is on the map twice") }
            parts.append(Part(number: index + 1, name: name, layer: layer, sitsOn: Baton.split(cells[3]).ticked))
        }
        joints = Self.rows(baton.section(titled: "The joints"))
        for (index, cells) in Self.rows(baton.section(titled: "The motions")).enumerated() {
            guard cells.count >= 3 else { faults.append("the motions, row \(index + 1): wants the cells Motion, The joint and The mover"); continue }
            let mover = Baton.split(cells[2]).ticked.first ?? cells[2]
            motions.append(Motion(name: cells[0], mover: mover))
        }
    }

    /// A section's table rows, the header and the rule under it left out, each its cells trimmed.
    static func rows(_ section: String?) -> [[String]] {
        let lines = (section ?? "").components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("|") }
        return lines.dropFirst(2).map { line in
            var cells = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            cells.removeFirst()
            if cells.last == "" { cells.removeLast() }
            return cells
        }
    }

    public func part(named name: String) -> Part? { parts.first { $0.name == name } }
}

/// The gates of a region's map (`Kind.map`), each observing the map's own tables and the parts' own ledgers:
///
/// - **Map:** every section written with no blank left from the template; one to twelve parts, each named once, in a
///   layer, ordered bone, then what lies on it, then skin, and sitting on no part of the map made after it; a joint at
///   least; one to ten motions, each driven by one muscle or cartilage part of the map; the map two pages at most.
/// - **Skeleton look:** the map still whole, every bone part past Block by its own ledger, and the skeleton look's
///   sheet named and a picture.
/// - **Whole look:** the map still whole, every part past Vary by its own ledger, and the whole look's two sheets, at
///   rest and in motion, named and pictures.
///
/// And one gate of a part's held here, since it is the map that knows it: a part of a region's map that is not bone
/// does not pass Block before the user has approved the skeleton look (`blockWaitsOnSkeleton`).
public enum MapGates {
    static let sections = ["What the region is", "The parts, inside out", "The joints", "The motions", "The creatures", "Sources"]
    /// Two pages.
    static let mapLines = 140

    public static func faults(step: Step, subject: Subject, baton: Baton) -> [String] {
        var out = map(baton)
        switch step.name {
        case "skeleton":
            let map = RegionMap(baton: baton)
            let bones = map.parts.filter { $0.layer == "bone" }
            if bones.isEmpty { out.append("the map has no bone part, so there is no skeleton to look at") }
            out += bones.compactMap { past($0.name, step: "block") }
            out += sheets(baton, look: "Skeleton look", count: 1)
        case "whole":
            out += RegionMap(baton: baton).parts.compactMap { past($0.name, step: "vary") }
            out += sheets(baton, look: "Whole look", count: 2)
        default:
            break
        }
        return out
    }

    /// The map as the Map step leaves it.
    static func map(_ baton: Baton) -> [String] {
        var out: [String] = []
        for title in sections {
            guard let section = baton.section(titled: title) else { out.append("\(baton.path): has no section `## \(title)`"); continue }
            out += baton.faults(of: section, called: "`\(title)`")
        }
        let lines = baton.text.components(separatedBy: "\n").count
        if lines > mapLines { out.append("the map is \(lines) lines; it fits two pages, \(mapLines) lines: a region that needs more is two regions") }
        let map = RegionMap(baton: baton)
        out += map.faults
        if map.parts.isEmpty { out.append("the map lists no part") }
        if map.parts.count > 12 { out.append("the map lists \(map.parts.count) parts; twelve at most, and a region that needs more is two regions") }
        var rank = 0
        for part in map.parts {
            let layer = RegionMap.layers[part.layer] ?? rank
            if layer < rank { out.append("`\(part.name)` (\(part.layer)) is made after a part that lies on it: bone first, then muscle, cartilage and fat, then skin") }
            rank = max(rank, layer)
            for below in part.sitsOn {
                if let found = map.part(named: below), found.number >= part.number {
                    out.append("`\(part.name)` sits on `\(below)`, which is made at or after it")
                }
            }
        }
        if map.joints.isEmpty { out.append("the map lists no joint") }
        if map.motions.isEmpty { out.append("the map lists no motion") }
        if map.motions.count > 10 { out.append("the map lists \(map.motions.count) motions; ten at most") }
        for motion in map.motions {
            guard let mover = map.part(named: motion.mover) else {
                out.append("the motion `\(motion.name)` is driven by `\(motion.mover)`, which is no part of the map")
                continue
            }
            if !["muscle", "cartilage"].contains(mover.layer) {
                out.append("the motion `\(motion.name)` is driven by `\(mover.name)`, a \(mover.layer) part; a motion's one owner is the muscle part that drives it")
            }
        }
        return out
    }

    /// Nil where the part's own ledger stands after `step`; else why not.
    static func past(_ name: String, step: String) -> String? {
        let kind = Kind.part
        guard FileManager.default.fileExists(atPath: "parts/\(name).md"), let subject = try? Subject(name: name) else {
            return "`\(name)` has no baton yet, so it has not passed \(kind.step(step).title)"
        }
        guard let standing = try? Ledger(subject: subject).standing(kind: kind) else { return "`\(name)`'s ledger names no state" }
        let after = kind.step(step).number
        switch standing {
        case .done: return nil
        case .at(let at) where at.number > after: return nil
        default: return "`\(name)` stands at `\(standing.text)` and has not passed \(kind.step(step).title)"
        }
    }

    /// The pictures a region's look names on its line under "The region's looks".
    static func sheets(_ baton: Baton, look: String, count: Int) -> [String] {
        let section = baton.section(titled: "The region's looks") ?? ""
        guard let line = section.components(separatedBy: "\n").first(where: { $0.hasPrefix("**\(look),**") }) else {
            return ["`The region's looks` has no line `**\(look),** …`"]
        }
        let body = line.components(separatedBy: ":").dropFirst().joined(separator: ":")
        var out = baton.faults(of: body, called: "the \(look.lowercased())'s line")
        let pictures = Baton.split(body).ticked.compactMap(Baton.path).filter(Gate.picture)
        if pictures.count < count {
            out.append("the \(look.lowercased())'s line names \(pictures.count) picture\(pictures.count == 1 ? "" : "s") that \(pictures.count == 1 ? "reads" : "read") as one; it wants \(count == 1 ? "its sheet" : "its sheet at rest and its sheet of the motions")")
        }
        return out
    }

    /// The region's map a part's baton names on its `**Region:**`, the part's row in it, and the map as a subject.
    static func region(of baton: Baton, part name: String) -> (Subject, RegionMap.Part)? {
        guard let from = baton.text.range(of: "**Region:** ") else { return nil }
        let rest = baton.text[from.upperBound...]
        let value = rest[..<(rest.range(of: " · ")?.lowerBound ?? rest.firstIndex(of: "\n") ?? rest.endIndex)]
        guard let path = Baton.split(String(value)).ticked.first(where: { $0.hasPrefix("parts/") && $0.hasSuffix(".map.md") }),
              let subject = try? Subject(name: String(path.dropFirst(6).dropLast(3))),
              let map = try? Baton(subject: subject), let row = RegionMap(baton: map).part(named: name)
        else { return nil }
        return (subject, row)
    }

    /// A part of a region's map that is not bone passes Block only once the user has approved the skeleton look.
    static func blockWaitsOnSkeleton(_ subject: Subject, baton: Baton) -> [String] {
        guard let (map, row) = region(of: baton, part: subject.name), row.layer != "bone" else { return [] }
        let standing = try? Ledger(subject: map).standing(kind: .map)
        switch standing {
        case .done?, .at(Kind.map.step("whole"))?, .forUser(Kind.map.step("whole"))?: return []
        default:
            return ["`\(subject.name)` is a \(row.layer) part of \(map.baton), which stands at `\(standing?.text ?? "no state")`: no part but bone passes Block before the user has approved the skeleton look"]
        }
    }
}
