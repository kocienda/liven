import CoreGraphics
import ImageIO
import LivenAppCore
import LivenKit
import XCTest

final class PromptContextTests: XCTestCase {
    /// A breakdown's prompt carries its shots: with one chosen, that it is the shot worked in, with its kind, its
    /// span in the video's seconds and its words, then every shot's line, the video's own line and the line on the
    /// two clocks; with none chosen, the shots alone; and a scene with no shots carries nothing of them.
    func testABreakdownsPromptCarriesItsShotsAndTheOneWorkedIn() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let scene = package.appendingPathComponent("Examples/breakdown.liven")
        var breakdown = try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
        breakdown.about = " Mostly to camera. "
        let words = try NarrationWords.read(FolderExport.wordsFile(for: scene))
        let numbers = try XCTUnwrap(breakdown.shots.first { $0.name == "numbers" })

        let list = ShotList(breakdown, chosen: "numbers", narration: words)
        XCTAssertEqual(list.chosen, "numbers")
        XCTAssertTrue(list.hasGaps)
        let spoken = words.words[try XCTUnwrap(numbers.words)].map(\.text).joined(separator: " ")
        XCTAssertEqual(list.chosenWords, spoken)
        let text = list.text
        XCTAssertTrue(text.hasPrefix("You are working in shot `numbers` (`split`), from \(NarrationWords.time(numbers.start)) to \(NarrationWords.time(numbers.end)) of the video: \(numbers.note ?? "")"))
        XCTAssertTrue(text.contains("\(numbers.note ?? ""). \"This shot\" in the request means it"), "the note is closed before the next sentence")
        XCTAssertTrue(text.contains("The words spoken in it: \"\(spoken)\""))
        XCTAssertTrue(text.contains("The scene is a breakdown, shot to camera, of 6 shots:"))
        for shot in breakdown.shots {
            XCTAssertTrue(text.contains("\n\(shot.number). `\(shot.name)` (\(shot.kind.rawValue)): \(shot.note ?? "")"), shot.name)
        }
        XCTAssertTrue(text.contains("This video's own line, which comes before the house rules: Mostly to camera."))
        XCTAssertTrue(text.contains("The narration's times above are the take's."))

