// What the AI is told about what the user is looking at, with each prompt: the playhead's time, what is selected on
// the canvas, one frame of the canvas at the playhead, so "make this one blue" and "that looks crowded" mean
// something, and the cast, so "add a phone" finds the member named `phone`. A member the sentence names with `#`
// gets a line of its own and its picture as the Cast panel draws it, so "put #logo here" means that member and the
// model sees it. Both connections send the same context; only how a picture travels differs.
//
// Where the scene has a narration, its lines go too, with their times as `liven words` prints them, read again for
// each prompt since a correction changes them, so a phrase the sentence quotes means those words. Words selected in
// the narration go as the canvas's selection does, so "make this land on this" can mean a shape and a phrase.

import CoreGraphics
import Foundation
import ImageIO
import LivenKit
import Underling
import UniformTypeIdentifiers

/// The canvas as the user sees it when they send a prompt.
public struct PromptContext: Equatable, Sendable {
    /// The playhead, in seconds; none when the scene draws nothing.
    public var time: Double?
    /// The addresses of what is selected, as the file writes them: `shapes[7]`, `groups.cable`.
    public var selection: [String]
    /// The frame at the playhead, a PNG at a modest size (`PromptFrame`); none when it could not be drawn.
    public var frame: Data?
    /// What each `!name` the prompt mentions means, a paragraph each (`MotionMentions`).
    public var motions: [String]
    /// What each `&name` the prompt mentions is, a line each (`FontMentions`).
    public var fonts: [String]
    /// The cast as it stands when the prompt is sent; read again for each prompt, since it changes between them.
    public var cast: CastList
    /// The members the sentence names with `#`, in the order named, each with its picture.
    public var named: [Named]
    /// The scene's narration as it stands when the prompt is sent; none where the scene has no words.
    public var narration: NarrationList?
    /// The words selected in the narration, as places in its words; none where none are.
    public var wordsSelected: ClosedRange<Int>?
    /// The state the canvas shows, chosen in the States section; none at Rest. The frame is then the state's picture.
    public var state: String?
    /// The pictures of a reference the prompt carries, in order: an image on the prompt, or a movie's strips, read
    /// for its story and never its look (`Treatment`).
    public var references: [Reference]
    /// The files the scene refers to and the castings they give; nil for a scene that refers to nothing.
    public var referred: ReferredList?
    /// The scene's shots, where it is a movie with shots, with the shot being worked in; none for a scene with no shots.
    public var shots: ShotList?
    /// What each `#` mention of the prompt names in the script and its shots, one paragraph a mention.
    public var script: [String] = []
    /// The Script's selection, where it covers text, as `ScriptMentions.selected` writes it.
    public var scriptSelected: String?
    /// The files the request links, in the order linked, each as its connection sends it (`PromptLinks`).
    public var links: [PromptLinks.Linked] = []
    /// The boards of the shots the request names with `#`, in the order named, each the frame its Storyboard board
    /// shows as a PNG and named by the shot's name.
    public var boards: [Reference] = []
    /// The files an Import holds, which a choice the assistant proposes may name as its landing (`Proposal`).
    public var imported: [URL] = []
    /// The members on audition while the Audition is up, each with its file and its part, in the roster's order;
    /// empty with any other editor up. With members here the request is an audition's (`PromptRequest.roster`), and
    /// `frame` is the Audition's picture, its first `auditionPictured` rows, in the place of the Stage's frame.
    public var auditioned: [Auditioned] = []

    /// How many members the Audition's picture holds; the rest go by name, as the boards past six do.
    public static let auditionPictured = 6
    /// The longer side of the Audition's picture, larger than a frame's since it holds up to six rows of takes.
    public static let auditionLongest = 1568

    /// A picture of a reference, a PNG, and the name the prompt calls it by.
    public struct Reference: Equatable, Sendable {
        public let name: String
        public let picture: Data

        public init(name: String, picture: Data) {
            self.name = name
            self.picture = picture
        }
    }

    /// A member the sentence names, and its picture as the Cast panel draws it, a PNG; none where it does not draw.
    public struct Named: Equatable, Sendable {
        public let entry: CastList.Entry
        public let picture: Data?
        /// The mention as the sentence wrote it: `#<name>`, or `#cast:<name>` for a member whose name is also a shot's.
        public let written: String

