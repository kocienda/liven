// Make Treatment from Reference…: an image or a movie read for its story, never its art. The Mac reads it
// (`ReferenceReading`: the shots as strips with their cut times, and its words as heard), and one prepared prompt sent
// in the scene's own conversation asks the assistant to write a treatment from that reading, `<scene>.treatment.md`
// beside the scene, and stop. The user corrects the treatment there; once they confirm it, the same conversation makes
// the scene from it: the missing cast members drawn beside the scene, the heard words written as the scene's script at
// the reference's measured rate, and the shots written as markers, shapes and acts in the scene's own style and cast.
// The engine never reads the treatment, and the reference's look and sound never reach the scene.

import CoreGraphics
import Foundation
import LivenKit
import Underling

public enum Treatment {
    public static let title = "Make Treatment from Reference…"

    /// Where a scene's treatment is written: `<scene>.treatment.md` beside it.
    public static func file(for scene: URL) -> URL {
        scene.deletingPathExtension().appendingPathExtension("treatment.md")
    }

    /// The name a shot's strip is sent under, counting from 1.
    public static func stripName(_ shot: Int) -> String { "shot-\(shot + 1).png" }

    /// The words spoken in each shot, by when each word starts: a word belongs to the shot it starts in, and one
    /// starting at or past the last shot's end to the last shot.
    public static func words(of heard: ReferenceReading.Heard, in shots: [ReferenceReading.Shot]) -> [[Narration.Word]] {
        var out = Array(repeating: [Narration.Word](), count: shots.count)
        guard !shots.isEmpty else { return out }
        for word in heard.words {
            let k = shots.lastIndex { $0.start <= word.start } ?? 0
            out[k].append(word)
        }
        return out
    }

    /// The longest side a strip is sent at: a strip holds up to eight frames, so it goes larger than a Stage frame.
    public static let stripLongest = 1568

    /// The prompt and the pictures that go with it: what `prepare` makes of a reference.
    public struct Prepared: Equatable, Sendable {
        public let prompt: String
        public let references: [PromptContext.Reference]

        public init(prompt: String, references: [PromptContext.Reference]) {
            self.prompt = prompt
            self.references = references
        }
    }

    /// A reference made ready to send: read for its shots and heard for its words off the main thread, each line of
    /// progress passed to `status`, then the prepared prompt and each shot's strip as a PNG named for the shot. A
    /// document's figures are placed in the scene's own frame.
    public static func prepare(_ url: URL, scene: URL, status: @escaping ReferenceReading.Status = { _ in },
                               hear: @escaping Transcribing.Hear = Transcribing.recognizer) async throws -> Prepared {
        let reading = try await ReferenceReading.read(url, frame: frame(of: scene), status: status)
        let heard = try await ReferenceReading.words(of: url, status: status, hear: hear)
        return Prepared(prompt: prompt(reference: url.lastPathComponent, reading: reading, heard: heard, scene: scene),
                        references: references(of: reading))
    }

    /// The frame a scene's file writes as its `size`, or the default frame where it writes none that can be read.
    public static func frame(of scene: URL) -> [Double] {
        guard let file = try? SceneFile(contentsOf: scene), let size = Placing.numbers(file.values["size"]),
              size.allSatisfy({ $0 > 0 }) else { return TugDiagrams.frame }
        return size
    }

    /// Each shot's strip as a PNG at the size it is sent, named for its shot; a strip that cannot be written is left out.
    public static func references(of reading: ReferenceReading.Reading) -> [PromptContext.Reference] {
        reading.shots.indices.compactMap { k in
            PromptFrame.png(reading.shots[k].strip, longest: stripLongest).map { PromptContext.Reference(name: stripName(k), picture: $0) }
        }
    }

    /// An image on the prompt sent with what was typed: the one picture, named by its file, read for its story.
    public static func picture(_ url: URL) throws -> PromptContext.Reference {
        let reading = try ReferenceReading.image(url)
        guard let strip = reading.shots.first?.strip, let png = PromptFrame.png(strip) else {
            throw LivenError("\(url.lastPathComponent) could not be sent as a picture")
        }
        return PromptContext.Reference(name: url.lastPathComponent, picture: png)
    }

