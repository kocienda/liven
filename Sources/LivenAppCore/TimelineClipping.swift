// Cut, copy and paste of a bar. A selected act's bar is its act's table: Copy puts it on the pasteboard as the TOML
// text of that table, `move = { at = 2, to = [400, 300] }`, and beside it under a private type its address, its
// file and how far its time key stands from the bar's start; Cut is Copy and Delete. Paste writes the act on the
// selected row with its start at the playhead and its keys as copied: the start is written as the beat it is on when
// the playhead stands on one, else in seconds, and a fly's `land` keeps its distance from the take-off. An act a
// thing has once, pasted on a row that has it, replaces it, as a `fly` replaces an `appear` and the other way round,
// since the engine reads only one; a `move` joins the row's moves in time order. A `type` pasted on a row that is not
// a `text` is refused, saying why, as is an act a group may not take. Text from another document or an editor
// pastes the same way, so long as it reads as one act.

import Foundation
import LivenKit

public enum TimelineClipping {
    /// An act as the pasteboard holds it.
    public struct Clip: Equatable {
        /// `fly`, `move` and so on.
        public let act: String
        /// The TOML text of its table, one line: `move = { at = 2, to = [400, 300] }`.
        public let text: String
        /// How far its time key stands after the bar's start: a fly's flight, 0 for every other act.
        public let lead: Double

        public init(act: String, text: String, lead: Double) {
            self.act = act
            self.text = text
            self.lead = lead
        }
    }

    /// What the private pasteboard type carries beside the text, as JSON.
    public struct Source: Codable, Equatable {
        public let act: String
        public let text: String
        public let lead: Double
        /// The act's address in its file, and the file's path, where it has one.
        public let address: String
        public let file: String?

        public init(_ clip: Clip, address: SceneFile.Address, file: URL?) {
            act = clip.act
            text = clip.text
            lead = clip.lead
            self.address = address.description
            self.file = file?.path
        }

        public var clip: Clip { Clip(act: act, text: text, lead: lead) }
    }

    /// The private pasteboard type's name.
    public static let pasteboardType = "org.liven.act"

    static func refusal(_ message: String) -> Placing.Refusal { Placing.Refusal(message: message) }

    // MARK: copy

    /// The clip of the act `part` names on its row: its table as the file writes it, template's or own.
    public static func copy(_ part: TimelinePart, bar: TimelineBar, in file: SceneFile) -> Result<Clip, Placing.Refusal> {
        guard case .act = part, let row = part.actsRow(in: file), let table = file.value(at: row.address) as? [String: Any] else {
            return .failure(refusal("This act is not written in the movie file"))
        }
        do {
            let text = try self.text(row.act, table)
            return .success(Clip(act: row.act, text: text, lead: row.act == "fly" ? max(bar.end - bar.start, 0) : 0))
        } catch {
            return .failure(refusal("\(error)"))
        }
    }

