import AVFoundation
import XCTest
@testable import LivenKit

/// A movie's animatic: its frames where the shot list says, its slates drawn with the clapperboard in the scene's
/// manner, each shot's frames the cards-on drawing's own, and the movie it writes.
final class AnimaticTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-animatic-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    var example: URL { package.appendingPathComponent("Examples/shots.liven") }

    /// The example's animatic.
    func animatic() throws -> Animatic { try Animatic(scene: example) }

    func bytes(_ image: CGImage) throws -> Data {
        let ctx = try XCTUnwrap(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return Data(bytes: try XCTUnwrap(ctx.data), count: image.width * image.height * 4)
    }

    /// The hex color at a pixel, counted from the top left.
    func color(_ image: CGImage, _ x: Int, _ y: Int) throws -> String {
        let data = try bytes(image)
        let i = (y * image.width + x) * 4
        return String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2])
    }

    func testFramesStandWhereTheShotListSays() throws {
        let a = try animatic()
        let list = try ShotList(try loadDrawing(scene: example), movies: .prores)
        XCTAssertEqual(a.slateFrames, list.slateFrames)
        XCTAssertEqual(a.frames, list.animatic.frame)
        XCTAssertEqual(a.frames, a.drawing.frames + 30 * 6)
        for (i, row) in list.rows.enumerated() {
            XCTAssertEqual(a.part(row.slate.frame), .slate(shot: i, frame: 0))
            XCTAssertEqual(a.part(row.animatic.in.frame - 1), .slate(shot: i, frame: 29))
            XCTAssertEqual(a.part(row.animatic.in.frame), .shot(shot: i, frame: row.video.in.frame))
            XCTAssertEqual(a.part(row.animatic.out.frame - 1), .shot(shot: i, frame: row.video.out.frame - 1))
        }
    }

    func testAShotsFramesAreTheCardsOnDrawings() throws {
        let a = try animatic()
        let cards = try loadDrawing(scene: example, cards: true)
        let list = try ShotList(cards, movies: nil)
        for i in [1, 2, 3] {
            let row = list.rows[i]
            let t = Double(row.video.in.frame) / cards.env.fps
            XCTAssertEqual(try bytes(try a.image(row.animatic.in.frame)), try bytes(try cards.image(at: t, panels: [])), "shot \(row.name)")
        }
    }

    func testASlateDrawsTheClapperboardAndClaps() throws {
        let a = try animatic()
        let ground = try a.drawing.env.style.hex(a.drawing.env.style.ground.color).lowercased()
        let open = try a.slateImage(shot: 2, frame: 0)
        XCTAssertEqual(open.width, 1080)
        XCTAssertEqual(open.height, 1920)
        // The corner is the ground; the clapperboard's middle is not.
        XCTAssertEqual(try color(open, 4, 4), ground)
        XCTAssertNotEqual(try color(open, 540, 960 - 173), ground)
        // Half a second in, the stick is down: the frame is not the open one.
        let shut = try a.slateImage(shot: 2, frame: 15)
        XCTAssertNotEqual(try bytes(shut), try bytes(open))
        // Each shot's slate has its own words.
        XCTAssertNotEqual(try bytes(try a.slateImage(shot: 3, frame: 0)), try bytes(open))
    }

    func testASlateNamesTheSceneWithTheShot() throws {
        let shots = try XCTUnwrap(try loadDrawing(scene: example).shots)
        XCTAssertEqual(shots.shots.map { Animatic.slateHead($0, scenes: shots.scenes) }, [
            "SCENE OPENING · SHOT 1 · GRAPHIC", "SCENE OPENING · SHOT 2 · CAMERA", "SCENE STORY · SHOT 3 · SPLIT",
            "SCENE STORY · SHOT 4 · OVERLAY", "SCENE WRAP · SHOT 5 · CAMERA", "SCENE WRAP · SHOT 6 · GRAPHIC",
        ])
        // A shot in no scene says only its number and kind, as every slate did before scenes.
        var shot = shots.shots[1]
        shot.scene = nil
        XCTAssertEqual(Animatic.slateHead(shot, scenes: shots.scenes), "SHOT 2 · CAMERA")
    }

    func testTheSlateCarriesTheScenesStyle() throws {
        XCTAssertNoThrow(try Animatic.slateScene(width: 200, height: 200, fps: 10, frames: 10, style: nil))
        let text = try Animatic.slateScene(width: 200, height: 200, fps: 10, frames: 10, style: ["name": "tooled", "ground": ["color": "#123456"]])
        let values = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        let style = try XCTUnwrap(values["style"] as? [String: Any])
        XCTAssertEqual(style["name"] as? String, "tooled")
        XCTAssertEqual((style["ground"] as? [String: Any])?["color"] as? String, "#123456")
        XCTAssertEqual(values["end"] as? Double, 1)
    }

    func testSlatesInEachManner() throws {
        // One slate in each manner, kept where it can be looked at by eye.
        let keep = FileManager.default.temporaryDirectory.appendingPathComponent("liven-slates")
        try FileManager.default.createDirectory(at: keep, withIntermediateDirectories: true)
        for style in ["neomod", "tooled"] {
            let text = try String(contentsOf: example, encoding: .utf8).replacingOccurrences(of: "name = \"neomod\"", with: "name = \"\(style)\"")
            let a = try Animatic(text: text, at: example)
            XCTAssertEqual(try a.slate(2).env.style.ground.color, a.drawing.env.style.ground.color, style)
            let ground = try a.drawing.env.style.hex(a.drawing.env.style.ground.color).lowercased()
            let slate = try a.slateImage(shot: 2, frame: 0)
            XCTAssertNotEqual(try color(slate, 540, 960 - 173), ground, style)
            XCTAssertNotEqual(try bytes(try a.slateImage(shot: 2, frame: 15)), try bytes(slate), style)
            try writePNG(slate, to: keep.appendingPathComponent("slate-\(style).png"))
            try writePNG(try a.slateImage(shot: 2, frame: 15), to: keep.appendingPathComponent("slate-\(style)-shut.png"))
        }
    }

    /// Five shots of a second each at 10 frames a second, the last a scene that holds nothing.
    func five() throws -> URL {
        let url = scratch.appendingPathComponent("five.liven")
        try """
        size = [200, 200]
        fps = 10

        [style]
        name = "neomod"

        [shot.hello]
        kind = "camera"
        length = 1

        [shot.title]
        kind = "graphic"
        length = 1

          [[shot.title.shape]]
          kind = "disc"
          id = "dot"
          color = "#ff0000"
          at = [100, 100]
          size = 60

        [shot.later]
        kind = "graphic"
        note = "The logo, to be drawn"
        length = 1
        """.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func testAnEmptyShotIsItsNoteOnACard() throws {
        let a = try Animatic(scene: try five())
        let ranges = a.ranges
        let n = ranges[2].lowerBound + 3 * a.slateFrames
        XCTAssertEqual(a.part(n), .shot(shot: 2, frame: ranges[2].lowerBound))
        let card = try a.image(n)
        // The card's fill is the style's second ground where it has one, and the card has type on it.
        let style = a.drawing.env.style
        let fill = try style.hex(style.ground.second ?? style.ground.color).lowercased()
        XCTAssertEqual(try color(card, 40, 40), fill)
        XCTAssertNotEqual(try bytes(card), try bytes(try a.drawing.image(at: Double(ranges[2].lowerBound) / 10, panels: [])))
    }

    /// A slate's lines are text shapes of the slate's own movie, each saying what the shot says as written: a `$`
    /// is no hole and a leading `=` no formula, even with a `'` in it.
    func testASlatesWordsAreItsShotsAsWritten() throws {
        for note in ["$5 a share, then Ana's $name", "= $5 a share, then Ana's $name"] {
            let text = try String(contentsOf: try five(), encoding: .utf8).replacingOccurrences(of: "The logo, to be drawn", with: note)
            let a = try Animatic(text: text, at: try five())
            let slate = try XCTUnwrap(try a.slate(2) as? Scene)
            let words = slate.actors.compactMap { ($0.shape as? Word)?.text }
            XCTAssertEqual(words, ["SHOT 3 · GRAPHIC", "later", note])
            XCTAssertNotEqual(try bytes(try a.slateImage(shot: 2, frame: 0)), try bytes(try a.slateImage(shot: 1, frame: 0)))
        }
    }

    func testTheMovieHoldsEveryFrame() async throws {
        let a = try Animatic(scene: try five())
        XCTAssertEqual(a.frames, 3 * 10 + 3 * 10 + 1)
        let url = scratch.appendingPathComponent("animatic.mp4")
        var seen = 0
        try a.write(to: url) { done, total in
            XCTAssertEqual(total, a.frames)
            seen = done
            return true
        }
        XCTAssertEqual(seen, a.frames)
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var count = 0
        while let sample = output.copyNextSampleBuffer() {
            if CMSampleBufferGetNumSamples(sample) > 0 { count += 1 }
        }
        XCTAssertEqual(count, a.frames)
    }

    func testAPipShowsItsWindowAndFootageItsCard() throws {
        let url = scratch.appendingPathComponent("pip.liven")
        try """
        size = [200, 200]
        fps = 10

        [shot.screen]
        kind = "pip"
        length = 1

          [[shot.screen.shape]]
          kind = "disc"
          color = "#ff0000"
          at = [100, 100]
          size = 60

        [shot.factory]
        kind = "footage"
        note = "The factory floor"
        length = 1
        """.write(to: url, atomically: true, encoding: .utf8)
        let a = try Animatic(scene: url)
        let style = a.drawing.env.style
        let fill = try style.hex(style.ground.second ?? style.ground.color).lowercased()
        // The pip's frame: the scene with the camera's card in its window, 60 px square 8 px in from the bottom right.
        let pip = try a.image(a.ranges[0].lowerBound + a.slateFrames)
        XCTAssertEqual(try color(pip, 100, 100), "#ff0000")
        XCTAssertEqual(try color(pip, 138, 140), fill)
        XCTAssertEqual(try color(pip, 20, 20), style.ground.color.lowercased())
        // The footage's frame: its card fills the frame.
        let footage = try a.image(a.ranges[1].lowerBound + 2 * a.slateFrames)
        XCTAssertEqual(try color(footage, 20, 20), fill)
        XCTAssertEqual(try color(footage, 180, 180), fill)
    }

    func testRefusesAPlainScene() throws {
        let url = scratch.appendingPathComponent("plain.liven")
        try "size = [200, 200]\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try Animatic(scene: url)) {
            XCTAssertEqual("\($0)", "the movie has no shots: it has no `[shot.<name>]` tables, so it has no animatic")
        }
    }
}
