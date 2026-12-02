// Make Cast for Script…: one prepared prompt sent in a scene's own conversation, which asks the assistant to list
// the things a script names and say which the cast already has, and, once the user confirms the list, to draw
// each missing member as a cast member beside the scene, one at a time, by the loop a member is drawn by. The scene's
// own file is not changed by the job. What the script is comes from the scene: the text `[narration].script`
// names, else the lines of the words file beside it, else a file the user chooses, read as a script attached to
// the prompt is, which changes nothing in `[narration]`. A script may say its own cast in HTML comments, which the
// narration never reads: `cast:` names members, with a note after `=` or a member already in the cast after `as`,
// `not cast:` names what to leave out and `cast only` says nothing else is to be listed. The app reads them and looks
// each up in the cast before anything is sent, and a script whose annotations are wrong sends nothing.

import Foundation
import LivenKit
import Underling

public enum CastForScript {
    public static let title = "Make Cast for Script…"

    /// Where a script came from: the file `[narration].script` names, the words file beside the scene, or a file
    /// chosen for this one job.
    public enum Source: Equatable, Sendable {
        case narration(String)
        case words
        case chosen(String)

        /// How the prompt names it.
        public var named: String {
            switch self {
            case .narration(let name): return "the movie's script, `\(name)`"
            case .words: return "the movie's narration, as its words file holds it"
            case .chosen(let name): return "the script `\(name)`, chosen for this job and not the movie's narration"
            }
        }
    }

    public struct Script: Equatable, Sendable {
        public var text: String
        public var source: Source

        public init(text: String, source: Source) {
            self.text = text
            self.source = source
        }
    }

    /// The scene's script as it stands: the text `[narration].script` names, read beside the scene, else the words
    /// file's lines; nil where the scene has neither, which is when a file is asked for. A `[narration].script`
    /// that names a file that is not there is an error, as `liven transcribe` makes it one.
    public static func script(for scene: URL) throws -> Script? {
        if let path = try NarrationSettings.read(scene: scene)?.script {
            let url = scene.deletingLastPathComponent().appendingPathComponent(path)
            guard FileManager.default.fileExists(atPath: url.path) else { throw LivenError("`narration.script` names \(path), which is not there") }
            return Script(text: try String(contentsOf: url, encoding: .utf8), source: .narration(path))
        }
        let words = FolderExport.wordsFile(for: scene)
        guard FileManager.default.fileExists(atPath: words.path) else { return nil }
        let lines = try NarrationWords.read(words).lines().map(\.text).filter { !$0.isEmpty }
        guard !lines.isEmpty else { return nil }
        return Script(text: lines.joined(separator: "\n"), source: .words)
    }

    /// A file chosen for the job, read as a script attached to the prompt is: as text. Nothing of the scene is
    /// changed by it.
    public static func script(chosen file: URL) throws -> Script {
        guard let text = try? String(contentsOf: file, encoding: .utf8) else {
            throw LivenError("\(file.lastPathComponent) can’t be read as a script: a script is a text file.")
        }
        return Script(text: text, source: .chosen(file.lastPathComponent))
    }

    /// The prepared prompt: the script's text, the three parts of the cast the list is checked against, the two
    /// halves of the job with the user's confirmation between them, and the rule that the scene file is not changed.
    /// Where the script says its own cast, the cast its annotations say goes with it as a fixed list the assistant
    /// keeps unchanged, adding what else it finds, or nothing under `cast only`; with no annotation the prompt is as
    /// it always was. The script is sent whole either way, its comments in place. Where the scene is a breakdown,
    /// its shots' notes follow the script, since a note often names a thing the prose never does; with no shots the
    /// prompt is as it always was.
    public static func prompt(_ script: Script, annotations: Annotations = Annotations(), shots: [BreakdownList.Row] = []) -> String {
        let fixed = annotations.isEmpty ? "" : "\n\n" + fixedList(annotations)
        return """
        Make the cast for a script. This message holds the script and asks only for a list; the drawing comes after I confirm it.

        The script is \(script.source.named). Read it and list the things it names that a movie of it would show: the objects, the people and the animals, one line each, named as a member of the cast is named (lowercase words joined by hyphens). Mark each as already in the cast or missing. The cast as it stands is listed with this message in its three parts, Internal Cast, External Cast and Built-In Cast; a thing one of them has by name or plainly as another name is in the cast, say which part, and anything else is missing. Draw nothing yet, and change nothing: answer with the list and stop.\(fixed)

        When I confirm the list, or confirm it with changes, make each missing member as its own cast member beside the movie, in `props/`, one at a time: draw it alone on the ground of the movie's manner, and on each where the manner has a day and a night, look at it, fix it, and finish it before the next is begun. Never change the movie's own file in this job; the members go beside it, and I will use them in the movie myself.

        The script:

        \(script.text.trimmingCharacters(in: .whitespacesAndNewlines))
        """ + notes(of: shots)
    }

