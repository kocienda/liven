import XCTest
@testable import LivenKit

/// A scene written as a movie with shots: its `[shots]` table and its `[shot.<name>]` tables, read in the order the file
/// writes them, with every refusal naming the place the file writes.
final class ShotsTests: XCTestCase {
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shots-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The shots of a scene's text, loaded as `scene.<ext>` in the test's folder.
    func shots(_ text: String, ext: String = "liven") throws -> Shots {
        let url = folder.appendingPathComponent("scene.\(ext)")
        let scene = try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
        return try XCTUnwrap(scene.env.shots)
    }

    /// What loading a scene's text refuses with.
    func refusal(_ text: String, file: StaticString = #filePath, line: UInt = #line) -> String {
        do {
            _ = try loadDrawing(text: text, at: folder.appendingPathComponent("scene.liven"))
            XCTFail("the movie loaded", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    let head = "size = [400, 400]\nend = 6\n"

    /// A words file of `(text, start)` pairs, each word spoken for half a second.
    static func words(_ spoken: [(String, Double)], estimated: Bool = false) -> String {
        let list = spoken.map { "{\"text\": \"\($0.0)\", \"start\": \($0.1), \"end\": \($0.1 + 0.5)}" }
        return "{\"source\": \"take.wav\"\(estimated ? ", \"estimated\": true" : ""), \"words\": [\(list.joined(separator: ", "))]}"
    }

    /// Words at 0, 10, 20 and 25 s: `zero`, `alpha`, `bravo`, `charlie`.
    static let spaced = words([("zero", 0), ("alpha", 10), ("bravo", 20), ("charlie", 25)])

    /// The scene of `text` loaded with `words` beside it.
    func timed(_ text: String, words: String = ShotsTests.spaced) throws -> Scene {
        let url = folder.appendingPathComponent("scene.liven")
        try words.write(to: FolderExport.wordsFile(for: url), atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene)
    }

    /// What loading `text` with `words` beside it refuses with.
    func timingRefusal(_ text: String, words: String? = ShotsTests.spaced, file: StaticString = #filePath, line: UInt = #line) -> String {
        let url = folder.appendingPathComponent("scene.liven")
        let beside = FolderExport.wordsFile(for: url)
        try? FileManager.default.removeItem(at: beside)
        if let words { try? words.write(to: beside, atomically: true, encoding: .utf8) }
        do {
            _ = try loadDrawing(text: text, at: url)
            XCTFail("the movie loaded", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    func testReadsShotsInFileOrder() throws {
        let b = try shots(head + """
        [shots]
        side = "left"
        scrim = { color = "#102030", opacity = 0.4 }
        about = "Mostly to camera."

        [shot.c]
        kind = "graphic"
        note = "The opening"
        length = 2

        [shot.a]
        kind = "split"
        note = "Beside the speaker"
        length = 1

          [[shot.a.shape]]
          kind = "disc"
          at = [0, 0]
          size = 40

        [shot.b]
        kind = "overlay"
        length = 3
        scrim = { opacity = 0.7 }
        """)
        XCTAssertEqual(b.shots.map(\.name), ["c", "a", "b"])
        XCTAssertEqual(b.shots.map(\.number), [1, 2, 3])
        XCTAssertEqual(b.shots.map(\.kind), [.graphic, .split, .overlay])
        XCTAssertEqual(b.shots[0].note, "The opening")
        XCTAssertEqual(b.shots[0].given, 2)
        XCTAssertEqual(b.shots[1].side, .left)
        XCTAssertNil(b.shots[0].side)
        XCTAssertEqual(b.shots[2].scrim, Shots.Scrim(color: "#102030", opacity: 0.7))
        XCTAssertNil(b.shots[1].scrim)
        XCTAssertEqual(b.shots.map(\.holds), [false, true, false])
        XCTAssertEqual(b.shots[1].address, SceneFile.Address([.key("shot"), .key("a")]))
        XCTAssertEqual(b.shoot, .camera)
        XCTAssertEqual(b.about, "Mostly to camera.")
    }

    func testReadsShotsInFileOrderFromJSON() throws {
        let b = try shots("""
        {"size": [400, 400], "end": 6, "shot": {"z": {"kind": "camera", "length": 1}, "m": {"kind": "graphic", "length": 1}, "a": {"kind": "camera", "length": 1}}}
        """, ext: "json")
        XCTAssertEqual(b.shots.map(\.name), ["z", "m", "a"])
    }

    func testDefaultsAndTheGroundScrim() throws {
        let scene = try XCTUnwrap(try loadDrawing(text: head + """
        [shot.o]
        kind = "overlay"
        length = 1

        [shot.s]
        kind = "split"
        length = 1
        """, at: folder.appendingPathComponent("scene.liven")) as? Scene)
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(b.shoot, .camera)
        XCTAssertEqual(b.side, .right)
        XCTAssertEqual(b.shots[1].side, .right)
        // With no color written, the scrim is the style's ground, at half.
        XCTAssertEqual(b.scrim, Shots.Scrim(color: scene.env.style.ground.color, opacity: 0.5))
        XCTAssertEqual(b.shots[0].scrim, b.scrim)
    }

    func testVoiceOverDefaultsToScene() throws {
        let b = try shots(head + """
        [shots]
        shoot = "voice-over"

        [shot.a]
        length = 1
        """)
        XCTAssertEqual(b.shoot, .voiceOver)
        XCTAssertEqual(b.shots[0].kind, .graphic)
        XCTAssertTrue(refusal(head + """
        [shots]
        shoot = "voice-over"

        [shot.a]
        kind = "split"
        length = 1
        """).contains("`shot.a.kind` is \"split\", but under `shots.shoot = \"voice-over\"` every shot is a graphic"))
    }

    func testNoShotsIsNoShots() throws {
        let scene = try XCTUnwrap(try loadDrawing(text: head, at: folder.appendingPathComponent("scene.liven")) as? Scene)
        XCTAssertNil(scene.env.shots)
    }

    func testFootageUnderAVoiceOver() throws {
        let b = try shots(head + """
        [shots]
        shoot = "voice-over"

        [shot.a]
        length = 1

        [shot.b]
        kind = "footage"
        note = "The factory floor"
        length = 1
        """)
        XCTAssertEqual(b.shots.map(\.kind), [.graphic, .footage])
        // Footage holds nothing and is never counted as a shot still to be drawn.
        XCTAssertFalse(b.shots[1].holds)
        XCTAssertFalse(Shots.isEmpty(b.shots[1]))
        XCTAssertTrue(refusal(head + """
        [shots]
        shoot = "voice-over"

        [shot.a]
        kind = "pip"
        length = 1
        """).contains("`shot.a.kind` is \"pip\", but under `shots.shoot = \"voice-over\"` every shot is a graphic or footage"))
    }

    func testSplitTakesFourSides() throws {
        let b = try shots(head + """
        [shots]
        side = "top"

        [shot.a]
        kind = "split"
        length = 1

        [shot.b]
        kind = "split"
        side = "bottom"
        length = 1

        [shot.c]
        kind = "split"
        side = "left"
        length = 1
        """)
        XCTAssertEqual(b.side, .top)
        XCTAssertEqual(b.shots.map(\.side), [.top, .bottom, .left])
    }

    func testPipWindowKeys() throws {
        // Each key's default, with nothing written.
        var b = try shots(head + "[shot.a]\nkind = \"pip\"\nlength = 1\n")
        XCTAssertEqual(b.pip, Shots.PiP(corner: .bottomRight, inset: 0.3, window: .rect))
        XCTAssertEqual(b.shots[0].pip, b.pip)
        // The video's value, and a shot's own winning key by key.
        b = try shots(head + """
        [shots]
        corner = "top-left"
        inset = 0.25
        window = "disc"

        [shot.a]
        kind = "pip"
        length = 1

        [shot.b]
        kind = "pip"
        corner = "bottom-left"
        inset = 0.5
        length = 1

        [shot.c]
        kind = "graphic"
        length = 1
        """)
        XCTAssertEqual(b.shots[0].pip, Shots.PiP(corner: .topLeft, inset: 0.25, window: .disc))
        XCTAssertEqual(b.shots[1].pip, Shots.PiP(corner: .bottomLeft, inset: 0.5, window: .disc))
        XCTAssertNil(b.shots[2].pip)
    }

    func testPipWindowBox() throws {
        func box(_ keys: String, _ w: Double = 1920, _ h: Double = 1080) throws -> CGRect? {
            let b = try shots(head + "[shot.a]\nkind = \"pip\"\nlength = 1\n" + keys)
            return Shots.window(of: b.shots[0], width: w, height: h)
        }
        // 1080 high: the margin is 0.04 of it, 43.2; a rect 0.3 of it high, 324, and 576 wide at 16:9.
        XCTAssertEqual(try box(""), CGRect(x: 1920 - 43.2 - 576, y: 1080 - 43.2 - 324, width: 576, height: 324))
        XCTAssertEqual(try box("corner = \"bottom-left\"\n"), CGRect(x: 43.2, y: 1080 - 43.2 - 324, width: 576, height: 324))
        XCTAssertEqual(try box("corner = \"top-right\"\n"), CGRect(x: 1920 - 43.2 - 576, y: 43.2, width: 576, height: 324))
        XCTAssertEqual(try box("corner = \"top-left\"\n"), CGRect(x: 43.2, y: 43.2, width: 576, height: 324))
        // A disc is a square of the window's height.
        XCTAssertEqual(try box("window = \"disc\"\ninset = 0.2\n"), CGRect(x: 1920 - 43.2 - 216, y: 1080 - 43.2 - 216, width: 216, height: 216))
        // A vertical frame: the width keeps its proportions.
        XCTAssertEqual(try box("corner = \"top-left\"\n", 1080, 1920), CGRect(x: 76.8, y: 76.8, width: 324, height: 576))
        // A shot of another kind has no window.
        let b = try shots(head + "[shot.a]\nkind = \"graphic\"\nlength = 1\n")
        XCTAssertNil(Shots.window(of: b.shots[0], width: 1920, height: 1080))
    }

    func testCuedShotsStartOnTheirWords() throws {
        let spoken = "Every video starts with a script then three numbers tell the story".split(separator: " ").enumerated().map { (String($1), Double($0)) }
        let scene = try timed("""
        size = [400, 400]

        [shot.hello]
        kind = "camera"

        [shot.numbers]
        kind = "split"
        cue = "three numbers"

        [shot.story]
        kind = "graphic"
        cue = "the story"
        """, words: ShotsTests.words(spoken, estimated: true))
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(b.shots.map(\.start), [0, 7, 10])
        XCTAssertEqual(b.shots.map(\.end), [7, 10, 11.5])
        XCTAssertEqual(b.end, 11.5)
        XCTAssertEqual(b.shots.map(\.cued), [false, true, true])
        XCTAssertEqual(b.shots[0].words, 0..<7)
        XCTAssertEqual(b.shots[0].firstWords, "Every video starts with a script then")
        XCTAssertEqual(b.shots[1].firstWords, "three numbers tell")
        XCTAssertEqual(b.shots[2].words, 10..<12)
        XCTAssertTrue(b.estimated)
        XCTAssertEqual(b.shots.map(\.estimated), [true, true, true])
        // Each shot is a marker at its start.
        XCTAssertEqual(scene.beats["numbers"], 7)
        XCTAssertEqual(scene.beats["story"], 10)
    }

    func testLengthShotInsertsTime() throws {
        let scene = try timed("""
        size = [400, 400]

        [beats]
        m = { cue = "charlie" }
        n = 25

        [shot.o]
        kind = "graphic"
        length = 1

        [shot.a]
        kind = "camera"
        cue = "alpha"

        [shot.l]
        kind = "graphic"
        length = 2

        [shot.b]
        kind = "camera"
        cue = "bravo"
        """)
        let b = try XCTUnwrap(scene.env.shots)
        // `o` adds its second at the very start, `l` its two where `bravo` is spoken.
        XCTAssertEqual(b.shots.map(\.start), [0, 11, 21, 23])
        XCTAssertEqual(b.shots.map(\.end), [11, 21, 23, 28.5])
        XCTAssertEqual(b.shots[2].given, 2)
        XCTAssertEqual(b.videoTime(take: 25), 28)
        XCTAssertEqual(scene.beats["m"], 28)
        XCTAssertEqual(scene.beats["n"], 25)
        XCTAssertEqual(scene.beats["l"], 21)
    }

    func testSpecExampleOfInsertedTime() throws {
        // Shots `a` at 10, `l` with `length = 2`, `b` at 20: `l` runs 20 to 22, `b` from 22, a word at 25 lands at 27.
        let scene = try timed("""
        size = [400, 400]

        [beats]
        m = { cue = "charlie" }
        n = 25

        [shot.o]
        kind = "camera"

        [shot.a]
        kind = "camera"
        cue = "alpha"

        [shot.l]
        kind = "graphic"
        length = 2

        [shot.b]
        kind = "camera"
        cue = "bravo"
        """)
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(b.shots.map(\.start), [0, 10, 20, 22])
        XCTAssertEqual(b.shots[1].end, 20)
        XCTAssertEqual(scene.beats["m"], 27)
        XCTAssertEqual(scene.beats["n"], 25)
    }

    func testOpeningLengthShotShiftsEveryWord() throws {
        let scene = try timed("""
        size = [400, 400]

        [beats]
        m = { cue = "charlie" }

        [shot.title]
        kind = "graphic"
        length = 3

        [shot.h]
        kind = "camera"
        cue = "alpha"
        """)
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(b.shots.map(\.start), [0, 13])
        XCTAssertEqual(b.shots[0].end, 13)
        XCTAssertEqual(scene.beats["m"], 28)
        XCTAssertEqual(b.end, 28.5)
        // `zero` is spoken in the take at 0, so in the video at 3, inside the title.
        XCTAssertEqual(b.shots[0].words, 0..<1)
    }

    /// A silent shot, cued on `alpha`'s end with a `length`, between `o` and a shot `after`: the movie's text.
    func silent(length: Double, after: String = "cue = \"bravo\"") -> String {
        """
        size = [400, 400]

        [beats]
        m = { cue = "charlie" }

        [shot.o]
        kind = "camera"

        [shot.s]
        kind = "graphic"
        cue = "alpha"
        edge = "end"
        length = \(length)

        [shot.b]
        kind = "camera"
        \(after)
        """
    }

    /// A pause shorter than the length: the shot covers the pause, 10.5 s to 20 s, and adds the 2.5 s it lacks where
    /// `bravo` is spoken, so every later word and marker moves by the added time alone.
    func testSilentShotCoversThePauseAndAddsWhatItLacks() throws {
        let scene = try timed(silent(length: 12))
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertTrue(b.shots[1].silent)
        XCTAssertFalse(b.shots[0].silent)
        XCTAssertEqual(b.shots.map(\.start), [0, 10.5, 22.5])
        XCTAssertEqual(b.shots.map(\.end), [10.5, 22.5, 28])
        XCTAssertEqual(b.shots[1].length, 12)
        XCTAssertEqual(b.gaps, [Shots.Gap(take: 20, start: 20, length: 2.5)])
        XCTAssertEqual(scene.beats["m"], 27.5)
        XCTAssertEqual(scene.beats["s"], 10.5)
        XCTAssertEqual(b.videoTime(take: 20), 22.5)
        XCTAssertEqual(b.takeTime(video: 15), 15)
        XCTAssertNil(b.takeTime(video: 21))
        XCTAssertEqual(b.takeTime(video: 23), 20.5)
        XCTAssertNil(b.shots[1].words)
        XCTAssertEqual(b.end, 28)
    }

    /// A pause longer than the length: the shot runs the whole pause and adds nothing, so there is no gap.
    func testSilentShotShorterThanThePauseAddsNothing() throws {
        let scene = try timed(silent(length: 4))
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(b.shots.map(\.start), [0, 10.5, 20])
        XCTAssertEqual(b.shots[1].end, 20)
        XCTAssertEqual(b.gaps, [])
        XCTAssertEqual(scene.beats["m"], 25)
        XCTAssertEqual(b.end, 25.5)
    }

    /// The next shot cued later than the next word: the silent shot ends where that shot starts, and the words
    /// between are spoken in it.
    func testSilentShotRunsToTheNextShot() throws {
        let b = try XCTUnwrap(try timed(silent(length: 12, after: "cue = \"charlie\"")).env.shots)
        // It adds 2.5 s at `bravo`, which it holds, and runs on to `charlie`.
        XCTAssertEqual(b.shots.map(\.start), [0, 10.5, 27.5])
        XCTAssertEqual(b.shots[1].words, 2..<3)
        XCTAssertEqual(b.gaps, [Shots.Gap(take: 20, start: 20, length: 2.5)])
    }

    /// Cued on the last word, a silent shot has no pause to cover and adds its whole length, as a plain `length`
    /// shot there does; an end card after it starts where it ends.
    func testSilentShotOnTheLastWord() throws {
        let last = """
        size = [400, 400]

        [shot.o]
        kind = "camera"

        [shot.c]
        kind = "camera"
        cue = "charlie"

        [shot.s]
        kind = "graphic"
        cue = "charlie"
        edge = "end"
        length = 3
        """
        let alone = try XCTUnwrap(try timed(last).env.shots)
        XCTAssertEqual(alone.shots.map(\.start), [0, 25, 25.5])
        XCTAssertEqual(alone.shots[2].end, 28.5)
        XCTAssertEqual(alone.gaps, [Shots.Gap(take: 25.5, start: 25.5, length: 3)])
        XCTAssertEqual(alone.end, 28.5)

        let carded = try XCTUnwrap(try timed(last + "\n\n[shot.e]\nkind = \"graphic\"\nlength = 2\n").env.shots)
        XCTAssertEqual(carded.shots.map(\.start), [0, 25, 25.5, 28.5])
        XCTAssertEqual(carded.shots.map(\.end), [25, 25.5, 28.5, 30.5])
        XCTAssertEqual(carded.end, 30.5)
    }

    /// Read leniently, a silent shot whose cue lands on no word is carried as broken and adds no time.
    func testBrokenSilentShotAddsNothing() throws {
        let url = folder.appendingPathComponent("scene.liven")
        try ShotsTests.spaced.write(to: FolderExport.wordsFile(for: url), atomically: true, encoding: .utf8)
        try silent(length: 12).replacingOccurrences(of: "cue = \"alpha\"", with: "cue = \"nobody says\"").write(to: url, atomically: true, encoding: .utf8)
        let b = try XCTUnwrap(try loadDrawing(scene: url, lenient: true).shots)
        XCTAssertNotNil(b.shots[1].broken)
        XCTAssertEqual(b.gaps, [])
        XCTAssertEqual(b.shots[1].start, 20)
        XCTAssertEqual(b.shots[2].start, 20)
    }

    /// The last shot silent, cued before the last word: it runs at least its length and on to the words' end, so the
    /// words after its pause are spoken in it rather than cut off past the video's end.
    func testLastSilentShotRunsToTheWordsEnd() throws {
        let alone = silent(length: 4).components(separatedBy: "[shot.b]")[0]
        let b = try XCTUnwrap(try timed(alone).env.shots)
        XCTAssertEqual(b.shots.map(\.start), [0, 10.5])
        XCTAssertEqual(b.gaps, [])
        XCTAssertEqual(b.end, 25.5)
        XCTAssertEqual(b.shots[1].words, 2..<4)
        // Longer than the pause, it adds what the pause lacks at `bravo`, and the words after still end it.
        let long = try XCTUnwrap(try timed(silent(length: 30).components(separatedBy: "[shot.b]")[0]).env.shots)
        XCTAssertEqual(long.gaps, [Shots.Gap(take: 20, start: 20, length: 20.5)])
        XCTAssertEqual(long.end, 46)
    }

    /// A `length` beside a cue on a word's start is still refused, and says the silent form.
    func testLengthBesideACueOnAStartIsRefused() {
        for edge in ["", "edge = \"start\"\n"] {
            let got = timingRefusal("size = [400, 400]\n[shot.o]\nkind = \"camera\"\n[shot.s]\nkind = \"graphic\"\ncue = \"alpha\"\n\(edge)length = 3\n")
            XCTAssertTrue(got.contains("`shot.s.length` is beside `shot.s.cue`: a shot that starts on its words takes no `length`, but a silent shot does, starting as a word ends, so write `edge = \"end\"` with its `cue`"), got)
        }
    }

    func testTimingRefusals() {
        let cases: [(String, String?, String)] = [
            ("[shot.o]\nkind = \"camera\"\n[shot.a]\nkind = \"camera\"\ncue = \"bravo\"\n[shot.b]\nkind = \"camera\"\ncue = \"alpha\"\n", ShotsTests.spaced,
             "`shot.b.cue` lands at 10.00 s, before `shot.a` starts at 20.00 s: the shots run in the order the file writes them"),
            ("[shot.o]\nkind = \"camera\"\n", nil, "`shot.o` has no words after it and no `length`: give it a `length`, or write `end`"),
            ("[shot.o]\nkind = \"camera\"\n[shot.a]\nkind = \"camera\"\n", ShotsTests.spaced, "`shot.a` has no `cue` and no `length`"),
            ("end = 5\n[shot.o]\nkind = \"camera\"\n[shot.a]\nkind = \"camera\"\ncue = \"alpha\"\n", ShotsTests.spaced, "`end` is at 5.00 s, not after `shot.a` starts at 10.00 s"),
            ("end = \"= 4\"\n[shot.o]\nkind = \"camera\"\nlength = 1\n", nil, "in a movie with shots it is a number or a marker with an offset"),
            ("[shot.o]\nkind = \"camera\"\n[shot.a]\nkind = \"camera\"\ncue = \"delta\"\n", ShotsTests.spaced, "`shot.a.cue`"),
            ("[shot.o]\nkind = \"camera\"\n[shot.a]\nkind = \"camera\"\ncue = \"alpha\"\n", nil, "`shot.a.cue` quotes the narration, but the movie has no words"),
            ("[shot.o]\nkind = \"camera\"\ncue = \"alpha\"\n", ShotsTests.spaced, "`shot.o.cue` is on the first shot, which starts at 0"),
            ("[beats]\no = 1\n[shot.o]\nkind = \"camera\"\nlength = 1\n", nil, "`shot.o` and `beats.o` are both markers of one name"),
            ("[shot.o]\nkind = \"camera\"\n[shot.l]\nkind = \"camera\"\nlength = 2\n", nil, "`shot.o` has no `cue` words after it and no `length`: give it a `length`, or a `cue` to the shot after it"),
        ]
        for (text, words, want) in cases {
            let got = timingRefusal("size = [400, 400]\n" + text, words: words)
            XCTAssertTrue(got.contains(want), "for:\n\(text)\nwanted: \(want)\ngot: \(got)")
        }
    }

    func testEndExtendsLastShot() throws {
        let scene = try timed("""
        size = [400, 400]
        end = "last+1"

        [shot.o]
        kind = "camera"

        [shot.last]
        kind = "camera"
        cue = "bravo"
        """)
        let b = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(b.shots[1].end, 21)
        XCTAssertEqual(b.end, 21)
        XCTAssertEqual(scene.until, 21)
    }

    // MARK: - A shot's things

    /// One pixel's color as hex at `t`, on a frame `width` wide drawn at the drawing's own scale.
    func pixels(_ d: Drawing, _ t: Double, width: Int = 400) throws -> (Int, Int) -> String {
        let image = try d.image(at: t, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let scale = w / width
        return { x, y in
            let i = ((y * scale) * w + x * scale) * 4
            return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
        }
    }

    /// A frame's bytes at `t`, to hold two frames equal.
    func bytes(_ d: Drawing, _ t: Double) throws -> Data {
        let image = try d.image(at: t, panels: [])
        return try XCTUnwrap(image.dataProvider?.data as Data?)
    }

    /// A red disc 60 across at the frame's `[200, 200]`, with `keys`, written under `[[<under>.shape]]`.
    func disc(under: String, id: String = "dot", at: String = "[200, 200]", _ keys: String = "") -> String {
        "\n[[\(under).shape]]\nkind = \"disc\"\nid = \"\(id)\"\ncolor = \"#ff0000\"\nat = \(at)\nsize = 60\nshadow = false\n\(keys)\n"
    }

    /// The shape the scene knows as `name`.
    func shape(_ scene: Scene, _ name: String) -> Scene.Actor? {
        guard case .shape(let n)? = scene.named[name] else { return nil }
        return scene.actors[n]
    }

    func load(_ text: String, picture: String? = nil, cards: Bool = false) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: text, at: folder.appendingPathComponent("scene.liven"), picture: picture, cards: cards) as? Scene)
    }

    func testShotDrawsOnlyInItsStretch() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.o]
        kind = "camera"
        length = 2

        [shot.b]
        kind = "graphic"
        length = 3
        \(disc(under: "shot.b"))
        [shot.c]
        kind = "graphic"
        length = 1
        """)
        XCTAssertEqual(scene.env.shots?.shots.map(\.start), [0, 2, 5])
        XCTAssertEqual(scene.until, 6)
        XCTAssertFalse(scene.isStill)
        XCTAssertEqual(try pixels(scene, 3)(200, 200), "#ff0000")
        XCTAssertNotEqual(try pixels(scene, 1.9)(200, 200), "#ff0000")
        XCTAssertNotEqual(try pixels(scene, 5.0)(200, 200), "#ff0000")
    }

    func testShotRunsOnItsOwnTime() throws {
        let shot = try load("""
        size = [400, 400]

        [shot.o]
        kind = "camera"
        length = 4

        [shot.s]
        kind = "graphic"
        length = 3
        \(disc(under: "shot.s", "appear = { at = 0.5 }"))
        """)
        let plain = try XCTUnwrap(try loadDrawing(text: """
        size = [400, 400]
        end = 7
        \(disc(under: "", "appear = { at = 4.5 }").replacingOccurrences(of: "[[.shape]]", with: "[[shape]]"))
        """, at: folder.appendingPathComponent("plain.liven")) as? Scene)
        for k in 0...10 {
            let t = 4.5 + Double(k) * 0.1
            XCTAssertEqual(try pixels(shot, t)(200, 200), try pixels(plain, t)(200, 200), "at \(t)")
        }
        XCTAssertNotEqual(try pixels(shot, 5.5)(200, 200), try pixels(shot, 4.5)(200, 200))
    }

    func testMovingACueMovesTheShot() throws {
        let text = """
        size = [400, 400]

        [shot.o]
        kind = "camera"

        [shot.b]
        kind = "graphic"
        cue = "alpha"
        \(disc(under: "shot.b", "appear = { at = 0.2 }"))
        """
        let early = try timed(text, words: ShotsTests.words([("zero", 0), ("alpha", 10), ("bravo", 20)]))
        try FileManager.default.removeItem(at: FolderExport.wordsFile(for: folder.appendingPathComponent("scene.liven")))
        let late = try timed(text, words: ShotsTests.words([("zero", 0), ("alpha", 11.5), ("bravo", 21.5)]))
        for t in [10.0, 10.2, 10.4, 10.9, 12] {
            XCTAssertEqual(try bytes(early, t), try bytes(late, t + 1.5), "at \(t)")
        }
    }

    func testNamesAreScoped() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.a]
        kind = "graphic"
        length = 2
        \(disc(under: "shot.a", id: "title", at: "[100, 100]"))
        \(disc(under: "shot.a", id: "follower", "frame = { at = \"= at(\\\"title\\\") + [0, 10]\" }"))
        \(disc(under: "shot.a", id: "other", "frame = { at = \"= at(\\\"b/title\\\")\" }"))
          [shot.a.group.row]
          at = [0, 0]
          each = 3
        \(disc(under: "shot.a", id: "mark", at: "\"= [100 + i * 50, 300]\"", "in = \"row\""))
        \(disc(under: "shot.a", id: "label", "in = \"row\"\nframe = { at = \"= at(\\\"mark\\\") + [0, 5]\" }"))
        [shot.b]
        kind = "graphic"
        length = 2
        \(disc(under: "shot.b", id: "title", at: "[300, 100]"))
        """)
        for name in ["a/title", "b/title", "a/follower", "a/row-1", "a/mark-2", "a/label-3"] {
            XCTAssertNotNil(scene.named[name], name)
        }
        XCTAssertNil(scene.named["title"])
        func point(_ name: String) throws -> [Double] {
            let run = try XCTUnwrap(scene.run(of: .named(name), key: "at"), name)
            guard case .point(let x, let y)? = run.value(at: 1) else { throw LivenError("\(name) has no point") }
            return [x, y]
        }
        XCTAssertEqual(try point("a/follower"), [100, 110])
        XCTAssertEqual(try point("a/other"), [300, 100])
        XCTAssertEqual(try point("a/label-2"), [150, 305])
    }