        public init(entry: CastList.Entry, picture: Data?, written: String? = nil) {
            self.entry = entry
            self.picture = picture
            self.written = written ?? "#" + entry.name
        }

        /// Its line: which member `#name` is, and how its picture reaches the model, where one does.
        func line(_ picture: MemberPicture?) -> String {
            var line = "`\(written)` in the request names the member `\(entry.name)`, a \(entry.kind.word) of the \(entry.part.rawValue)"
            if let path = entry.path { line += ", at `\(path)`" }
            line += "."
            switch picture {
            case .image(let n): line += " Image \(n) is how it looks."
            case .file(let url): line += " How it looks is `\(url.path)`; read it to see it."
            case nil: break
            }
            return line
        }
    }

    /// How a named member's picture reaches the model: the nth image of the request, counting the canvas's, or a
    /// file it is told to read.
    public enum MemberPicture: Equatable {
        case image(Int)
        case file(URL)
    }

    public init(time: Double? = nil, selection: [String] = [], frame: Data? = nil, motions: [String] = [], fonts: [String] = [], cast: CastList = CastList(), named: [Named] = [],
                narration: NarrationList? = nil, wordsSelected: ClosedRange<Int>? = nil, state: String? = nil, references: [Reference] = [],
                referred: ReferredList? = nil, shots: ShotList? = nil) {
        self.time = time
        self.selection = selection
        self.frame = frame
        self.motions = motions
        self.fonts = fonts
        self.cast = cast
        self.named = named
        self.narration = narration
        self.wordsSelected = wordsSelected
        self.state = state
        self.references = references
        self.referred = referred
        self.shots = shots
    }

    /// How a frame reaches the model: in the request beside the text, or as a file it is told to read.
    public enum Picture: Equatable {
        case attached
        case file(URL)
        /// The same picture as the last one sent, so none goes with this turn.
        case unchanged
    }

    /// What a turn says in place of a picture of the Stage, or of the cast member or the Audition, that is the same as
    /// the last one sent.
    public static let unchangedPicture = "The picture is unchanged since the last one above, so none is attached this time."

    /// The lines that go before the prompt: the playhead, the selection, the words selected, where the frame is, if
    /// one goes, the cast, where it has a member, the narration, where there is one, and a line for each member named,
    /// with how its picture reaches the model, by `members`, one a named member, nil for one that goes without, and
    /// the reference's pictures, by `references`, one each, the boards of the shots named, by `boards`, one each, and
    /// the linked files, by `links`, one each.
    public func lines(picture: Picture? = nil, members: [MemberPicture?] = [], references: [MemberPicture?] = [],
                      boards: [MemberPicture?] = [], links: [MemberPicture?] = []) -> [String] {
        var lines: [String] = []
        // A cast member's prompt is about a member at rest: it names the playhead only where the cast member has a time to be at,
        // and never calls what the canvas shows a scene.
        let castMember = cast.imitated
        // While the Audition is up the Stage is not, so its playhead, state and selection are not told.
        let auditioning = !auditioned.isEmpty
        if let time, !castMember || time != 0, state == nil, !auditioning { lines.append("The playhead is at \(Self.seconds(time)) s.") }
        if let state, !castMember, !auditioning {
            lines.append("The Stage shows the state `\(state)`, chosen in the States section: each thing as `[state.\(state)]` sets it over the movie as written. "
                + "A change to where a thing is or how it is painted that the request means for what the Stage shows goes in `[state.\(state)]`; one meant for the movie as written goes on the thing.")
        }
        if auditioning {
            lines.append(Self.auditionLine(auditioned))
        } else if selection.isEmpty {
            lines.append("Nothing is selected on the Stage.")
        } else {
            let names = selection.map { "`\($0)`" }.joined(separator: ", ")
            lines.append("Selected on the Stage: \(names). \"This\" or \"these\" in the request means \(selection.count == 1 ? "it" : "them").")
        }
        if let range = wordsSelected, let phrase = narration?.phrase(range) {
            var line = "Selected in the narration: \"\(phrase.text)\", spoken from \(NarrationWords.time(phrase.start)) to \(NarrationWords.time(phrase.end)). "
                + "\"This\", \"here\" or \"these words\" in the request may mean them."
            if !selection.isEmpty {
                line += " With both selected, \"make this land on this\" means what is selected on the Stage and these words."
            }
            lines.append(line)
        }
        if let scriptSelected { lines.append(scriptSelected) }
        switch picture {
        case .attached where auditioning:
            lines.append("The image is the Audition: " + Self.auditionPicture(auditioned))
        case .file(let url) where auditioning:
            lines.append("A picture of the Audition is `\(url.path)`; read it to see the members: " + Self.auditionPicture(auditioned))
        case .attached:
            lines.append(castMember ? "The image is the cast member as its Stage shows it now, standing alone."
                              : state.map { "The image is the Stage showing the state `\($0)`, drawn as the movie stands now." }
                              ?? "The image is the Stage at the playhead, drawn as the movie stands now.")
        case .file(let url):
            lines.append(castMember ? "A picture of the cast member as its Stage shows it now, standing alone, is `\(url.path)`. Read it to see what the cast member draws."
                              : state.map { "A picture of the Stage showing the state `\($0)`, drawn as the movie stands now, is `\(url.path)`. Read it to see what the state draws." }
                              ?? "A picture of the Stage at the playhead, drawn as the movie stands now, is `\(url.path)`. Read it to see what the movie draws.")
        case .unchanged:
            lines.append(Self.unchangedPicture)
        case nil:
            break
        }
        if let cast = cast.text { lines.append(cast) }
        if let referred { lines.append(referred.text) }
        if let narration = narration?.text { lines.append(narration) }
        if let shots { lines.append(shots.text) }
        lines.append(contentsOf: script)
        for (i, named) in named.enumerated() { lines.append(named.line(i < members.count ? members[i] : nil)) }
        if let line = Self.referenceLine(self.references, references) { lines.append(line) }
        if let line = Self.boardLine(self.boards, boards) { lines.append(line) }
        lines.append(contentsOf: Self.linkLines(self.links, links))
        return lines
    }