    /// The shots' notes as the prompt carries them after the script: one line a shot that has a note, and what the
    /// assistant does with them. Empty where no shot has one.
    static func notes(of shots: [BreakdownList.Row]) -> String {
        let lines = shots.filter { !$0.note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }.map { shot in
            "- `\(shot.name)` (\(shot.kind.rawValue)): " + shot.note.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
        }
        guard !lines.isEmpty else { return "" }
        return "\n\nThe shots' notes:\n\nThe movie is a breakdown, and each shot's note says what it shows. List what the notes name as you list what the script names.\n\n" + lines.joined(separator: "\n")
    }

    /// The cast a script's annotations say, as the prompt carries it: each member as written, in the cast with its
    /// part or missing, with its note; each `as` with the member it is drawn as; each name left out; and what the
    /// assistant does with the list, under `cast only` add nothing to it.
    static func fixedList(_ annotations: Annotations) -> String {
        var lines: [String] = []
        for member in annotations.members {
            var line = "- `\(member.name)`: "
            if let uses = member.uses {
                line += "drawn as `\(uses)`, in the cast, \(member.part?.rawValue ?? "missing"); nothing to draw"
            } else if let part = member.part {
                line += "in the cast, \(part.rawValue)"
            } else {
                line += "missing"
            }
            if let note = member.note {
                line += "; note: " + note.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
            }
            lines.append(line)
        }
        var said = ["The script says its own cast in `cast:` comments, which the app has read and checked against the cast. Carry these members into your list unchanged, with these names, these parts and these notes: drop none, rename none and match none to a near name. A missing member with a note is drawn as its note says, and one drawn as another member is not drawn at all."]
        if !lines.isEmpty { said.append(lines.joined(separator: "\n")) }
        if !annotations.leftOut.isEmpty {
            said.append("Left out, though the script names them; list none of these: " + annotations.leftOut.map { "`\($0.name)`" }.joined(separator: ", ") + ".")
        }
        said.append(annotations.only
            ? "The script says `cast only`: these members are the whole of the list. Add nothing to it."
            : "Then add what else the script names that a movie of it would show, marked in the cast or missing as above.")
        return said.joined(separator: "\n\n")
    }

    /// A script's cast as its comments say it: the members named, in the order each is first named, the names left
    /// out, and whether the list is the annotations alone.
    public struct Annotations: Equatable, Sendable {
        /// A member a `cast:` annotation names.
        public struct Member: Equatable, Sendable {
            /// The name as written.
            public var name: String
            /// What a `=` says of it, how it is to be drawn.
            public var note: String?
            /// The member of the cast an `as` says it is drawn as.
            public var uses: String?
            /// The part of the cast that has it: the `as` member's part where it has one, else its own name's, nil
            /// where it is missing. The first part that has the name, in the order Internal, External, Built-In.
            public var part: CastList.Entry.Part?
            /// The line it is first named on.
            public var line: Int

            public init(name: String, note: String? = nil, uses: String? = nil, part: CastList.Entry.Part? = nil, line: Int) {
                self.name = name
                self.note = note
                self.uses = uses
                self.part = part
                self.line = line
            }
        }

        /// A name a `not cast:` annotation leaves out, and the line it is first left out on.
        public struct LeftOut: Equatable, Sendable {
            public var name: String
            public var line: Int

            public init(name: String, line: Int) {
                self.name = name
                self.line = line
            }
        }

        public var members: [Member] = []
        public var leftOut: [LeftOut] = []
        /// Whether a `cast only` stands anywhere in the script.
        public var only = false

        public init(members: [Member] = [], leftOut: [LeftOut] = [], only: Bool = false) {
            self.members = members
            self.leftOut = leftOut
            self.only = only
        }

        /// Whether the script says nothing of its cast, which is when the prompt is sent as it always was.
        public var isEmpty: Bool { members.isEmpty && leftOut.isEmpty && !only }
    }

    /// One thing wrong with a script's annotations, on the line its comment starts on.
    public struct Problem: Equatable, Sendable {
        public var line: Int
        public var text: String

        public init(line: Int, text: String) {
            self.line = line
            self.text = text
        }
    }

    /// Every problem with a script's annotations, found together; the script is sent with none of them.
    public struct AnnotationProblems: Error, Equatable, CustomStringConvertible {
        public var problems: [Problem]

        public var description: String {
            let head = problems.count == 1
                ? "The script's cast annotations have a problem, so nothing was sent:"
                : "The script's cast annotations have \(problems.count) problems, so nothing was sent:"
            return ([head] + problems.map { "line \($0.line): \($0.text)" }).joined(separator: "\n")
        }
    }