        // A shot that adds its own time says no words.
        XCTAssertTrue(ShotList(breakdown, chosen: "open", narration: words).text.contains("No words are spoken in it."))
        // With none chosen, or a name that is no shot, the shots are listed and none is worked in.
        for chosen in [nil, "gone"] as [String?] {
            let plain = ShotList(breakdown, chosen: chosen, narration: words)
            XCTAssertNil(plain.chosen)
            XCTAssertTrue(plain.text.hasPrefix("The scene is a breakdown, shot to camera, of 6 shots:\n1. `open` (scene)"))
            XCTAssertFalse(plain.text.contains("You are working in"))
        }
        // The shots follow the narration's lines, and a scene with no shots says what it always did.
        let narration = NarrationList(words, name: "breakdown.words.json")
        let with = PromptContext(time: 1, narration: narration, shots: list).lines()
        let without = PromptContext(time: 1, narration: narration).lines()
        XCTAssertEqual(with, without + [text])
        // A long shot's words are cut.
        let many = NarrationWords(words: (0..<(ShotList.wordLimit + 30)).map { NarrationWords.Word("w\($0)", Double($0), Double($0) + 0.5) })
        var long = breakdown
        long.shots[1].words = 0..<many.words.count
        let cut = ShotList(long, chosen: long.shots[1].name, narration: many).chosenWords
        XCTAssertTrue(cut.hasPrefix("w0 w1 ") && cut.hasSuffix("w\(ShotList.wordLimit - 1) …"))
    }

    func testTheContextSaysThePlayheadAndTheSelection() {
        let none = PromptContext(time: 2.5)
        XCTAssertEqual(none.lines(), ["The playhead is at 2.5 s.", "Nothing is selected on the Stage."])
        let one = PromptContext(time: 0, selection: ["shapes[7]"])
        XCTAssertEqual(one.lines(), ["The playhead is at 0 s.", "Selected on the Stage: `shapes[7]`. \"This\" or \"these\" in the request means it."])
        let two = PromptContext(time: 1.25, selection: ["shapes[7]", "groups.cable"])
        XCTAssertEqual(two.lines()[1], "Selected on the Stage: `shapes[7]`, `groups.cable`. \"This\" or \"these\" in the request means them.")
        XCTAssertEqual(two.text(before: "make these blue"), two.lines().joined(separator: "\n\n") + "\n\nmake these blue")
        XCTAssertEqual(PromptContext(time: nil).lines(), ["Nothing is selected on the Stage."])
    }

    func testTheMotionsNamedFollowThePrompt() {
        let plain = PromptContext(time: 1)
        XCTAssertEqual(plain.text(before: "make it !pop"), plain.lines().joined(separator: "\n\n") + "\n\nmake it !pop")
        let named = PromptContext(time: 1, motions: ["one", "two"])
        XCTAssertTrue(named.text(before: "make it !pop").hasSuffix("make it !pop\n\nMotion named in this prompt:\n\none\n\ntwo"))
        XCTAssertNotEqual(plain, named)
    }

    func testTheContextSaysWhereThePictureIs() {
        let context = PromptContext(time: 1)
        XCTAssertEqual(context.lines(picture: .attached).last, "The image is the Stage at the playhead, drawn as the scene stands now.")
        let file = URL(fileURLWithPath: "/tmp/Liven/abc/canvas-1.png")
        XCTAssertTrue(context.lines(picture: .file(file)).last!.contains("`/tmp/Liven/abc/canvas-1.png`. Read it"))
    }

    /// A prompt sent while a state is chosen says which state the canvas shows, and that the frame is its picture,
    /// in place of the playhead; at Rest nothing of a state is said.
    func testAPromptInAStateSaysWhichStateIsShowing() {
        let context = PromptContext(time: 0, selection: ["shape[0]"], state: "focus")
        let lines = context.lines(picture: .attached)
        XCTAssertFalse(lines.contains { $0.hasPrefix("The playhead") }, "\(lines)")
        XCTAssertTrue(lines[0].hasPrefix("The Stage shows the state `focus`, chosen in the States section"), lines[0])
        XCTAssertTrue(lines[0].contains("goes in `[state.focus]`"), lines[0])
        XCTAssertEqual(lines.last, "The image is the Stage showing the state `focus`, drawn as the scene stands now.")
        let file = URL(fileURLWithPath: "/tmp/Liven/abc/canvas-1.png")
        XCTAssertTrue(context.lines(picture: .file(file)).last!.hasPrefix("A picture of the Stage showing the state `focus`"))
        let rest = PromptContext(time: 0, selection: ["shape[0]"])
        XCTAssertFalse(rest.lines(picture: .attached).joined().contains("state"))
        XCTAssertNotEqual(context, rest)
    }

    func testBothConnectionsAreToldAStateCanBeArrangedOnTheCanvas() {
        let scene = URL(fileURLWithPath: "/tmp/card.liven")
        let checker = URL(fileURLWithPath: "/Applications/Liven.app/Contents/Resources/liven")
        let code = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: checker, pictures: URL(fileURLWithPath: "/tmp/pics"))
        let api = AnthropicAPI.system(reference: nil).compactMap { $0["text"] as? String }.joined()
        for said in [code, api] {
            XCTAssertTrue(said.contains(ClaudeCode.arrangingStates))
            XCTAssertTrue(said.contains("arrange it on the Stage"))
        }
    }

    func testTheCastListIsOneLineAMemberOfBothKindsAndBothParts() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-cast-list-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let scene = scratch.appendingPathComponent("project/card.liven")
        let library = Library(scratch.appendingPathComponent("library", isDirectory: true))
        func write(_ text: String, _ url: URL) throws {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try text.write(to: url, atomically: true, encoding: .utf8)
        }
        func png(_ url: URL) throws {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            let context = try XCTUnwrap(CGContext(data: nil, width: 2, height: 2, bitsPerComponent: 8, bytesPerRow: 0,
                                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            let out = try XCTUnwrap(CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil))
            CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
            XCTAssertTrue(CGImageDestinationFinalize(out))
        }
        try write("size = [100, 100]\n", scene)
        try write("about = \"an original iPhone\"\n\n[params]\nlit = 0\nwater = \"blue\"\n\n[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n",
                  scene.deletingLastPathComponent().appendingPathComponent("props/phone.toml"))
        try png(scene.deletingLastPathComponent().appendingPathComponent("pictures/logo.png"))
        try write("about = \"the company mark\"\n", scene.deletingLastPathComponent().appendingPathComponent("pictures/logo.toml"))
        try write("[[shape]]\nkind = \"disc\"\nat = [0, 0]\nsize = [10, 10]\n", library.folder(.props).appendingPathComponent("dot.toml"))
        try png(library.folder(.pictures).appendingPathComponent("lake.jpg").deletingPathExtension().appendingPathExtension("png"))

        let cast = CastList.read(scene: scene, library: library)
        let text = try XCTUnwrap(cast.text)
        XCTAssertTrue(text.hasPrefix("""
            The cast, the cast members, pictures and fonts this scene can use by name. The Internal Cast's stand beside the scene file; the External Cast's are the library's, which every scene sees; the Built-In Cast's are the cast members Liven carries, which a scene uses by name with nothing to take:
            - `phone`: cast member, Internal Cast; params lit = 0, water = blue; an original iPhone
            - `logo`: picture, Internal Cast; path `pictures/logo.png`; the company mark
            - `dot`: cast member, External Cast
            - `lake`: picture, External Cast

            """), text)
        // Then the built-ins, each a cast member of Built In with its note, less the `phone` the scene has its own of.
        let builtIn = text.components(separatedBy: "\n").dropFirst(5)
        XCTAssertEqual(builtIn.map { $0.components(separatedBy: ";")[0] }, BuiltInCastMembers.names.filter { $0 != "phone" }.map { "- `\($0)`: cast member, Built-In Cast" })
        // It goes last before the prompt, after the playhead and the selection; both connections send these lines.
        let context = PromptContext(time: 1, cast: cast)
        XCTAssertEqual(context.lines().last, cast.text)
        XCTAssertTrue(context.text(before: "add a phone").hasSuffix(cast.text! + "\n\nadd a phone"))
    }

    /// A cast with no members adds no line; a scene with nothing beside it and no library still has Built In.
    func testAnEmptyCastAddsNoLine() {
        XCTAssertNil(CastList().text)
        XCTAssertEqual(PromptContext(time: 2.5).lines(), PromptContext(time: 2.5, cast: CastList()).lines())
        let nowhere = URL(fileURLWithPath: "/nowhere/card.liven")
        XCTAssertEqual(CastList.read(scene: nowhere, library: nil).entries.map(\.part), BuiltInCastMembers.names.map { _ in .builtIn })
    }

    /// A cast member's prompt carries the cast as members to imitate, Built In among them, never as members to place in it,
    /// and with no narration; a scene's says the cast is to use.
    func testACastMembersPromptCarriesTheCastToImitate() throws {
        let cast = CastList.imitated(library: nil)
        XCTAssertTrue(cast.imitated)
        XCTAssertEqual(cast.entries.map(\.name), BuiltInCastMembers.names)
        let text = try XCTUnwrap(cast.text)
        XCTAssertTrue(text.hasPrefix("The cast, the members already drawn:"))
        XCTAssertTrue(text.contains("imitate its shape; never place it in this cast member"))
        XCTAssertTrue(text.contains("- `cat`: cast member, Built-In Cast"))
        XCTAssertFalse(text.contains("can use by name"))
        XCTAssertTrue(CastList.read(scene: nil, library: nil).text?.hasPrefix("The cast, the cast members, pictures and fonts this scene can use by name.") == true)
        let lines = PromptContext(time: 0, cast: cast, narration: NarrationList.read(scene: nil)).lines()
        XCTAssertFalse(lines.contains { $0.contains("narration") })
        // What goes with it never calls the cast member a scene, and names no playhead for a member at rest.
        let file = URL(fileURLWithPath: "/tmp/p/canvas-1.png")
        let shown = PromptContext(time: 0, cast: cast).lines(picture: .file(file))
        XCTAssertEqual(shown.first, "Nothing is selected on the Stage.")
        XCTAssertTrue(shown.contains("A picture of the cast member as its Stage shows it now, standing alone, is `/tmp/p/canvas-1.png`. Read it to see what the cast member draws."))
        XCTAssertTrue(PromptContext(time: 0, cast: cast).lines(picture: .attached).contains("The image is the cast member as its Stage shows it now, standing alone."))
        XCTAssertFalse(shown.contains { $0.contains("scene") || $0.contains("playhead") })
        // A cast member with acts of its own is still told where its playhead stands.
        XCTAssertEqual(PromptContext(time: 0.5, cast: cast).lines().first, "The playhead is at 0.5 s.")
        // A scene's is as it was.
        XCTAssertEqual(PromptContext(time: 0).lines(picture: .attached), ["The playhead is at 0 s.", "Nothing is selected on the Stage.", "The image is the Stage at the playhead, drawn as the scene stands now."])
    }

    func testSharedPastTheLimitGoesAsNamesAndKindsAlone() {
        let own = CastList.Entry(name: "phone", kind: .castMember, part: .scene, params: ["lit = 0"], note: "an original iPhone")
        let shared = (1 ... CastList.limit).map { CastList.Entry(name: "m\($0)", kind: .picture, part: .shared, note: "note \($0)") }
        // At the limit every member has its full line.
        let at = CastList([own] + shared).text!
        XCTAssertTrue(at.contains("- `m100`: picture, External Cast; note 100"))
        XCTAssertFalse(at.contains("so each is given by its name and kind alone"))
        // One more, and Shared goes short, with one line saying so; This Scene keeps its full lines.
        let past = CastList([own] + shared + [CastList.Entry(name: "extra", kind: .castMember, part: .shared, params: ["x = 1"], note: "more")]).text!
        let lines = past.components(separatedBy: "\n")
        XCTAssertEqual(lines[1], "- `phone`: cast member, Internal Cast; params lit = 0; an original iPhone")
        XCTAssertEqual(lines[2], "The External Cast has 101 members, more than 100, so each is given by its name and kind alone:")
        XCTAssertEqual(lines[3], "- `m1`: picture, External Cast")
        XCTAssertEqual(lines.last, "- `extra`: cast member, External Cast")
        XCTAssertEqual(lines.count, 1 + 1 + 1 + 101)
    }

    func testBothConnectionsAreToldHowToUseTheCast() {
        let scene = URL(fileURLWithPath: "/tmp/card.liven")
        let checker = URL(fileURLWithPath: "/Applications/Liven.app/Contents/Resources/liven")
        // A scene in a style with no manner of its own is told the fallback's, Neomod's, as each connection resolves it.
        let manner = Manner.fallback
        let code = ClaudeCode.systemPrompt(scene: scene, reference: nil, checker: checker, pictures: URL(fileURLWithPath: "/tmp/pics"), manner: manner, own: false)
        let api = AnthropicAPI.system(reference: nil, manner: manner, own: false).compactMap { $0["text"] as? String }.joined()
        for said in [code, api] {
            // One sentence through both: a member no part of the cast has is made first as a cast member beside the scene,
            // drawn alone on its manner's one ground, and only then used and animated, never drawn as shapes in the scene.
            XCTAssertTrue(said.contains(ClaudeCode.casting(manner)), said)
            XCTAssertTrue(said.contains("make it first, as `props/<name>.toml` beside the scene, and never as shapes drawn in the scene"))
            XCTAssertTrue(said.contains("draw it standing alone on its manner's ground, look at it"))
            XCTAssertTrue(said.contains("Only then use it in the scene by name and animate it there."))
            XCTAssertFalse(said.contains("drawn as shapes in the scene."))
            XCTAssertTrue(said.contains("naming it in `cast-member`"), said)
            XCTAssertTrue(said.contains("a `picture` shape whose `path` names its file"), said)
            XCTAssertTrue(said.contains("use it rather than drawing the thing anew"), said)
        }
        // Each says how it draws the member alone.
        XCTAssertTrue(code.contains("`/Applications/Liven.app/Contents/Resources/liven still /tmp/props/<name>.toml --style neomod --size <px> --out /tmp/pics/<name>.png`, on its manner's one ground"), code)
        XCTAssertFalse(code.contains("neomod-night"))
        XCTAssertTrue(api.contains("call write_member with its name and the cast member's whole file"))
        XCTAssertTrue(api.contains("call draw_cast_member with its name, which draws it on its manner's one ground, and look at it"))
    }

    func testTheFrameIsScaledToAModestSize() {
        XCTAssertTrue(PromptFrame.size(width: 1920, height: 1080) == (800, 450))
        XCTAssertTrue(PromptFrame.size(width: 1080, height: 1920) == (450, 800))
        XCTAssertTrue(PromptFrame.size(width: 640, height: 360) == (640, 360))
    }

    /// The frame a scene draws, as `liven still` draws it, comes out a PNG of the modest size.
    func testTheFrameOfASceneIsAPNGOfTheModestSize() throws {
        let scene = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/hello.toml")
        let drawing = try loadDrawing(scene: scene)
        let image = try drawing.image(at: 0.5, panels: [])
        let png = try XCTUnwrap(PromptFrame.png(image))
        XCTAssertEqual(Array(png.prefix(4)), [0x89, 0x50, 0x4E, 0x47])
        let source = try XCTUnwrap(CGImageSourceCreateWithData(png as CFData, nil))
        let read = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        let expected = PromptFrame.size(width: image.width, height: image.height)
        XCTAssertEqual(read.width, expected.width)
        XCTAssertEqual(read.height, expected.height)
        XCTAssertLessThanOrEqual(max(read.width, read.height), PromptFrame.longest)
    }

    /// Through the API the frame is an image block ahead of the text, and the text carries the context.
    func testTheAPITurnCarriesTheFrameAndTheContext() throws {
        let frame = Data([0x89, 0x50, 0x4E, 0x47])
        let context = PromptContext(time: 3, selection: ["shapes[0]"], frame: frame)
        let turn = AnthropicAPI.userTurn(prompt: "make this one blue", scene: URL(fileURLWithPath: "/s/hello.toml"), text: "end = 1\n", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.count, 2)
        XCTAssertEqual(content[0]["type"] as? String, "image")
        let source = try XCTUnwrap(content[0]["source"] as? [String: String])
        XCTAssertEqual(source, ["type": "base64", "media_type": "image/png", "data": frame.base64EncodedString()])
        let text = try XCTUnwrap(content[1]["text"] as? String)
        XCTAssertTrue(text.hasPrefix("The scene file is `/s/hello.toml`."))
        XCTAssertTrue(text.hasSuffix(context.text(before: "make this one blue", picture: .attached)))

        let bare = AnthropicAPI.userTurn(prompt: "hi", scene: URL(fileURLWithPath: "/s/hello.toml"), text: "")
        let only = try XCTUnwrap(bare["content"] as? [[String: Any]])
        XCTAssertEqual(only.map { $0["type"] as? String }, ["text"])
        XCTAssertFalse((only[0]["text"] as? String ?? "").contains("image is the canvas"))
    }

    /// Through Claude Code the frame is a file outside the scene's folder, which the session may read by name.
    func testClaudeCodeMayReadTheSessionsPictures() throws {
        let session = try XCTUnwrap(UUID(uuidString: "8F6DDE47-20E5-4BB6-BC62-05D36B72ADE4"))
        let pictures = ClaudeCode.pictures(session: session, in: URL(fileURLWithPath: "/private/var/tmp"))
        XCTAssertEqual(pictures.path, "/private/var/tmp/Liven/8f6dde47-20e5-4bb6-bc62-05d36b72ade4")
        let arguments = ClaudeCode.arguments(session: session, resuming: false, systemPrompt: "S", checker: nil, pictures: pictures)
        XCTAssertEqual(arguments[arguments.firstIndex(of: "--allowedTools")! + 1],
                       "Read,Edit,Write,Read(//private/var/tmp/Liven/8f6dde47-20e5-4bb6-bc62-05d36b72ade4/**)")
        XCTAssertEqual(arguments[arguments.firstIndex(of: "--tools")! + 1], "Read,Edit,Write")
    }

    /// Quitting the app takes every session's frames with it, and nothing else in the temporary folder.
    func testQuittingDiscardsTheFrames() throws {
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("liven-discard-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: temporary) }
        let pictures = ClaudeCode.pictures(session: UUID(), in: temporary)
        try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
        try Data([1]).write(to: pictures.appendingPathComponent("canvas-1.png"))
        let other = temporary.appendingPathComponent("other.txt")
        try Data([2]).write(to: other)
        ClaudeCode.discardAllPictures(in: temporary)
        XCTAssertFalse(FileManager.default.fileExists(atPath: temporary.appendingPathComponent("Liven").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: other.path))
    }

    // MARK: Members named with #

    let cast = CastList([
        CastList.Entry(name: "logo", kind: .picture, part: .scene, path: "pictures/logo.png"),
        CastList.Entry(name: "lamp", kind: .castMember, part: .scene),
        CastList.Entry(name: "lamp post", kind: .castMember, part: .shared),
        CastList.Entry(name: "logo", kind: .picture, part: .shared),
        CastList.Entry(name: "dot", kind: .castMember, part: .shared),
    ])

    func testASentenceNamesTheMembersItsHashWordsName() {
        XCTAssertEqual(cast.names, ["logo", "lamp", "lamp post", "dot"], "each name once, This Scene's first")
        let named = cast.named(inHash: "put #logo by #dot, then #lamp post and #logo again")
        XCTAssertEqual(named.map(\.entry.name), ["logo", "dot", "lamp post"], "the order first named, each once, the longest name that fits")
        XCTAssertEqual(named[0].entry.part, .scene, "a name both parts have is This Scene's")
        XCTAssertEqual(named.map(\.written), ["#logo", "#dot", "#lamp post"])
        XCTAssertEqual(cast.named(inHash: "#lamp.").map(\.entry.name), ["lamp"], "a mark ends a name")
        XCTAssertEqual(cast.named(inHash: "#lamps #ghost mail#dot #").map(\.entry.name), [], "a name that goes on, no member, or inside a word names nothing")
    }

    func testABareNameThatIsAShotsNamesTheShotAndCastNamesTheMember() {
        XCTAssertEqual(cast.named(inHash: "#dot", shots: ["dot"]).map(\.entry.name), [], "the shot's, as before")
        let member = cast.named(inHash: "(#cast:dot)", shots: ["dot"])
        XCTAssertEqual(member.map(\.entry.name), ["dot"])
        XCTAssertEqual(member.map(\.written), ["#cast:dot"])
        let line = PromptContext(time: 1, named: member.map { PromptContext.Named(entry: $0.entry, picture: nil, written: $0.written) }).lines().last
        XCTAssertEqual(line, "`#cast:dot` in the request names the member `dot`, a cast member of the External Cast.")
    }

    func testEachNamedMemberGetsALineSayingWhichMemberAndWhereItsPictureIs() {
        let named = cast.named(inHash: "put #logo by #dot").map { PromptContext.Named(entry: $0.entry, picture: Data([1])) }
        let context = PromptContext(time: 1, named: named)
        let file = URL(fileURLWithPath: "/tmp/p/member-dot-2.png")
        XCTAssertEqual(Array(context.lines(members: [.image(2), .file(file)]).suffix(2)), [
            "`#logo` in the request names the member `logo`, a picture of the Internal Cast, at `pictures/logo.png`. Image 2 is how it looks.",
            "`#dot` in the request names the member `dot`, a cast member of the External Cast. How it looks is `/tmp/p/member-dot-2.png`; read it to see it.",
        ])
        // The sentence is sent as typed, after the lines; a member that did not draw goes without its picture.
        XCTAssertTrue(context.text(before: "put #logo by #dot", members: [nil, nil]).hasSuffix("a cast member of the External Cast.\n\nput #logo by #dot"))
        XCTAssertEqual(PromptContext(time: 1).lines(), PromptContext(time: 1, named: []).lines(), "no # adds nothing")
    }

    func testTheAPITurnAttachesEachNamedMembersPictureAfterTheCanvas() throws {
        let frame = Data([0x89, 0x50]), logo = Data([1, 2]), dot = Data([3])
        let named = cast.named(inHash: "#logo #dot #lamp").enumerated().map { i, found in
            PromptContext.Named(entry: found.entry, picture: [logo, dot, nil][i])
        }
        let context = PromptContext(time: 0, frame: frame, named: named)
        let turn = AnthropicAPI.userTurn(prompt: "#logo #dot #lamp", scene: URL(fileURLWithPath: "/s/a.toml"), text: "end = 1\n", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertEqual(content.map { $0["type"] as? String }, ["image", "image", "image", "text"])
        XCTAssertEqual((content[1]["source"] as? [String: String])?["data"], logo.base64EncodedString())
        XCTAssertEqual((content[2]["source"] as? [String: String])?["data"], dot.base64EncodedString())
        let text = try XCTUnwrap(content[3]["text"] as? String)
        XCTAssertTrue(text.contains("a picture of the Internal Cast, at `pictures/logo.png`. Image 2 is how it looks."))
        XCTAssertTrue(text.contains("a cast member of the External Cast. Image 3 is how it looks."))
        XCTAssertTrue(text.contains("`#lamp` in the request names the member `lamp`, a cast member of the Internal Cast.\n"))
    }

    func testANamedMembersEntryCarriesItsFileForItsPicture() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-named-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: scratch) }
        let scene = scratch.appendingPathComponent("card.liven")
        let castMember = scratch.appendingPathComponent("props/lamp.toml")
        try FileManager.default.createDirectory(at: castMember.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "size = [100, 100]\n".write(to: scene, atomically: true, encoding: .utf8)
        try "[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [10, 10]\n".write(to: castMember, atomically: true, encoding: .utf8)
        let named = CastList.read(scene: scene, library: nil).named(inHash: "add #lamp")
        XCTAssertEqual(named.map { $0.entry.file?.resolvingSymlinksInPath() }, [castMember.resolvingSymlinksInPath()])
        XCTAssertNotNil(LibraryPictures.castMember(castMember).flatMap { PromptFrame.png($0) }, "its picture, as the panel draws it, travels as a PNG")
    }

    /// Three sentences, the second after a pause: three lines, as `liven words` prints them.
    let spoken = NarrationWords(words: [
        .init("A", 0, 0.2), .init("chart", 0.2, 0.6), .init("appears.", 0.6, 1.0),
        .init("It", 1.1, 1.2), .init("comes", 1.2, 1.5), .init("back", 1.5, 1.8), .init("as", 1.8, 1.9), .init("a", 1.9, 2.0), .init("picture.", 2.0, 2.6),
        .init("Done.", 3.5, 4.0),
    ])

    func testTheNarrationGoesAsItsLinesWithTheirTimes() throws {
        let heard = NarrationList(spoken, name: "card.words.json")
        XCTAssertEqual(heard.text, """
            The scene's narration, the words spoken over it, as `liven words` prints it, each line with the time it starts. A phrase the request quotes means these words, where they are spoken.
            Its times are heard in a take.
            card.words.json: 10 words in 3 lines, to 4.00 s
               0.00 s  A chart appears.
               1.10 s  It comes back as a picture.
               3.50 s  Done.
            """)
        var guessed = spoken
        guessed.estimated = true
        let estimated = try XCTUnwrap(NarrationList(guessed, name: "card.words.json").text)
        XCTAssertTrue(estimated.contains("\nIts times are estimated from a speaking rate, not heard in a take, so they move when a take is recorded.\n"))
        XCTAssertNil(NarrationList(NarrationWords(words: []), name: "card.words.json").text, "a narration with no words adds nothing")

        // It goes after the cast, and both connections send these lines.
        let context = PromptContext(time: 1, narration: heard)
        XCTAssertEqual(context.lines().last, heard.text)
        XCTAssertTrue(context.text(before: "pace it").hasSuffix(heard.text! + "\n\npace it"))
        let turn = AnthropicAPI.userTurn(prompt: "pace it", scene: URL(fileURLWithPath: "/s/card.liven"), text: "end = 4\n", context: context)
        let content = try XCTUnwrap(turn["content"] as? [[String: Any]])
        XCTAssertTrue(try XCTUnwrap(content.last?["text"] as? String).contains(heard.text!))
    }

    func testALongNarrationGoesAsEachLinesStartAndFirstWords() throws {
        let words = (0..<(NarrationList.limit + 1)).flatMap { i -> [NarrationWords.Word] in
            let t = Double(i)
            return [.init("Line", t, t + 0.1), .init("number", t + 0.1, t + 0.2), .init("\(i)", t + 0.2, t + 0.3),
                    .init("has", t + 0.3, t + 0.4), .init("five", t + 0.4, t + 0.5), .init("words.", t + 0.5, t + 0.6)]
        }
        let text = try XCTUnwrap(NarrationList(NarrationWords(words: words), name: "long.words.json").text)
        let lines = text.components(separatedBy: "\n")
        XCTAssertEqual(lines[3], "It has 61 lines, more than 60, so each is given by its start and its first words alone; `liven words`, or the read_narration tool, prints them whole.")
        XCTAssertEqual(lines[4], "   0.00 s  Line number 0 has …")
        XCTAssertEqual(lines.last, "  60.00 s  Line number 60 has …")
        XCTAssertEqual(lines.count, 4 + 61)
        // At the limit, every line goes whole.
        let whole = try XCTUnwrap(NarrationList(NarrationWords(words: Array(words.dropLast(6))), name: "long.words.json").text)
        XCTAssertTrue(whole.hasSuffix("  59.00 s  Line number 59 has five words."))
    }

    func testSelectedWordsGoAsTheirTextAndTimeSpan() {
        let narration = NarrationList(spoken, name: "card.words.json")
        let words = PromptContext(time: 1, narration: narration, wordsSelected: 4...8)
        XCTAssertEqual(words.lines()[2], "Selected in the narration: \"comes back as a picture.\", spoken from 1.20 s to 2.60 s. \"This\", \"here\" or \"these words\" in the request may mean them.")
        let both = PromptContext(time: 1, selection: ["shapes[2]"], narration: narration, wordsSelected: 1...1)
        XCTAssertEqual(both.lines()[2], "Selected in the narration: \"chart\", spoken from 0.20 s to 0.60 s. \"This\", \"here\" or \"these words\" in the request may mean them."
            + " With both selected, \"make this land on this\" means what is selected on the Stage and these words.")
        // A selection past the words, or with no narration to read it in, says nothing.
        XCTAssertFalse(PromptContext(time: 1, narration: narration, wordsSelected: 9...10).lines().contains { $0.hasPrefix("Selected in the narration") })
        XCTAssertFalse(PromptContext(time: 1, wordsSelected: 0...1).lines().contains { $0.hasPrefix("Selected in the narration") })
    }

    /// What the prompt's `#` mentions name goes after the shots' text, and the Script's selection after the words
    /// selected in the narration.
    func testScriptMentionsFollowTheShotsAndTheSelectionGoesWithTheSelectedWords() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let scene = package.appendingPathComponent("Examples/breakdown.liven")
        let breakdown = try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
        let shots = ShotList(breakdown, chosen: nil, narration: nil)
        var context = PromptContext(time: 1, shots: shots)
        context.script = ["Line 1 of the script:\n1: Every video starts."]
        context.scriptSelected = "Selected in the script: line 1, \"Every\"."
        let lines = context.lines()
        let shotsAt = try XCTUnwrap(lines.firstIndex(of: shots.text))
        XCTAssertEqual(lines[shotsAt + 1], context.script[0])
        let selectedAt = try XCTUnwrap(lines.firstIndex(of: "Selected in the script: line 1, \"Every\"."))
        XCTAssertLessThan(selectedAt, shotsAt)
    }

    func testTheNarrationIsReadFromTheWordsFileBesideTheScene() throws {
        let examples = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples")
        let narration = try XCTUnwrap(NarrationList.read(scene: examples.appendingPathComponent("narration.liven")))
        XCTAssertEqual(narration.name, "narration.words.json")
        XCTAssertTrue(narration.words.estimated)
        XCTAssertEqual(narration.text?.components(separatedBy: "\n")[2],
                       narration.words.listing(name: "narration.words.json")[0], "the header is the one `liven words` prints")
        XCTAssertNil(NarrationList.read(scene: examples.appendingPathComponent("hello.toml")), "a scene with no words file has no narration")
        XCTAssertNil(NarrationList.read(scene: nil))
    }

    /// The boards of the shots a request names are said by their mentions, each as an image of the request or a file
    /// to read, after the reference's pictures; none that reaches the model says nothing.
    func testTheBoardsOfTheShotsNamedAreSaidAfterTheReference() {
        var context = PromptContext(time: 0, references: [.init(name: "shot-1.png", picture: Data([1]))])
        context.boards = [.init(name: "open", picture: Data([2])), .init(name: "numbers", picture: Data([3]))]
        let file = URL(fileURLWithPath: "/p/board-numbers-4.png")
        XCTAssertEqual(PromptContext.boardLine(context.boards, [.image(3), .file(file)]),
                       "The boards of the shots the request names, the frame each shot's Storyboard board shows: "
                       + "`#open` is image 3; `#numbers` is `/p/board-numbers-4.png`, which you read to see it.")
        XCTAssertEqual(PromptContext.boardLine(context.boards, [.image(3), nil]),
                       "The boards of the shots the request names, the frame each shot's Storyboard board shows: `#open` is image 3.")
        XCTAssertNil(PromptContext.boardLine(context.boards, [nil, nil]))
        XCTAssertNil(PromptContext.boardLine([], []))
        let lines = context.lines(references: [.image(2)], boards: [.image(3), .image(4)])
        let reference = lines.firstIndex { $0.hasPrefix("The reference's pictures") }
        let boards = lines.firstIndex { $0.hasPrefix("The boards of the shots") }
        XCTAssertNotNil(reference)
        XCTAssertEqual(boards, reference.map { $0 + 1 }, "the boards follow the reference")
        XCTAssertTrue(context.text(before: "make #open brighter", references: [.image(2)], boards: [.image(3), nil])
            .hasSuffix("`#open` is image 3.\n\nmake #open brighter"))
        XCTAssertFalse(PromptContext(time: 0).lines().contains { $0.contains("boards of the shots") })
    }

    /// Through Claude Code the linked files are named by their paths, to be read with its tools.
    func testThroughClaudeCodeTheLinkedPathsAreNamed() {
        var context = PromptContext()
        context.links = [PromptLinks.Linked(url: URL(fileURLWithPath: "/w/notes.md"), kind: .named),
                         PromptLinks.Linked(url: URL(fileURLWithPath: "/w/parts"), kind: .named)]
        XCTAssertTrue(context.lines().contains("The request links files by their paths in backticks: `/w/notes.md`, `/w/parts`. "
            + "Read one with your tools when the request needs what it holds."))
        XCTAssertFalse(PromptContext().lines().contains { $0.contains("links files") })
    }
}