    /// The lines the linked files add: through Claude Code one line naming every path, which it reads with its tools;
    /// through the API each text file's words in a fence, and each picture's place among the request's images, by
    /// `pictures`, one a link. Which is written follows from each link's kind alone.
    static func linkLines(_ links: [PromptLinks.Linked], _ pictures: [MemberPicture?]) -> [String] {
        var lines: [String] = []
        let named = links.filter { $0.kind == .named }.map { "`\($0.url.path)`" }
        if !named.isEmpty {
            lines.append("The request links files by their paths in backticks: \(named.joined(separator: ", ")). "
                + "Read one with your tools when the request needs what it holds.")
        }
        for (i, link) in links.enumerated() {
            switch link.kind {
            case .named:
                break
            case .text(let words):
                let fence = fence(for: words)
                lines.append("The file `\(link.url.path)` the request links holds:\n\n\(fence)\n\(words)\(words.hasSuffix("\n") ? "" : "\n")\(fence)")
            case .picture:
                if i < pictures.count, case .image(let n)? = pictures[i] {
                    lines.append("`\(link.url.path)` the request links is image \(n).")
                }
            }
        }
        return lines
    }

    /// A fence of backticks longer than any run of them in `text`, and never shorter than three.
    static func fence(for text: String) -> String {
        var longest = 0, run = 0
        for character in text {
            run = character == "`" ? run + 1 : 0
            longest = max(longest, run)
        }
        return String(repeating: "`", count: max(3, longest + 1))
    }

    /// The line that names the members on audition, each with its file and its part, and what "this" means.
    static func auditionLine(_ members: [Auditioned]) -> String {
        "The Audition is up in place of the Stage, and the request is about the cast members on audition: "
            + members.map(\.line).joined(separator: "; ") + ". "
            + "\"This\", \"these\" or \"it\" in the request means \(members.count == 1 ? "that member" : "them")."
    }

    /// What the Audition's picture shows, its first `auditionPictured` members by name, and the rest named as not in it.
    static func auditionPicture(_ members: [Auditioned]) -> String {
        let names = { (some: ArraySlice<Auditioned>) in some.map { "`\($0.name)`" }.joined(separator: ", ") }
        let shown = members.prefix(auditionPictured), rest = members.dropFirst(auditionPictured)
        var line = "a row a member, \(names(shown)), Before at the left, the member as it came on or was last kept, and Now at the right, "
            + "its file as it stands, a row with no change one picture across."
        if !rest.isEmpty { line += " The picture holds the first \(auditionPictured); \(names(rest)) \(rest.count == 1 ? "is" : "are") not in it, and \(rest.count == 1 ? "goes" : "go") by name." }
        return line
    }

