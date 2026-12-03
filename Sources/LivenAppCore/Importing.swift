// Import…: a file from outside the movie's cast and the library brought into the movie. Each file is sorted by what
// it is. A font or an SVG drawing has one reading and lands in the Internal Cast at once, and a script or a take
// becomes the narration at once; a picture, a video or a document has several readings, and nothing is written for it
// until the user has chosen one. Those files are read with no model, and one prompt hands the reading, where the movie
// stands and the line a movie is made along to the assistant, which answers with two to four choices of what to do
// next. With no file the same prompt asks what comes next for the movie as it stands (What Next?). A movie under way
// gets the same prompt as a new one: the prompt states where it stands and branches on nothing.

import AVFoundation
import Foundation
import ImageIO
import LivenKit
import Underling

public enum Importing {
    public static let title = "Import…"
    public static let whatNext = "What Next?"
    public static let invitation = "Drop a script, a take, a picture or a video on the window, or type what you want."
    public static let panelMessage = "Choose what to import: a script, a take, a picture, a video, a Tug transcript, an SVG drawing or a font."
    public static let waiting = "Import waits until the request running now has ended, and starts then."

    /// What the transcript shows as the turn's prompt where nothing was typed.
    public static func shown(names: [String]) -> String {
        names.isEmpty ? "What next?" : "Import " + listed(names)
    }

    /// The bar's refusal of a file Liven itself writes.
    public static func liven(name: String) -> String {
        "`\(name)` is a Liven file, and is opened or dragged from the Cast, not imported."
    }

    /// What Liven imports, as the refusal of a file that is none of it says.
    public static let kinds = "a script (text, markdown, RTF, Word, PDF, SRT or VTT), a take, a picture, a video, a Tug transcript, an SVG drawing or a font"

    /// The bar's refusal of files that are none of the kinds, saying what Liven does import.
    public static func refused(names: [String]) -> String {
        let are = names.count == 1 ? "is not something" : "are not things"
        return "\(listed(names)) \(are) Liven imports. Liven imports \(kinds)."
    }

    /// The bar, where a proposal is wanted and no connection is set up.
    public static func noConnection(names: [String]) -> String {
        names.isEmpty
            ? "No AI connection is set up, so Liven cannot propose what comes next. Set one up in Settings ▸ AI."
            : "No AI connection is set up, so Liven cannot propose what to do with \(listed(names)). Set one up in Settings ▸ AI."
    }

    /// The call an import with no connection ends its turn on, drawn as its buttons: Liven's own, never a model's.
    public static let nextTool = "liven_next_step"
    /// The ids of its buttons.
    public static let openScript = "open-script", setUpAI = "set-up-ai"

    /// How the call is drawn: a header reading Next, opening to nothing, its buttons under it.
    public static let nextShown = ToolPresentation(title: "Next", target: "", result: "", body: ToolBody.none)

    /// The next step an import with no connection ends on: what needs no model, the script opened where there is
    /// one, and Settings ▸ AI, where a connection is set up so Liven can propose what comes next.
    public static func nextStep(script: String?) -> ToolAsk {
        var choices: [ToolChoice] = []
        if let script {
            choices.append(ToolChoice(id: openScript, title: "Open Script", role: .default,
                                      detail: "Shows `\(script)` in the Script, where its words are read and changed."))
        }
        choices.append(ToolChoice(id: setUpAI, title: "Set Up AI…", role: choices.isEmpty ? .default : .other,
                                  detail: "Opens Settings ▸ AI, where a connection is chosen, so Liven can propose what comes next."))
        return ToolAsk(word: "says what is next", detail: "No AI connection is set up, so this is what can be done next.",
                       choices: choices, kind: .choices)
    }

    /// The bar, once an SVG drawing is a cast member: then what the import could not carry, where it says anything.
    public static func addedDrawing(name: String, report: String = "") -> String {
        let said = "Added `\(name)` to the Internal Cast. Drag it onto the Stage to use it."
        let rest = report.trimmingCharacters(in: .whitespacesAndNewlines)
        return rest.isEmpty ? said : said + " " + rest
    }

    /// Names as the words above write them: each in backticks, joined as a list is said.
    static func listed(_ names: [String]) -> String {
        let quoted = names.map { "`\($0)`" }
        switch quoted.count {
        case 0: return ""
        case 1: return quoted[0]
        case 2: return quoted[0] + " and " + quoted[1]
        default: return quoted.dropLast().joined(separator: ", ") + " and " + quoted[quoted.count - 1]
        }
    }

