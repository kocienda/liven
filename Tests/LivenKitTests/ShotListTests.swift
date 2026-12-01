import XCTest
@testable import LivenKit

/// A breakdown's shot list over `Examples/breakdown.liven`: its rows on the video's timeline and the animatic's,
/// timecode at the whole and the fractional rates, the estimate's line, the movies it names and the JSON read back.
final class ShotListTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shot-list-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    var example: URL { package.appendingPathComponent("Examples/breakdown.liven") }

    func breakdown(fps: String? = nil) throws -> Drawing {
        guard let fps else { return try loadDrawing(scene: example) }
        let text = try String(contentsOf: example, encoding: .utf8).replacingOccurrences(of: "fps = 30\n", with: "fps = \(fps)\n")
        return try loadDrawing(text: text, at: example)
    }

    func testTimecode() {
        XCTAssertEqual(ShotList.timecode(0, nominal: 30), "00:00:00:00")
        XCTAssertEqual(ShotList.timecode(75, nominal: 30), "00:00:02:15")
        XCTAssertEqual(ShotList.timecode(3600 * 30 + 61, nominal: 30), "01:00:02:01")
        XCTAssertEqual(ShotList.timecode(24 * 61, nominal: 24), "00:01:01:00")
        XCTAssertEqual(ShotList.slateFrames(fps: 30), 30)
        XCTAssertEqual(ShotList.slateFrames(fps: 30000.0 / 1001), 30)
        XCTAssertEqual(ShotList.slateFrames(fps: 23.976), 24)
    }

    func testRowsOnBothTimelines() throws {
        let d = try breakdown()
        let ranges = try XCTUnwrap(d.shotFrames)
        let list = try ShotList(d, movies: .prores)
        XCTAssertEqual(list.rows.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(list.rows.map(\.kind), ["scene", "camera", "split", "overlay", "camera", "scene"])
        XCTAssertEqual(list.rows.map(\.movie), ["01-open.mov", nil, "03-numbers.mov", "04-quiet.mov", nil, "06-close.mov"])
        XCTAssertEqual(list.slateFrames, 30)
        XCTAssertEqual(list.video.frame, d.frames)
        XCTAssertEqual(list.animatic.frame, d.frames + 6 * 30)
        for (i, row) in list.rows.enumerated() {
            // The video's own: the shot's frames.
            XCTAssertEqual(row.video.in.frame, ranges[i].lowerBound)
            XCTAssertEqual(row.video.out.frame, ranges[i].upperBound)
            XCTAssertEqual(row.video.length.frame, ranges[i].count)
            XCTAssertEqual(row.video.in.seconds, Double(ranges[i].lowerBound) / 30, accuracy: 1e-12)
            // The animatic's: the slates before it and its own.
            XCTAssertEqual(row.slate.frame, ranges[i].lowerBound + 30 * i)
            XCTAssertEqual(row.animatic.in.frame, ranges[i].lowerBound + 30 * (i + 1))
            XCTAssertEqual(row.animatic.length, row.video.length)
            if i > 0 {
                XCTAssertEqual(row.video.in, list.rows[i - 1].video.out)
                XCTAssertEqual(row.slate, list.rows[i - 1].animatic.out)
            }
        }
        // The title adds two and a half seconds: the speaker starts at 2.5 s, 00:00:02:15, and 3.5 s in the animatic.
        XCTAssertEqual(list.rows[1].video.in.timecode, "00:00:02:15")
        XCTAssertEqual(list.rows[1].animatic.in.timecode, "00:00:04:15")
        XCTAssertEqual(list.rows.last?.animatic.out, list.animatic)
    }

    func testLinesSpokenInEachShot() throws {
        let list = try ShotList(try breakdown(), movies: .prores)
        let first = try XCTUnwrap(try breakdown().breakdown?.shots[1].firstWords)
        XCTAssertTrue(list.rows[1].lines.joined(separator: " ").hasPrefix(first), list.rows[1].lines.joined(separator: " / "))
        // The title and the end card add time and say nothing.
        XCTAssertEqual(list.rows[0].lines, [])
        XCTAssertEqual(list.rows[5].lines, [])
        // Every word of the narration is in exactly one shot's lines.
        let d = try breakdown()
        let all = try XCTUnwrap(d.env.narration).words.map(\.text).joined(separator: " ")
        XCTAssertEqual(list.rows.flatMap(\.lines).joined(separator: " "), all)
    }

    func testMoviesNamedByFormatOrNone() throws {
        let d = try breakdown()
        XCTAssertEqual(try ShotList(d, movies: .h264).rows.compactMap(\.movie), ["01-open.mp4", "03-numbers.mp4", "04-quiet.mp4", "06-close.mp4"])
        XCTAssertEqual(try ShotList(d, movies: nil).rows.compactMap(\.movie), [])
    }

    func testTheEstimateAndTheHead() throws {
        let list = try ShotList(try breakdown(), movies: .prores)
        XCTAssertTrue(list.estimated)
        let md = list.markdown(title: "breakdown")
        let lines = md.components(separatedBy: "\n")
        XCTAssertEqual(lines[0], "# Shot list: breakdown")
        XCTAssertTrue(lines[2].hasPrefix("6 shots at 30 fps: the video runs "), lines[2])
        XCTAssertEqual(lines[4], "An in is a shot's first frame and an out the frame after its last. Timecode is non-drop frame.")
        XCTAssertEqual(lines[6], "**The times are estimated from a speaking rate, not heard in a take.** They move when a take is transcribed.")
        XCTAssertTrue(md.contains("| 2 | camera | hello | — | 00:00:02:15 |"), md)
        XCTAssertTrue(md.contains("## 2 · hello (camera)\n"))
        XCTAssertTrue(md.contains("Movie: none, the camera's"))
        XCTAssertTrue(md.contains("Movie: `03-numbers.mov`"))
    }

    func testAFractionalRateSaysHowItCounts() throws {
        let list = try ShotList(try breakdown(fps: "29.97"), movies: .prores)
        XCTAssertEqual(list.nominal, 30)
        XCTAssertEqual(list.slateFrames, 30)
        let md = list.markdown(title: "breakdown")
        XCTAssertTrue(md.contains("at 29.97 fps"), md)
        XCTAssertTrue(md.contains("Timecode is non-drop frame, counted at 30 frames a second for a scene that runs at 29.97."), md)
        // Seconds are the movie's: a frame at 29.97 is stamped at exactly 1001/30000 s a frame.
        XCTAssertEqual(list.rows[1].video.in.seconds, Double(list.rows[1].video.in.frame) * 1001 / 30000, accuracy: 1e-12)
    }

    func testAnEmptyShotIsListedWithWhy() throws {
        let text = """
        size = [200, 200]
        fps = 10

        [shot.hello]
        kind = "camera"
        length = 1

        [shot.later]
        kind = "scene"
        note = "The logo, to be drawn."
        length = 1
        """
        let list = try ShotList(try loadDrawing(text: text, at: scratch.appendingPathComponent("two.liven")), movies: .prores)
        XCTAssertFalse(list.estimated)
        XCTAssertNil(list.rows[1].movie)
        XCTAssertEqual(list.rows[1].omitted, "holds nothing yet")
        let md = list.markdown(title: "two")
        XCTAssertFalse(md.contains("estimated"))
        XCTAssertTrue(md.contains("## 2 · later (scene)\n\nThe logo, to be drawn.\n\nMovie: none, it holds nothing yet"), md)
    }

    func testWrittenAndReadBack() throws {
        let list = try ShotList(try breakdown(), movies: .prores)
        let files = try list.write(into: scratch.appendingPathComponent("out"), title: "breakdown")
        XCTAssertEqual(files.map(\.lastPathComponent), ["shots.md", "shots.json"])
        XCTAssertEqual(try String(contentsOf: files[0], encoding: .utf8), list.markdown(title: "breakdown"))
        let read = try JSONDecoder().decode(ShotList.self, from: Data(contentsOf: files[1]))
        XCTAssertEqual(read, list)
        // The JSON carries each time readable as well as by frame.
        let raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: files[1])) as? [String: Any])
        let rows = try XCTUnwrap(raw["rows"] as? [[String: Any]])
        let video = try XCTUnwrap(rows[1]["video"] as? [String: Any])
        let start = try XCTUnwrap(video["in"] as? [String: Any])
        XCTAssertEqual(start["timecode"] as? String, "00:00:02:15")
        XCTAssertEqual(start["frame"] as? Int, 75)
        XCTAssertNil(rows[1]["movie"])
    }

    func testAPipsWindowAndFootageAreListed() throws {
        let text = """
        size = [1920, 1080]
        fps = 30

        [breakdown]
        inset = 0.25

        [shot.screen]
        kind = "pip"
        length = 1

          [[shot.screen.shape]]
          kind = "disc"
          at = [960, 540]
          size = 60

        [shot.factory]
        kind = "footage"
        note = "The factory floor"
        length = 1

        [shot.face]
        kind = "pip"
        corner = "top-left"
        window = "disc"
        length = 1

          [[shot.face.shape]]
          kind = "disc"
          at = [960, 540]
          size = 60
        """
        let d = try loadDrawing(text: text, at: scratch.appendingPathComponent("pip.liven"))
        let list = try ShotList(d, movies: .h264)
        XCTAssertEqual(list.rows.map(\.kind), ["pip", "footage", "pip"])
        XCTAssertEqual(list.rows.map(\.movie), ["01-screen.mp4", nil, "03-face.mp4"])
        // 0.25 of 1080 high is 270, 480 wide at 16:9, 43.2 in from the bottom and the right.
        XCTAssertEqual(list.rows[0].window, ShotList.Window(x: 1920 - 43.2 - 480, y: 1080 - 43.2 - 270, width: 480, height: 270, corner: "bottom-right", form: "rect"))
        XCTAssertNil(list.rows[1].window)
        XCTAssertEqual(list.rows[2].window, ShotList.Window(x: 43.2, y: 43.2, width: 270, height: 270, corner: "top-left", form: "disc"))

        let md = list.markdown(title: "pip")
        XCTAssertTrue(md.contains("## 1 · screen (pip)\n\nMovie: `01-screen.mp4`\n\nWindow for the speaker: bottom-right, a rounded rectangle, 480 × 270 px at x 1396.8, y 766.8 from the top left\n"), md)
        XCTAssertTrue(md.contains("## 2 · factory (footage)\n\nThe factory floor\n\nMovie: none, footage from elsewhere\n"), md)
        XCTAssertTrue(md.contains("Window for the speaker: top-left, a circle, 270 × 270 px at x 43.2, y 43.2 from the top left"), md)

        // The JSON carries the window and reads back the same.
        let back = try JSONDecoder().decode(ShotList.self, from: try list.json())
        XCTAssertEqual(back, list)
        let json = String(decoding: try list.json(), as: UTF8.self)
        XCTAssertTrue(json.contains("\"form\" : \"disc\""))
    }

    func testRefusesAPlainScene() throws {
        let plain = try loadDrawing(text: "size = [200, 200]\n", at: scratch.appendingPathComponent("plain.liven"))
        XCTAssertThrowsError(try ShotList(plain, movies: .prores)) {
            XCTAssertEqual("\($0)", "the scene is not a breakdown: it has no `[shot.<name>]` tables, so it has no shot list")
        }
    }
}