    func testPictureIsOneFrame() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.a]
        kind = "graphic"
        length = 2
        \(disc(under: "shot.a"))
        """, picture: "rest")
        XCTAssertEqual(scene.until, 0)
    }

    func testShotThingAddressIsTrue() throws {
        let text = """
        size = [400, 400]

        [shot.a]
        kind = "graphic"
        length = 2
          [shot.a.group.row]
          at = [0, 0]
        \(disc(under: "shot.a", id: "first"))
        \(disc(under: "shot.a", id: "second", "in = \"row\""))
        """
        let scene = try load(text)
        XCTAssertEqual(shape(scene, "a/second")?.address, try SceneFile.Address(parsing: "shot.a.shape[1]"))
        XCTAssertEqual(scene.groups.first { $0.name == "a/row" }?.address, try SceneFile.Address(parsing: "shot.a.group.row"))
        XCTAssertEqual(scene.groups.first { $0.name == "a" }?.address, try SceneFile.Address(parsing: "shot.a"))
        let refused = refusal(text + "colour = 1\n")
        XCTAssertTrue(refused.contains("`shot.a.shape[1].colour`"), refused)
    }

    func testMarkerInsideShotIsLocal() throws {
        let scene = try timed("""
        size = [400, 400]

        [beats]
        kilo = { cue = "kilo" }

        [shot.o]
        kind = "camera"

        [shot.a]
        kind = "graphic"
        cue = "alpha"
        \(disc(under: "shot.a", "appear = { at = \"kilo\" }"))
        """, words: ShotsTests.words([("zero", 0), ("alpha", 10), ("kilo", 12), ("bravo", 20)]))
        XCTAssertEqual(scene.beats["kilo"], 12)
        guard case .appear(let e)? = shape(scene, "a/dot")?.enter else {
            return XCTFail("the dot does not appear")
        }
        XCTAssertEqual(e.at, 2)
    }

    func testCastMemberUseInShot() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.a]
        kind = "graphic"
        length = 2

          [[shot.a.shape]]
          cast-member = "arrow"
          id = "pointer"
          at = [200, 200]
          size = 120
        """)
        XCTAssertNotNil(scene.groups.first { $0.name == "a/pointer" })
        XCTAssertEqual(scene.groups.first { $0.name == "a/pointer" }.flatMap { $0.parent }.map { scene.groups[$0].name }, "a")
    }

    /// A cast member's shapes are written at the cast member file's places, not under `shot.`; a marker its time param names
    /// still reads in the shot's own time, as one written in the shot does.
    func testCastMemberTimeParamInShotIsLocal() throws {
        let props = folder.appendingPathComponent("props", isDirectory: true)
        try FileManager.default.createDirectory(at: props, withIntermediateDirectories: true)
        try """
        [params]
        when = { default = 0, about = "when it appears" }

        [[shape]]
        kind = "disc"
        id = "dot"
        at = [0, 0]
        size = 60
        appear = { at = "$when" }
        """.write(to: props.appendingPathComponent("blip.toml"), atomically: true, encoding: .utf8)
        let scene = try load("""
        size = [400, 400]

        [beats]
        mark = 6

        [shot.o]
        kind = "camera"
        length = 2

        [shot.a]
        kind = "graphic"
        length = 8

          [[shot.a.shape]]
          cast-member = "blip"
          id = "b"
          at = [200, 200]
          with = { when = "mark" }
        """)
        guard case .appear(let e)? = shape(scene, "a/b/dot")?.enter else {
            return XCTFail("the cast member's dot does not appear")
        }
        XCTAssertEqual(e.at, 4)
    }

    /// A shot's clock runs once, forward, so a go changes a thing in a shot at the movie's time, which the thing
    /// keeps in its shot's own; under a clock inside the shot that repeats, it is refused as anywhere.
    func testGoIntoShotLandsAtTheMoviesTime() throws {
        func text(_ more: String = "", in group: String = "") -> String {
            """
        size = [400, 400]

        [state.dim]
        "a/dot" = { opacity = 0.5 }

        [[go]]
        to = "dim"
        at = 3

        [shot.open]
        kind = "camera"
        length = 2

        [shot.a]
        kind = "graphic"
        length = 2
        \(more)
        \(disc(under: "shot.a", group))
        """
        }
        let scene = try load(text())
        XCTAssertEqual(shape(scene, "a/dot")?.moves.map(\.at), [1])
        let refused = refusal(text("[shot.a.group.spin]\nat = [0, 0]\nclock = { mode = \"loop\", span = 1 }\n", in: "in = \"spin\""))
        XCTAssertTrue(refused.contains("a state's change is on the movie's time"), refused)
    }

    // MARK: - The kinds

    /// One pixel at `t` as its color in hex, its alpha taken out, and its alpha from 0 to 255, on a frame drawn at
    /// scale 1 with the ground on or off.
    func rgba(_ d: Drawing, _ t: Double, ground: Bool = true) throws -> (Int, Int) -> (String, Int) {
        let image = try d.image(at: t, scale: 1, ground: ground)
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        return { x, y in
            let i = (y * w + x) * 4
            let a = Int(data[i + 3])
            func un(_ c: UInt8) -> Int { a == 0 ? 0 : min(255, Int((Double(c) * 255 / Double(a)).rounded())) }
            return (String(format: "#%02x%02x%02x", un(data[i]), un(data[i + 1]), un(data[i + 2])), a)
        }
    }

    /// A scene of one shot of `kind`, 400 square, with `keys` in its table and `body` after it.
    func oneShot(_ kind: String, _ keys: String = "", _ body: String = "", cards: Bool = false) throws -> Scene {
        try load("""
        size = [400, 400]

        [shot.a]
        kind = "\(kind)"
        length = 2
        \(keys)
        \(body)
        """, cards: cards)
    }

    func testCameraShotIsTransparent() throws {
        let scene = try oneShot("camera")
        XCTAssertEqual(try rgba(scene, 1)(200, 200).1, 0)
    }

    func testSceneShotHasGround() throws {
        let scene = try oneShot("scene")
        let ground = scene.env.style.ground.color.lowercased()
        let px = try rgba(scene, 1)(200, 200)
        XCTAssertEqual(px.0, ground)
        XCTAssertEqual(px.1, 255)
        // With the ground off, a scene shot draws none.
        XCTAssertEqual(try rgba(scene, 1, ground: false)(200, 200).1, 0)
    }

    func testSplitDrawsItsHalf() throws {
        let right = try oneShot("split", "", disc(under: "shot.a", id: "corner", at: "[0, 0]") + disc(under: "shot.a", id: "across", at: "[0, 200]"))
        let ground = right.env.style.ground.color.lowercased()
        let r = try rgba(right, 1)
        XCTAssertEqual(r(300, 300).0, ground)
        XCTAssertEqual(r(300, 300).1, 255)
        XCTAssertEqual(r(100, 300).1, 0)
        // A disc written at `[0, 0]` stands at the half's corner, the frame's middle at the top.
        XCTAssertEqual(r(210, 10).0, "#ff0000")
        // One that crosses the middle is not drawn on the camera's half.
        XCTAssertEqual(r(210, 200).0, "#ff0000")
        XCTAssertEqual(r(190, 200).1, 0)
        XCTAssertEqual(r(190, 10).1, 0)

        let left = try oneShot("split", "side = \"left\"", disc(under: "shot.a", id: "edge", at: "[200, 200]"))
        let l = try rgba(left, 1)
        XCTAssertEqual(l(100, 300).0, ground)
        XCTAssertEqual(l(100, 300).1, 255)
        XCTAssertEqual(l(300, 300).1, 0)
        XCTAssertEqual(l(190, 200).0, "#ff0000")
        XCTAssertEqual(l(210, 200).1, 0)
    }

    func testSplitTopAndBottomDrawTheirHalves() throws {
        let top = try oneShot("split", "side = \"top\"", disc(under: "shot.a", id: "edge", at: "[200, 200]"))
        let ground = top.env.style.ground.color.lowercased()
        let t = try rgba(top, 1)
        XCTAssertEqual(t(200, 100).0, ground)
        XCTAssertEqual(t(200, 100).1, 255)
        XCTAssertEqual(t(200, 300).1, 0)
        // A disc across the middle is drawn on the top half alone.
        XCTAssertEqual(t(200, 190).0, "#ff0000")
        XCTAssertEqual(t(200, 210).1, 0)

        // A bottom split's things stand at its half's corner, the frame's middle at the left.
        let bottom = try oneShot("split", "side = \"bottom\"", disc(under: "shot.a", id: "edge", at: "[200, 0]"))
        let b = try rgba(bottom, 1)
        XCTAssertEqual(b(200, 300).0, ground)
        XCTAssertEqual(b(200, 300).1, 255)
        XCTAssertEqual(b(200, 100).1, 0)
        XCTAssertEqual(b(200, 210).0, "#ff0000")
        XCTAssertEqual(b(200, 190).1, 0)
    }

    func testPipDrawsTheFullFrameAndItsWindowOnlyWithCards() throws {
        // A disc as big as the frame's corner, under where the window stands: 120 px square, 16 px in.
        let under = disc(under: "shot.a", id: "under", at: "[300, 300]").replacingOccurrences(of: "size = 60", with: "size = 200")
        let off = try oneShot("pip", "", under)
        let ground = off.env.style.ground.color.lowercased()
        let o = try rgba(off, 1)
        // The ground is the whole frame's, as a scene's is.
        XCTAssertEqual(o(20, 20).0, ground)
        XCTAssertEqual(o(20, 20).1, 255)
        XCTAssertEqual(o(380, 20).0, ground)
        // With the cards off nothing stands in the window: the shot's things show there.
        XCTAssertEqual(o(275, 300).0, "#ff0000")

        let on = try oneShot("pip", "", under, cards: true)
        let fill = try cardFill(on)
        let c = try rgba(on, 1)
        // The card is in the window, over the things, and only there.
        XCTAssertEqual(c(275, 300).0, fill)
        XCTAssertEqual(c(275, 300).1, 255)
        XCTAssertEqual(c(250, 300).0, "#ff0000")
        XCTAssertEqual(c(20, 20).0, ground)
        // A rectangle's corner is rounded: the box's very corner is outside it.
        XCTAssertEqual(c(265, 265).0, "#ff0000")
        XCTAssertEqual(c(272, 272).0, fill)

        // A disc window is a circle: inward of the box's corner is still the things.
        let disc = try oneShot("pip", "window = \"disc\"", under, cards: true)
        let d = try rgba(disc, 1)
        XCTAssertEqual(d(272, 272).0, "#ff0000")
        XCTAssertEqual(d(275, 324).0, fill)

        // In a top-left corner the window stands there instead.
        let corner = try oneShot("pip", "corner = \"top-left\"", "", cards: true)
        let k = try rgba(corner, 1)
        XCTAssertEqual(k(30, 76).0, fill)
        XCTAssertEqual(k(330, 324).0, ground)
    }

    func testOverlayScrim() throws {
        let scene = try oneShot("overlay", "scrim = { color = \"#00ff00\", opacity = 0.5 }", disc(under: "shot.a"))
        for ground in [true, false] {
            let px = try rgba(scene, 1, ground: ground)
            // Away from the content: the scrim's color at its opacity.
            XCTAssertEqual(px(20, 20).0, "#00ff00")
            XCTAssertEqual(px(20, 20).1, 128, "ground \(ground)")
            // The content is drawn over it.
            XCTAssertEqual(px(200, 200).0, "#ff0000")
            XCTAssertEqual(px(200, 200).1, 255)
        }
        // With no scrim of its own, an overlay's is the video's: the style's ground at half.
        let plain = try oneShot("overlay")
        let px = try rgba(plain, 1)(20, 20)
        XCTAssertEqual(px.0, plain.env.style.ground.color.lowercased())
        XCTAssertEqual(px.1, 128)
    }

    // MARK: - The shot list

    /// Six shots on the spaced words: a scene that adds 2 s first, which moves every word 2 s later, a camera shot
    /// and a split on `alpha` and `bravo`, an empty scene that adds 1.5 s before `charlie`, an empty overlay on it,
    /// and a scene that adds 3 s after the words.
    var six: String { """
    size = [400, 400]

    [shot.open]
    kind = "graphic"
    note = "The title"
    length = 2
    \(disc(under: "shot.open"))
    [shot.hello]
    kind = "camera"
    cue = "alpha"

    [shot.numbers]
    kind = "split"
    cue = "bravo"
    \(disc(under: "shot.numbers"))
    [shot.pause]
    kind = "graphic"
    note = "A breath"
    length = 1.5

    [shot.over]
    kind = "overlay"
    cue = "charlie"

    [shot.close]
    kind = "graphic"
    note = "The end card"
    length = 3
    \(disc(under: "shot.close"))
    """ }

    func testListing() throws {
        let scene = try timed(six)
        XCTAssertEqual(try XCTUnwrap(scene.shots).listing(), [
            "shots: 6 shots, shoot camera, to 32.00 s",
            "   1  graphic  open       0.00 s – 12.00 s  12.00 s  (adds time)  \"zero\"",
            "   2  camera   hello     12.00 s – 22.00 s  10.00 s  \"alpha\"",
            "   3  split    numbers   22.00 s – 27.00 s   5.00 s  right half  \"bravo\"",
            "   4  graphic  pause     27.00 s – 28.50 s   1.50 s  (adds time)  \"A breath\"  empty",
            "   5  overlay  over      28.50 s – 29.00 s   0.50 s  \"charlie\"  empty",
            "   6  graphic  close     29.00 s – 32.00 s   3.00 s  (adds time)  \"The end card\"",
        ])
        let estimated = try timed(six, words: ShotsTests.words([("zero", 0), ("alpha", 10), ("bravo", 20), ("charlie", 25)], estimated: true))
        XCTAssertEqual(estimated.shots?.listing().first, "shots: 6 shots, shoot camera, to 32.00 s, estimated from a speaking rate")
    }

    /// Each scene's line stands before its first shot, and a shot before the first scene stands under none.
    func testListingSaysTheScenes() throws {
        let scenes = """

        [scene.middle]
        from = "hello"
        note = "The talk"

        [scene.end]
        from = "close"
        """
        let scene = try timed(six + scenes)
        let b = try XCTUnwrap(scene.shots)
        XCTAssertEqual(b.listing(), [
            "shots: 6 shots in 2 scenes, shoot camera, to 32.00 s",
            "   1  graphic  open       0.00 s – 12.00 s  12.00 s  (adds time)  \"zero\"",
            "scene middle  shots 2–5  12.00 s – 29.00 s  \"The talk\"",
            "   2  camera   hello     12.00 s – 22.00 s  10.00 s  \"alpha\"",
            "   3  split    numbers   22.00 s – 27.00 s   5.00 s  right half  \"bravo\"",
            "   4  graphic  pause     27.00 s – 28.50 s   1.50 s  (adds time)  \"A breath\"  empty",
            "   5  overlay  over      28.50 s – 29.00 s   0.50 s  \"charlie\"  empty",
            "scene end  shot 6  29.00 s – 32.00 s",
            "   6  graphic  close     29.00 s – 32.00 s   3.00 s  (adds time)  \"The end card\"",
        ])
        XCTAssertEqual(scene.summary[1], "shots: 6 shots (1 camera, 3 graphic, 1 split, 1 overlay), 2 scenes, 2 empty, to 32.00 s")
    }

    func testListingSaysTheNewKinds() throws {
        let b = try shots(head + """
        [shot.a]
        kind = "pip"
        corner = "top-left"
        window = "disc"
        length = 1
        \(disc(under: "shot.a"))
        [shot.b]
        kind = "footage"
        note = "B-roll"
        length = 1

        [shot.c]
        kind = "split"
        side = "bottom"
        length = 1

        [shot.d]
        kind = "pip"
        length = 1
        """)
        let lines = b.listing()
        XCTAssertEqual(lines[1], "   1  pip      a    0.00 s –  1.00 s   1.00 s  window top-left disc  (adds time)")
        XCTAssertEqual(lines[2], "   2  footage  b    1.00 s –  2.00 s   1.00 s  (adds time)  \"B-roll\"")
        XCTAssertEqual(lines[3], "   3  split    c    2.00 s –  3.00 s   1.00 s  bottom half  (adds time)  empty")
        XCTAssertEqual(lines[4], "   4  pip      d    3.00 s –  6.00 s   3.00 s  window bottom-right  (adds time)  empty")
        XCTAssertTrue(b.summaryLine.hasPrefix("shots: 4 shots (1 split, 2 pip, 1 footage), 2 empty"), b.summaryLine)
    }

    func testSummaryLineAndNote() throws {
        let heard = try timed(six).summary
        XCTAssertEqual(heard[1], "shots: 6 shots (1 camera, 3 graphic, 1 split, 1 overlay), 2 empty, to 32.00 s")
        // Only `pause` stands after a pause the take holds: `open` has no word before it, and `close` follows the
        // last word with no pause.
        let note = try XCTUnwrap(heard.firstIndex { $0.hasPrefix("note: shots that add their own `length` after a pause the take already holds") })
        XCTAssertTrue(heard[note].contains("make each a silent shot, with a `cue` on the word before the pause and `edge = \"end\"` beside its `length`"), heard[note])
        XCTAssertEqual(heard[note + 1], "  shot.pause adds 1.50 s after a 4.50 s pause in the take, following \"bravo\" at 20.50 s")
        XCTAssertFalse(heard.contains { $0.hasPrefix("  shot.open") || $0.hasPrefix("  shot.close") })

        let estimated = try timed(six, words: ShotsTests.words([("zero", 0), ("alpha", 10), ("bravo", 20), ("charlie", 25)], estimated: true)).summary
        XCTAssertTrue(estimated[1].hasPrefix("shots: 6 shots"))
        XCTAssertFalse(estimated.contains { $0.contains("after a pause the take already holds") })
    }

    /// A silent shot is not noted as counting its pause twice; it is listed with the pause it covers and the time it
    /// adds, and counted on the summary line.
    func testSilentShotSummaryAndListing() throws {
        let scene = try timed(silent(length: 12))
        let summary = scene.summary
        XCTAssertEqual(summary[1], "shots: 3 shots (2 camera, 1 graphic), 1 silent, 1 empty, to 28.00 s")
        XCTAssertFalse(summary.contains { $0.hasPrefix("note: shots that add their own `length`") })
        XCTAssertFalse(summary.contains { $0.hasPrefix("note: silent shots that hold spoken words") })
        let lines = try XCTUnwrap(scene.shots).listing()
        XCTAssertEqual(lines[2], "   2  graphic  s   10.50 s – 22.50 s  12.00 s  (silent: covers 9.50 s, adds 2.50 s)  empty")
        let shot = try XCTUnwrap(scene.shots).shots[1]
        XCTAssertEqual(shot.pause, 9.5)
        XCTAssertEqual(shot.pauseAfter, 1)
        XCTAssertEqual(shot.added, 2.5)

        // Longer than its length, the pause is covered whole and nothing is added.
        XCTAssertTrue(try XCTUnwrap(timed(silent(length: 4)).shots).listing()[2].contains("(silent: covers 9.50 s, adds 0.00 s)"))
    }

    /// A silent shot whose next shot is cued later than the word after its pause holds the words between, and the
    /// check notes it.
    func testSilentShotHoldingWordsIsNoted() throws {
        let summary = try timed(silent(length: 12, after: "cue = \"charlie\"")).summary
        let note = try XCTUnwrap(summary.firstIndex { $0.hasPrefix("note: silent shots that hold spoken words") })
        XCTAssertEqual(summary[note + 1], "  shot.s holds 1 word from 22.50 s (\"bravo\")")
    }

    /// The example: six shots of every kind in three scenes, opening and closing on a shot that adds its own time,
    /// and every shot but the camera's holding something.
    func testExample() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/shots.liven"))
        let shots = try XCTUnwrap(drawing.shots)
        XCTAssertEqual(shots.shoot, .camera)
        XCTAssertEqual(shots.shots.count, 6)
        XCTAssertEqual(Set(shots.shots.map(\.kind)), [.camera, .graphic, .split, .overlay])
        XCTAssertNotNil(shots.shots.first?.given)
        XCTAssertNotNil(shots.shots.last?.given)
        for shot in shots.shots {
            XCTAssertEqual(shot.holds, shot.kind != .camera, shot.name)
            XCTAssertGreaterThan(shot.length, 0, shot.name)
        }
        XCTAssertEqual(shots.scenes.map(\.name), ["opening", "story", "wrap"])
        XCTAssertEqual(shots.scenes.map(\.shots), [0..<2, 2..<4, 4..<6])
        XCTAssertEqual(drawing.summary[1], "shots: 6 shots (2 camera, 2 graphic, 1 split, 1 overlay), 3 scenes, to \(String(format: "%.2f", shots.end)) s")
    }

    /// `Examples/shot-kinds.liven`: the other kinds on a vertical frame, a lower third as an overlay with a clear
    /// scrim, a pip in a disc at the video's corner, footage holding nothing, and a split on the top and the bottom.
    func testShotKindsExample() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/shot-kinds.liven"))
        let shots = try XCTUnwrap(drawing.shots)
        XCTAssertEqual(shots.shots.map(\.kind), [.overlay, .pip, .footage, .split, .split, .camera])
        XCTAssertEqual(shots.shots[0].scrim?.opacity, 0, "a lower third")
        XCTAssertEqual(shots.shots[1].pip, Shots.PiP(corner: .topRight, inset: 0.25, window: .disc))
        XCTAssertEqual(shots.shots[3].side, .top)
        XCTAssertEqual(shots.shots[4].side, .bottom)
        for shot in shots.shots {
            XCTAssertEqual(shot.holds, shot.kind.drawn, shot.name)
            XCTAssertGreaterThan(shot.length, 0, shot.name)
        }
        // The pip's things stand clear of its window.
        let window = try XCTUnwrap(Shots.window(of: shots.shots[1], width: 1080, height: 1920))
        XCTAssertLessThan(window.maxY, 900, "the bars start below the window")
    }

    /// `Examples/silent.liven`: a silent shot between two spoken stretches, cued on the end of the word before the
    /// pause, which covers the pause the take holds and adds what it lacks of its `length`, holding no words.
    func testSilentExample() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/silent.liven"))
        let shots = try XCTUnwrap(drawing.shots)
        XCTAssertEqual(shots.shots.map(\.name), ["talk", "beat", "again"])
        let beat = shots.shots[1]
        XCTAssertTrue(beat.silent)
        XCTAssertNil(beat.words, "a silent shot holds no words")
        let pause = try XCTUnwrap(beat.pause)
        XCTAssertGreaterThan(pause, 0)
        XCTAssertEqual(beat.added, 4 - pause, accuracy: 1e-9)
        XCTAssertEqual(beat.length, 4, accuracy: 1e-9)
        XCTAssertEqual(shots.gaps.count, 1)
        XCTAssertEqual(shots.gaps[0].length, 4 - pause, accuracy: 1e-9)
        XCTAssertEqual(shots.shots[2].start, beat.end, accuracy: 1e-9)
        XCTAssertTrue(drawing.summary[1].contains("1 silent"), drawing.summary[1])
    }

    /// The example's two `length` shots are its gaps, the title before the first word and the end card after the
    /// last; the take has no time inside either, and outside them `takeTime(video:)` undoes `videoTime(take:)`.
    func testGapsAndTakeTime() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let shots = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/shots.liven")).shots)
        let open = shots.shots[0], close = shots.shots[5]
        XCTAssertEqual(shots.gaps.count, 2)
        XCTAssertEqual(shots.gaps[0], Shots.Gap(take: 0, start: 0, length: 2.5))
        XCTAssertEqual(shots.gaps[1].start, close.start, accuracy: 1e-9)
        XCTAssertEqual(shots.gaps[1].take, close.start - 2.5, accuracy: 1e-9)
        XCTAssertEqual(shots.gaps[1].length, 3)
        // Inside a gap the take has no time, its first moment included and its end not.
        XCTAssertNil(shots.takeTime(video: 0))
        XCTAssertNil(shots.takeTime(video: 1.2))
        XCTAssertNil(shots.takeTime(video: close.start + 1))
        XCTAssertEqual(try XCTUnwrap(shots.takeTime(video: open.end)), 0, accuracy: 1e-9)
        // Outside, the two clocks undo one another.
        for take in [0, 0.4, 7.25, 19, 33.3] {
            let video = shots.videoTime(take: take)
            XCTAssertEqual(video, take + 2.5, accuracy: 1e-9)
            XCTAssertEqual(try XCTUnwrap(shots.takeTime(video: video)), take, accuracy: 1e-9)
        }
        // The example's words are estimated, so they were not heard.
        XCTAssertFalse(shots.heard)
    }

    /// The example copied into the test's folder with one shot's `cue` changed to words the narration does not say,
    /// as an edit made outside the app leaves it.
    private func exampleBreaking(_ shot: String, cue: String) throws -> URL {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for name in ["shots.liven", "shots.txt", "shots.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
        let url = folder.appendingPathComponent("shots.liven")
        var file = try SceneFile(contentsOf: url)
        try file.set(cue, at: SceneFile.Address([.key("shot"), .key(shot), .key("cue")]))
        try file.save()
        return url
    }

    /// A cue the words no longer say: a lenient load carries the shot as broken, holding no time where the next shot
    /// that times starts, and every other shot keeps its time; a strict load refuses it as before.
    func testBrokenCueIsCarriedUnderLenient() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let whole = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/shots.liven")).shots)
        let url = try exampleBreaking("quiet", cue: "words nobody says")
        let broken = try XCTUnwrap(try loadDrawing(scene: url, lenient: true).shots)
        let quiet = try XCTUnwrap(broken.shots.first { $0.name == "quiet" })
        let back = try XCTUnwrap(broken.shots.first { $0.name == "back" })
        XCTAssertNotNil(quiet.broken)
        XCTAssertEqual(quiet.start, quiet.end)
        XCTAssertEqual(quiet.start, back.start, accuracy: 1e-9)
        XCTAssertNil(quiet.words)
        XCTAssertEqual(try XCTUnwrap(broken.shots.first { $0.name == "numbers" }).end, back.start, accuracy: 1e-9)
        for (was, now) in zip(whole.shots, broken.shots) where now.name != "quiet" {
            XCTAssertEqual(now.start, was.start, accuracy: 1e-9, now.name)
            XCTAssertNil(now.broken, now.name)
        }
        XCTAssertEqual(broken.gaps, whole.gaps)
        XCTAssertEqual(broken.end, whole.end, accuracy: 1e-9)
        // Strict, it is refused with the very message the shot carries.
        XCTAssertThrowsError(try loadDrawing(scene: url)) { XCTAssertEqual("\($0)", quiet.broken) }
    }

    /// A broken shot right after a `length` shot: the `length` shot anchors on the next shot that times, and the first
    /// shot still starts at 0.
    func testBrokenCueAfterALengthShot() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let whole = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/shots.liven")).shots)
        let url = try exampleBreaking("hello", cue: "words nobody says")
        let broken = try XCTUnwrap(try loadDrawing(scene: url, lenient: true).shots)
        let open = broken.shots[0], hello = broken.shots[1], numbers = broken.shots[2]
        XCTAssertEqual(open.start, 0)
        XCTAssertNotNil(hello.broken)
        XCTAssertEqual(hello.start, numbers.start, accuracy: 1e-9)
        XCTAssertEqual(hello.length, 0)
        XCTAssertEqual(open.end, numbers.start, accuracy: 1e-9)
        XCTAssertEqual(numbers.start, whole.shots[2].start, accuracy: 1e-9)
        XCTAssertEqual(broken.end, whole.end, accuracy: 1e-9)
    }

    /// `heard` is true only for words from a take: not for an estimate, and not for a movie with shots with no words.
    func testHeardNeedsATakesWords() throws {
        let cued = "size = [400, 400]\n[shot.a]\nkind = \"camera\"\n[shot.b]\nkind = \"camera\"\ncue = \"alpha\"\n"
        XCTAssertTrue(try XCTUnwrap(try timed(cued).env.shots).heard)
        let estimate = ShotsTests.words([("zero", 0), ("alpha", 10)], estimated: true)
        XCTAssertFalse(try XCTUnwrap(try timed(cued, words: estimate).env.shots).heard)
        try? FileManager.default.removeItem(at: FolderExport.wordsFile(for: folder.appendingPathComponent("scene.liven")))
        XCTAssertFalse(try shots(head + "[shot.a]\nkind = \"camera\"\n").heard)
    }

    func testNoShots() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let hello = try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
        XCTAssertNil(hello.shots)
        XCTAssertFalse(hello.summary.contains { $0.hasPrefix("shots:") })
    }

    // MARK: - The camera's cards

    /// The card's fill: the style's second ground where it has one, else its ground.
    func cardFill(_ scene: Scene) throws -> String {
        let g = scene.env.style.ground
        return try scene.env.style.hex(g.second ?? g.color).lowercased()
    }

    /// Two hex colors' channels, each within `by` of the other's.
    func near(_ a: String, _ b: String, by: Int = 3, file: StaticString = #filePath, line: UInt = #line) {
        func channels(_ h: String) -> [Int] {
            let v = Int(h.dropFirst().prefix(6), radix: 16) ?? 0
            return [(v >> 16) & 255, (v >> 8) & 255, v & 255]
        }
        XCTAssertTrue(zip(channels(a), channels(b)).allSatisfy { abs($0 - $1) <= by }, "\(a) is not \(b)", file: file, line: line)
    }

    func testCardsOffByDefault() throws {
        let scene = try oneShot("camera")
        XCTAssertFalse(scene.env.cards)
        let px = try rgba(scene, 1)
        for x in stride(from: 0, to: 400, by: 20) {
            for y in stride(from: 0, to: 400, by: 20) { XCTAssertEqual(px(x, y).1, 0, "(\(x), \(y))") }
        }
    }

    func testCardsOn() throws {
        // A camera shot's card fills the frame; inside its rule, away from the type, is the card's fill.
        let camera = try oneShot("camera", cards: true)
        let fill = try cardFill(camera)
        let c = try rgba(camera, 1)
        XCTAssertEqual(c(40, 40).0, fill)
        XCTAssertEqual(c(40, 40).1, 255)
        // The card has type on it about its middle, and none near its rule.
        let middle = (100..<300).flatMap { x in stride(from: 150, to: 250, by: 2).map { c(x, $0).0 } }
        XCTAssertTrue(middle.contains { $0 != fill }, "no type at the card's middle")
        XCTAssertTrue((100..<300).allSatisfy { c($0, 60).0 == fill })

        // A split on the right has the card on the camera's half, the left, and only there.
        let split = try oneShot("split", cards: true)
        let s = try rgba(split, 1, ground: false)
        XCTAssertEqual(s(40, 40).0, fill)
        XCTAssertEqual(s(40, 40).1, 255)
        XCTAssertEqual(s(360, 40).1, 0)
        let left = try oneShot("split", "side = \"left\"", cards: true)
        let l = try rgba(left, 1, ground: false)
        XCTAssertEqual(l(360, 40).0, fill)
        XCTAssertEqual(l(40, 40).1, 0)
        // A top split's card is on the bottom half, and a bottom split's on the top.
        let top = try rgba(try oneShot("split", "side = \"top\"", cards: true), 1, ground: false)
        XCTAssertEqual(top(40, 360).0, fill)
        XCTAssertEqual(top(40, 40).1, 0)
        let bottom = try rgba(try oneShot("split", "side = \"bottom\"", cards: true), 1, ground: false)
        XCTAssertEqual(bottom(40, 40).0, fill)
        XCTAssertEqual(bottom(40, 360).1, 0)

        // A footage shot draws nothing with the cards off, and its card fills the frame with them on, saying
        // Footage under its name, so it is not a camera shot's card.
        XCTAssertEqual(try rgba(try oneShot("footage"), 1)(200, 200).1, 0)
        let footage = try rgba(try oneShot("footage", "note = \"The factory floor\"", cards: true), 1)
        XCTAssertEqual(footage(40, 40).0, fill)
        XCTAssertEqual(footage(40, 40).1, 255)
        let points = (100..<300).flatMap { x in stride(from: 150, to: 250, by: 2).map { (x, $0) } }
        XCTAssertTrue(points.contains { footage($0.0, $0.1).0 != c($0.0, $0.1).0 }, "the footage card is the camera's")

        // An overlay's scrim is laid over its card.
        let overlay = try oneShot("overlay", "scrim = { color = \"#00ff00\", opacity = 0.5 }", cards: true)
        let o = try rgba(overlay, 1)(40, 40)
        XCTAssertEqual(o.1, 255)
        let v = Int(fill.dropFirst(), radix: 16)!
        let blend = String(format: "#%02x%02x%02x", ((v >> 16) & 255) / 2, (((v >> 8) & 255) + 255) / 2, (v & 255) / 2)
        near(o.0, blend)
    }

    // MARK: - A shot's end and length

    func testCutIsTheShotsEnd() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.o]
        kind = "camera"
        length = 2

        [shot.b]
        kind = "graphic"
        length = 4
        \(disc(under: "shot.b", "exit = { at = \"cut-0.5\" }"))
        """)
        let acts = try XCTUnwrap(scene.schedule.item(at: "shot.b.shape[0]")?.acts)
        let exit = try XCTUnwrap(acts.first { $0.name == "exit" })
        // 3.5 s into the shot, which starts 2 s into the video.
        XCTAssertEqual(exit.start, 5.5, accuracy: 1e-9)
    }

    func testShotLengthFunction() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.o]
        kind = "camera"
        length = 2

        [shot.b]
        kind = "graphic"
        length = 3

        [shot.numbers]
        kind = "graphic"
        length = 4.5
        \(disc(under: "shot.numbers", "frame = { opacity = \"= shot_length('b') / 3\" }"))
        """)
        let shots = try XCTUnwrap(scene.env.shots)
        XCTAssertEqual(Double(try ValueText.eval("shot_length('numbers')", scene: scene)), shots.shots[2].length)
        XCTAssertEqual(shots.shots[2].length, 4.5)
        // A formula inside a shot reads it too.
        XCTAssertEqual(Double(try ValueText.eval("shot_length('b')", scene: scene, at: 6, thing: "numbers/dot", key: "opacity")), 3)

        XCTAssertThrowsError(try ValueText.eval("shot_length('nope')", scene: scene)) { error in
            XCTAssertTrue("\(error)".contains("no shot `nope` (there are: b, numbers, o)"), "\(error)")
        }
        let plain = try load("size = [400, 400]\n")
        XCTAssertThrowsError(try ValueText.eval("shot_length('b')", scene: plain)) { error in
            XCTAssertTrue("\(error)".contains("this movie has no `[shot.<name>]`"), "\(error)")
        }
    }

    func testSpreadAcrossShot() throws {
        let scene = try load("""
        size = [400, 400]

        [shot.o]
        kind = "camera"
        length = 2

        [shot.b]
        kind = "graphic"
        length = 5
        \(disc(under: "shot.b", "each = 5\nappear = { at = \"= i * cut / 5\" }"))
        """)
        let starts = scene.schedule.items.filter { $0.address == "shot.b.shape[0]" }.compactMap { $0.acts.first?.start }
        XCTAssertEqual(starts.count, 5)
        for (k, start) in starts.sorted().enumerated() {
            XCTAssertEqual(start, 2 + Double(k), accuracy: 1e-9)
        }
    }

    func testScenesGroupTheShotsInShotOrder() throws {
        let b = try shots(head + """
        [shot.title]
        kind = "graphic"
        length = 1

        [shot.a]
        kind = "graphic"
        length = 1

        [shot.b]
        kind = "graphic"
        length = 1

        [shot.c]
        kind = "graphic"
        length = 1

        [scene.late]
        from = "c"

        [scene.early]
        from = "a"
        note = "The setup"
        """)
        // Written late first, they stand in their shots' order; the title is before the first and in none.
        XCTAssertEqual(b.scenes.map(\.name), ["early", "late"])
        XCTAssertEqual(b.scenes.map(\.shots), [1..<3, 3..<4])
        XCTAssertEqual(b.scenes.map(\.from), ["a", "c"])
        XCTAssertEqual(b.scenes.map(\.note), ["The setup", nil])
        XCTAssertEqual(b.scenes[1].address, SceneFile.Address([.key("scene"), .key("late")]))
        XCTAssertEqual(b.shots.map(\.scene), [nil, 0, 0, 1])
    }

    func testAShotsWithNoScenesHasNone() throws {
        let b = try shots(head + "[shot.a]\nkind = \"graphic\"\nlength = 1\n[shot.b]\nkind = \"graphic\"\nlength = 1\n")
        XCTAssertEqual(b.scenes, [])
        XCTAssertEqual(b.shots.map(\.scene), [nil, nil])
    }

    func testRefusals() {
        let shot = "[shot.a]\nkind = \"graphic\"\nlength = 1\n"
        // Each case: the text after `head`, and what the refusal must say, the place first.
        let cases: [(String, String)] = [
            // [shots]
            ("[shots]\nshoot = \"camera\"\n", "`[shots]` has no shot under it: add a `[shot.<name>]` table"),
            ("[shots]\nshoot = \"film\"\n" + shot, "`shots.shoot` is \"film\""),
            ("[shots]\nside = \"middle\"\n" + shot, "`shots.side` is \"middle\": it is \"right\" or \"left\" or \"top\" or \"bottom\""),
            ("[shots]\nscrim = 3\n" + shot, "`shots.scrim` must be a table"),
            ("[shots]\nscrim = { tint = 1 }\n" + shot, "`shots.scrim.tint` is not a key here"),
            ("[shots]\nscrim = { opacity = 2 }\n" + shot, "`shots.scrim.opacity` is a number from 0 to 1"),
            ("[shots]\nscrim = { color = \"nowhere\" }\n" + shot, "`shots.scrim.color` is \"nowhere\", which is neither hex nor a color"),
            ("[shots]\nabout = 3\n" + shot, "`shots.about` must be a string"),
            ("[shots]\ncamera = 1\n" + shot, "`shots.camera` is not a key here"),
            // [shot.<name>]
            ("[shot.a]\nlength = 1\n", "`shot.a.kind` is missing: a shot is \"camera\", \"graphic\", \"split\", \"overlay\", \"pip\" or \"footage\""),
            ("[shot.a]\nkind = \"wide\"\nlength = 1\n", "`shot.a.kind` is \"wide\""),
            ("[shot.a]\nkind = \"graphic\"\nnote = 3\nlength = 1\n", "`shot.a.note` must be a string"),
            ("[shot.a]\nkind = \"graphic\"\ncue = \"hello\"\n", "`shot.a.cue` is on the first shot, which starts at 0"),
            (shot + "[shot.b]\nkind = \"graphic\"\ncue = \"hello\"\nlength = 2\n", "`shot.b.length` is beside `shot.b.cue`"),
            ("[shot.a]\nkind = \"graphic\"\nlength = 0\n", "`shot.a.length` is the shot's seconds, a number above 0"),
            ("[shot.a]\nkind = \"graphic\"\nlength = \"two\"\n", "`shot.a.length` must be a number"),
            ("[shot.a]\nkind = \"graphic\"\nside = \"left\"\nlength = 1\n", "`shot.a.side` is a split's: `shot.a` is a graphic"),
            ("[shot.a]\nkind = \"split\"\nside = \"up\"\nlength = 1\n", "`shot.a.side` is \"up\""),
            ("[shot.a]\nkind = \"split\"\nscrim = { opacity = 0.2 }\nlength = 1\n", "`shot.a.scrim` is an overlay's: `shot.a` is a split"),
            ("[shot.a]\nkind = \"overlay\"\nscrim = { opacity = -1 }\nlength = 1\n", "`shot.a.scrim.opacity` is a number from 0 to 1"),
            ("[shot.a]\nkind = \"camera\"\n[[shot.a.shape]]\nkind = \"disc\"\n", "`shot.a.shape` is in a camera shot"),
            ("[shot.a]\nkind = \"camera\"\n[shot.a.group.g]\nat = [0, 0]\n", "`shot.a.group` is in a camera shot"),
            ("[shot.a]\nkind = \"footage\"\n[[shot.a.shape]]\nkind = \"disc\"\n", "`shot.a.shape` is in a footage shot, which Liven draws nothing for"),
            ("[shot.a]\nkind = \"footage\"\n[shot.a.group.g]\nat = [0, 0]\n", "`shot.a.group` is in a footage shot"),
            ("[shot.a]\nkind = \"graphic\"\ncorner = \"top-left\"\nlength = 1\n", "`shot.a.corner` is a pip's: `shot.a` is a graphic"),
            ("[shot.a]\nkind = \"split\"\ninset = 0.2\nlength = 1\n", "`shot.a.inset` is a pip's: `shot.a` is a split"),
            ("[shot.a]\nkind = \"overlay\"\nwindow = \"disc\"\nlength = 1\n", "`shot.a.window` is a pip's: `shot.a` is an overlay"),
            ("[shot.a]\nkind = \"pip\"\ncorner = \"middle\"\nlength = 1\n", "`shot.a.corner` is \"middle\": it is \"bottom-right\" or \"bottom-left\" or \"top-right\" or \"top-left\""),
            ("[shot.a]\nkind = \"pip\"\ninset = 0.6\nlength = 1\n", "`shot.a.inset` is the window's height as a share of the frame's, a number from 0.1 to 0.5"),
            ("[shot.a]\nkind = \"pip\"\ninset = 0.05\nlength = 1\n", "`shot.a.inset` is the window's height"),
            ("[shot.a]\nkind = \"pip\"\nwindow = \"oval\"\nlength = 1\n", "`shot.a.window` is \"oval\": it is \"rect\" or \"disc\""),
            ("[shots]\ninset = 1\n" + shot, "`shots.inset` is the window's height"),
            ("[shots]\ncorner = \"left\"\n" + shot, "`shots.corner` is \"left\""),
            ("[shot.a]\nkind = \"graphic\"\nlength = 1\nangle = 3\n", "`shot.a.angle` is not a key here"),
            ("shot = 3\n", "`shot` is a table of shots"),
            ("[shot]\na = 3\n", "`shot.a` is a shot, so a table"),
            ("[shot.cut]\nkind = \"graphic\"\nlength = 1\n", "`shot.cut` is not a shot's name"),
            ("[shot.script]\nkind = \"graphic\"\nlength = 1\n", "`shot.script` is not a shot's name: `#script` in a prompt names the movie's script"),
            ("[shot.\"a b\"]\nkind = \"graphic\"\nlength = 1\n", "`shot.a b` is not a shot's name"),
            ("[beats]\na = 1\n" + shot, "`shot.a` and `beats.a` are both markers of one name"),
            // [P03] and the anchors of a shot's things
            ("[[shape]]\nkind = \"disc\"\n" + shot, "`shape` is outside every shot"),
            ("[group.g]\nat = [0, 0]\n" + shot, "`group` is outside every shot"),
            ("clear = { at = 1 }\n" + shot, "`clear` is not in a movie with shots"),
            ("choreography = \"pile\"\n" + shot, "`choreography` is \"pile\", but a movie with shots is always a movie"),
            ("[beats]\ncut = 1\n" + shot, "`beats.cut` is a name a movie with shots keeps"),
            (shot + "[[shot.a.shape]]\nkind = \"disc\"\non = \"x\"\n", "`shot.a.shape[0].on` stands a thing on an anchor"),
            (shot + "[shot.a.group.g]\non = \"x\"\n", "`shot.a.group.g.on` stands a group on an anchor"),
            // [scene.<name>]
            ("[scene.one]\nfrom = \"a\"\n", "`scene` groups a movie's shots, but this movie has no `[shot.<name>]` table"),
            ("scene = 3\n" + shot, "`scene` is a table of scenes"),
            (shot + "[scene]\none = 3\n", "`scene.one` is a scene, so a table"),
            (shot + "[scene.one]\nnote = \"x\"\n", "`scene.one.from` is missing: a scene opens on a shot, as `from = \"a\"`"),
            (shot + "[scene.one]\nfrom = \"z\"\n", "`scene.one.from` is \"z\", which names no shot"),
            (shot + "[scene.one]\nfrom = 3\n", "`scene.one.from` must be a string"),
            (shot + "[scene.one]\nfrom = \"a\"\nnote = 3\n", "`scene.one.note` must be a string"),
            (shot + "[scene.one]\nfrom = \"a\"\nlength = 2\n", "`scene.one.length` is not a key here"),
            (shot + "[scene.one]\nfrom = \"a\"\n[scene.two]\nfrom = \"a\"\n", "`scene.two.from` is \"a\", which `scene.one` opens on too: two scenes cannot open on one shot"),
            (shot + "[scene.a]\nfrom = \"a\"\n", "`scene.a` and `shot.a` share a name"),
            (shot + "[scene.\"a b\"]\nfrom = \"a\"\n", "`scene.a b` is not a scene's name"),
            (shot + "[scene.script]\nfrom = \"a\"\n", "`scene.script` is not a scene's name: `#script` in a prompt names the movie's script"),
        ]
        for (text, want) in cases {
            let got = refusal(head + text)
            XCTAssertTrue(got.contains(want), "for:\n\(text)\nwanted: \(want)\ngot: \(got)")
        }
    }
}