    /// Whether the window invites a first import: a blank movie (`Development.isBlank`), saved or not, whose
    /// conversation has no turn.
    public static func invites(blank: Bool, turns: Int) -> Bool {
        blank && turns == 0
    }

    /// Whether a file dropped on the window is placed rather than imported: a built-in member's file, a cast member's
    /// or a style's `.toml`, a movie, or a picture already cast, under `pictures/` beside the movie or in the library.
    /// Every other file is imported.
    public static func isPlacement(_ file: URL, scene: URL, library: Library?) -> Bool {
        if Cast.builtInName(of: file) != nil { return true }
        let ext = file.pathExtension.lowercased()
        if ext == "toml" || ext == SceneFiles.own { return true }
        guard Cast.isImage(file), !Dropping.isDrawing(file) else { return false }
        let folder = file.deletingLastPathComponent().standardizedFileURL.path
        let cast = [Cast.picturesFolder(of: scene)] + (library.map { [$0.folder(.pictures)] } ?? [])
        return cast.contains { $0.standardizedFileURL.path == folder }
    }

    // MARK: What a file is

    /// What a file is, decided in this order: a file Liven writes, a font, an SVG drawing, a picture, a document (a
    /// markdown file holding a figure), a script (any other text), a take (sound and no picture, or a video with sound
    /// too long to be read as a reference), a video, or none.
    public enum Kind: String, Equatable, Sendable {
        case liven, font, drawing, picture, document, script, take, video, other
    }

    /// Where a file of one reading lands, with no request.
    public enum Landing: Equatable, Sendable {
        /// Copied into `fonts/` beside the movie.
        case font
        /// Written into `props/` beside the movie as a cast member.
        case castMember
        /// Made the movie's narration.
        case narration
    }

    /// The kind of the file at `url`. A movie or a cast member's file is sorted first, by its extension, since its type
    /// may read as plain text and it would otherwise be taken for a script.
    public static func kind(of url: URL) async -> Kind {
        await file(of: url).kind
    }

    /// The file at `url` sorted, with what the set's resolution weighs: a take's seconds and whether it has a
    /// picture, a script's characters. RTF, Word, PDF and caption files are scripts.
    public static func file(of url: URL) async -> ImportSet.File {
        let ext = url.pathExtension.lowercased()
        if ["toml", "json", SceneFiles.own].contains(ext) { return .init(url: url, kind: .liven) }
        if Cast.isFont(url) { return .init(url: url, kind: .font) }
        if Dropping.isDrawing(url) { return .init(url: url, kind: .drawing) }
        if ScriptFormats.isScript(url) { return script(url) }
        switch Attachment.Kind.guess(for: url) {
        case .image:
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 else { return .init(url: url, kind: .other) }
            return .init(url: url, kind: .picture)
        case .text:
            return Attaching.isFigured(url) ? .init(url: url, kind: .document) : script(url)
        case .audio, .file:
            let video = await hasPicture(url)
            let sound = await Attaching.hasSound(url)
            let seconds = (try? await AVURLAsset(url: url).load(.duration).seconds) ?? 0
            guard video else { return .init(url: url, kind: sound ? .take : .other, length: seconds) }
            return .init(url: url, kind: kind(ofVideo: seconds, sound: sound), length: seconds, video: true)
        }
    }

    /// A script, its length its text's characters; one whose text cannot be read is none of the kinds.
    static func script(_ url: URL) -> ImportSet.File {
        guard let text = try? ScriptFormats.text(of: url) else { return .init(url: url, kind: .other) }
        return .init(url: url, kind: .script, length: Double(text.count))
    }

    /// What a video is: a take where it has sound and runs longer than a reference is read, since it can only be the
    /// movie's narration, and otherwise a video, read and proposed about.
    public static func kind(ofVideo seconds: Double, sound: Bool, longest: Double = ReferenceReading.longest) -> Kind {
        sound && seconds > longest + 0.5 ? .take : .video
    }

    /// Whether the file has a video track AVFoundation can read.
    static func hasPicture(_ url: URL) async -> Bool {
        guard let tracks = try? await AVURLAsset(url: url).loadTracks(withMediaType: .video) else { return false }
        return !tracks.isEmpty
    }