    /// The line that says how the reference's pictures reach the model, each by its name; nil where none reaches it.
    static func referenceLine(_ references: [Reference], _ pictures: [MemberPicture?]) -> String? {
        let each = zip(references, pictures).compactMap { reference, picture -> String? in
            switch picture {
            case .image(let n): return "`\(reference.name)` is image \(n)"
            case .file(let url): return "`\(reference.name)` is `\(url.path)`, which you read to see it"
            case nil: return nil
            }
        }
        guard !each.isEmpty else { return nil }
        return "The reference's pictures, read for its story and never its look: " + each.joined(separator: "; ") + "."
    }

    /// The line that says how the boards of the shots the request names reach the model, each by its shot's mention;
    /// nil where none reaches it.
    public static func boardLine(_ boards: [Reference], _ pictures: [MemberPicture?]) -> String? {
        let each = zip(boards, pictures).compactMap { board, picture -> String? in
            switch picture {
            case .image(let n): return "`#\(board.name)` is image \(n)"
            case .file(let url): return "`#\(board.name)` is `\(url.path)`, which you read to see it"
            case nil: return nil
            }
        }
        guard !each.isEmpty else { return nil }
        return "The boards of the shots the request names, the frame each shot's Storyboard board shows: " + each.joined(separator: "; ") + "."
    }

    /// The prompt as the model gets it: the context, a blank line, then what the user typed, as typed, and after it
    /// what each motion and each font it names means.
    public func text(before prompt: String, picture: Picture? = nil, members: [MemberPicture?] = [], references: [MemberPicture?] = [],
                     boards: [MemberPicture?] = [], links: [MemberPicture?] = []) -> String {
        let motion = motions.isEmpty ? [] : ["Motion named in this prompt:\n\n" + motions.joined(separator: "\n\n")]
        let font = fonts.isEmpty ? [] : ["Fonts named in this prompt:\n\n" + fonts.joined(separator: "\n\n")]
        return (lines(picture: picture, members: members, references: references, boards: boards, links: links) + [prompt] + motion + font).joined(separator: "\n\n")
    }

    /// A time in seconds as a person writes it: `0`, `2.5`, `1.25`.
    static func seconds(_ t: Double) -> String {
        var s = String(format: "%.2f", t)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }
}

/// The cast as a prompt carries it: one line a member, its name, its kind, the part it is in, a cast member's params with
/// their defaults, the `path` a picture of This Scene is written with, and its note where it has one. Every member of
/// This Scene gets its full line; Shared's do up to `limit`, and past that Shared goes as names and kinds alone,
/// with a line saying so.
public struct CastList: Equatable, Sendable {
    /// One member as the list says it.
    public struct Entry: Equatable, Sendable {
        public enum Part: String, Equatable, Sendable {
            case scene = "Internal Cast"
            case shared = "External Cast"
            case builtIn = "Built-In Cast"

            /// The part's name as the app shows it, in the Cast panel and the prompt's completion.
            public var title: String {
                switch self {
                case .scene: return Cast.internalPart
                case .shared: return Cast.externalPart
                case .builtIn: return Cast.builtInPart
                }
            }
        }

        public let name: String
        public let kind: CastMember.Kind
        public let part: Part
        /// A cast member's params with their defaults, as `name = default`; none for a picture or a font.
        public let params: [String]
        /// For a picture of This Scene, the `path` a `picture` shape names it by, from the scene's folder.
        public let path: String?
        public let note: String?
        /// For a font, the names a `text` shape's `font` takes for the faces its file holds.
        public let faces: [String]
        /// The member's file, which its picture is drawn from; not said in the list.
        public let file: URL?

        public init(name: String, kind: CastMember.Kind, part: Part, params: [String] = [], path: String? = nil, note: String? = nil,
                    faces: [String] = [], file: URL? = nil) {
            self.name = name
            self.kind = kind
            self.part = part
            self.params = params
            self.path = path
            self.note = note
            self.faces = faces
            self.file = file
        }

        /// Its full line.
        var line: String {
            var line = "- `\(name)`: \(kind.word), \(part.rawValue)"
            if !params.isEmpty { line += "; params " + params.joined(separator: ", ") }
            if let path { line += "; path `\(path)`" }
            if !faces.isEmpty { line += "; a text shape's `font` names " + faces.map { "`\($0)`" }.joined(separator: ", ") }
            if let note { line += "; \(note)" }
            return line
        }

