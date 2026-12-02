import XCTest
@testable import LivenKit

/// A breakdown seen as boards: one a shot, in order, with its words, its markers, its length against the longest
/// shot's and its board frame, the fullest by default or the one a shot's `board` key pins.
final class StoryboardTests: XCTestCase {
    var folder: URL!
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-storyboard-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["breakdown.liven", "breakdown.txt", "breakdown.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    var example: URL { folder.appendingPathComponent("breakdown.liven") }

    func scene(_ url: URL? = nil, words: URL? = nil, lenient: Bool = false) throws -> Scene {
        try XCTUnwrap(try loadDrawing(scene: url ?? example, words: words, lenient: lenient) as? Scene)
    }

    /// The example with `value` written as `shot.<shot>.board`.
    func pinned(_ shot: String, _ value: Any) throws -> URL {
        var file = try SceneFile(contentsOf: example)
        try file.set(value, at: SceneFile.Address([.key("shot"), .key(shot), .key("board")]))
        try file.save()
        return example
    }

    func refusal(_ shot: String, _ value: Any, file: StaticString = #filePath, line: UInt = #line) throws -> String {
        try? FileManager.default.removeItem(at: example)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.liven"), to: example)
        let url = try pinned(shot, value)
        do {
            _ = try loadDrawing(scene: url)
            XCTFail("the scene loaded", file: file, line: line)
            return ""
        } catch {
            return "\(error)"
        }
    }

    func board(_ s: Storyboard, _ name: String) throws -> Storyboard.Board {
        try XCTUnwrap(s.boards.first { $0.name == name })
    }

    func testBoardsOfTheExample() throws {
        let scene = try scene()
        let breakdown = try XCTUnwrap(scene.breakdown)
        let storyboard = try XCTUnwrap(scene.storyboard)
        let words = try XCTUnwrap(scene.env.narration).words
        XCTAssertEqual(storyboard.boards.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(storyboard.boards.map(\.number), [1, 2, 3, 4, 5, 6])
        XCTAssertEqual(storyboard.boards.map(\.kind), breakdown.shots.map(\.kind))
        XCTAssertEqual(storyboard.boards.map(\.note), breakdown.shots.map(\.note))
        XCTAssertTrue(storyboard.notes.isEmpty)
        for (b, shot) in zip(storyboard.boards, breakdown.shots) {
            XCTAssertEqual(b.start, shot.start)
            XCTAssertEqual(b.end, shot.end)
            XCTAssertEqual(b.caption, shot.words.map { words[$0].map(\.text).joined(separator: " ") } ?? "", b.name)
            XCTAssertEqual(b.share, b.length / storyboard.longest, accuracy: 1e-9, b.name)
            XCTAssertEqual(b.pin, .worked, b.name)
            XCTAssertNil(b.broken)
            for w in b.words { XCTAssertTrue(w.start >= b.start && w.start < b.end, "\(b.name) \(w.text)") }
        }
        XCTAssertEqual(storyboard.longest, breakdown.shots.map(\.length).max())
        XCTAssertEqual(storyboard.boards.map(\.share).max(), 1)
        // The title and the end card are added time: nothing is spoken across them.
        XCTAssertEqual(try board(storyboard, "open").caption, "")
        XCTAssertEqual(try board(storyboard, "close").caption, "")
        XCTAssertTrue(try board(storyboard, "hello").caption.hasPrefix("Every video starts"))
        // The numbers' three markers are inside it, in its own time; no shot's own marker is a tick.
        let numbers = try board(storyboard, "numbers")
        XCTAssertEqual(numbers.markers.map(\.name), ["hundred", "forty", "six"])
        for m in numbers.markers { XCTAssertTrue(m.time > 0 && m.time < numbers.length, m.name) }
        XCTAssertTrue(try board(storyboard, "hello").markers.isEmpty)
        XCTAssertNil(try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml")).storyboard)
    }

    /// The fullest frame, not the last: the title and the thought leave on `cut`, so their boards are drawn before
    /// they go; the numbers board waits for the last number; the camera's is its card, its first frame.
    func testDefaultFrames() throws {
        let scene = try scene()
        let storyboard = try XCTUnwrap(scene.storyboard)
        let frames = try XCTUnwrap(scene.shotFrames)
        for (k, b) in storyboard.boards.enumerated() {
            let f = try XCTUnwrap(b.frame, b.name)
            XCTAssertTrue(frames[k].contains(f), b.name)
            XCTAssertEqual(try XCTUnwrap(b.time), Double(f) / scene.env.fps, accuracy: 1e-9)
        }
        let open = try board(storyboard, "open")
        // Both lines have landed (the subtitle appears at 0.6) and neither has started to leave (at `cut-0.5`).
        XCTAssertGreaterThan(try XCTUnwrap(open.ownTime), 0.6)
        XCTAssertLessThan(try XCTUnwrap(open.ownTime), open.length - 0.5)
        XCTAssertLessThan(try XCTUnwrap(open.frame), frames[0].upperBound - 1)
        let quiet = try board(storyboard, "quiet")
        XCTAssertGreaterThan(try XCTUnwrap(quiet.ownTime), 0.3)
        XCTAssertLessThan(try XCTUnwrap(quiet.ownTime), quiet.length - 0.4)
        let numbers = try board(storyboard, "numbers")
        XCTAssertGreaterThan(try XCTUnwrap(numbers.ownTime), try XCTUnwrap(numbers.markers.last).time)
        XCTAssertEqual(try board(storyboard, "hello").frame, frames[1].lowerBound)
        XCTAssertEqual(try board(storyboard, "back").frame, frames[4].lowerBound)
        // Drawn at its board frame, the title is there; at the shot's last frame it has gone.
        let fps = scene.env.fps
        func lit(_ f: Int) throws -> Int {
            let image = try scene.image(at: Double(f) / fps, panels: [])
            let ctx = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            let data = ctx.data!.assumingMemoryBound(to: UInt8.self)
            // The title's band, rows from the top as the bitmap holds them; count its bright pixels.
            var n = 0
            let y0 = 840, y1 = 960
            for y in y0..<y1 { for x in stride(from: 0, to: image.width, by: 2) {
                let p = (y * ctx.bytesPerRow) + x * 4
                if Int(data[p]) + Int(data[p + 1]) + Int(data[p + 2]) > 600 { n += 1 }
            } }
            return n
        }
        XCTAssertGreaterThan(try lit(try XCTUnwrap(open.frame)), 100)
        XCTAssertEqual(try lit(frames[0].upperBound - 1), 0)
    }

    func testPinBySecondsAndByMarker() throws {
        _ = try pinned("numbers", 1.0)
        var storyboard = try XCTUnwrap(try scene().storyboard)
        var numbers = try board(storyboard, "numbers")
        XCTAssertEqual(numbers.pin, .pinned)
        XCTAssertEqual(try XCTUnwrap(numbers.ownTime), 1.0, accuracy: 1 / 30 + 1e-9)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(numbers.ownTime), 1.0 - 1e-9)

        _ = try pinned("numbers", "forty")
        storyboard = try XCTUnwrap(try scene().storyboard)
        numbers = try board(storyboard, "numbers")
        let forty = try XCTUnwrap(numbers.markers.first { $0.name == "forty" }).time
        XCTAssertEqual(numbers.pin, .pinned)
        XCTAssertEqual(try XCTUnwrap(numbers.ownTime), forty, accuracy: 1 / 30 + 1e-9)

        // The take retimed: every word from "forty" on a second later. The marker moves, and the board with it.
        let words = try NarrationWords.read(folder.appendingPathComponent("breakdown.words.json"))
        let at = try XCTUnwrap(words.words.firstIndex { $0.text.lowercased().hasPrefix("forty") })
        var list: [[String: Any]] = []
        for (i, w) in words.words.enumerated() {
            let d = i >= at ? 1.0 : 0
            list.append(["text": w.text, "start": w.start + d, "end": w.end + d])
        }
        let retimed = folder.appendingPathComponent("retimed.words.json")
        try JSONSerialization.data(withJSONObject: ["source": "breakdown.txt", "estimated": true, "words": list]).write(to: retimed)
        let moved = try board(try XCTUnwrap(try scene(words: retimed).storyboard), "numbers")
        let movedForty = try XCTUnwrap(moved.markers.first { $0.name == "forty" }).time
        XCTAssertEqual(movedForty, forty + 1, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(moved.ownTime), movedForty, accuracy: 1 / 30 + 1e-9)
    }

    /// A marker no longer there, or outside the shot, draws the default and is noted in `liven check`; it fails nothing.
    func testMissingMarkerIsNoted() throws {
        let default_ = try board(try XCTUnwrap(try scene().storyboard), "quiet")
        _ = try pinned("quiet", "nowhere")
        let storyboard = try XCTUnwrap(try scene().storyboard)
        let quiet = try board(storyboard, "quiet")
        XCTAssertEqual(quiet.pin, .missing("nowhere"))
        XCTAssertEqual(quiet.frame, default_.frame)
        XCTAssertEqual(storyboard.notes.count, 1)
        XCTAssertTrue(storyboard.notes[0].contains("`shot.quiet.board` names `nowhere`"), storyboard.notes[0])
        // `liven check` says so under its note, and the scene still draws.
        let summary = try scene().summary
        let head = try XCTUnwrap(summary.firstIndex { $0.hasPrefix("note: boards whose `board` names no marker") })
        XCTAssertEqual(summary[head + 1], "  " + storyboard.notes[0])
        // The numbers' marker `six` is a marker, but not inside the thought's shot.
        _ = try pinned("quiet", "six")
        XCTAssertEqual(try board(try XCTUnwrap(try scene().storyboard), "quiet").pin, .missing("six"))
    }

    func testRefusals() throws {
        var r = try refusal("hello", 1.0)
        XCTAssertTrue(r.contains("`shot.hello.board` is in a camera shot"), r)
        r = try refusal("numbers", true)
        XCTAssertTrue(r.contains("`shot.numbers.board` is true: it is a marker's name"), r)
        r = try refusal("numbers", -1.0)
        XCTAssertTrue(r.contains("`shot.numbers.board` is -1"), r)
        r = try refusal("numbers", "two words")
        XCTAssertTrue(r.contains("which is not a marker's name"), r)
        r = try refusal("numbers", 99.0)
        XCTAssertTrue(r.contains("`shot.numbers.board` is") && r.contains("past the shot's end"), r)
    }

    /// A broken shot's board carries its reason and no frame.
    func testBrokenShotsBoard() throws {
        var file = try SceneFile(contentsOf: example)
        try file.set("words nobody says", at: SceneFile.Address([.key("shot"), .key("quiet"), .key("cue")]))
        try file.save()
        let quiet = try board(try XCTUnwrap(try scene(lenient: true).storyboard), "quiet")
        XCTAssertNotNil(quiet.broken)
        XCTAssertNil(quiet.frame)
        XCTAssertNil(quiet.time)
    }

    /// A footage shot draws nothing, as a camera shot does: its board is its card, its first frame, and it takes no
    /// `board`.
    func testAFootageShotsBoardIsItsCard() throws {
        for name in ["shot-kinds.liven", "shot-kinds.txt", "shot-kinds.words.json"] {
            try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/\(name)"), to: folder.appendingPathComponent(name))
        }
        let url = folder.appendingPathComponent("shot-kinds.liven")
        let kinds = try scene(url)
        let storyboard = try XCTUnwrap(kinds.storyboard)
        let frames = try XCTUnwrap(kinds.shotFrames)
        let k = try XCTUnwrap(storyboard.boards.firstIndex { $0.name == "workshop" })
        XCTAssertEqual(storyboard.boards[k].kind, .footage)
        XCTAssertEqual(storyboard.boards[k].frame, frames[k].lowerBound)

        var file = try SceneFile(contentsOf: url)
        try file.set(1.0, at: SceneFile.Address([.key("shot"), .key("workshop"), .key("board")]))
        try file.save()
        XCTAssertThrowsError(try loadDrawing(scene: url)) { error in
            XCTAssertTrue("\(error)".contains("`shot.workshop.board` is in a footage shot, whose board is its card"), "\(error)")
        }
    }

    /// A shot that writes `board` is read through `SceneFile` and saved again untouched.
    func testBoardRoundTrips() throws {
        let text = try String(contentsOf: example, encoding: .utf8)
            .replacingOccurrences(of: "cue = \"three numbers tell\"\n", with: "cue = \"three numbers tell\"\nboard = \"forty\"\n")
        let file = try SceneFile(text: text)
        XCTAssertEqual(file.text, text)
        try text.write(to: example, atomically: true, encoding: .utf8)
        XCTAssertEqual(try scene().breakdown?.shots[2].board, .marker("forty"))
        var edited = try SceneFile(contentsOf: example)
        try edited.set(1.5, at: SceneFile.Address([.key("shot"), .key("numbers"), .key("board")]))
        XCTAssertEqual(edited.text, text.replacingOccurrences(of: "board = \"forty\"", with: "board = 1.5"))
    }

    /// The sheet of a breakdown with no scenes: an even grid in reading order, six tall boards to a row, every cell
    /// the same size, under a title.
    func testSheetLayout() throws {
        let scene = try scene()
        var storyboard = try XCTUnwrap(scene.storyboard)
        storyboard.sections = []
        let sheet = StoryboardSheet(storyboard, frameWidth: 1080, frameHeight: 1920)
        XCTAssertEqual(sheet.columns, 6)
        XCTAssertEqual(sheet.cells.count, 6)
        XCTAssertEqual(sheet.pictureSize, CGSize(width: 203, height: 360))
        let w = Double(StoryboardSheet.leastWidth), g = Double(StoryboardSheet.gutter)
        for (k, cell) in sheet.cells.enumerated() {
            XCTAssertEqual(cell.rect.size, sheet.cells[0].rect.size)
            XCTAssertEqual(cell.rect.minX, g + Double(k) * (w + g))
            XCTAssertEqual(cell.rect.minY, Double(StoryboardSheet.title) + g)
            XCTAssertEqual(cell.picture.midX, cell.rect.midX)
            XCTAssertEqual(cell.head.maxY, cell.picture.minY)
            XCTAssertEqual(cell.picture.maxY, cell.bar.minY)
            XCTAssertEqual(cell.bar.maxY, cell.caption.minY)
            XCTAssertEqual(cell.caption.maxY, cell.rect.maxY)
        }
        XCTAssertEqual(sheet.width, 6 * Int(w) + 7 * Int(g))
        XCTAssertEqual(sheet.height, StoryboardSheet.title + Int(sheet.cells[0].rect.height) + 2 * Int(g))
        // Four columns asked: two rows, the fifth board starting the second.
        let four = StoryboardSheet(storyboard, frameWidth: 1080, frameHeight: 1920, columns: 4)
        XCTAssertEqual(four.cells[4].rect.minX, four.cells[0].rect.minX)
        XCTAssertEqual(four.cells[4].rect.minY, four.cells[0].rect.maxY + g)
        // A wide frame takes three to a row.
        XCTAssertEqual(StoryboardSheet(storyboard, frameWidth: 1920, frameHeight: 1080).columns, 3)
        XCTAssertEqual(sheet.heads, [])
    }

    /// The example's scenes: three sections of two boards, each scene's boards starting a row of their own under its
    /// band, which names the scene and its note.
    func testSheetHeadsTheScenes() throws {
        let storyboard = try XCTUnwrap(try scene().storyboard)
        XCTAssertEqual(storyboard.sections.map(\.name), ["opening", "story", "wrap"])
        XCTAssertEqual(storyboard.sections.map(\.boards), [0..<2, 2..<4, 4..<6])
        XCTAssertEqual(storyboard.sections[0].note, "The title, then hello")
        let sheet = StoryboardSheet(storyboard, frameWidth: 1080, frameHeight: 1920)
        let g = Double(StoryboardSheet.gutter), band = Double(StoryboardSheet.sceneHead)
        XCTAssertEqual(sheet.columns, 2, "no wider than the largest scene")
        XCTAssertEqual(sheet.heads.map(\.name), ["opening", "story", "wrap"])
        XCTAssertEqual(sheet.heads.map(\.note), ["The title, then hello", "The numbers and a thought", "Back to camera and the end card"])
        XCTAssertEqual(sheet.cells.map(\.index), Array(0..<6))
        for (s, head) in sheet.heads.enumerated() {
            let first = sheet.cells[2 * s], second = sheet.cells[2 * s + 1]
            XCTAssertEqual(first.rect.minY, head.rect.maxY, "a scene's boards start under its band")
            XCTAssertEqual(first.rect.minX, g, "and at the row's start")
            XCTAssertEqual(second.rect.minY, first.rect.minY)
            if s > 0 { XCTAssertEqual(head.rect.minY, sheet.cells[2 * s - 1].rect.maxY + g) }
        }
        let cellH = sheet.cells[0].rect.height
        XCTAssertEqual(Double(sheet.height), Double(StoryboardSheet.title) + g + 3 * (band + cellH + g))
        // Shots before the first scene stand under no band.
        var late = storyboard
        late.sections = [Storyboard.Section(name: nil, note: nil, boards: 0..<2), Storyboard.Section(name: "rest", note: nil, boards: 2..<6)]
        let partly = StoryboardSheet(late, frameWidth: 1080, frameHeight: 1920)
        XCTAssertEqual(partly.heads.map(\.name), ["rest"])
        XCTAssertEqual(partly.cells[0].rect.minY, Double(StoryboardSheet.title) + g)
        XCTAssertEqual(partly.cells[2].rect.minY, partly.heads[0].rect.maxY)
    }

    /// A bar is drawn against the longest shot's: its length its share of the track, a tick a marker, and the pin
    /// where the board frame stands, solid only when pinned.
    func testBars() throws {
        let storyboard = try XCTUnwrap(try scene().storyboard)
        let width = 240.0, track = width - StoryboardSheet.lengthLabel
        let longest = try XCTUnwrap(storyboard.boards.max { $0.length < $1.length })
        XCTAssertEqual(StoryboardSheet.bar(longest, width: width).length, track, accuracy: 1e-9)
        let numbers = try board(storyboard, "numbers")
        let bar = StoryboardSheet.bar(numbers, width: width)
        XCTAssertEqual(bar.track, track)
        XCTAssertEqual(bar.length, track * numbers.length / storyboard.longest, accuracy: 1e-9)
        XCTAssertEqual(bar.ticks.count, 3)
        for (t, m) in zip(bar.ticks, numbers.markers) { XCTAssertEqual(t, bar.length * m.time / numbers.length, accuracy: 1e-9) }
        XCTAssertEqual(try XCTUnwrap(bar.pin), bar.length * (try XCTUnwrap(numbers.ownTime)) / numbers.length, accuracy: 1e-9)
        XCTAssertFalse(bar.solid)
        XCTAssertEqual(StoryboardSheet.length(numbers), Strip.label(numbers.length))
        XCTAssertEqual(StoryboardSheet.headLine(numbers), "3  split  numbers")

        _ = try pinned("numbers", "forty")
        let pinned = try board(try XCTUnwrap(try scene().storyboard), "numbers")
        XCTAssertTrue(StoryboardSheet.bar(pinned, width: width).solid)
    }

    /// The sheet is drawn whole, and a scene with no breakdown has none.
    func testSheetImage() throws {
        let drawing = try loadDrawing(scene: example, lenient: true, cards: true)
        let image = try drawing.storyboardSheet(title: "breakdown.liven")
        let sheet = StoryboardSheet(try XCTUnwrap(drawing.storyboard), frameWidth: drawing.env.width, frameHeight: drawing.env.height)
        XCTAssertEqual(image.width, sheet.width)
        XCTAssertEqual(image.height, sheet.height)
        XCTAssertThrowsError(try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml")).storyboardSheet(title: "hello")) {
            XCTAssertTrue("\($0)".contains("has no storyboard"))
        }
    }
}
