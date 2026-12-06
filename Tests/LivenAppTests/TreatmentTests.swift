import CoreGraphics
import Foundation
import ImageIO
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// A treatment from a reference: the treatment's file, the prepared prompt it sends in the scene's own conversation,
/// what both connections are told of a treatment, and the words Liven makes for a script the assistant writes.
final class TreatmentTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("treatment-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("ad.liven")
        try "size = [400, 300]\nend = 2\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private static let dot: CGImage = {
        let ctx = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return ctx.makeImage()!
    }()

    /// A movie of three shots, cut at 2 s and 5 s, 8 s long.
    private static let movie = ReferenceReading.Reading(
        kind: .movie, duration: 8, width: 1920, height: 1080, cuts: [2, 5],
        shots: [.init(start: 0, end: 2, times: [0.5, 1.5], strip: dot),
                .init(start: 2, end: 5, times: [2.5, 3.5, 4.5], strip: dot),
                .init(start: 5, end: 8, times: [5.5, 6.5, 7.5], strip: dot)])

    private static let heard = ReferenceReading.Heard(
        words: [.init("Meet", 0.2, 0.5), .init("Pip.", 0.6, 1.0), .init("He", 5.1, 5.3), .init("delivers.", 5.4, 6.0)],
        rate: 142.6, line: "4 words heard in ad.mov, spoken at about 143 words a minute")

    func testTheTreatmentIsWrittenBesideTheScene() {
        XCTAssertEqual(Treatment.file(for: scene).lastPathComponent, "ad.treatment.md")
        XCTAssertEqual(Treatment.file(for: scene).deletingLastPathComponent(), scene.deletingLastPathComponent())
        XCTAssertEqual(Treatment.stripName(0), "shot-1.png")
    }

    func testEachWordBelongsToTheShotItStartsIn() {
        let grouped = Treatment.words(of: Self.heard, in: Self.movie.shots)
        XCTAssertEqual(grouped.map { $0.map(\.text) }, [["Meet", "Pip."], [], ["He", "delivers."]])
    }

    /// The reading hands over the shots and the words as heard; the rules ask for the treatment in its shape with the
    /// art left out, stop, and say what a confirmed treatment becomes: members made, the words as the script at the
    /// measured rate, markers that quote them, and the reference's sound never in the scene.
    func testThePromptForASpokenMovie() {
        let read = Treatment.reading(reference: "ad.mov", reading: Self.movie, heard: Self.heard)
        XCTAssertTrue(read.contains("The reference is `ad.mov`, a video 8s long, read as 3 shots"))
        XCTAssertTrue(read.contains("- Shot 1, 0 s to 2 s, `shot-1.png`; spoken: \u{201C}Meet Pip.\u{201D}."))
        XCTAssertTrue(read.contains("- Shot 2, 2 s to 5 s, `shot-2.png`; no words spoken."))
        XCTAssertTrue(read.contains("- Shot 3, 5 s to 8 s, `shot-3.png`; spoken: \u{201C}He delivers.\u{201D}."))
        XCTAssertTrue(read.contains("4 words heard in ad.mov"))
        let told = Treatment.rules(scene: scene, spoken: true, rate: 143)
        // Roles, never looks.
        XCTAssertTrue(told.contains("never by how it looks"))
        XCTAssertTrue(told.contains("take no color, palette, layout, framing or likeness from the reference"))
        // The logline and the six parts of an entry.
        for part in ["a logline", "its roles", "its action", "its words", "its point", "its casting"] { XCTAssertTrue(told.contains(part), part) }
        XCTAssertTrue(told.contains("as heard and never paraphrased"))
        for part in ["Internal Cast", "External Cast", "Built-In Cast"] { XCTAssertTrue(told.contains(part), part) }
        // The file, and the stop.
        XCTAssertTrue(told.contains("Write the treatment to `ad.treatment.md` beside the movie"))
        XCTAssertTrue(told.contains("Draw nothing yet, and change nothing in the movie or beside it but that file: write the treatment and stop."))
        // What a confirmed treatment becomes.
        XCTAssertTrue(told.contains("When I confirm the treatment"))
        XCTAssertTrue(told.contains("in `props/`, one at a time"))
        XCTAssertTrue(told.contains("as the movie's script, `ad.script.md` beside the movie, and name it in the movie's `[narration]` as `script`, with `rate = 143`"))
        XCTAssertTrue(told.contains("the rate the reference is spoken at. " + ClaudeCode.annotatingScript))
        XCTAssertTrue(told.contains("Liven makes the words file from them"))
        XCTAssertTrue(told.contains("never write the words file"))
        XCTAssertTrue(told.contains("Never copy the reference's sound beside the movie and never name it as the movie's `audio`"))
        XCTAssertTrue(told.contains("markers in `[beats]` that quote the narration's words, never a word's time typed in"))
        XCTAssertTrue(told.contains("never from the reference's pictures"))
    }

    /// A silent movie has no narration: its shots become markers at their starts.
    func testThePromptForASilentMovie() {
        let silent = ReferenceReading.Heard(words: [], rate: nil, line: "ad.mov has no sound, so it has no spoken words")
        let read = Treatment.reading(reference: "ad.mov", reading: Self.movie, heard: silent)
        XCTAssertTrue(read.contains("Ad.mov has no sound, so it has no spoken words. The treatment's words are only what is written on screen."))
        XCTAssertTrue(read.contains("- Shot 2, 2 s to 5 s, `shot-2.png`; no words spoken."))
        let told = Treatment.rules(scene: scene, spoken: false, rate: nil)
        XCTAssertFalse(told.contains("[narration]"))
        XCTAssertFalse(told.contains("script.md"))
        XCTAssertFalse(told.contains("`cast:` annotations"), "a silent reference writes no script, so no annotations")
        XCTAssertTrue(told.contains("give each shot a marker in `[beats]` at the time it starts in the treatment"))
        XCTAssertTrue(told.contains("write the treatment and stop"))
    }

    /// An image is one shot, sent as one picture.
    func testThePromptForAnImage() {
        let image = ReferenceReading.Reading(kind: .image, duration: 0, width: 1600, height: 900, cuts: [],
                                             shots: [.init(start: 0, end: 0, times: [], strip: Self.dot)])
        let none = ReferenceReading.Heard(words: [], rate: nil, line: "board.png is a picture, so it has no spoken words")
        let read = Treatment.reading(reference: "board.png", reading: image, heard: none)
        XCTAssertTrue(read.contains("The reference is `board.png`, a picture. It comes with this message as `shot-1.png`; read it as one shot."))
        XCTAssertFalse(read.contains("The shots:"))
        XCTAssertTrue(Treatment.rules(scene: scene, spoken: false, rate: nil).contains("write the treatment and stop"))
    }

    /// A picture sent with words goes with them; files sent with nothing typed are imported, so nothing goes as a
    /// reference; a script or a take is never one.
    func testWhatAPromptsReferencesComeTo() {
        let board = URL(fileURLWithPath: "/r/board.png"), still = URL(fileURLWithPath: "/r/still.jpg")
        let ad = URL(fileURLWithPath: "/r/ad.mov"), script = URL(fileURLWithPath: "/r/s.md"), take = URL(fileURLWithPath: "/r/t.m4a")
        let image = Attachment(kind: .image, url: board), other = Attachment(kind: .image, url: still)
        let text = Attachment(kind: .text, url: script), audio = Attachment(kind: .audio, url: take)
        XCTAssertEqual(Treatment.referring("", [text, audio]), .none)
        XCTAssertEqual(Treatment.referring("make it blue", []), .none)
        XCTAssertEqual(Treatment.referring(" \n", [text, image, other]), .none)
        XCTAssertEqual(Treatment.referring("", [Treatment.attachment(for: ad)]), .none)
        XCTAssertEqual(Treatment.referring("tell this story", [image, audio, other]), .pictures([board, still]))
        XCTAssertEqual(Treatment.referring("tell this story", [text, audio]), .none)
        XCTAssertEqual(Treatment.attachment(for: ad).kind, .file, "an imported movie is shown as a file, never a take")
        XCTAssertEqual(Treatment.attachment(for: board).kind, .image)
    }

    /// Each shot's strip goes as a PNG named for its shot, at the larger size a strip is sent at.
    func testTheStripsGoAsPicturesNamedForTheirShots() throws {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 2000, height: 400, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let wide = try XCTUnwrap(ctx.makeImage())
        var movie = Self.movie
        movie.shots[1] = .init(start: 2, end: 5, times: [2.5, 3.5, 4.5], strip: wide)
        let references = Treatment.references(of: movie)
        XCTAssertEqual(references.map(\.name), ["shot-1.png", "shot-2.png", "shot-3.png"])
        let source = try XCTUnwrap(CGImageSourceCreateWithData(references[1].picture as CFData, nil))
        let sent = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        XCTAssertEqual(sent.width, Treatment.stripLongest)
    }

    /// An import's whole reading short of the model: a silent movie read with a strip for each shot, its prompt made,
    /// and the recognizer never asked.
    func testASilentMovieIsPreparedWithAStripForEachShot() async throws {
        let source = folder.appendingPathComponent("quiet.liven")
        try "size = [64, 36]\nfps = 10\nend = 1\n".write(to: source, atomically: true, encoding: .utf8)
        let movie = folder.appendingPathComponent("quiet.mp4")
        try writeMovie(try loadDrawing(scene: source, lenient: false), to: movie, format: .h264)
        let reads = try await Importing.prepare(files: [(movie, .video)], scene: scene, hear: { _, _ in
            XCTFail("a movie with no sound was heard")
            return Narration(source: "", duration: 0, locale: "en-US", words: [])
        })
        XCTAssertEqual(reads.flatMap(\.references).map(\.name), ["shot-1.png"])
        let told = Importing.prompt(files: reads, development: Development(), scene: scene, tool: Proposal.tool)
        XCTAssertTrue(told.contains("The reference is `quiet.mp4`, a video"))
        XCTAssertTrue(told.contains("Quiet.mp4 has no sound, so it has no spoken words."))
        XCTAssertTrue(told.contains("write the treatment and stop"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: Treatment.file(for: scene).path), "Liven writes no treatment itself")
    }

    /// An image on the prompt with words typed goes as one picture named by its file.
    func testAPictureOnThePromptGoesNamedByItsFile() throws {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 40, height: 30, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        let url = folder.appendingPathComponent("board.png")
        try XCTUnwrap(ctx.makeImage().flatMap { PromptFrame.png($0) }).write(to: url)
        XCTAssertEqual(try Treatment.picture(url).name, "board.png")
        let fake = folder.appendingPathComponent("fake.png")
        try "not a picture".write(to: fake, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try Treatment.picture(fake))
    }

    /// The reference's pictures follow the members': images through the API, files through Claude Code, each said by
    /// its name, with the rule that they are read for the story and never the look.
    func testBothConnectionsCarryTheReferencesPictures() throws {
        let strip1 = Data([1]), strip2 = Data([2]), frame = Data([0x89])
        let context = PromptContext(time: 0, frame: frame, references: [.init(name: "shot-1.png", picture: strip1), .init(name: "shot-2.png", picture: strip2)])
        let turn = AnthropicAPI.userTurn(prompt: "Make a treatment", scene: scene, text: "end = 2\n", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.map { $0["type"] as? String }, ["image", "image", "image", "text"])
        XCTAssertEqual((content[1]["source"] as? [String: String])?["data"], strip1.base64EncodedString())
        XCTAssertEqual((content[2]["source"] as? [String: String])?["data"], strip2.base64EncodedString())
        let text = try XCTUnwrap(content[3]["text"] as? String)
        XCTAssertTrue(text.contains("The reference's pictures, read for its story and never its look: `shot-1.png` is image 2; `shot-2.png` is image 3.\n\nMake a treatment"), text)

        let file = URL(fileURLWithPath: "/tmp/p/reference-shot-1-4.png")
        XCTAssertEqual(context.lines(references: [.file(file), nil]).last,
                       "The reference's pictures, read for its story and never its look: `shot-1.png` is `/tmp/p/reference-shot-1-4.png`, which you read to see it.")
        XCTAssertEqual(PromptContext(time: 0).lines(), PromptContext(time: 0, references: []).lines(), "no reference adds nothing")
    }

    /// Both connections are told to end a rung by proposing what comes next, each naming its own tool for choices;
    /// a cast member's run is told nothing of it, and the rate a treatment's script is written at is the import's.
    func testBothConnectionsAreToldToProposeWithTheirOwnTool() {
        let code = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil)
        XCTAssertTrue(code.contains(ClaudeCode.proposing(tool: Proposal.questionTool)))
        XCTAssertFalse(code.contains(ClaudeCode.proposing(tool: Proposal.tool)))
        let api = AnthropicAPI.system(reference: "# Liven").compactMap { $0["text"] as? String }.joined(separator: "\n")
        XCTAssertTrue(api.contains(ClaudeCode.proposing(tool: Proposal.tool)))
        XCTAssertFalse(api.contains(ClaudeCode.proposing(tool: Proposal.questionTool)))
        XCTAssertTrue(ClaudeCode.proposing(tool: "T").contains("with `T`: two to four choices"))
        let member = URL(fileURLWithPath: "/m/props/lamp.toml")
        let memberCode = ClaudeCode.castMemberPrompt(castMember: member, reference: nil, checker: nil)
        let memberAPI = AnthropicAPI.castMemberSystem(reference: nil).compactMap { $0["text"] as? String }.joined(separator: "\n")
        for told in [memberCode, memberAPI] {
            XCTAssertFalse(told.contains("When a rung of it is done and stopped on"))
        }
        XCTAssertTrue(ClaudeCode.treating(treatment: "T", script: "S").contains("with the `rate` the import gave"))
    }

    /// Both connections are told what a treatment is in the same words, but for how each writes its files.
    func testBothConnectionsAreToldOfATreatment() {
        let code = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: nil)
        XCTAssertTrue(code.contains(ClaudeCode.treating(treatment: "write that file and nothing else", script: "write the movie's script")))
        let api = AnthropicAPI.system(reference: "# Liven").compactMap { $0["text"] as? String }.joined(separator: "\n")
        XCTAssertTrue(api.contains(ClaudeCode.treating(treatment: "call write_treatment with the whole treatment", script: "call write_script with the movie's script")))
        let said = ClaudeCode.treating(treatment: "T", script: "S")
        XCTAssertTrue(said.contains("never how anything looks"))
        XCTAssertTrue(said.contains("Asked for a treatment, T and stop"))
        XCTAssertTrue(said.contains("Liven makes the words file from them"))
        XCTAssertTrue(said.contains("never copied beside the movie or named as its `audio`"))
        XCTAssertTrue(said.contains("so name the script before any marker quotes it. " + ClaudeCode.annotatingScript))
        let tool = try? XCTUnwrap(AnthropicAPI.tools.first { $0["name"] as? String == "write_script" })
        XCTAssertTrue((tool?["description"] as? String)?.hasSuffix(ClaudeCode.annotatingScript) == true)
        let text = ((tool?["input_schema"] as? [String: Any])?["properties"] as? [String: [String: String]])?["text"]?["description"]
        XCTAssertEqual(text, "The whole script: the words to be spoken, as prose, with the cast annotations in HTML comments.")
    }

    /// A script written as the treatment's casting is told to be is one Make Cast for Script… reads: a role cast as a
    /// member the cast has, one made with its note, and `cast only`.
    func testAnAnnotatedScriptFromATreatmentIsReadBack() throws {
        let script = "Meet Pip. <!-- cast: pip as man-1 -->\nHe drives the van. <!-- cast: delivery-van = the van Pip drives his round in -->\nHe delivers.\n<!-- cast only -->\n"
        let cast = CastList([.init(name: "man-1", kind: .castMember, part: .builtIn)])
        let read = try CastForScript.annotations(in: script, cast: cast)
        XCTAssertEqual(read.members, [
            .init(name: "pip", uses: "man-1", part: .builtIn, line: 1),
            .init(name: "delivery-van", note: "the van Pip drives his round in", line: 2),
        ])
        XCTAssertTrue(read.only)
        XCTAssertEqual(Narration.spoken(script: script).words, ["Meet", "Pip.", "He", "drives", "the", "van.", "He", "delivers."])
    }

    /// The API writes the treatment and the script beside the scene through its two tools; the script, once the scene
    /// names it with a rate and no take, has its words made by the app, and the scene file is never touched by either.
    func testTheAPIWritesTheTreatmentAndTheScriptAndTheAppMakesTheWords() throws {
        var tools = SceneTools(file: try SceneFile(contentsOf: scene), options: OpenOptions())
        let treatment = tools.run("write_treatment", ["text": "# Pip delivers\n"])
        XCTAssertFalse(treatment.isError, treatment.answer)
        XCTAssertEqual(treatment.answer, "Saved `ad.treatment.md` beside the movie.")
        XCTAssertEqual(try String(contentsOf: Treatment.file(for: scene), encoding: .utf8), "# Pip delivers\n")

        let wordsFile = FolderExport.wordsFile(for: scene)
        let script = tools.run("write_script", ["text": "Meet Pip. He delivers.\n"])
        XCTAssertEqual(script.answer, "Saved `ad.script.md` beside the movie.", "no words until the movie names the script")
        XCTAssertFalse(FileManager.default.fileExists(atPath: wordsFile.path))
        XCTAssertEqual(try String(contentsOf: scene, encoding: .utf8), "size = [400, 300]\nend = 2\n")

        let named = tools.run("replace_in_scene", ["old": "end = 2\n", "new": "end = 2\n\n[narration]\nscript = \"ad.script.md\"\nrate = 120\n"])
        XCTAssertFalse(named.isError, named.answer)
        XCTAssertTrue(named.answer.hasSuffix("The app wrote `ad.words.json`, the narration's words estimated from its script."), named.answer)
        let words = try Narration.load(wordsFile)
        XCTAssertTrue(words.estimated)
        XCTAssertEqual(words.words.map(\.text), ["Meet", "Pip.", "He", "delivers."])
        XCTAssertEqual(words.words[1].start, 0.5, accuracy: 0.0001, "120 words a minute is half a second a word")

        let rewritten = tools.run("write_script", ["text": "Meet Pip.\n"])
        XCTAssertTrue(rewritten.answer.hasSuffix("The app wrote `ad.words.json`, the narration's words estimated from its script."), rewritten.answer)
        XCTAssertEqual(try Narration.load(wordsFile).words.map(\.text), ["Meet", "Pip."])
    }

    /// The estimate is made only for a script without a take, never over words heard from a take, and only where the
    /// words file is missing or out of step.
    func testTheEstimateIsMadeOnlyWhereAScriptStandsAlone() throws {
        let script = Narrating.scriptFile(for: scene)
        try "One two three.".write(to: script, atomically: true, encoding: .utf8)
        XCTAssertNil(try Narrating.estimate(scene: scene), "no [narration]")

        try "size = [400, 300]\nend = 2\n\n[narration]\nscript = \"ad.script.md\"\nrate = 60\n".write(to: scene, atomically: true, encoding: .utf8)
        let write = try XCTUnwrap(try Narrating.estimate(scene: scene))
        try write.apply()
        let made = try Narration.load(FolderExport.wordsFile(for: scene))
        XCTAssertEqual(made.words.map(\.start), [0, 1, 2])
        XCTAssertNil(try Narrating.estimate(scene: scene), "already in step")

        // Heard words are never replaced by an estimate.
        try Narration(source: "take.m4a", duration: 2, locale: "en-US", words: [.init("One", 0.1, 0.3)]).write(to: FolderExport.wordsFile(for: scene))
        XCTAssertNil(try Narrating.estimate(scene: scene))

        // A take named: the words are the take's to make.
        try "size = [400, 300]\nend = 2\n\n[narration]\naudio = \"take.m4a\"\nscript = \"ad.script.md\"\n".write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertNil(try Narrating.estimate(scene: scene))

        // A script named and not there is refused.
        try "size = [400, 300]\nend = 2\n\n[narration]\nscript = \"gone.md\"\n".write(to: scene, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try Narrating.estimate(scene: scene))
    }
}