    /// An act's table as one line of TOML, its keys in the inspector's order and any others after them.
    static func text(_ act: String, _ table: [String: Any]) throws -> String {
        var scratch = try SceneFile(text: "")
        try scratch.set(pairs(act, table), at: SceneFile.Address([.key(act)]))
        return scratch.text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func pairs(_ act: String, _ table: [String: Any]) -> [(String, Any)] {
        let known = Acting.keys(of: act).map(\.name)
        let order = known.filter { table[$0] != nil } + table.keys.filter { !known.contains($0) }.sorted()
        return order.map { ($0, table[$0]!) }
    }

    // MARK: reading text

    /// The clip a text pastes: one act, written as a key and its table (`move = { … }`, or `[move]` and its keys), or
    /// a list of one move or accent. `lead` is the private type's; without it a fly's lead is its `flight`, where it says one.
    public static func clip(text: String, lead: Double? = nil) -> Result<Clip, Placing.Refusal> {
        let refused = refusal("The pasteboard holds no act: paste one act's table, such as `move = { at = 1, to = [400, 300] }`")
        guard let file = try? SceneFile(text: text) else { return .failure(refused) }
        let values = file.values
        guard values.count == 1, let (act, value) = values.first, Acting.names.contains(act) else { return .failure(refused) }
        var table = value as? [String: Any]
        if table == nil, act == "move" || act == "accent", let list = value as? [Any] {
            guard list.count == 1 else { return .failure(refusal("The pasteboard holds \(list.count) \(act)s: paste one act at a time")) }
            table = list[0] as? [String: Any]
        }
        guard let table, !table.isEmpty else { return .failure(refused) }
        let lead = lead ?? (act == "fly" ? number(table["flight"]) ?? 0 : 0)
        do {
            return .success(Clip(act: act, text: try self.text(act, table), lead: lead))
        } catch {
            return .failure(refused)
        }
    }

    static func number(_ v: Any?) -> Double? {
        if let i = v as? Int { return Double(i) }
        return v as? Double
    }

    // MARK: paste

    /// What a paste did beside writing the act, for the window's toasts: the act it replaced, if any.
    public struct Pasted {
        public let edit: Edit
        public let note: String?
    }

    /// The edit that writes the clip's act on `row` with its start at `time`, named "Paste Move". The start is the
    /// beat it is on, within half a frame, else seconds.
    public static func paste(_ clip: Clip, on row: TimelineRow, at time: Double, beats: [SceneSchedule.Beat], fps: Double, in file: SceneFile) -> Result<Pasted, Placing.Refusal> {
        let thing = row.address, act = clip.act
        if row.locked { return .failure(refusal("`\(thing)` is locked: unlock it with its lock to paste on it")) }
        guard file.value(at: thing) != nil else { return .failure(refusal("`\(thing)` is not in the movie file")) }
        guard case .success(let read) = self.clip(text: clip.text, lead: clip.lead),
              let parsed = try? SceneFile(text: read.text), var table = parsed.values[act] as? [String: Any] else {
            return .failure(refusal("The pasteboard holds no act"))
        }
        let group = Acting.isGroup(thing, in: file)
        if group, !Acting.groupNames.contains(act) {
            return .failure(refusal("A group does not take a `\(act)`: \(act == "type" ? "a `text` types its words" : "a shape in no group does")"))
        }
        if act == "type", FieldValue.kind(of: thing, in: file) != "text" {
            let kind = FieldValue.kind(of: thing, in: file).map { "a `\($0)`" } ?? "not a shape"
            return .failure(refusal("A `type` types a `text`'s words, and `\(thing)` is \(kind)"))
        }
        if act == "tuck", Placing.current(thing + "in", file) != nil {
            return .failure(refusal("A `tuck` is for a shape in no group, and `\(thing)` is in one"))
        }
        if act == "move" || act == "accent", Acting.source(act, of: thing, in: file)?.1 != nil {
            return .failure(refusal("`\(thing)`'s \(act)s come from its template: change them there, in the text"))
        }
        if group { for k in act == "accent" ? ["stagger"] : ["stagger", "size", "morph"] { table[k] = nil } }

        // The start at the playhead, on the beat it stands on.
        let start = max(time, 0)
        let beat = beats.first { abs($0.time - start) <= 0.5 / max(fps, 1) }
        let at: TimelineTime = beat.map { .beat($0.name, offset: clip.lead) } ?? .seconds(start + clip.lead)
        table[Acting.timeKey(act)] = at.written
        let pairs = self.pairs(act, table)
        let name = "Paste \(Acting.title(act))"

        if act == "move" || act == "accent" {
            // Among the row's moves, or accents, by when each starts.
            let moves = row.bars.filter { $0.act == act }
            let index = moves.filter { $0.start <= start }.count
            let edit = Edit(name, needs: [thing]) { file in
                let address = thing + act
                guard let existing = file.value(at: address) else { return try file.set(pairs, at: address) }
                if !(existing is [Any]) { try file.wrap(at: address) }
                let count = (file.value(at: address) as? [Any])?.count ?? 0
                try file.insert(pairs, at: min(index, count), in: address)
            }
            return .success(Pasted(edit: edit, note: nil))
        }

        // An act the thing has once: what it has of it, and of the arrival the engine reads instead, goes.
        let rivals = act == "fly" ? ["fly", "appear"] : act == "appear" ? ["appear", "fly"] : [act]
        let replaced = rivals.filter { file.value(at: thing + $0) != nil }
        let edit = Edit(name, needs: [thing]) { file in
            for r in replaced { try file.remove(at: thing + r) }
            try file.set(pairs, at: thing + act)
        }
        let note = replaced.isEmpty ? nil : "The pasted `\(act)` replaces `\(thing)`'s \(replaced.map { "`\($0)`" }.joined(separator: " and "))"
        return .success(Pasted(edit: edit, note: note))
    }
}
