import Foundation

/// The `states` form, after Tug's: a lifecycle, the states a thing can be in and what moves it between them, placed by
/// rule rather than by a graph layout. States with no `under` stand on a main line in the order written, the path when
/// all goes well; a state `under` one of them hangs beside it, for a failure or a side exit. Each transition is placed
/// by where its two ends stand (`Move`), never by the direction the main line runs, so one placement serves a figure
/// across the frame and one down it.
struct StatesForm {
    /// An outcome a state or a transition wears, or `outside`, a place beyond the system the figure explains.
    typealias Tone = Pen.Tone

    /// The way the main line runs.
    enum Orient: String, CaseIterable {
        /// Left to right, side states beneath.
        case horizontal
        /// Top to bottom, side states to the right.
        case vertical
    }

    /// How a transition is placed, by where its two ends stand.
    enum Move: Equatable {
        /// To the next state on the main line: a straight arrow.
        case step
        /// Between two other states on the main line: past the line's side, in a lane of its own.
        case over
        /// From a main-line state to the state hanging beside it.
        case drop
        /// From a side state back to the state it hangs beside.
        case rise
        /// From a side state to another main-line state: along the far side and into the target's near edge.
        case back
    }

    struct State {
        var id: String
        var name: String
        var sub: String?
        var tone: Tone?
        /// A state the thing ends in: drawn with a second outline.
        var end: Bool
        /// The main-line state this one hangs beside, by index into `states`; nil stands it on the main line.
        var under: Int?
        var path: String
    }

    struct Transition {
        /// The states it leaves and reaches, by index into `states`.
        var from: Int
        var to: Int
        var label: String?
        var tone: Tone?
        var dashed: Bool
        var path: String
    }

    /// In the order written: the main line's states first to last, with the side states among them.
    var states: [State]
    var transitions: [Transition]
    /// The state it begins in, by index.
    var start: Int
    /// The direction the entry pins; nil leaves the layout to choose.
    var orient: Orient?

    static let entryKeys = ["states", "transitions", "start", "orient"]
    static let stateKeys = ["id", "name", "sub", "tone", "end", "under"]
    static let transitionKeys = ["from", "to", "label", "tone", "dashed"]

    // MARK: Placing

    /// The main line's states, first to last, by index.
    var main: [Int] { states.indices.filter { states[$0].under == nil } }

    /// How a transition between `from` and `to` is placed, or nil where no rule places it: a state to itself, two side
    /// states, or a side state reached from any but the state it hangs beside.
    func placed(from: Int, to: Int) -> Move? {
        guard from != to else { return nil }
        switch (states[from].under, states[to].under) {
        case (nil, nil):
            let line = main
            guard let a = line.firstIndex(of: from), let b = line.firstIndex(of: to) else { return nil }
            return b == a + 1 ? .step : .over
        case let (nil, u?):
            return u == from ? .drop : nil
        case let (u?, nil):
            return u == to ? .rise : .back
        case (_?, _?):
            return nil
        }
    }

    /// How each transition is drawn. A second step between the same two states would lie on the first, so it goes
    /// over instead.
    var moves: [Move] {
        var stepped: [(Int, Int)] = []
        return transitions.map { t in
            switch placed(from: t.from, to: t.to) {
            case .step?:
                if stepped.contains(where: { $0 == (t.from, t.to) }) { return .over }
                stepped.append((t.from, t.to))
                return .step
            case let m?:
                return m
            case nil:
                // The reader drops what no rule places.
                return .over
            }
        }
    }

    // MARK: Reading