        /// Its line with its name and kind alone.
        var short: String { "- `\(name)`: \(kind.word), \(part.rawValue)" }
    }

    /// How many members of Shared get their full line.
    public static let limit = 100

    public var entries: [Entry]
    /// Whether the list goes with a cast member's prompt, where it is a cast to imitate rather than one to use: a member is
    /// drawn in a cast member file of its own, never by placing another member.
    public var imitated: Bool

    public init(_ entries: [Entry] = [], imitated: Bool = false) {
        self.entries = entries
        self.imitated = imitated
    }

    /// The cast a cast member's prompt carries: Shared's and Built In's, read now, as members to imitate.
    public static func imitated(library: Library?) -> CastList {
        var cast = read(scene: nil, library: library)
        cast.imitated = true
        return cast
    }

    /// The cast of `scene`, where there is one, and of `library`, read from their folders now, then the cast of the
    /// scene's style, read with `styles` (the library's `styles/` where none is given), that the scene has none of its
    /// own of by name.
    public static func read(scene: URL?, library: Library?, styles: URL? = nil) -> CastList {
        let own = scene.map(Cast.members(of:)) ?? []
        let shared = library?.members ?? []
        let builtIn = Cast.builtIns(besides: scene, styles: styles ?? library?.folder(.styles))
        return CastList(own.map { entry($0, .scene, scene: scene) } + shared.map { entry($0, .shared, scene: nil) }
            + builtIn.map { entry($0, .builtIn, scene: nil) })
    }

    static func entry(_ member: CastMember, _ part: Entry.Part, scene: URL?) -> Entry {
        var params: [String] = []
        let text = Cast.builtInText(of: member.file)
        if member.kind == .castMember, let file = try? (text.map { try SceneFile(text: $0) } ?? SceneFile(contentsOf: member.file)) {
            params = Params.declared(in: file).map { "\($0.name) = \($0.fallback)" }
        }
        let path = member.kind == .picture ? scene.map { FieldValue.path(to: member.file, fromSceneAt: $0) } : nil
        let faces = member.kind == .font ? Cast.faces(of: member.file).map(\.name) : []
        return Entry(name: member.name, kind: member.kind, part: part, params: params, path: path, note: member.note, faces: faces, file: member.file)
    }

    /// The names `#` offers: This Scene's, then Shared's that This Scene does not already have, then the built-ins
    /// that neither has, each once.
    public var names: [String] {
        var seen = Set<String>()
        return entries.compactMap { seen.insert($0.name).inserted ? $0.name : nil }
    }

    /// The members `sentence` names with `#`, each once, in the order first named, with each mention as written. A
    /// name is `#` at the start or after a space, a line break or `(`, then `cast:` or nothing, then a member's name,
    /// then the end, a space or a mark that cannot continue a name; where several names fit, the longest is meant,
    /// and a name two parts share is the first part's: This Scene's, then Shared's, then Built In's. A bare name that
    /// is also one of `shots` names the shot, and the member only when written `#cast:<name>`.
    /// A `#word` that names no member names nothing here.
    public func named(inHash sentence: String, shots: Set<String> = []) -> [(entry: Entry, written: String)] {
        let text = sentence as NSString
        var found: [(entry: Entry, written: String)] = []
        var i = 0
        while i < text.length {
            defer { i += 1 }
            guard text.character(at: i) == 0x23 /* # */, UnderlingCompletion.opens(text, before: i) else { continue }
            var rest = text.substring(from: i + 1)
            let prefixed = rest.hasPrefix(MentionCompletion.castPrefix)
            if prefixed { rest = String(rest.dropFirst(MentionCompletion.castPrefix.count)) }
            let fits = entries.filter { entry in
                guard rest.hasPrefix(entry.name) else { return false }
                guard let next = rest.dropFirst(entry.name.count).unicodeScalars.first else { return true }
                return !(CharacterSet.alphanumerics.contains(next) || next == "-" || next == "_")
            }
            guard let longest = fits.map(\.name.count).max(), let entry = fits.first(where: { $0.name.count == longest }) else { continue }
            guard prefixed || !shots.contains(entry.name) else { continue }
            if !found.contains(where: { $0.entry.name == entry.name }) {
                found.append((entry, prefixed ? "#" + MentionCompletion.castPrefix + entry.name : "#" + entry.name))
            }
        }
        return found
    }

