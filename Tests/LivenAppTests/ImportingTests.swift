import CoreGraphics
import Foundation
@testable import LivenAppCore
import LivenKit
import Underling
import XCTest

/// Import…: what each file is and where a file of one reading lands, the words the app says, and the one prompt that
/// hands the reading, where the movie stands and the line to the assistant, which answers with choices.
final class ImportingTests: XCTestCase {
    private var folder: URL!
    private var scene: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("importing-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        scene = folder.appendingPathComponent("ad.liven")
        try "size = [1920, 1080]\nend = 2\n".write(to: scene, atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    private var here: URL { URL(fileURLWithPath: #filePath).deletingLastPathComponent() }

    /// The short take the recognizer is tested on.
    private var take: URL {
        here.deletingLastPathComponent().appendingPathComponent("UnderlingTests/Fixtures/example.wav")
    }

    private func write(_ name: String, _ text: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static let dot: CGImage = {
        let ctx = CGContext(data: nil, width: 4, height: 3, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        return ctx.makeImage()!
    }()

    private func picture(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try XCTUnwrap(PromptFrame.png(Self.dot)).write(to: url)
        return url
    }

    func testEachFileIsSortedByWhatItIs() async throws {
        let font = try write("Face.otf", "not really a font")
        let drawing = try write("lamp.svg", "<svg xmlns=\"http://www.w3.org/2000/svg\"/>")
        let png = try picture("board.png")
        let script = try write("talk.txt", "Meet Pip. He delivers.\n")
        let document = folder.appendingPathComponent("halo.md")
        try FileManager.default.copyItem(at: here.appendingPathComponent("Fixtures/tug/tug-transcript.md"), to: document)
        let plain = try write("notes.md", "# Notes\n\nSay it plainly.\n")
        let wav = folder.appendingPathComponent("take.wav")
        try FileManager.default.copyItem(at: take, to: wav)
        let source = folder.appendingPathComponent("quiet.liven")
        try "size = [64, 36]\nfps = 10\nend = 1\n".write(to: source, atomically: true, encoding: .utf8)
        let mov = folder.appendingPathComponent("ad.mov")
        try writeMovie(try loadDrawing(scene: source, lenient: false), to: mov, format: .h264)
        let other = try write("data.bin", "")

        let kinds: [(URL, Importing.Kind)] = [
            (font, .font), (drawing, .drawing), (png, .picture), (script, .script), (document, .document), (plain, .script),
            (wav, .take), (mov, .video), (scene, .liven), (try write("rig.toml", "x = 1\n"), .liven), (other, .other),
        ]
        for (url, kind) in kinds {
            let read = await Importing.kind(of: url)
            XCTAssertEqual(read, kind, url.lastPathComponent)
        }
        let fake = try write("fake.png", "not a picture")
        let fakeKind = await Importing.kind(of: fake)
        XCTAssertEqual(fakeKind, .other, "a picture ImageIO cannot read is not one")
    }

    /// A video too long to read as a reference is a take where it has sound, so it lands as the narration.
    func testALongVideoWithSoundIsATake() {
        XCTAssertEqual(Importing.kind(ofVideo: 800, sound: true), .take)
        XCTAssertEqual(Importing.kind(ofVideo: 800, sound: false), .video)
        XCTAssertEqual(Importing.kind(ofVideo: ReferenceReading.longest, sound: true), .video)
        XCTAssertEqual(Importing.kind(ofVideo: 30, sound: true), .video)
    }

    func testAFileOfOneReadingLandsByRuleAndTheRestAreRead() {
        XCTAssertEqual(Importing.byRule(.font), .font)
        XCTAssertEqual(Importing.byRule(.drawing), .castMember)
        XCTAssertEqual(Importing.byRule(.script), .narration)
        XCTAssertEqual(Importing.byRule(.take), .narration)
        for kind in [Importing.Kind.picture, .document, .video, .liven, .other] {
            XCTAssertNil(Importing.byRule(kind), kind.rawValue)
        }
        XCTAssertEqual([Importing.Kind.picture, .document, .video, .script, .take, .font].filter(Importing.isRead), [.picture, .document, .video])
    }

    func testTheWordsTheAppSays() {
        XCTAssertEqual(Importing.title, "Import…")
        XCTAssertEqual(Importing.whatNext, "What Next?")
        XCTAssertEqual(Importing.shown(names: []), "What next?")
        XCTAssertEqual(Importing.shown(names: ["a.png", "b.mov"]), "Import `a.png` and `b.mov`")
        XCTAssertEqual(Importing.liven(name: "rig.toml"), "`rig.toml` is a Liven file, and is opened or dragged from the Cast, not imported.")
        XCTAssertEqual(Importing.noConnection(names: ["ad.mov"]),
                       "No AI connection is set up, so Liven cannot propose what to do with `ad.mov`. Set one up in Settings ▸ AI.")
        XCTAssertEqual(Importing.noConnection(names: []),
                       "No AI connection is set up, so Liven cannot propose what comes next. Set one up in Settings ▸ AI.")
        XCTAssertEqual(Importing.addedDrawing(name: "lamp"), "Added `lamp` to the Internal Cast. Drag it onto the Stage to use it.")
        XCTAssertEqual(Importing.addedDrawing(name: "lamp", report: "1 filter was not carried."),
                       "Added `lamp` to the Internal Cast. Drag it onto the Stage to use it. 1 filter was not carried.")
    }

    /// With no connection, an import's turn ends on Open Script where the narration has a script, and Set Up AI….
    func testWithNoConnectionTheTurnEndsOnANextStep() {
        let both = Importing.nextStep(script: "talk.script.md")
        XCTAssertEqual(both.kind, .choices)
        XCTAssertEqual(both.choices.map(\.id), [Importing.openScript, Importing.setUpAI])
        XCTAssertEqual(both.choices.map(\.title), ["Open Script", "Set Up AI…"])
        XCTAssertEqual(both.defaultChoice?.id, Importing.openScript)
        XCTAssertTrue(both.choices[0].detail?.contains("`talk.script.md`") == true)
        let ai = Importing.nextStep(script: nil)
        XCTAssertEqual(ai.choices.map(\.id), [Importing.setUpAI])
        XCTAssertEqual(ai.defaultChoice?.id, Importing.setUpAI)
    }

    func testOnlyABlankMovieWithNoTurnInvitesAnImport() {
        XCTAssertTrue(Importing.invites(blank: true, turns: 0))
        XCTAssertFalse(Importing.invites(blank: true, turns: 1))
        XCTAssertFalse(Importing.invites(blank: false, turns: 0))
        XCTAssertEqual(Importing.invitation, "Drop a script, a take, a picture or a video on the window, or type what you want.")
        XCTAssertEqual(Importing.panelMessage, "Choose what to import: a script, a take, a picture, a video, a Tug transcript, an SVG drawing or a font.")
        XCTAssertEqual(Importing.waiting, "Import waits until the request running now has ended, and starts then.")
    }

    /// A drop of what the movie already casts is placed; a file from outside is imported, whatever it is.
    func testWhatADropPlacesAndWhatItImports() async throws {
        let pictures = Cast.picturesFolder(of: scene)
        try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        let cast = pictures.appendingPathComponent("board.png")
        try XCTUnwrap(PromptFrame.png(Self.dot)).write(to: cast)
        let outside = try picture("elsewhere.png")
        let builtIn = BuiltInCastMembers.file(named: "lock")
        XCTAssertNotNil(Cast.builtInName(of: builtIn))
        for file: URL in [folder.appendingPathComponent("rig.toml"), scene, builtIn, cast] {
            XCTAssertTrue(Importing.isPlacement(file, scene: scene, library: nil), file.lastPathComponent)
        }
        let others = ["talk.txt", "take.wav", "ad.mov", "lamp.svg", "Face.otf"].map { folder.appendingPathComponent($0) } + [outside]
        for file in others {
            XCTAssertFalse(Importing.isPlacement(file, scene: scene, library: nil), file.lastPathComponent)
        }
        // A movie's own file and a cast member's are never read as a script.
        for file: URL in [try write("rig.toml", "x = 1\n"), scene] {
            let kind = await Importing.kind(of: file)
            XCTAssertNotEqual(kind, .script, file.lastPathComponent)
            XCTAssertEqual(kind, .liven)
        }
    }

    // MARK: The prompt

    private func prompt(_ files: [Importing.Read] = [], landed: Importing.Landed? = nil, development: Development = Development(),
                        typed: String = "") -> String {
        Importing.prompt(files: files, landed: landed, development: development, typed: typed, scene: scene, tool: Proposal.tool)
    }

    func testWithNoFileItAsksWhatNextFromWhereTheMovieStands() {
        let told = prompt()
        XCTAssertTrue(told.hasPrefix("What next for this movie?\n\n"), told)
        XCTAssertTrue(told.contains("Where the movie stands:\n\n" + Development().lines.map { "- " + $0 }.joined(separator: "\n")))
        XCTAssertTrue(told.contains(Rungs.line))
        XCTAssertTrue(told.contains(Rungs.breakdown))
        XCTAssertTrue(told.contains(Rungs.cast))
        XCTAssertTrue(told.contains(Rungs.proposing(Proposal.tool)))
        XCTAssertTrue(told.contains("`propose_choices`"))
        XCTAssertFalse(told.contains("A treatment is the reference's story"), "no reference, no treatment's rules")
        XCTAssertFalse(told.contains("With the import I wrote"))
    }

    func testAPictureCarriesItsReadingTheTreatmentsRulesAndItsCastMark() throws {
        let reading = try ReferenceReading.image(try picture("board.png"))
        let heard = ReferenceReading.Heard(words: [], rate: nil, line: "board.png is a picture, so it has no spoken words")
        let file = Importing.Read(url: folder.appendingPathComponent("board.png"), kind: .picture, reading: reading, heard: heard)
        let told = prompt([file])
        XCTAssertTrue(told.hasPrefix("I am importing `board.png` into this movie."))
        XCTAssertTrue(told.contains(Treatment.reading(reference: "board.png", reading: reading, heard: heard)))
        XCTAssertTrue(told.contains(Treatment.rules(scene: scene, spoken: false, rate: nil)))
        XCTAssertTrue(told.contains("`[liven: cast board.png]`"))
        XCTAssertFalse(told.contains("[liven: narration"))
    }

    func testAVideoMayBeMarkedAsTheNarration() {
        let reading = ReferenceReading.Reading(kind: .movie, duration: 8, width: 1920, height: 1080, cuts: [],
                                               shots: [.init(start: 0, end: 8, times: [1], strip: Self.dot)])
        let heard = ReferenceReading.Heard(words: [.init("Meet", 0.2, 0.5)], rate: 142.6, line: "1 word heard in ad.mov, spoken at about 143 words a minute")
        let told = prompt([Importing.Read(url: folder.appendingPathComponent("ad.mov"), kind: .video, reading: reading, heard: heard)])
        XCTAssertTrue(told.contains("`[liven: narration ad.mov]`"))
        XCTAssertFalse(told.contains("[liven: cast"))
        XCTAssertTrue(told.contains(Treatment.rules(scene: scene, spoken: true, rate: 143)))
    }

    func testADocumentHandsOverEachFiguresTable() async throws {
        let url = here.appendingPathComponent("Fixtures/tug/tug-transcript.md")
        let reading = try await ReferenceReading.read(url, frame: Treatment.frame(of: scene))
        let heard = ReferenceReading.Heard(words: [], rate: nil, line: "")
        let told = prompt([Importing.Read(url: url, kind: .document, reading: reading, heard: heard)])
        XCTAssertTrue(told.contains(Treatment.documentReading(reference: "tug-transcript.md", blocks: reading.document)))
        XCTAssertTrue(told.contains("```toml\n[[diagram]]\nid = \"tug-settles-the-work-in-writing-then\"\n"))
        XCTAssertTrue(told.contains(Treatment.documentRules(scene: scene, drawn: 1)))
        XCTAssertFalse(told.contains("[liven: "))
    }

    func testALandedNarrationIsSaidAndTypedWordsGoAsTheUsers() {
        let told = prompt(landed: Importing.Landed(name: "talk.txt", report: "The narration is now `talk.txt`."), typed: "  make it short\n")
        XCTAssertTrue(told.hasPrefix("I am importing `talk.txt` into this movie.\n\nLiven has already made `talk.txt` the movie's narration: The narration is now `talk.txt`."))
        XCTAssertTrue(told.hasSuffix("With the import I wrote:\n\nmake it short"))
    }

    /// A movie under way gets the same prompt as a blank one but for the lines that say where it stands.
    func testAMovieUnderWayGetsTheSamePromptButForWhereItStands() {
        let blank = Development()
        let underWay = Development(shoot: "camera", shots: [.init(name: "open", kind: "full", stage: .drawn)], sprites: 3)
        let a = prompt(development: blank), b = prompt(development: underWay)
        XCTAssertNotEqual(a, b)
        XCTAssertEqual(a.replacingOccurrences(of: blank.lines.joined(separator: "\n- "), with: "LINES"),
                       b.replacingOccurrences(of: underWay.lines.joined(separator: "\n- "), with: "LINES"))
    }

    func testTheScriptAndItsFixedCastGoWithThePrompt() {
        var annotations = CastForScript.Annotations()
        annotations.members = [.init(name: "delivery-van", note: "a van", uses: nil, part: nil, line: 1)]
        let told = Importing.prompt(files: [], development: Development(), script: "The van pulls up.\n", annotations: annotations,
                                    scene: scene, tool: Proposal.questionTool)
        XCTAssertTrue(told.contains("The script:\n\nThe van pulls up."))
        XCTAssertTrue(told.contains(CastForScript.fixedList(annotations)))
        XCTAssertTrue(told.contains("`AskUserQuestion`"))
    }
}