    /// Where a kind lands by rule, or nil where it has several readings or none.
    public static func byRule(_ kind: Kind) -> Landing? {
        switch kind {
        case .font: .font
        case .drawing: .castMember
        case .script, .take: .narration
        case .liven, .picture, .document, .video, .other: nil
        }
    }

    /// Whether a kind is read and proposed about: a picture, a document or a video.
    public static func isRead(_ kind: Kind) -> Bool {
        kind == .picture || kind == .document || kind == .video
    }

    // MARK: The reading

    /// A file read with no model: what it is, how it was read, its words as heard, and its strips as pictures.
    public struct Read {
        public var url: URL
        public var kind: Kind
        public var reading: ReferenceReading.Reading
        public var heard: ReferenceReading.Heard
        public var references: [PromptContext.Reference]

        public init(url: URL, kind: Kind, reading: ReferenceReading.Reading, heard: ReferenceReading.Heard,
                    references: [PromptContext.Reference] = []) {
            self.url = url
            self.kind = kind
            self.reading = reading
            self.heard = heard
            self.references = references
        }
    }

    /// Each picture, video and document of `files` read off the main thread, with no model:
    /// its shots as strips, its words as heard, a document's figures placed in the movie's own frame. A picture
    /// is read as the one shot it is. Each line of progress goes to `status`.
    public static func prepare(files: [(url: URL, kind: Kind)], scene: URL, status: @escaping ReferenceReading.Status = { _ in },
                               hear: @escaping Transcribing.Hear = Transcribing.recognizer) async throws -> [Read] {
        var out: [Read] = []
        for (url, kind) in files where isRead(kind) {
            let reading = kind == .picture
                ? try ReferenceReading.image(url)
                : try await ReferenceReading.read(url, frame: Treatment.frame(of: scene), status: status)
            let heard = try await ReferenceReading.words(of: url, status: status, hear: hear)
            out.append(Read(url: url, kind: kind, reading: reading, heard: heard, references: Treatment.references(of: reading)))
        }
        return out
    }

    /// A narration Liven has already made of the import's script or take: its file's name and the report of it.
    public struct Landed: Equatable, Sendable {
        public var name: String
        public var report: String

        public init(name: String, report: String) {
            self.name = name
            self.report = report
        }

        public init(_ change: NarrationChange, name: String) {
            self.init(name: name, report: NarrationReport.detail(change))
        }
    }

    // MARK: The prompt

    /// The Import prompt: what is imported, or What Next?'s question; each read file's reading with the marks its
    /// choices may carry; where the movie stands; the script and the cast its comments fix; the line; the rules of
    /// the treatment, the breakdown and the cast; the rule of proposing with `tool`; and what was typed with it.
    public static func prompt(files: [Read], landed: Landed? = nil, development: Development, script: String? = nil,
                              annotations: CastForScript.Annotations = CastForScript.Annotations(), typed: String = "",
                              scene: URL, tool: String) -> String {
        var parts: [String] = []
        let names = files.map(\.url.lastPathComponent) + (landed.map { [$0.name] } ?? [])
        parts.append(names.isEmpty ? "What next for this movie?" : "I am importing \(listed(names)) into this movie.")
        if let landed {
            parts.append("Liven has already made `\(landed.name)` the movie's narration: \(landed.report)")
        }
        for file in files {
            let name = file.url.lastPathComponent
            switch file.kind {
            case .document:
                parts.append(Treatment.documentReading(reference: name, blocks: file.reading.document))
            default:
                parts.append(Treatment.reading(reference: name, reading: file.reading, heard: file.heard))
            }
            switch file.kind {
            case .video:
                parts.append("A choice that makes `\(name)`'s sound the movie's narration ends its words with `[liven: narration \(name)]`, and Liven makes it the narration when the choice is pressed, hearing its words; never write it as the narration yourself.")
            case .picture:
                parts.append("A choice that puts `\(name)` in the movie's Internal Cast as a picture ends its words with `[liven: cast \(name)]`, and Liven copies it there when the choice is pressed; never copy it yourself.")
            default:
                break
            }
        }
        parts.append("Where the movie stands:\n\n" + development.lines.map { "- " + $0 }.joined(separator: "\n"))
        if let script = script?.trimmingCharacters(in: .whitespacesAndNewlines), !script.isEmpty {
            parts.append("The script:\n\n" + script)
        }
        if !annotations.isEmpty { parts.append(CastForScript.fixedList(annotations)) }
        parts.append(Rungs.line)
        for file in files {
            if file.kind == .document {
                parts.append(Treatment.documentRules(scene: scene, drawn: Treatment.drawnFigures(file.reading.document)))
            } else {
                parts.append(Treatment.rules(scene: scene, spoken: !file.heard.words.isEmpty, rate: file.heard.rate.map { Int($0.rounded()) }))
            }
        }
        parts.append(Rungs.breakdown)
        parts.append(Rungs.cast)
        parts.append(Rungs.proposing(tool))
        let said = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        if !said.isEmpty { parts.append("With the import I wrote:\n\n" + said) }
        return parts.joined(separator: "\n\n")
    }
}

