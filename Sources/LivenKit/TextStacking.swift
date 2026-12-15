import AppKit

// A text that stands `below` another: its first line set `gap` px under the other's last line, worked out when the
// movie is read from how many lines the other wraps to, so a column of wrapped paragraphs and points stacks with no
// place written by hand. Run before the shapes are built, in entry order, so a text may stand below one that itself
// stands below another.
extension Scene.Builder {
    /// A text as it stands for the ones below it: where its first line is, and its table, measured only when a text
    /// stands below it, so a movie that stacks nothing sets no text twice.
    private struct Stacked {
        let x: Double
        let y: Double
        let table: Table

        /// From its first line's place to its last line's, and one line's baseline to the next in px, the `gap` a
        /// text below it takes by default.
        func measured(_ env: Env) throws -> (depth: Double, line: Double) {
            let size = Word.writtenSize(table)
            let word = try Word(table, env)
            return (Double(word.lineCount(h: size) - 1) * word.leading * size, word.leading * size)
        }
    }

    /// Each text with `below` given its `at`: its x its own `at`'s where it has one, else the other's, and its y the
    /// other's last line's plus its `gap`, by default the other's own line spacing. `below = true` names the text
    /// written just before it; a word names a text by its `id`.
    func stackTexts() throws {
        var byID: [String: Stacked] = [:]
        var previous: Stacked?
        for n in expanded.shapes.indices {
            let raw = expanded.shapes[n]
            var s = raw
            if let like = try raw.string("like") {
                guard let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) else { continue }
                s = Table(deepMerge(base, raw.values), path: raw.path, written: raw.written)
            }
            guard (s.values["kind"] as? String) == "text" else {
                if s.has("below") || s.has("gap") { throw LivenError("\(s.here(s.has("below") ? "below" : "gap")): only a text stands below another") }
                continue
            }
            // A place this pass cannot read is left to the build, which refuses it where it is wrong.
            var at = (try? s.numbers("at", count: [2])) ?? nil
            // `below = false` takes back a template's `below`: the first block of a column, placed by its own `at`.
            if let asked = s.values["below"], asked as? Bool != false {
                let over: Stacked
                if let name = asked as? String {
                    guard let found = byID[name] else {
                        throw LivenError("\(s.here("below")) names `\(name)`, which no text written before it has as its `id`")
                    }
                    over = found
                } else if asked as? Bool == true {
                    guard let found = previous else { throw LivenError("\(s.here("below")): no text is written before this one") }
                    over = found
                } else {
                    throw LivenError("\(s.here("below")) is `true`, the text written just before, or the `id` of a text written before")
                }
                if s.has("gap"), try s.number("gap") == nil { throw LivenError("\(s.here("gap")) is a number of px") }
                let (depth, line) = try over.measured(env)
                let gap = try s.number("gap", or: line)
                at = [at?[0] ?? over.x, over.y + depth + gap]
                var values = raw.values
                values["at"] = at
                expanded.shapes[n] = Table(values, path: raw.path, written: raw.written)
                s = Table(deepMerge(s.values, ["at": at as Any]), path: raw.path, written: raw.written)
            } else if s.has("gap"), s.values["below"] == nil {
                throw LivenError("\(s.here("gap")) is the space above a text that stands `below` another, and this one stands below none")
            }
            guard let at else { continue }
            let stacked = Stacked(x: at[0], y: at[1], table: s)
            previous = stacked
            if let id = s.values["id"] as? String { byID[id] = stacked }
        }
    }
}

extension Word {
    /// How many lines it is set in when its letters are `h` tall: one with no `wrap`.
    func lineCount(h: Double) -> Int {
        guard let wrap else { return 1 }
        return wrappedLines(text, font: face?.font(h) ?? type(h), kern: tracking * h / 1000, wrap: wrap * h).count
    }
}
