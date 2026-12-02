import LivenAppCore
import LivenKit
import XCTest

/// The Storyboard's grid sizes and the words and bars of its boards.
final class StoryboardGridTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    func testARowFillsThePaneFlushAtItsMargin() {
        // 800 wide, 16 a margin, 14 a gap: 768 of room holds three boards of 220, each stretched to 246.
        XCTAssertEqual(StoryboardGrid.row(width: 800, board: 220, margin: 16, gap: 14), CastGrid.Row(columns: 3, cell: 246))
        for width in stride(from: 300.0, through: 1600, by: 37) {
            for size in [140.0, 220, 333, 420] {
                let row = StoryboardGrid.row(width: width, board: size, margin: 16, gap: 14)
                let used = Double(row.columns) * row.cell + Double(row.columns - 1) * 14
                XCTAssertLessThanOrEqual(used, width - 32, "a row never runs past the right margin")
                XCTAssertGreaterThan(used, width - 32 - Double(row.columns), "and ends within a point a board of it")
                XCTAssertGreaterThanOrEqual(row.cell, min(size, width - 32), "a board is never drawn smaller than asked while one fits")
            }
        }
        XCTAssertEqual(StoryboardGrid.row(width: 100, board: 420, margin: 16, gap: 14), CastGrid.Row(columns: 1, cell: 68), "a pane narrower than a board holds one")
    }

    func testTheSizeIsHeldToTheSliderAndKept() throws {
        XCTAssertEqual(StoryboardGrid.held(10), 140)
        XCTAssertEqual(StoryboardGrid.held(9000), 420)
        XCTAssertEqual(StoryboardGrid.held(.nan), StoryboardGrid.standard)
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "liven-storyboard-grid-\(UUID().uuidString)"))
        XCTAssertEqual(StoryboardGrid.board(in: defaults), StoryboardGrid.standard)
        StoryboardGrid.setBoard(300, in: defaults)
        XCTAssertEqual(StoryboardGrid.board(in: defaults), 300)
        StoryboardGrid.setBoard(1, in: defaults)
        XCTAssertEqual(StoryboardGrid.board(in: defaults), 140)
    }

    func testABoardStandsInTheFramesProportions() {
        XCTAssertEqual(StoryboardGrid.pictureHeight(cell: 180, frameWidth: 1080, frameHeight: 1920), 320)
        XCTAssertEqual(StoryboardGrid.pictureHeight(cell: 320, frameWidth: 1920, frameHeight: 1080), 180)
        XCTAssertEqual(StoryboardGrid.boardHeight(cell: 180, frameWidth: 1080, frameHeight: 1920),
                       StoryboardGrid.head + 320 + StoryboardGrid.inset + StoryboardGrid.bar + StoryboardGrid.inset + 3 * StoryboardGrid.captionLine)
        let pixels = StoryboardGrid.pixels(points: 180, scale: 2, frameWidth: 1080, frameHeight: 1920)
        XCTAssertEqual(pixels.width, 360)
        XCTAssertEqual(pixels.height, 640)
        XCTAssertEqual(pixels.scale, 360.0 / 1080, accuracy: 1e-12)
    }

    func testTheExamplesBoardsSayTheirShots() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let breakdown = try XCTUnwrap(drawing.breakdown)
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let boards = StoryboardListing.boards(of: storyboard, breakdown: breakdown)
        XCTAssertEqual(boards.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(boards.map(\.head), ["1  scene  open", "2  camera  hello", "3  split  numbers",
                                            "4  overlay  quiet", "5  camera  back", "6  scene  close"])
        // The stage is the Breakdown tab's: a camera shot on estimated words is proposed, a drawn one drawn.
        XCTAssertEqual(boards.map(\.stage), BreakdownList.rows(of: breakdown).map(\.stage))
        XCTAssertEqual(boards.map(\.stage), [.drawn, .proposed, .drawn, .drawn, .proposed, .drawn])
        XCTAssertEqual(boards[0].note, "The title over a held beat")
        XCTAssertEqual(boards[0].words, "", "a shot that adds time has no words")
        XCTAssertTrue(boards[1].words.hasPrefix("\u{201C}Every video starts with a script."))
        XCTAssertTrue(boards[1].words.hasSuffix("\u{201D}"))
        XCTAssertEqual(boards.map(\.length), storyboard.boards.map(StoryboardSheet.length))
        XCTAssertTrue(boards.allSatisfy { $0.broken == nil && $0.frame != nil && !$0.pinned })
        XCTAssertEqual(boards.map(\.frame), storyboard.boards.map(\.frame))
    }

    func testOnlyADrawnShotThatHoldsThingsHasAnythingToPlay() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let boards = StoryboardListing.boards(of: try XCTUnwrap(drawing.storyboard), breakdown: try XCTUnwrap(drawing.breakdown))
        // The camera's cards play nothing; every drawn shot here holds things.
        XCTAssertEqual(boards.map(\.playable), [true, false, true, true, false, true])

        // A footage shot's card plays nothing either, and nor does a drawn shot that holds nothing yet.
        let kinds = try loadDrawing(scene: package.appendingPathComponent("Examples/shot-kinds.liven"))
        let breakdown = try XCTUnwrap(kinds.breakdown)
        let listed = StoryboardListing.boards(of: try XCTUnwrap(kinds.storyboard), breakdown: breakdown)
        for (board, shot) in zip(listed, breakdown.shots) {
            XCTAssertEqual(board.playable, shot.kind.drawn && shot.holds, "\(shot.name), a \(shot.kind.rawValue) shot")
        }
        XCTAssertTrue(listed.contains { $0.model.kind == .footage && !$0.playable })
    }

    func testABoardsBarIsItsOwnShotsTime() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let boards = StoryboardListing.boards(of: try XCTUnwrap(drawing.storyboard), breakdown: try XCTUnwrap(drawing.breakdown))
        let numbers = try XCTUnwrap(boards.first { $0.name == "numbers" })
        XCTAssertEqual(numbers.bar(width: 200).ticks.count, 3, "a tick for each of hundred, forty and six")
        XCTAssertFalse(numbers.bar(width: 200).solid, "the default's pin is hollow")
        // Every board's bar is the whole of its track, however long its shot is beside the others, and a marker
        // and the pin stand at their share of the shot's own time. The sheet's bar is against the longest shot's.
        for board in boards {
            let bar = board.bar(width: 260), model = board.model
            XCTAssertEqual(bar.track, 260 - StoryboardSheet.lengthLabel)
            XCTAssertEqual(bar.length, bar.track, accuracy: 1e-9, "\(board.name)'s bar is its own time")
            for (tick, marker) in zip(bar.ticks, model.markers) {
                XCTAssertEqual(tick, bar.track * marker.time / model.length, accuracy: 1e-9)
            }
            if let own = model.ownTime, let pin = bar.pin { XCTAssertEqual(pin, bar.track * own / model.length, accuracy: 1e-9) }
            XCTAssertEqual(bar.solid, StoryboardSheet.bar(model, width: 260).solid)
        }
    }

    func testAPinAndItsRingAreWholeAtEitherEndOfTheBar() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let boards = StoryboardListing.boards(of: try XCTUnwrap(drawing.storyboard), breakdown: try XCTUnwrap(drawing.breakdown))
        let longest = try XCTUnwrap(boards.max { $0.model.length < $1.model.length })
        let ring = StoryboardGrid.pinDot / 2 + StoryboardGrid.ringGap + StoryboardGrid.ringWidth / 2
        for width in [StoryboardGrid.range.lowerBound, StoryboardGrid.standard, StoryboardGrid.range.upperBound] {
            let bar = longest.bar(width: StoryboardGrid.barWidth(board: width))
            // A pin at 0, every camera board's, and one at the end of the longest shot's bar, each with its ring.
            for place in [0, bar.length] {
                let x = StoryboardGrid.point(ofBarPlace: place)
                XCTAssertGreaterThanOrEqual(x - ring, StoryboardGrid.play, "a pin at \(place) on a \(width) pt board is whole, clear of the play button")
                XCTAssertLessThanOrEqual(x + ring, width, "a pin at \(place) on a \(width) pt board is whole at the right")
                XCTAssertEqual(StoryboardGrid.barPlace(ofPoint: x), place, accuracy: 1e-9, "a point maps to the bar and back")
            }
        }
        let camera = try XCTUnwrap(boards.first { $0.model.kind == .camera && $0.model.broken == nil })
        XCTAssertEqual(camera.bar(width: StoryboardGrid.barWidth(board: 220)).pin, 0, "a camera board's pin is at the bar's start")
    }

    // MARK: the pin

    func testAPointOnTheBarWritesSecondsOrSnapsToAMarker() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let numbers = try XCTUnwrap(drawing.storyboard?.boards.first { $0.name == "numbers" })
        let bar = StoryboardSheet.bar(numbers, width: 260)
        XCTAssertEqual(bar.ticks.count, numbers.markers.count)

        // On a marker's tick and within the snap of it, its name; past the snap, seconds.
        for (marker, tick) in zip(numbers.markers, bar.ticks) {
            XCTAssertEqual(StoryboardPin.board(atX: tick, of: numbers, bar: bar), .marker(marker.name))
            XCTAssertEqual(StoryboardPin.board(atX: tick + StoryboardPin.snap - 0.5, of: numbers, bar: bar), .marker(marker.name))
        }
        // Where no tick is near, the seconds there, cut down to two places and never past the shot's length.
        let edges = [0] + bar.ticks + [bar.length]
        let gaps = zip(edges, edges.dropFirst()).map { ($0.1 - $0.0, ($0.0 + $0.1) / 2) }
        let (room, x) = try XCTUnwrap(gaps.max { $0.0 < $1.0 })
        XCTAssertGreaterThan(room, 2 * StoryboardPin.snap)
        guard case .seconds(let s) = StoryboardPin.board(atX: x, of: numbers, bar: bar) else { return XCTFail("seconds") }
        let own = StoryboardPin.ownTime(atX: x, of: numbers, bar: bar)
        XCTAssertLessThanOrEqual(s, own + 1e-6)
        XCTAssertGreaterThan(s, own - 0.01)
        XCTAssertEqual(s * 100, (s * 100).rounded(), accuracy: 1e-6)
        guard case .seconds(let end) = StoryboardPin.board(atX: bar.length + 40, of: numbers, bar: bar) else { return XCTFail("seconds") }
        XCTAssertLessThanOrEqual(end, numbers.length)
        // A pin written stands back where it was pointed.
        XCTAssertEqual(try XCTUnwrap(StoryboardPin.x(of: .seconds(s), on: numbers, bar: bar)), x, accuracy: bar.length / numbers.length * 0.01 + 1e-9)
        XCTAssertEqual(try XCTUnwrap(StoryboardPin.x(of: .marker(numbers.markers[0].name), on: numbers, bar: bar)), bar.ticks[0], accuracy: 1e-9)
        XCTAssertNil(StoryboardPin.x(of: .marker("nowhere"), on: numbers, bar: bar))
    }

    func testThePlayheadPinsItsShotAtItsFrame() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let fps = drawing.env.fps
        let frames = try XCTUnwrap(drawing.shotFrames)
        let k = try XCTUnwrap(storyboard.boards.firstIndex { $0.name == "numbers" })
        let numbers = storyboard.boards[k]

        // On a marker's frame, the marker's name.
        let marker = numbers.markers[1]
        let on = Int(((numbers.start + marker.time) * fps).rounded())
        let pinned = try StoryboardPin.board(atFrame: on, fps: fps, shot: k, in: storyboard).get()
        XCTAssertEqual(pinned.shot, "numbers")
        XCTAssertEqual(pinned.board, .marker(marker.name))

        // Elsewhere, seconds the engine shows at the very frame the playhead is on.
        let f = frames[k].lowerBound + 7
        XCTAssertFalse(numbers.markers.contains { abs($0.time - (Double(f) / fps - numbers.start)) <= 0.5 / fps })
        guard case .seconds(let s) = try StoryboardPin.board(atFrame: f, fps: fps, shot: k, in: storyboard).get().board else { return XCTFail("seconds") }
        let text = try String(contentsOf: package.appendingPathComponent("Examples/breakdown.liven"), encoding: .utf8)
            .replacingOccurrences(of: "[shot.numbers]\n", with: "[shot.numbers]\nboard = \(s)\n")
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("storyboard-pin-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let scene = folder.appendingPathComponent("breakdown.liven")
        try text.write(to: scene, atomically: true, encoding: .utf8)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/breakdown.words.json"), to: FolderExport.wordsFile(for: scene))
        let again = try XCTUnwrap(try loadDrawing(scene: scene).storyboard?.boards[k])
        XCTAssertEqual(again.pin, .pinned)
        XCTAssertEqual(again.frame, f)

        // Outside a shot, in a camera shot and refused in words.
        let message = { (r: Result<(shot: String, board: Breakdown.Board), Placing.Refusal>) -> String? in
            if case .failure(let refusal) = r { return refusal.message } else { return nil }
        }
        XCTAssertEqual(message(StoryboardPin.board(atFrame: 0, fps: fps, shot: nil, in: storyboard)),
                       "The playhead is in no shot: put it in the shot whose board frame to set")
        let hello = try XCTUnwrap(storyboard.boards.firstIndex { $0.name == "hello" })
        XCTAssertEqual(message(StoryboardPin.board(atFrame: frames[hello].lowerBound, fps: fps, shot: hello, in: storyboard)),
                       "`hello` is a camera shot, whose board is its card: it has no frame to set")

        let kinds = try loadDrawing(scene: package.appendingPathComponent("Examples/shot-kinds.liven"))
        let kindsBoard = try XCTUnwrap(kinds.storyboard)
        let workshop = try XCTUnwrap(kindsBoard.boards.firstIndex { $0.name == "workshop" })
        let workshopFrame = try XCTUnwrap(kinds.shotFrames)[workshop].lowerBound
        XCTAssertEqual(message(StoryboardPin.board(atFrame: workshopFrame, fps: kinds.env.fps, shot: workshop, in: kindsBoard)),
                       "`workshop` is a footage shot, whose board is its card: it has no frame to set")
    }

    func testAScrubRunsThroughTheShotsFrames() {
        XCTAssertEqual(StoryboardPin.frame(atShare: 0, of: 100..<130), 100)
        XCTAssertEqual(StoryboardPin.frame(atShare: 0.5, of: 100..<130), 115)
        XCTAssertEqual(StoryboardPin.frame(atShare: 1, of: 100..<130), 129)
        XCTAssertEqual(StoryboardPin.frame(atShare: -3, of: 100..<130), 100)
        XCTAssertEqual(StoryboardPin.frame(atShare: 7, of: 100..<130), 129)
        XCTAssertNil(StoryboardPin.frame(atShare: 0.5, of: 100..<100))
    }

    // MARK: the gestures

    func testADropBetweenTwoBoardsTakesTheShotToThatPlace() {
        // Six boards, gaps 0 before the first to 6 after the last.
        XCTAssertEqual(StoryboardGestures.place(moving: 2, toGap: 0, count: 6), 0)
        XCTAssertEqual(StoryboardGestures.place(moving: 2, toGap: 1, count: 6), 1)
        XCTAssertNil(StoryboardGestures.place(moving: 2, toGap: 2, count: 6), "just before itself")
        XCTAssertNil(StoryboardGestures.place(moving: 2, toGap: 3, count: 6), "just after itself")
        XCTAssertEqual(StoryboardGestures.place(moving: 2, toGap: 4, count: 6), 3)
        XCTAssertEqual(StoryboardGestures.place(moving: 2, toGap: 6, count: 6), 5)
        XCTAssertEqual(StoryboardGestures.place(moving: 5, toGap: 0, count: 6), 0)
        XCTAssertNil(StoryboardGestures.place(moving: 0, toGap: 7, count: 6))
        XCTAssertNil(StoryboardGestures.place(moving: 6, toGap: 0, count: 6))
    }

    func testAClickBetweenTwoWordsSplitsBeforeTheSecond() throws {
        let words = ["three", "numbers", "tell"]
        let text = "\u{201C}three numbers tell\u{201D}" as NSString
        XCTAssertEqual(StoryboardGestures.starts(of: words), [1, 7, 15])
        for (k, start) in StoryboardGestures.starts(of: words).enumerated() {
            XCTAssertEqual(text.substring(with: NSRange(location: start, length: words[k].utf16.count)), words[k])
        }
        // Either side of the space between two words, the second of them.
        XCTAssertEqual(StoryboardGestures.word(splittingAt: 6, words: words), 1)
        XCTAssertEqual(StoryboardGestures.word(splittingAt: 7, words: words), 1)
        XCTAssertEqual(StoryboardGestures.word(splittingAt: 14, words: words), 2)
        XCTAssertEqual(StoryboardGestures.word(splittingAt: 15, words: words), 2)
        // Inside a word, before the first and after the last: no cut.
        for i in [0, 1, 3, 9, 18, 19] { XCTAssertNil(StoryboardGestures.word(splittingAt: i, words: words), "\(i)") }
        XCTAssertNil(StoryboardGestures.word(splittingAt: 1, words: ["alone"]))

        // The caption's words are the board's, in the order the shot speaks them, so word k is a spoken word's start.
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let boards = StoryboardListing.boards(of: try XCTUnwrap(drawing.storyboard), breakdown: try XCTUnwrap(drawing.breakdown))
        let numbers = try XCTUnwrap(boards.first { $0.name == "numbers" })
        let spoken = numbers.model.words.map(\.text)
        let written = numbers.words as NSString
        for (k, start) in StoryboardGestures.starts(of: spoken).enumerated() {
            XCTAssertEqual(written.substring(with: NSRange(location: start, length: spoken[k].utf16.count)), spoken[k])
        }
    }
}
