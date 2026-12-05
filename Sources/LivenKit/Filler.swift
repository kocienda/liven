import Foundation

/// The one filler of a `$name`, for a cast member's params, a behavior's params and a row's fields alike: each value
/// filled by its kind.
///
/// - A whole string that is one `$name` gives the value itself, typed.
/// - In a text, a value is written as text reads it. A word from data is drawn as written: a text
///   it starts is escaped with `==`, so it is never read again as a formula, whatever it starts with.
/// - In a formula, a number or a point is written as a formula reads it, and a word is refused, save inside
///   quotes: `'$name'` is the word as a word, and `at('$name')` a name it is part of. A word that holds a `'`
///   would close the quotes it is filled into, so it is refused there.
/// - `$$` is a `$`.
///
/// Where a run of name characters is no value but starts with one, the longest such value is taken (`$water2`
/// with a value `water`).
enum Filler {
    struct Value {
        /// What a whole string of one `$name` gives, typed.
        var plain: Any
        /// How it is written inside a text.
        var text: String
        /// How a formula reads it outside a quoted name; nil for a word, which a formula may not read bare.
        var formula: String?
        /// A word from data: drawn as written, and never read as a formula.
        var word = false
        /// Where it came from, for a refusal: `the field `score` of row 3 of `team` (from team.csv)`.
        var origin: String? = nil
        /// For a param a use moves in time, why it moves (`` `with.yaw` is a formula of `t` ``): it fills a formula
        /// under `frame` as its hole `$name`, read in each frame, and is refused anywhere else.
        var live: String? = nil

        /// A param a use moves in time, `name`, moved because `why`.
        static func moving(_ name: String, because why: String) -> Value {
            Value(plain: "$" + name, text: "$" + name, formula: "$" + name, live: why)
        }

        /// A value read as it is written, in a text and a formula alike: a cast member's param, a move's, a picture path's.
        static func given(_ v: Any, write: (Any) -> String = CastMembers.written) -> Value {
            let s = write(v)
            return Value(plain: v, text: s, formula: s)
        }

        /// A field of a row, or a list's `item`: a number or a point a formula reads, a word drawn as written. `text`
        /// is a number's cell as its file wrote it (`007`), which a text draws and a formula does not read.
        static func field(_ v: Any, origin: String, text: String? = nil) -> Value {
            if let s = v as? String { return Value(plain: s, text: s, formula: nil, word: true, origin: origin) }
            let s = BingoValues.writtenField(v)
            return Value(plain: v, text: text ?? s, formula: s, origin: origin)
        }
    }

    /// `s` with each `$name` filled from `values`. `missing` refuses a name no value has; `bare` refuses a word
    /// written bare in a formula, given its name and value, and a value holding a `'` filled into quotes in one,
    /// which would close them. `formula` says whether `s` is read as Bingo, a formula or a block; nil reads it so
    /// when it starts with `=`.
    /// `drawn` says `s` is a text's `text`, which a whole `$name` fills with the value as written, so a number a CSV
    /// cell wrote `007` is drawn `007`.
    /// A param a use moves in time (`Value.live`) is left as its hole `$name` where `framed` says `s` is read in
    /// each frame, a formula under `frame` or the member's block, outside quotes; anywhere else it is refused by
    /// `live`, given its name and value.
    static func fill(_ s: String, _ values: [String: Value], formula: Bool? = nil, drawn: Bool = false, framed: Bool = false,
                     live: ((String, Value) -> Error)? = nil, missing: (String) -> Error, bare: (String, Value) -> Error) throws -> Any {
        guard s.contains("$") else { return s }
        func quote(_ name: String, _ value: Value) -> Error {
            let from = value.origin.map { ", \($0)," } ?? ""
            return LivenError("`$\(name)` is `\(value.text)`\(from) which holds a `'`, and in `\(s)` it is filled into quotes, which a `'` would close: a formula takes no word with a `'` in it")
        }
        func starts(_ c: Character) -> Bool { c == "_" || (c.isASCII && c.isLetter) }
        func runs(_ c: Character) -> Bool { starts(c) || (c.isASCII && c.isNumber) }
        let formula = formula ?? BingoValues.isExpression(s)
        var out = ""
        var quoted = false
        // A block's comment, from its `#` to the line's end, holds no quoted name.
        var comment = false
        // Whether the text begins with a word: a word that starts it with `=` would make it a formula.
        var leadWord = false
        var i = s.startIndex
        while i < s.endIndex {
            let c = s[i]
            let next = s.index(after: i)
            if c == "\n" { quoted = false; comment = false }
            if formula, c == "#", !quoted { comment = true }
            if formula, c == "'", !comment { quoted.toggle() }
            if c == "$", next < s.endIndex, s[next] == "$" {
                out.append("$")
                i = s.index(after: next)
                continue
            }
            guard c == "$", next < s.endIndex, starts(s[next]) else {
                out.append(c)
                i = next
                continue
            }
            var end = next
            while end < s.endIndex, runs(s[end]) { end = s.index(after: end) }
            let run = String(s[next..<end])
            guard let name = values.keys.filter({ run.hasPrefix($0) }).max(by: { $0.count < $1.count }) else { throw missing(run) }
            let value = values[name]!
            if value.live != nil {
                let refused = live?(name, value) ?? LivenError("`\(s)` reads `$\(name)`, which moves in time: read it under `frame`")
                // A hole runs to the end of its name, so one with more name after it would read as another name.
                guard formula, framed, !quoted, name == run || comment else { throw refused }
                out += comment ? value.text : "$" + name
                i = s.index(next, offsetBy: name.count)
                continue
            }
            if i == s.startIndex, end == s.endIndex, name == run {
                if formula { return value.formula ?? value.text }
                if value.word, let w = value.plain as? String { return escaped(w) }
                if drawn { return value.text }
                return value.plain
            }
            if formula {
                if quoted || comment {
                    if quoted, !comment, value.text.contains("'") {
                        throw quote(name, value)
                    }
                    out += value.text
                } else {
                    guard let f = value.formula else { throw bare(name, value) }
                    out += f
                }
            } else {
                if value.word, blank(out) { leadWord = true }
                out += value.text
            }
            i = s.index(next, offsetBy: name.count)
        }
        return leadWord ? escaped(out) : out
    }

    /// A text that must not be read as a formula: one that begins with `=` gets a second, which `==` escapes.
    static func escaped(_ s: String) -> String {
        guard let at = s.firstIndex(where: { $0 != " " && $0 != "\t" }), s[at] == "=" else { return s }
        var out = s
        out.insert("=", at: at)
        return out
    }

    private static func blank(_ s: String) -> Bool { s.allSatisfy { $0 == " " || $0 == "\t" } }

    /// Whether the value at `path` is a text's `text`, which the filler fills as written.
    static func drawn(_ path: String) -> Bool { path == "text" || path.hasSuffix(".text") }

    /// The refusal of a word written bare in a formula: `place` is `s`, which reads `$name`.
    static func refusedWord(_ place: String, _ s: String, _ name: String, _ value: Value) -> LivenError {
        let from = value.origin.map { ", \($0)," } ?? ""
        return LivenError("`\(place)` is `\(s)`: `$\(name)` is the word `\(value.text)`\(from) and a formula reads a word in quotes: write it `'$\(name)'`, as `if '$\(name)' == 'gold' then …`, or write it into a text")
    }
}
