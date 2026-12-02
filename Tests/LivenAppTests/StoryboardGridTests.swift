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
                       StoryboardGrid.head + 320 + StoryboardGrid.inset + StoryboardGrid.bar + StoryboardScrubber.times + StoryboardGrid.inset + 3 * StoryboardGrid.captionLine)
        let pixels = StoryboardGrid.pixels(points: 180, scale: 2, frameWidth: 1080, frameHeight: 1920)
        XCTAssertEqual(pixels.width, 360)
        XCTAssertEqual(pixels.height, 640)
        XCTAssertEqual(pixels.scale, 360.0 / 1080, accuracy: 1e-12)
    }

    /// The grid's sections are the example's scenes, and a board's place in the grid goes there and back; a storyboard
    /// with no scenes is one section of every board.
    func testTheGridIsSectionedByScene() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        var storyboard = try XCTUnwrap(drawing.storyboard)
        let sections = StoryboardListing.sections(of: storyboard)
        XCTAssertEqual(sections.map(\.name), ["opening", "story", "wrap"])
        for k in storyboard.boards.indices {
            let place = try XCTUnwrap(StoryboardListing.place(of: k, in: sections))
            XCTAssertEqual(place.section, k / 2)
            XCTAssertEqual(place.item, k % 2)
            XCTAssertEqual(StoryboardListing.board(section: place.section, item: place.item, in: sections), k)
        }
        // A drop in the gap after a section's last board is the gap before the next section's first.
        XCTAssertEqual(StoryboardListing.board(section: 0, item: 2, in: sections), 2)
        XCTAssertNil(StoryboardListing.place(of: 6, in: sections))
        storyboard.sections = []
        XCTAssertEqual(StoryboardListing.sections(of: storyboard), [Storyboard.Section(name: nil, note: nil, boards: 0..<6)])
    }

    func testTheExamplesBoardsSayTheirShots() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let breakdown = try XCTUnwrap(drawing.breakdown)
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let boards = StoryboardListing.boards(of: storyboard, breakdown: breakdown)
        XCTAssertEqual(boards.map(\.name), ["open", "hello", "numbers", "quiet", "back", "close"])
        XCTAssertEqual(boards.map(\.head), ["1  full  open", "2  camera  hello", "3  split  numbers",
                                            "4  overlay  quiet", "5  camera  back", "6  full  close"])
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

    // MARK: the scrubber

    func testTheKnobStandsAtTheFrameTheBoardShows() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let numbers = try XCTUnwrap(storyboard.boards.first { $0.name == "numbers" })
        let length = StoryboardScrubber.trackLength(board: StoryboardGrid.standard)
        XCTAssertGreaterThan(length, 0)

        // At rest, the board frame; while played or held, the playhead; while seeking, the pointer's own time.
        let rest = try XCTUnwrap(StoryboardScrubber.knob(.rest, of: numbers, length: length))
        XCTAssertEqual(rest, length * (try XCTUnwrap(numbers.ownTime)) / numbers.length, accuracy: 1e-9)
        let played = numbers.start + numbers.length / 4
        XCTAssertEqual(try XCTUnwrap(StoryboardScrubber.knob(.played(played), of: numbers, length: length)), length / 4, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(StoryboardScrubber.knob(.seeking(numbers.length / 2), of: numbers, length: length)), length / 2, accuracy: 1e-9)
        // Held to the track at either end.
        XCTAssertEqual(StoryboardScrubber.knob(.played(numbers.start - 3), of: numbers, length: length), 0)
        XCTAssertEqual(StoryboardScrubber.knob(.played(numbers.end + 3), of: numbers, length: length), length)

        // A camera shot's card has no frame, so its board has no knob, playing or not.
        let hello = try XCTUnwrap(storyboard.boards.first { $0.name == "hello" })
        XCTAssertNil(StoryboardScrubber.knob(.rest, of: hello, length: length))
        XCTAssertNil(StoryboardScrubber.knob(.played(hello.start + 1), of: hello, length: length))
        // A broken shot's board has none either.
        var broken = numbers
        broken.broken = "its cue lands on no word"
        XCTAssertNil(StoryboardScrubber.knob(.rest, of: broken, length: length))
    }

    func testAPointOnTheTrackSeeksToTheShotsFrameThere() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let fps = drawing.env.fps
        let frames = try XCTUnwrap(drawing.shotFrames)
        let k = try XCTUnwrap(storyboard.boards.firstIndex { $0.name == "numbers" })
        let numbers = storyboard.boards[k], shot = frames[k]
        let length = 200.0

        // The track is the shot, start to cut: its start seeks to the shot's first frame and its end to its last.
        XCTAssertEqual(StoryboardScrubber.ownTime(atX: 0, of: numbers, length: length), 0)
        XCTAssertEqual(StoryboardScrubber.ownTime(atX: length, of: numbers, length: length), numbers.length, accuracy: 1e-9)
        XCTAssertEqual(StoryboardScrubber.frame(atX: 0, of: numbers, length: length, fps: fps, frames: shot), shot.lowerBound)
        XCTAssertEqual(StoryboardScrubber.frame(atX: length, of: numbers, length: length, fps: fps, frames: shot), shot.upperBound - 1)
        XCTAssertEqual(StoryboardScrubber.frame(atX: -40, of: numbers, length: length, fps: fps, frames: shot), shot.lowerBound)
        XCTAssertEqual(StoryboardScrubber.frame(atX: length + 40, of: numbers, length: length, fps: fps, frames: shot), shot.upperBound - 1)

        // Between, the frame showing at the shot's own time under the point, and the knob stands back there.
        for x in stride(from: 10.0, to: length, by: 23) {
            let f = try XCTUnwrap(StoryboardScrubber.frame(atX: x, of: numbers, length: length, fps: fps, frames: shot))
            XCTAssertTrue(shot.contains(f))
            let own = StoryboardScrubber.ownTime(atX: x, of: numbers, length: length)
            XCTAssertLessThanOrEqual(Double(f) / fps, numbers.start + own + 1e-6, "never a frame after the time pointed at")
            XCTAssertGreaterThan(Double(f + 1) / fps, numbers.start + own - 1e-6, "and never one before the frame showing there")
            XCTAssertEqual(try XCTUnwrap(StoryboardScrubber.knob(.seeking(own), of: numbers, length: length)), x, accuracy: 1e-9)
        }
        XCTAssertNil(StoryboardScrubber.frame(atX: 50, of: numbers, length: length, fps: fps, frames: 10..<10), "a shot with no frames seeks nowhere")
    }

    func testTheReadoutSaysWhereTheKnobIsAgainstTheShotsLength() throws {
        XCTAssertEqual(StoryboardScrubber.clock(0), "0:00.0")
        XCTAssertEqual(StoryboardScrubber.clock(12.4), "0:12.4")
        XCTAssertEqual(StoryboardScrubber.clock(12.49), "0:12.4", "tenths cut down, never ahead of the frame")
        XCTAssertEqual(StoryboardScrubber.clock(86.2), "1:26.2")
        XCTAssertEqual(StoryboardScrubber.clock(600), "10:00.0")
        XCTAssertEqual(StoryboardScrubber.clock(-2), "0:00.0")

        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let numbers = try XCTUnwrap(storyboard.boards.first { $0.name == "numbers" })
        let total = StoryboardScrubber.clock(numbers.length)
        // At rest, the board frame's time in the shot; while played, the playhead's; held to the shot's length.
        XCTAssertEqual(StoryboardScrubber.readout(own: StoryboardScrubber.ownTime(.rest, of: numbers), of: numbers),
                       "\(StoryboardScrubber.clock(try XCTUnwrap(numbers.ownTime))) / \(total)")
        XCTAssertEqual(StoryboardScrubber.readout(own: StoryboardScrubber.ownTime(.played(numbers.start + 1.25), of: numbers), of: numbers),
                       "0:01.2 / \(total)")
        XCTAssertEqual(StoryboardScrubber.readout(own: numbers.length + 9, of: numbers), "\(total) / \(total)")
        // A camera board reads from its shot's start.
        let hello = try XCTUnwrap(storyboard.boards.first { $0.name == "hello" })
        XCTAssertEqual(StoryboardScrubber.readout(own: nil, of: hello), "0:00.0 / \(StoryboardScrubber.clock(hello.length))")
    }

    func testTheScrubbersRowIsLargerAndItsTrackLeavesTheButtonAndTheReadoutRoom() {
        XCTAssertEqual(StoryboardScrubber.row, 26, "a row easier to grab than the old bar's 18")
        XCTAssertEqual(StoryboardScrubber.track, 6)
        XCTAssertGreaterThan(StoryboardScrubber.knob, StoryboardScrubber.track, "the knob stands proud of the track")
        XCTAssertLessThanOrEqual(StoryboardScrubber.knob, StoryboardScrubber.row)
        // The track stands low in the row, the knob whole beneath its top edge and the flag clear above it.
        XCTAssertEqual(StoryboardGrid.bar, StoryboardScrubber.row, "the board counts the scrubber's row")
        XCTAssertLessThanOrEqual(StoryboardScrubber.trackMid + StoryboardScrubber.knob / 2, StoryboardScrubber.row)
        XCTAssertGreaterThan(StoryboardScrubber.trackMid - StoryboardScrubber.knob / 2, 1 + StoryboardFlag.height, "the flag above the knob's top")
        XCTAssertEqual(StoryboardScrubber.trackTop, StoryboardScrubber.trackMid - StoryboardScrubber.track / 2)
        // A marker's notch is short and under the track, whole inside the row.
        XCTAssertGreaterThan(StoryboardScrubber.notchTop, StoryboardScrubber.trackMid + StoryboardScrubber.track / 2, "the notch under the track")
        XCTAssertLessThanOrEqual(StoryboardScrubber.notchTop + StoryboardScrubber.notch, StoryboardScrubber.row)
        XCTAssertLessThan(StoryboardScrubber.notch, StoryboardScrubber.track, "a short notch")
        // The track has the bar's row to itself, the board's whole width after Back to Start and Play; the times and
        // the button stand in the row under it.
        for width in stride(from: StoryboardGrid.range.lowerBound, through: StoryboardGrid.range.upperBound, by: 10) {
            XCTAssertEqual(StoryboardScrubber.trackLength(board: width), StoryboardGrid.barWidth(board: width), "the track is the whole bar at \(width)")
            XCTAssertGreaterThan(StoryboardScrubber.trackLength(board: width), width - 60, "a long track on every board, \(width) pt")
        }
        XCTAssertEqual(StoryboardGrid.barLead, 2 * StoryboardGrid.play + StoryboardGrid.playGap + StoryboardGrid.barInset, "two buttons before the track")
        XCTAssertLessThanOrEqual(StoryboardScrubber.button, StoryboardScrubber.times, "the button whole in the times' row")
    }

    func testAPointerOnAMarkersNotchNamesIt() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let numbers = try XCTUnwrap(drawing.storyboard?.boards.first { $0.name == "numbers" })
        XCTAssertFalse(numbers.markers.isEmpty)
        let length = StoryboardScrubber.trackLength(board: StoryboardGrid.standard)
        for marker in numbers.markers {
            let x = StoryboardScrubber.place(ofOwn: marker.time, of: numbers, length: length)
            XCTAssertEqual(StoryboardScrubber.marker(atX: x, of: numbers, length: length)?.name, marker.name)
        }
        // Between two notches, the nearer one's; past the reach of every notch, none.
        let places = numbers.markers.map { StoryboardScrubber.place(ofOwn: $0.time, of: numbers, length: length) }
        XCTAssertGreaterThan(places[1] - places[0], 2, "two notches apart at the standard size")
        XCTAssertEqual(StoryboardScrubber.marker(atX: places[1] - 1, of: numbers, length: length)?.name, numbers.markers[1].name)
        XCTAssertEqual(StoryboardScrubber.marker(atX: places[0] + 1, of: numbers, length: length)?.name, numbers.markers[0].name)
        let clear = (0...Int(length)).map(Double.init).first { x in places.allSatisfy { abs($0 - x) > StoryboardScrubber.notchReach } }
        XCTAssertNil(StoryboardScrubber.marker(atX: try XCTUnwrap(clear), of: numbers, length: length))
    }

    func testAFootageBoardKeepsItsTrackAndReadoutWithNoKnobFlagOrSeek() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/shot-kinds.liven"), lenient: true)
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let boards = StoryboardListing.boards(of: storyboard, breakdown: try XCTUnwrap(drawing.breakdown))
        let workshop = try XCTUnwrap(boards.first { $0.name == "workshop" })
        let length = StoryboardScrubber.trackLength(board: StoryboardGrid.standard)
        // Its track and readout stand as any board's, the shot's own length.
        XCTAssertGreaterThan(length, 0)
        XCTAssertEqual(StoryboardScrubber.readout(own: StoryboardScrubber.ownTime(.rest, of: workshop.model), of: workshop.model),
                       "0:00.0 / \(StoryboardScrubber.clock(workshop.model.length))")
        // No knob, no flag, nothing to set, and nothing to play.
        XCTAssertNil(StoryboardScrubber.knob(.rest, of: workshop.model, length: length))
        XCTAssertNil(StoryboardScrubber.knob(.played(workshop.model.start + 1), of: workshop.model, length: length))
        XCTAssertNil(StoryboardFlag.place(of: workshop.model, length: length))
        XCTAssertFalse(StoryboardFlag.offersSet(.played(workshop.model.start + 1), of: workshop.model, fps: drawing.env.fps))
        XCTAssertFalse(workshop.playable)
    }

    // MARK: the flag and Set as Board Frame

    func testTheFlagStandsAtTheBoardFrameAndIsTakenUpAboveTheTrack() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let boards = StoryboardListing.boards(of: storyboard, breakdown: try XCTUnwrap(drawing.breakdown))
        let numbers = try XCTUnwrap(boards.first { $0.name == "numbers" })
        let length = 180.0
        let flag = try XCTUnwrap(StoryboardFlag.place(of: numbers.model, length: length))
        XCTAssertEqual(flag, try XCTUnwrap(StoryboardScrubber.knob(.rest, of: numbers.model, length: length)), "the knob comes home to the flag")
        // The track bar the flag is dragged against stands where the knob's track does.
        let bar = numbers.track(length: length)
        XCTAssertEqual(bar.length, length, accuracy: 1e-9)
        XCTAssertEqual(try XCTUnwrap(bar.pin), flag, accuracy: 1e-9)
        for (tick, marker) in zip(bar.ticks, numbers.model.markers) {
            XCTAssertEqual(tick, StoryboardScrubber.place(ofOwn: marker.time, of: numbers.model, length: length), accuracy: 1e-9)
        }
        // Taken up above the track and within reach of its pole; below the track's top a press seeks instead.
        XCTAssertTrue(StoryboardFlag.hits(x: flag, y: 2, flag: flag, trackTop: 9))
        XCTAssertTrue(StoryboardFlag.hits(x: flag + StoryboardFlag.reach, y: 8, flag: flag, trackTop: 9))
        XCTAssertFalse(StoryboardFlag.hits(x: flag + StoryboardFlag.reach + 1, y: 2, flag: flag, trackTop: 9))
        XCTAssertFalse(StoryboardFlag.hits(x: flag, y: 9, flag: flag, trackTop: 9), "on the track, a seek")
        // A camera board has no flag to take up.
        let hello = try XCTUnwrap(boards.first { $0.name == "hello" })
        XCTAssertNil(StoryboardFlag.place(of: hello.model, length: length))
        XCTAssertFalse(StoryboardFlag.hits(x: 0, y: 0, flag: nil, trackTop: 9))
    }

    func testSetAsBoardFrameIsOfferedAwayFromTheFlagAndPinsTheFrameShown() throws {
        let drawing = try loadDrawing(scene: package.appendingPathComponent("Examples/breakdown.liven"))
        let storyboard = try XCTUnwrap(drawing.storyboard)
        let fps = drawing.env.fps
        let k = try XCTUnwrap(storyboard.boards.firstIndex { $0.name == "numbers" })
        let numbers = storyboard.boards[k]
        let home = try XCTUnwrap(numbers.ownTime)

        // At rest, and anywhere within half a frame of the board frame, nothing to set.
        XCTAssertFalse(StoryboardFlag.offersSet(.rest, of: numbers, fps: fps))
        XCTAssertFalse(StoryboardFlag.offersSet(.played(numbers.start + home + 0.4 / fps), of: numbers, fps: fps))
        // Elsewhere, played, held or seeking, it is offered.
        let away = home > numbers.length / 2 ? home / 3 : (home + numbers.length) / 2
        XCTAssertTrue(StoryboardFlag.offersSet(.played(numbers.start + away), of: numbers, fps: fps))
        XCTAssertTrue(StoryboardFlag.offersSet(.seeking(away), of: numbers, fps: fps))
        // Never on a camera board, which has no frame to pin.
        let hello = try XCTUnwrap(storyboard.boards.first { $0.name == "hello" })
        XCTAssertFalse(StoryboardFlag.offersSet(.played(hello.start + 2), of: hello, fps: fps))

        // It pins the frame shown as Set Board Frame at Playhead would at that frame: a marker's name on a marker's
        // frame, else seconds in the shot.
        let marker = numbers.markers[0]
        let onMarker = try StoryboardFlag.pin(own: marker.time, shot: k, in: storyboard, fps: fps).get()
        XCTAssertEqual(onMarker.shot, "numbers")
        XCTAssertEqual(onMarker.board, .marker(marker.name))
        let frame = Int(((numbers.start + away) * fps).rounded())
        let set = try StoryboardFlag.pin(own: away, shot: k, in: storyboard, fps: fps).get()
        let playhead = try StoryboardPin.board(atFrame: frame, fps: fps, shot: k, in: storyboard).get()
        XCTAssertEqual(set.shot, playhead.shot)
        XCTAssertEqual(set.board, playhead.board)
        // A camera shot is refused in the words Set Board Frame at Playhead uses.
        let h = try XCTUnwrap(storyboard.boards.firstIndex { $0.name == "hello" })
        guard case .failure(let refusal) = StoryboardFlag.pin(own: 1, shot: h, in: storyboard, fps: fps) else { return XCTFail("refused") }
        XCTAssertEqual(refusal.message, "`hello` is a camera shot, whose board is its card: it has no frame to set")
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
