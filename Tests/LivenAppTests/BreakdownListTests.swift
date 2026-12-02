import LivenAppCore
import LivenKit
import XCTest

/// The Breakdown tab's rows, stages and selection, and the frames a shot runs for.
final class BreakdownListTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-breakdown-list-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// The example's breakdown as it stands, its words estimated from the script.
    func example() throws -> Breakdown {
        try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven")).breakdown)
    }

    /// The example copied beside a words file that no longer says `estimated`, so its words read as a take's.
    func heardExample() throws -> Breakdown {
        let scene = folder.appendingPathComponent("breakdown.liven")
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.liven"), to: scene)
        let words = try String(contentsOf: package.appendingPathComponent("Examples/breakdown.words.json"), encoding: .utf8)
        let heard = words.replacingOccurrences(of: "  \"estimated\" : true,\n", with: "")
        XCTAssertNotEqual(heard, words)
        try heard.write(to: FolderExport.wordsFile(for: scene), atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
    }

    /// A breakdown of the text given, with words at 0 and 10 s beside it, heard or estimated.
    func breakdown(_ text: String, estimated: Bool) throws -> Breakdown {
        let scene = folder.appendingPathComponent("small-\(UUID().uuidString).liven")
        try text.write(to: scene, atomically: true, encoding: .utf8)
        let words = "{\"source\": \"take.wav\"\(estimated ? ", \"estimated\": true" : ""), \"words\": ["
            + "{\"text\": \"zero\", \"start\": 0, \"end\": 0.5}, {\"text\": \"alpha\", \"start\": 10, \"end\": 10.5}]}"
        try words.write(to: FolderExport.wordsFile(for: scene), atomically: true, encoding: .utf8)
        return try XCTUnwrap(try loadDrawing(scene: scene).breakdown)
    }

    /// Each scene's head stands just before its first shot's row, saying its shots and its length; the foot counts
    /// the scenes. Shots before the first scene stand under no head.
    func testTheExamplesScenesHeadTheirShots() throws {
        let breakdown = try example()
        let scenes = BreakdownList.scenes(of: breakdown)
        XCTAssertEqual(scenes.map(\.name), ["opening", "story", "wrap"])
        XCTAssertEqual(scenes.map(\.note), ["The title, then hello", "The numbers and a thought", "Back to camera and the end card"])
        XCTAssertEqual(scenes[1].start, breakdown.shots[2].start)
        XCTAssertEqual(scenes[1].end, breakdown.shots[3].end)
        XCTAssertEqual(scenes[1].address, SceneFile.Address([.key("scene"), .key("story")]))
        XCTAssertEqual(BreakdownList.lines(shots: 6, scenes: scenes),
                       [.scene(scenes[0]), .shot(0), .shot(1), .scene(scenes[1]), .shot(2), .shot(3), .scene(scenes[2]), .shot(4), .shot(5)])
        XCTAssertEqual(BreakdownList.detail(of: scenes[1]), "shots 3–4 · \(BreakdownList.lengthText(scenes[1].end - scenes[1].start))")
        XCTAssertTrue(BreakdownList.summary(BreakdownList.rows(of: breakdown), scenes: 3).hasPrefix("6 shots in 3 scenes · "))
        XCTAssertTrue(BreakdownList.summary(BreakdownList.rows(of: breakdown)).hasPrefix("6 shots · "))
        // A scene that opens on the third shot: the first two stand under no head, and a scene of one shot says so.
        let late = [BreakdownList.SceneRow(name: "end", note: "", shots: 2..<3, start: 0, end: 1, address: SceneFile.Address([.key("scene"), .key("end")]))]
        XCTAssertEqual(BreakdownList.lines(shots: 3, scenes: late), [.shot(0), .shot(1), .scene(late[0]), .shot(2)])
        XCTAssertEqual(BreakdownList.detail(of: late[0]), "shot 3 · 1.0 s")
        XCTAssertEqual(BreakdownList.lines(shots: 2, scenes: []), [.shot(0), .shot(1)])
    }

    func testTheExamplesRowsAreTheEnginesShots() throws {
        let breakdown = try example()
        let rows = BreakdownList.rows(of: breakdown)
        XCTAssertEqual(rows.map(\.number), [1, 2, 3, 4, 5, 6])
        XCTAssertEqual(rows.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(rows.map(\.kind), [.scene, .camera, .split, .overlay, .camera, .scene])
        XCTAssertEqual(rows.map(\.note), ["The title over a held beat", "Hello to camera", "The three numbers beside the speaker",
                                          "A thought over the speaker", "Back to camera to wrap up", "The end card"])
        XCTAssertEqual(rows.map(\.side), [nil, nil, .left, nil, nil, nil])
        XCTAssertEqual(rows.map(\.given), [2.5, nil, nil, nil, nil, 3])
        XCTAssertEqual(rows.map(\.holds), [true, false, true, true, false, true])
        XCTAssertEqual(rows.map(\.address.description), ["shot.open", "shot.hello", "shot.numbers", "shot.quiet", "shot.back", "shot.close"])
        for (row, shot) in zip(rows, breakdown.shots) {
            XCTAssertEqual(row.firstWords, shot.firstWords)
            XCTAssertEqual(row.start, shot.start)
            XCTAssertEqual(row.end, shot.end)
            XCTAssertEqual(row.length, shot.length)
        }
        XCTAssertEqual(rows[0].firstWords, "")
        XCTAssertTrue(rows[1].firstWords.hasPrefix("Every video starts"), rows[1].firstWords)
        XCTAssertEqual(rows[1].firstWords.split(separator: " ").count, 8)
        XCTAssertEqual(rows[0].length, 2.5, accuracy: 1e-9)
    }

    /// A shot whose cue the words no longer say, as the app loads it, leniently: its row carries why, and stands
    /// where the next shot starts, holding no time; every other row carries nothing.
    func testBrokenRow() throws {
        for name in ["breakdown.liven", "breakdown.txt", "breakdown.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
        let scene = folder.appendingPathComponent("breakdown.liven")
        var file = try SceneFile(contentsOf: scene)
        try file.set("words nobody says", at: SceneFile.Address([.key("shot"), .key("quiet"), .key("cue")]))
        try file.save()
        let rows = BreakdownList.rows(of: try XCTUnwrap(try loadDrawing(scene: scene, lenient: true).breakdown))
        let quiet = try XCTUnwrap(rows.first { $0.name == "quiet" })
        let message = try XCTUnwrap(quiet.broken)
        XCTAssertTrue(message.contains("words nobody says"), message)
        XCTAssertEqual(quiet.length, 0)
        XCTAssertEqual(rows.filter { $0.broken != nil }.map(\.name), ["quiet"])
    }

    func testAStageIsReadFromTheShotAndWhetherTheWordsWereHeard() throws {
        // Estimated: what holds something is drawn, and a camera shot is proposed.
        XCTAssertEqual(BreakdownList.rows(of: try example()).map(\.stage), [.drawn, .proposed, .drawn, .drawn, .proposed, .drawn])
        // Heard: all of them are timed, the camera shots too.
        XCTAssertEqual(BreakdownList.rows(of: try heardExample()).map(\.stage), Array(repeating: .timed, count: 6))
        // A shot of any drawn kind that holds nothing is proposed whatever the words are.
        let empty = "size = [400, 400]\n[shot.a]\nkind = \"scene\"\n[shot.b]\nkind = \"split\"\ncue = \"alpha\"\n"
        for estimated in [true, false] {
            let breakdown = try breakdown(empty, estimated: estimated)
            XCTAssertEqual(breakdown.heard, !estimated)
            XCTAssertEqual(BreakdownList.rows(of: breakdown).map(\.stage), [.proposed, .proposed])
            for shot in breakdown.shots {
                XCTAssertEqual(BreakdownList.stage(of: shot, heard: !estimated), .proposed)
            }
        }
        // The stage is the function's alone: the same shot with the words heard or not.
        let shots = try example().shots
        XCTAssertEqual(BreakdownList.stage(of: shots[0], heard: true), .timed)
        XCTAssertEqual(BreakdownList.stage(of: shots[0], heard: false), .drawn)
        XCTAssertEqual(BreakdownList.stage(of: shots[1], heard: true), .timed)
        XCTAssertEqual(BreakdownList.stage(of: shots[1], heard: false), .proposed)
        XCTAssertEqual(BreakdownList.help(for: .proposed, kind: .camera), "A camera shot is never drawn.")
    }

    func testARowCarriesAPipsWindowAnOverlaysScrimAndFootageIsNeverDrawn() throws {
        let text = """
        size = [400, 400]
        [breakdown]
        corner = "top-left"
        scrim = { opacity = 0.4 }
        [shot.a]
        kind = "pip"
        inset = 0.2
        [[shot.a.shape]]
        kind = "rect"
        size = [10, 10]
        at = [20, 20]
        [shot.b]
        kind = "overlay"
        cue = "alpha"
        scrim = { opacity = 0 }
        [shot.c]
        kind = "footage"
        length = 2
        [shot.d]
        kind = "overlay"
        length = 2

        """
        for estimated in [true, false] {
            let rows = BreakdownList.rows(of: try breakdown(text, estimated: estimated))
            XCTAssertEqual(rows[0].pip, Breakdown.PiP(corner: .topLeft, inset: 0.2, window: .rect), "its own inset over the video's corner")
            XCTAssertNil(rows[0].scrim)
            XCTAssertEqual(rows[1].scrim, 0, "a lower third's clear scrim")
            XCTAssertNil(rows[1].pip)
            XCTAssertEqual(rows[3].scrim, 0.4, "the video's scrim where the shot writes none")
            // Footage is never drawn: proposed until the words are heard, then timed, as a camera shot is.
            XCTAssertEqual(rows[2].stage, estimated ? .proposed : .timed)
            XCTAssertEqual(rows[0].stage, estimated ? .drawn : .timed)
        }
        XCTAssertEqual(BreakdownList.help(for: .proposed, kind: .footage), "A footage shot is never drawn: its picture comes from elsewhere.")
    }

    func testTheSummaryAndTheLengths() throws {
        let rows = BreakdownList.rows(of: try example())
        let end = try XCTUnwrap(rows.last).end
        XCTAssertEqual(BreakdownList.summary(rows), "6 shots · 2 proposed, 4 drawn · \(BreakdownList.clockText(end))")
        XCTAssertEqual(BreakdownList.summary(BreakdownList.rows(of: try heardExample())), "6 shots · 6 timed · \(BreakdownList.clockText(end))")
        XCTAssertEqual(BreakdownList.summary(Array(rows.prefix(1))), "1 shot · 1 drawn · 0:03")
        XCTAssertEqual(BreakdownList.summary([]), "0 shots · 0:00")
        XCTAssertEqual(BreakdownList.lengthText(12.44), "12.4 s")
        XCTAssertEqual(BreakdownList.lengthText(3), "3.0 s")
        XCTAssertEqual(BreakdownList.clockText(48.2), "0:48")
        XCTAssertEqual(BreakdownList.clockText(125), "2:05")
    }

    func testTheSelectionIsNamesInTheListsOrder() throws {
        let breakdown = try example()
        var shots = ShotSelection()
        XCTAssertNil(shots.chosen)
        shots.select(["quiet"], in: breakdown)
        XCTAssertEqual(shots.chosen, "quiet")
        // Several, picked in any order, stand in the list's; several is no chosen shot.
        shots.select(["close", "hello", "nowhere"], in: breakdown)
        XCTAssertEqual(shots.names, ["hello", "close"])
        XCTAssertNil(shots.chosen)
        // A reload that lost a name drops it and keeps the rest in order.
        let fewer = try self.breakdown("size = [400, 400]\n[shot.close]\nkind = \"camera\"\n[shot.b]\nkind = \"camera\"\ncue = \"alpha\"\n", estimated: true)
        shots.resolve(in: fewer)
        XCTAssertEqual(shots.names, ["close"])
        XCTAssertEqual(shots.chosen, "close")
        // A rename is followed.
        shots.renamed("close", to: "end")
        XCTAssertEqual(shots.names, ["end"])
        // A scene with no breakdown has no shot selected.
        shots.resolve(in: nil)
        XCTAssertEqual(shots.names, [])
    }

    func testAShotsFramesAtThirtyFramesASecond() throws {
        let timeline = Timeline(fps: 30, frames: 300)
        // A shot starting and ending on frames: its first frame is its start's, its last the one before its end's.
        XCTAssertEqual(ShotFrames.range(start: 2.5, end: 5, in: timeline), 75...149)
        XCTAssertEqual(ShotFrames.range(start: 0, end: 2.5, in: timeline), 0...74)
        // Starting between frames, it begins on the next; ending between frames, it holds the frame its end is in.
        XCTAssertEqual(ShotFrames.range(start: 2.51, end: 5.01, in: timeline), 76...150)
        // Sums that fall a hair off a frame are read as on it.
        XCTAssertEqual(ShotFrames.range(start: 0.1 + 0.2, end: 0.7 + 0.1 + 0.2, in: timeline), 9...29)
        // Inside the timeline, and never empty.
        XCTAssertEqual(ShotFrames.range(start: 9, end: 12, in: timeline), 270...299)
        XCTAssertEqual(ShotFrames.range(start: 1, end: 1.001, in: timeline), 30...30)
        XCTAssertEqual(ShotFrames.range(start: 20, end: 30, in: timeline), 299...299)

        let breakdown = try example()
        let whole = Timeline(fps: 30, frames: Int((breakdown.end * 30).rounded(.up)))
        XCTAssertEqual(ShotFrames.first(of: breakdown.shots[0], in: whole), 0)
        XCTAssertEqual(ShotFrames.first(of: breakdown.shots[1], in: whole), 75)
        // Each shot's frames run on from the one before, with none shared and none left out.
        let ranges = breakdown.shots.map { ShotFrames.range(of: $0, in: whole) }
        for (a, b) in zip(ranges, ranges.dropFirst()) { XCTAssertEqual(a.upperBound + 1, b.lowerBound) }
    }

    func testAChosenShotsFramesAreTheOnesTheEngineDrawsAsIt() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let breakdown = try XCTUnwrap(drawing.breakdown)
        let timeline = Timeline(fps: drawing.env.fps, frames: drawing.frames)
        for (i, shot) in breakdown.shots.enumerated() {
            let range = ShotFrames.range(of: i, in: drawing, timeline: timeline)
            // The frame a chosen shot puts the playhead on, and every frame Play Shot Only plays, is drawn as that
            // shot, and the Breakdown tab and the Storyboard mark that shot as the one the playhead is in.
            for f in [range.lowerBound, range.upperBound] {
                XCTAssertEqual(breakdown.shot(at: timeline.time(of: f)), i, "\(shot.name) frame \(f)")
            }
            XCTAssertEqual(range.lowerBound, try XCTUnwrap(drawing.shotFrames)[i].lowerBound)
        }
    }

    func testTheTabsAWindowShows() {
        XCTAssertEqual(SidebarTab.allCases.map(\.rawValue), [0, 1, 2])
        XCTAssertEqual(SidebarTab.allCases.map(\.title), ["Message", "Cast", "Breakdown"])
        XCTAssertEqual(SidebarTab.allCases.map(\.key), ["k", "l", "b"])
        XCTAssertEqual(SidebarTab.shown(castMember: false), [.assistant, .cast, .breakdown])
        XCTAssertEqual(SidebarTab.shown(castMember: true), [.assistant, .cast])
        XCTAssertEqual(SidebarTab.breakdown.shown(castMember: true), .assistant)
        XCTAssertEqual(SidebarTab.breakdown.shown(castMember: false), .breakdown)
        XCTAssertEqual(SidebarTab.cast.shown(castMember: true), .cast)
        XCTAssertEqual(WindowPart.breakdown.title, "Breakdown")
        XCTAssertEqual(WindowPart.breakdown.key, "")
        XCTAssertEqual(WindowPart.allCases.map(\.key), ["1", "0", "5", "2", "3", "", "4", "", ""])
    }
}