    /// The cast a script's comments say, each name looked up in the cast's three parts. A comment that does not begin
    /// with the word `cast`, or `not cast`, is an ordinary comment and is passed over. Throws every problem at once:
    /// a `cast` comment of no form, a name not written as a member's name, an `as` naming a member no part has, a name
    /// both cast and not, and a name given two notes or two `as` members.
    public static func annotations(in text: String, cast: CastList) throws -> Annotations {
        var result = Annotations()
        var problems: [Problem] = []
        func problem(_ line: Int, _ text: String) { problems.append(Problem(line: line, text: text)) }
        var castLine: [String: Int] = [:]
        var leftLine: [String: Int] = [:]
        // The line each name's `as` is written on, where a member no part has is reported.
        var usesLine: [String: Int] = [:]

        for comment in Narration.comments(script: text) {
            let body = comment.text.trimmingCharacters(in: .whitespacesAndNewlines)
            let line = comment.line
            let leaving: Bool
            let list: Substring
            if startsWithWord(body, "not cast") {
                guard body.hasPrefix("not cast:") else { problem(line, "`\(body)` fits no annotation; write `not cast: <names>`"); continue }
                leaving = true
                list = body.dropFirst("not cast:".count)
            } else if startsWithWord(body, "cast") {
                if body == "cast only" { result.only = true; continue }
                guard body.hasPrefix("cast:") else {
                    problem(line, "`\(body)` fits no annotation; write `cast: <names>`, `not cast: <names>` or `cast only`")
                    continue
                }
                leaving = false
                list = body.dropFirst("cast:".count)
            } else {
                continue
            }

            // A note runs from its `=` to the comment's end, so only the last item may carry one.
            var items = Substring(list)
            var note: String?
            if let equals = items.firstIndex(of: "=") {
                note = items[items.index(after: equals)...].trimmingCharacters(in: .whitespacesAndNewlines)
                items = items[..<equals]
            }
            let parts = items.split(separator: ",", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard !parts.contains(where: \.isEmpty) else {
                problem(line, "`\(body)` has an empty name; names are separated by commas")
                continue
            }
            if leaving {
                guard note == nil else { problem(line, "`\(body)` gives a note; a name left out takes none"); continue }
            } else if note?.isEmpty == true {
                problem(line, "`\(body)` has nothing after its `=`; a note says how the member is drawn")
                continue
            }

            for (i, item) in parts.enumerated() {
                let words = item.split(whereSeparator: \.isWhitespace).map(String.init)
                var name = item
                var uses: String?
                if words.count == 3, words[1] == "as", !leaving {
                    name = words[0]
                    uses = words[2]
                }
                guard isMemberName(name) else {
                    problem(line, "`\(name)` is not written as a member's name: lowercase words joined by hyphens")
                    continue
                }
                if let uses, !isMemberName(uses) {
                    problem(line, "`\(uses)` is not written as a member's name: lowercase words joined by hyphens")
                    continue
                }

                if leaving {
                    if castLine[name] != nil { problem(line, "`\(name)` is both cast and not cast"); continue }
                    if leftLine[name] == nil {
                        leftLine[name] = line
                        result.leftOut.append(.init(name: name, line: line))
                    }
                    continue
                }
                if leftLine[name] != nil { problem(line, "`\(name)` is both cast and not cast"); continue }
                let itsNote = i == parts.count - 1 ? note : nil
                if let at = result.members.firstIndex(where: { $0.name == name }) {
                    if let itsNote, let had = result.members[at].note, had != itsNote {
                        problem(line, "`\(name)` is given two notes, here and on line \(result.members[at].line)")
                        continue
                    }
                    if let uses, let had = result.members[at].uses, had != uses {
                        problem(line, "`\(name)` is cast as both `\(had)` and `\(uses)`")
                        continue
                    }
                    if let itsNote { result.members[at].note = itsNote }
                    if let uses, result.members[at].uses == nil {
                        result.members[at].uses = uses
                        usesLine[name] = line
                    }
                } else {
                    castLine[name] = line
                    if uses != nil { usesLine[name] = line }
                    result.members.append(.init(name: name, note: itsNote, uses: uses, line: line))
                }
            }
        }

        for i in result.members.indices {
            let member = result.members[i]
            if let uses = member.uses {
                guard let part = part(of: uses, in: cast) else {
                    problem(usesLine[member.name] ?? member.line, "`\(member.name) as \(uses)`: no part of the cast has a member `\(uses)`")
                    continue
                }
                result.members[i].part = part
            } else {
                result.members[i].part = part(of: member.name, in: cast)
            }
        }
        guard problems.isEmpty else { throw AnnotationProblems(problems: problems.sorted { $0.line < $1.line }) }
        return result
    }

    /// The first part of the cast that has a member of the name, in the order Internal, External, Built-In.
    static func part(of name: String, in cast: CastList) -> CastList.Entry.Part? {
        [CastList.Entry.Part.scene, .shared, .builtIn].first { part in cast.entries.contains { $0.part == part && $0.name == name } }
    }

    /// A member's name as the cast spells one: lowercase words or numbers joined by single hyphens.
    static func isMemberName(_ name: String) -> Bool {
        let words = name.split(separator: "-", omittingEmptySubsequences: false)
        return !words.isEmpty && words.allSatisfy { word in
            !word.isEmpty && word.allSatisfy { ("a"..."z").contains($0) || ("0"..."9").contains($0) }
        }
    }

    /// Whether a comment begins with the word given, so `cast` is the word in `cast: crow` and `cast only` and not in
    /// `castle`.
    static func startsWithWord(_ body: String, _ word: String) -> Bool {
        guard body.hasPrefix(word) else { return false }
        guard let next = body.dropFirst(word.count).first else { return true }
        return !(next.isLetter || next.isNumber || next == "-")
    }
}