    /// The list as the prompt carries it; nil for an empty cast, which adds nothing.
    public var text: String? {
        guard !entries.isEmpty else { return nil }
        let shared = entries.filter { $0.part == .shared }
        let brief = shared.count > Self.limit
        var lines = [imitated
            ? "The cast, the members already drawn: the External Cast's are the library's, and the Built-In Cast's are the cast members Liven carries. Where one is the thing you are drawing or near it, imitate its shape; never place it in this cast member:"
            : "The cast, the cast members, pictures and fonts this movie can use by name. The Internal Cast's stand beside the movie file; the External Cast's are the library's, which every movie sees; the Built-In Cast's are the cast members Liven carries, which a movie uses by name with nothing to take:"]
        lines += entries.filter { $0.part == .scene }.map(\.line)
        if brief {
            lines.append("The External Cast has \(shared.count) members, more than \(Self.limit), so each is given by its name and kind alone:")
            lines += shared.map(\.short)
        } else {
            lines += shared.map(\.line)
        }
        lines += entries.filter { $0.part == .builtIn }.map(\.line)
        return lines.joined(separator: "\n")
    }
}

/// A movie's shots as a prompt carries them: the video's own line, how it is shot, one line a shot, and, where one
/// shot is chosen in the Shots tab or the Score, that it is the shot being worked in, with its span in the video's
/// seconds and the words spoken in it. Read from the drawing as the prompt is sent, so it is the shots as they stand.
public struct ShotList: Equatable, Sendable {
    /// How many of the chosen shot's words go; past it the words end in an ellipsis.
    public static let wordLimit = 120

    /// One shot as its line says it.
    public struct Row: Equatable, Sendable {
        public var number: Int
        public var name: String
        public var kind: String
        public var note: String
        public var start: Double
        public var end: Double
    }

    /// The video's own line, `[shots].about`.
    public var about: String?
    /// How the video is shot: `camera` or `voice-over`.
    public var shoot: String
    public var rows: [Row]
    /// The shot being worked in, by name; nil where none or several are chosen.
    public var chosen: String?
    /// The words spoken in the chosen shot, joined; empty for a shot with none.
    public var chosenWords: String
    /// Whether a shot adds time of its own, so the video runs later than the take.
    public var hasGaps: Bool

    public init(_ shots: Shots, chosen: String?, narration: NarrationWords?) {
        about = shots.about.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.flatMap { $0.isEmpty ? nil : $0 }
        shoot = shots.shoot.rawValue
        rows = shots.shots.map { Row(number: $0.number, name: $0.name, kind: $0.kind.rawValue, note: $0.note ?? "", start: $0.start, end: $0.end) }
        let shot = shots.shots.first { $0.name == chosen }
        self.chosen = shot?.name
        var spoken = ""
        if let range = shot?.words, let narration, range.upperBound <= narration.words.count {
            let texts = narration.words[range].map(\.text)
            spoken = texts.prefix(Self.wordLimit).joined(separator: " ") + (texts.count > Self.wordLimit ? " …" : "")
        }
        chosenWords = spoken
        hasGaps = !shots.gaps.isEmpty
    }

    /// The shots as the prompt carries them.
    public var text: String {
        var out: [String] = []
        if let row = rows.first(where: { $0.name == chosen }) {
            var line = "You are working in shot `\(row.name)` (`\(row.kind)`), from \(NarrationWords.time(row.start)) to \(NarrationWords.time(row.end)) of the video"
            // A note is a phrase more often than a sentence: it is closed before the next one starts.
            line += row.note.isEmpty ? "." : ": \(row.note)" + (row.note.last.map { ".!?".contains($0) } == true ? "" : ".")
            line += " \"This shot\" in the request means it, and a thing made for it goes in its table."
            out.append(line)
            out.append(chosenWords.isEmpty ? "No words are spoken in it." : "The words spoken in it: \"\(chosenWords)\"")
        }
        out.append("The movie is shot \(shoot == "voice-over" ? "as a voice-over" : "to camera"), in \(rows.count == 1 ? "1 shot" : "\(rows.count) shots"):")
        out.append(rows.map { row in
            "\(row.number). `\(row.name)` (\(row.kind))" + (row.note.isEmpty ? "" : ": \(row.note)")
        }.joined(separator: "\n"))
        if let about { out.append("This video's own line, which comes before the house rules: \(about)") }
        if hasGaps {
            out.append("The narration's times above are the take's. The video runs later than the take by the time each shot that adds time adds, a plain `length` shot its whole `length` and a silent shot its `length` less the pause it covers, so a shot's span here is in the video's seconds.")
        }
        return out.joined(separator: "\n")
    }
}