    /// What a prompt's references come to: none; a treatment made from the first, sent with nothing typed (an image
    /// on the prompt, or the movie or image Make Treatment from Reference… chose), the other pictures going with it;
    /// or, with something typed, the pictures going with what was typed.
    public enum Referring: Equatable {
        case none
        case treatment(URL, pictures: [URL])
        case pictures([URL])
    }

    /// The references among a prompt's attachments: a picture, a markdown document holding a figure, or the file Make
    /// Treatment from Reference… chose. A script or a take is the narration's, never a reference. A document has no
    /// picture to go with typed words, so it makes a treatment with or without them, the words going with its prompt
    /// (`typed(_:with:)`).
    public static func referring(_ prompt: String, _ attachments: [Attachment]) -> Referring {
        let references = attachments.filter { $0.kind == .image || $0.kind == .file }.map(\.url)
        guard let first = references.first else { return .none }
        let pictures = attachments.filter { $0.kind == .image }.map(\.url)
        if prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .treatment(first, pictures: pictures.filter { $0 != first })
        }
        if let document = references.first(where: ReferenceReading.isDocument) {
            return .treatment(document, pictures: pictures)
        }
        return pictures.isEmpty ? .none : .pictures(pictures)
    }

    /// A treatment's prepared prompt with what the user typed beside its reference, said as theirs; the prompt as it
    /// is where nothing was typed.
    public static func typed(_ prepared: String, with words: String) -> String {
        let said = words.trimmingCharacters(in: .whitespacesAndNewlines)
        return said.isEmpty ? prepared : prepared + "\n\nWith the reference I wrote:\n\n" + said
    }

    /// What the transcript shows the user sent for a treatment: the file it is made from goes as the attachment.
    public static func attachment(for reference: URL) -> Attachment {
        Attachment(kind: ReferenceReading.isImage(reference) ? .image : .file, url: reference)
    }

    /// The prepared prompt: what the reference is and how it was read, each shot's span with its strip's name and
    /// its spoken words, the measured rate, the treatment's shape and rules, the stop, and what a confirmed treatment
    /// becomes. `reference` is the reference's file name; the strips go with the prompt as pictures, in order.
    public static func prompt(reference: String, reading: ReferenceReading.Reading, heard: ReferenceReading.Heard, scene: URL) -> String {
        if reading.kind == .document { return documentPrompt(reference: reference, blocks: reading.document, scene: scene) }
        let treatment = file(for: scene).lastPathComponent
        let script = Narrating.scriptFile(for: scene).lastPathComponent
        let image = reading.kind == .image
        let spoken = !heard.words.isEmpty
        let rate = heard.rate.map { Int($0.rounded()) }

        var reads: [String] = []
        if image {
            reads.append("The reference is `\(reference)`, a picture. It comes with this message as `\(stripName(0))`; read it as one shot.")
        } else {
            let shots = reading.shots.count == 1 ? "1 shot" : "\(reading.shots.count) shots"
            reads.append("The reference is `\(reference)`, a video \(UnderlingFormat.duration(reading.duration)) long, read as \(shots), cut where its picture changes. Each shot comes with this message as one picture, a strip of its frames with each frame's time under it, named for the shot in order. A cut found by the reading may be wrong: two shots that are one, or one that is two. Say so in the treatment and keep the shots as they tell the story.")
            let lines = zip(reading.shots.indices, words(of: heard, in: reading.shots)).map { k, said -> String in
                let shot = reading.shots[k]
                let words = said.isEmpty ? "no words spoken" : "spoken: \u{201C}\(said.map(\.text).joined(separator: " "))\u{201D}"
                return "- Shot \(k + 1), \(Strip.label(shot.start)) to \(Strip.label(shot.end)), `\(stripName(k))`; \(words)."
            }
            reads.append("The shots:\n\n" + lines.joined(separator: "\n"))
        }
        reads.append(spoken
            ? "The reference's words were heard by the Mac's recognizer: \(heard.line). A heard word may be wrong; keep it as heard and mark it where it reads wrongly, for me to correct."
            : "\(heard.line.prefix(1).uppercased() + heard.line.dropFirst()). The treatment's words are only what is written on screen.")

        let narration = spoken
            ? "Then the narration: write the treatment's spoken words, as the confirmed treatment has them, as the movie's script, `\(script)` beside the movie, and name it in the movie's `[narration]` as `script`, with `rate = \(rate ?? Int(Narration.defaultRate))`, the rate the reference is spoken at. \(ClaudeCode.annotatingScript) Liven makes the words file from them, estimated at that rate, so write the script and `[narration]` before any marker that quotes the narration, and never write the words file. Never copy the reference's sound beside the movie and never name it as the movie's `audio`: the movie is narrated later by its own take, which moves every marker that quotes the words. Then the movie: write it shot by shot, each shot's things timed to markers in `[beats]` that quote the narration's words, never a word's time typed in."
            : "Then the movie: the reference has no spoken words, so give each shot a marker in `[beats]` at the time it starts in the treatment, and write the movie shot by shot, each shot's things timed to its marker."

        return """
        Make a treatment from a reference. This message holds a reading of the reference and asks only for the treatment; the movie comes after I confirm it.

        A treatment is the reference's story, shot by shot, so this movie can tell the same story in its own style and with its own cast. What carries over is the narrative, never the art: who is in each shot, what they do, what is said, in what order and at what pace. Name each role by what it is in the story, such as "the customer" or "a delivery van", never by how it looks: take no color, palette, layout, framing or likeness from the reference, and describe nothing that is only its look.

        \(reads.joined(separator: "\n\n"))

        Write the treatment as markdown: first a logline, one sentence that says what the reference tells; then one entry for each shot, headed by its number and span, holding its roles (who and what is in it), its action (what each role does, in verbs), its words (what is said, as heard and never paraphrased, and what text is on screen), its point (what the shot is for in the story) and its casting (each role tied to a member of the cast by name, from the cast listed with this message in its three parts, Internal Cast, External Cast and Built-In Cast, or marked as to be made, and each action tied to a named move or behavior where one fits).

        Write the treatment to `\(treatment)` beside the movie, in place of any treatment there. Draw nothing yet, and change nothing in the movie or beside it but that file: write the treatment and stop.

        When I confirm the treatment, or confirm it with changes, make the movie from it. First the cast: make each member the treatment marks as to be made as its own cast member beside the movie, in `props/`, one at a time: draw it alone on the ground of the movie's manner, and on each where the manner has a day and a night, look at it, fix it, and finish it before the next is begun. \(narration) Draw every shot in the movie's own manner, from its cast, and never from the reference's pictures.
        """
    }

    /// The prepared prompt for a markdown document: its headings, paragraphs and figures in order, each figure Liven
    /// draws handed over as its ready `[[diagram]]` table with each part's line, each one it does not draw named; the
    /// shots it is asked to propose, following the argument; the stop; and the script a confirmed treatment becomes,
    /// the prose made speakable at the default rate. A part's `where` is never offered.
    static func documentPrompt(reference: String, blocks: [TugDiagrams.Block], scene: URL) -> String {
        let treatment = file(for: scene).lastPathComponent
        let script = Narrating.scriptFile(for: scene).lastPathComponent

        var prose: [String] = []
        var figures: [String] = []
        var drawn = 0
        for block in blocks {
            switch block {
            case let .heading(level, text):
                prose.append(String(repeating: "#", count: level) + " " + text)
            case let .paragraph(text):
                prose.append(text)
            case let .figure(outcome):
                let n = figures.count + 1
                switch outcome {
                case let .figure(f):
                    drawn += 1
                    let title = f.title.map { ", \u{201C}\($0)\u{201D}" } ?? ""
                    prose.append("[Figure \(n)\(title), a \(f.form) figure, given below as `\(f.id)`]")
                    var entry = "Figure \(n)\(title), a \(f.form) figure. Liven translated it from the document exactly, as this `[[diagram]]` table; paste it unchanged into the shot that shows it, and never retype its names or labels:\n\n```toml\n\(f.toml)```"
                    if !f.explained.isEmpty {
                        let lines = f.explained.map { "- `on = \"\($0.on)\"`, \($0.name): \u{201C}\($0.what)\u{201D}" }
                        entry += "\n\nWhat the document says about its parts, each the line spoken while that part is lit, with a thing standing `on` it, as written here:\n\n" + lines.joined(separator: "\n")
                    }
                    figures.append(entry)
                case let .undrawn(u):
                    let title = u.title.map { ", \u{201C}\($0)\u{201D}" } ?? ""
                    prose.append("[Figure \(n)\(title), a \(u.form) figure]")
                    figures.append("Figure \(n)\(title), a \(u.form) figure, which Liven does not draw yet: tell what it shows in the shots' words, and never draw it, as a figure or in shapes that stand in for one.")
                case let .unreadable(u):
                    prose.append("[Figure \(n), not read]")
                    figures.append("Figure \(n), at line \(u.line) of the document, could not be read: \(u.reason). Leave it out.")
                }
            }
        }
        let count = figures.isEmpty ? "no figures" : figures.count == 1 ? "1 figure" : "\(figures.count) figures"
        let rate = Int(Narration.defaultRate)
        let lit = drawn > 0
            ? " While a part's line is said, stand a thing `on` that part, timed to a marker that quotes the line."
            : ""

        return """
        Make a treatment from a reference. This message holds a reading of the reference and asks only for the treatment; the movie comes after I confirm it.

        A treatment is the reference's story, shot by shot, so this movie can tell the same story in its own style and with its own cast. The reference is `\(reference)`, a document: an explanation written as markdown, read here as text alone, with \(count). It has no pictures, no cuts and no spoken words, so propose the shots yourself: follow the document's argument in order, one shot for each step of it and as few as tell it, and show each figure in the shot where the argument reaches it. What carries over is the argument and its figures, never the document's look.

        The document, in order, its headings marked with #, each figure in its place:

        \(prose.joined(separator: "\n\n"))
        \(figures.isEmpty ? "" : "\nThe figures:\n\n" + figures.joined(separator: "\n\n") + "\n")
        Write the treatment as markdown: first a logline, one sentence that says what the document explains; then one entry for each shot, headed by its number, holding its roles (who and what is in it), its action (what each role does, in verbs), its words (what is said, the document's own prose for that step rewritten to be spoken aloud: plain sentences a narrator says, with no headings, lists, markup, code or file paths, and what text is on screen), its figure (the figure it shows, by its number, and the parts lit in turn), its point (what the shot is for in the argument) and its casting (each role tied to a member of the cast by name, from the cast listed with this message in its three parts, Internal Cast, External Cast and Built-In Cast, or marked as to be made, and each action tied to a named move or behavior where one fits).

        Write the treatment to `\(treatment)` beside the movie, in place of any treatment there. Draw nothing yet, and change nothing in the movie or beside it but that file: write the treatment and stop.

        When I confirm the treatment, or confirm it with changes, make the movie from it. First the cast: make each member the treatment marks as to be made as its own cast member beside the movie, in `props/`, one at a time: draw it alone on the ground of the movie's manner, and on each where the manner has a day and a night, look at it, fix it, and finish it before the next is begun. Then the narration: write the treatment's spoken words, as the confirmed treatment has them, as the movie's script, `\(script)` beside the movie, and name it in the movie's `[narration]` as `script`, with `rate = \(rate)`, the default rate, since a document is not spoken. \(ClaudeCode.annotatingScript) Liven makes the words file from them, estimated at that rate, so write the script and `[narration]` before any marker that quotes the narration, and never write the words file. Then the movie: write it shot by shot, each figure as its table pasted unchanged, each shot's things timed to markers in `[beats]` that quote the narration's words, never a word's time typed in.\(lit) Draw every shot in the movie's own manner, from its cast.
        """
    }
}