    /// The lifecycle of a diagram entry `t`: refused only where nothing could be drawn, every slip noted and left out.
    static func read(_ t: Table, notes: inout [String]) throws -> StatesForm {
        guard t.has("states") else { throw LivenError("\(t.here("states")) is missing: a states diagram is its states, the main line first to last") }
        let tables = try t.tables("states")

        var states: [State] = []
        // Each state's `under` as written, and each id with the index of its first state.
        var written: [(id: String, here: String)?] = []
        var ids: [String: Int] = [:]
        for s in tables {
            unknown(s, known: stateKeys, what: "a state", notes: &notes)
            let id = text(s, "id", notes: &notes)
            let name = text(s, "name", notes: &notes)
            guard let id, let name else {
                let missing = [id == nil ? "`id`" : nil, name == nil ? "`name`" : nil].compactMap { $0 }.joined(separator: " and ")
                notes.append("`\(s.path)` has no \(missing): every state has both, so it is left out")
                continue
            }
            if let first = ids[id] {
                notes.append("\(s.here("id")) is `\(id)`, already the id of `\(states[first].path)`, which is the state a transition naming it reaches")
            } else {
                ids[id] = states.count
            }
            written.append(text(s, "under", notes: &notes).map { ($0, s.here("under")) })
            states.append(State(id: id, name: name, sub: text(s, "sub", notes: &notes), tone: tone(s, notes: &notes),
                                end: flag(s, "end", notes: &notes), under: nil, path: s.path))
        }
        guard !states.isEmpty else {
            throw LivenError("\(t.here("states")) holds no state with an `id` and a `name`: a states diagram needs at least one")
        }

        // A side state hangs one deep, beside a state on the main line; one whose `under` names no other state stands
        // on the main line itself.
        let hangs = states.indices.map { i in written[i].flatMap { ids[$0.id] }.map { $0 != i } ?? false }
        for i in states.indices {
            guard let w = written[i] else { continue }
            guard let target = ids[w.id] else {
                notes.append("\(w.here) is `\(w.id)`, which no state's id is, so this state stands on the main line")
                continue
            }
            if target == i {
                notes.append("\(w.here): a state cannot hang beside itself, so it stands on the main line")
            } else if hangs[target] {
                notes.append("\(w.here) is `\(w.id)`, which hangs beside another state, and a side state hangs beside one on the main line, so this state stands on the main line")
            } else {
                states[i].under = target
            }
        }
        // There is always one: a state hangs only beside one on the main line.
        let first = states.indices.first { states[$0].under == nil } ?? 0

        var orient: Orient?
        if let o = t.values["orient"] {
            if let s = o as? String, let found = Orient(rawValue: s) { orient = found } else {
                notes.append("\(t.here("orient")) is \(shown(o)): it is one of horizontal and vertical, so it is left out and the layout chooses")
            }
        }

        var start = first
        if let s = t.values["start"] {
            if let id = s as? String, let found = ids[id] { start = found } else {
                let what = s is String ? "which no state's id is" : "which is not a state's id"
                notes.append("\(t.here("start")) is \(shown(s)), \(what), so it starts at the first state on the main line")
            }
        }

        var figure = StatesForm(states: states, transitions: [], start: start, orient: orient)
        for tr in try t.tables("transitions") {
            unknown(tr, known: transitionKeys, what: "a transition", notes: &notes)
            func end(_ key: String) -> Int? {
                guard let id = text(tr, key, notes: &notes) else {
                    let reach = key == "from" ? "leaves" : "reaches"
                    if !tr.has(key) {
                        notes.append("\(tr.here(key)) is missing: a transition names the state it \(reach), so it is dropped")
                    } else if tr.values[key] is String {
                        notes.append("\(tr.here(key)) is empty: a transition names the state it \(reach), so it is dropped")
                    }
                    return nil
                }
                guard let at = ids[id] else {
                    notes.append("\(tr.here(key)) is `\(id)`, which no state's id is, so this transition is dropped")
                    return nil
                }
                return at
            }
            let from = end("from"), to = end("to")
            let label = text(tr, "label", notes: &notes), tone = tone(tr, notes: &notes), dashed = flag(tr, "dashed", notes: &notes)
            guard let from, let to else { continue }
            if figure.placed(from: from, to: to) == nil {
                let why = from == to ? "a transition from a state to itself is not drawn"
                    : states[from].under != nil ? "a side state's transitions go to the main line"
                    : "a side state is reached only from the state it hangs beside"
                notes.append("`\(tr.path)`: \(why), so it is dropped")
                continue
            }
            figure.transitions.append(Transition(from: from, to: to, label: label, tone: tone, dashed: dashed, path: tr.path))
        }
        return figure
    }

    private static func unknown(_ t: Table, known: [String], what: String, notes: inout [String]) {
        for k in t.values.keys.sorted() where !known.contains(k) {
            notes.append("\(t.here(k)) is not a key of \(what), so it is ignored")
        }
    }

    /// A line of text: nil where absent or empty, and noted and left out where it is not a string.
    private static func text(_ t: Table, _ key: String, notes: inout [String]) -> String? {
        guard let v = t.values[key] else { return nil }
        guard let s = v as? String else {
            notes.append("\(t.here(key)) must be a string, so it is left out")
            return nil
        }
        return s.trimmingCharacters(in: .whitespaces).isEmpty ? nil : s
    }

    private static func flag(_ t: Table, _ key: String, notes: inout [String]) -> Bool {
        guard let v = t.values[key] else { return false }
        guard let b = v as? Bool else {
            notes.append("\(t.here(key)) must be true or false, so it is left out")
            return false
        }
        return b
    }

    private static func tone(_ t: Table, notes: inout [String]) -> Tone? {
        guard let v = t.values["tone"] else { return nil }
        if let s = v as? String, let found = Tone(rawValue: s) { return found }
        notes.append("\(t.here("tone")) is \(shown(v)): a tone is one of \(Tone.allCases.map(\.rawValue).joined(separator: ", ")), so it is left out")
        return nil
    }

    private static func shown(_ v: Any) -> String { v is String ? "`\(v)`" : "\(v)" }
}