/// The line a movie is made along, rung by rung, and the rules each rung shares with the command that runs it alone.
public enum Rungs {
    /// The rungs in order, and the rule that one is skipped where the movie has what it makes.
    public static let line = "A movie is made along a line of rungs, in this order: a reference, read for its story; a treatment, the reference's story told shot by shot; a script, the words spoken; a breakdown, the script cut into shots; the cast, each thing the script and the shots name, made as a member; and the movie, drawn shot by shot. Each rung makes what the next is made from, and a rung is skipped where the movie already has what it makes. The treatment's, the breakdown's and the cast's rules follow; the movie's are how a movie is written."

    /// The shots a breakdown is written as, which Make Breakdown for Script… asks for too.
    public static let shots = "one `[shot.<name>]` a shot in the script's order, each with its `kind`, a `note` saying what it shows and, after the first, a `cue` quoting the words it starts on."
    /// The shot kinds of a video shot to camera.
    public static let toCamera = "The video is shot to camera: a shot is `camera`, `full`, `split`, `overlay`, `pip` or `footage`."
    /// The shot kinds of a voice-over.
    public static let voiceOver = "The video is a voice-over: there is no camera, so every shot is `full` or `footage`."
    /// A breakdown's stop: nothing is drawn while the shots are proposed.
    public static let drawNothing = "Draw nothing: write no `[[shot.<name>.shape]]` and no `[shot.<name>.group.<g>]`."

    /// The breakdown's rules, as the Import prompt carries them.
    public static let breakdown = "The breakdown: write `[breakdown]` with its `shoot` and \(shots) \(toCamera) \(voiceOver) \(drawNothing) Check the file, then answer with one line a shot, its name, its kind and its note, and stop."

    /// The list Make Cast for Script… asks for, from a script.
    public static let castList = "Read it and list the things it names that a movie of it would show: the objects, the people and the animals, one line each, named as a member of the cast is named (lowercase words joined by hyphens). Mark each as already in the cast or missing. The cast as it stands is listed with this message in its three parts, Internal Cast, External Cast and Built-In Cast; a thing one of them has by name or plainly as another name is in the cast, say which part, and anything else is missing. Draw nothing yet, and change nothing: answer with the list and stop."
    /// What a confirmed list becomes.
    public static let castMaking = "When I confirm the list, or confirm it with changes, make each missing member as its own cast member beside the movie, in `props/`, one at a time: draw it alone on the ground of the movie's manner, and on each where the manner has a day and a night, look at it, fix it, and finish it before the next is begun. Never change the movie's own file in this job; the members go beside it, and I will use them in the movie myself."

    /// The cast's rules, as the Import prompt carries them.
    public static let cast = "The cast is made from the script. \(castList)\n\n\(castMaking)"

    /// The sentence each rung's own prompt ends on: propose what comes next once the rung is done.
    public static let chain = "When this is done and stopped on, end by proposing what comes next for the movie as it then stands: two to four choices with the tool for proposing them, and write nothing after it."

    /// How the Import prompt's answer is given: choices with `tool`, nothing written before one is chosen, and the
    /// shoot asked for where a breakdown is chosen and the file does not say it.
    public static func proposing(_ tool: String) -> String {
        "Answer by proposing what to do next with `\(tool)`: two to four choices, the likely one first, each with a label of a few words and one short sentence, fifteen words at most, saying what choosing it would write, in plain words that name no key or table of the file. Write nothing and change nothing before I choose. Where `breakdown.shoot` is not written and a breakdown is among the choices, offer it as two choices, the video shot to camera and as a voice-over, so the choice says how it is shot."
    }
}