/// The narration as a prompt carries it: the lines `liven words` prints, each with its start, and a sentence saying
/// whether the times were heard in a take or estimated. Past `limit` lines each goes as its start and its first words
/// alone, with a line saying `liven words` prints them whole.
public struct NarrationList: Equatable, Sendable {
    /// How many lines go whole.
    public static let limit = 60
    /// How many of a line's words go when the lines are cut down.
    public static let firstWords = 4

    public let words: NarrationWords
    /// The words file's name, as the listing's header gives it.
    public let name: String

    public init(_ words: NarrationWords, name: String) {
        self.words = words
        self.name = name
    }

    /// The narration of the scene at `scene`, read now from the `<scene>.words.json` beside it; nil where there is
    /// none or it does not read.
    public static func read(scene: URL?) -> NarrationList? {
        guard let scene else { return nil }
        let file = FolderExport.wordsFile(for: scene)
        guard FileManager.default.fileExists(atPath: file.path), let words = try? NarrationWords.read(file) else { return nil }
        return NarrationList(words, name: file.lastPathComponent)
    }

    /// The words at the places `range`, as the narration says them, one space between each, with the first's start
    /// and the last's end; nil where the range runs past the words.
    public func phrase(_ range: ClosedRange<Int>) -> (text: String, start: Double, end: Double)? {
        guard range.lowerBound >= 0, range.upperBound < words.words.count else { return nil }
        let run = words.words[range]
        return (run.map(\.text).joined(separator: " "), run.first!.start, run.last!.end)
    }

    /// The narration as the prompt carries it; nil for one with no words, which adds nothing.
    public var text: String? {
        guard !words.words.isEmpty else { return nil }
        var listing = words.listing(name: name)
        let header = listing.removeFirst()
        var out = [
            "The movie's narration, the words spoken over it, as `liven words` prints it, each line with the time it starts. A phrase the request quotes means these words, where they are spoken.",
            words.estimated
                ? "Its times are estimated from a speaking rate, not heard in a take, so they move when a take is recorded."
                : "Its times are heard in a take.",
            header,
        ]
        let lines = words.lines()
        if lines.count > Self.limit {
            out.append("It has \(lines.count) lines, more than \(Self.limit), so each is given by its start and its first words alone; `liven words`, or the read_narration tool, prints them whole.")
            out += lines.map { line in
                let first = words.words[line.words].prefix(Self.firstWords).map(\.text).joined(separator: " ")
                return "\(NarrationWords.spokenAt(line.start))  \(first)" + (line.words.count > Self.firstWords ? " …" : "")
            }
        } else {
            out += listing
        }
        return out.joined(separator: "\n")
    }
}

/// The frame sent with a prompt: the image the engine draws at the playhead, as `liven still` draws it, scaled down so
/// its longer side is at most `longest` pixels. One frame at this size is what its cost in tokens buys.
public enum PromptFrame {
    public static let longest = 800

    /// The image's size once scaled: unchanged when it already fits, else its longer side at `longest`.
    public static func size(width: Int, height: Int, longest: Int = longest) -> (width: Int, height: Int) {
        let side = max(width, height)
        guard side > longest, side > 0 else { return (width, height) }
        let scale = Double(longest) / Double(side)
        return (max(1, Int((Double(width) * scale).rounded())), max(1, Int((Double(height) * scale).rounded())))
    }

    /// The image as a PNG at the modest size; nil if it cannot be drawn or written.
    public static func png(_ image: CGImage, longest: Int = longest) -> Data? {
        guard let scaled = scaled(image, longest: longest) else { return nil }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, scaled, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    /// The image with its longer side at `longest` where it is longer; the image itself where it fits.
    public static func scaled(_ image: CGImage, longest: Int = longest) -> CGImage? {
        let (width, height) = size(width: image.width, height: image.height, longest: longest)
        guard width != image.width || height != image.height else { return image }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }
}
