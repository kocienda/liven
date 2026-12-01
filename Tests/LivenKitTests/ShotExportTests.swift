import AVFoundation
import XCTest
@testable import LivenKit

/// A breakdown's shots written as movies: which shots get one, what each is named, the refusal of H.264 where alpha
/// is needed, and each kind's alpha read back out of the movie.
final class ShotExportTests: XCTestCase {
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-shot-export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// A red disc 60 across at the frame's middle, written under `[[shot.<shot>.shape]]`.
    func disc(_ shot: String, at: String = "[100, 100]") -> String {
        "\n[[shot.\(shot).shape]]\nkind = \"disc\"\nid = \"dot\"\ncolor = \"#ff0000\"\nat = \(at)\nsize = 60\nshadow = false\n"
    }

    /// Five shots of a second each at 10 frames a second: a camera, a scene, a split on the right, an overlay under
    /// a half scrim, and a scene that holds nothing.
    func five(cards: Bool = false) throws -> Drawing {
        let text = """
        size = [200, 200]
        fps = 10

        [shot.hello]
        kind = "camera"
        length = 1

        [shot.title]
        kind = "scene"
        length = 1
        \(disc("title"))
        [shot.numbers]
        kind = "split"
        length = 1
        \(disc("numbers", at: "[50, 100]"))
        [shot.quiet]
        kind = "overlay"
        length = 1
        scrim = { color = "#000000", opacity = 0.5 }
        \(disc("quiet", at: "[150, 40]"))
        [shot.later]
        kind = "scene"
        length = 1
        """
        return try loadDrawing(text: text, at: folder.appendingPathComponent("five.liven"), cards: cards)
    }

    func testNames() throws {
        let d = try five()
        let shots = try XCTUnwrap(d.breakdown).shots
        XCTAssertEqual(ShotExport.name(of: shots[1], among: 5), "02-title")
        var many = shots[1]
        many.number = 7
        XCTAssertEqual(ShotExport.name(of: many, among: 120), "007-title")
        many.number = 120
        XCTAssertEqual(ShotExport.name(of: many, among: 120), "120-title")
    }

    func testWhichShotsGetAMovie() throws {
        let d = try five()
        let plan = try ShotExport.plan(d, format: .prores)
        XCTAssertEqual(plan.movies.map(\.file), ["02-title.mov", "03-numbers.mov", "04-quiet.mov"])
        XCTAssertEqual(plan.cameras, [0])
        XCTAssertEqual(plan.omitted, [ShotExport.Omission(shot: 4, reason: .empty)])
        XCTAssertEqual(plan.omitted[0].why, "holds nothing yet")
        // Each movie holds its shot's frames of the video.
        let ranges = try XCTUnwrap(d.shotFrames)
        XCTAssertEqual(plan.movies.map(\.frames), [ranges[1], ranges[2], ranges[3]])
        XCTAssertEqual(try ShotExport.plan(d, format: .hevc).movies.map(\.file), ["02-title.mov", "03-numbers.mov", "04-quiet.mov"])
    }

    func testH264IsRefusedForASplitOrAnOverlay() throws {
        let d = try five()
        XCTAssertThrowsError(try ShotExport.plan(d, format: .h264)) {
            XCTAssertEqual("\($0)", "an H.264 movie has no alpha, so it would fill what must be transparent with the ground: shot 3 `numbers`, a split; shot 4 `quiet`, an overlay. Write ProRes 4444 or HEVC with alpha")
        }
    }

    func testH264IsTakenForScenesAlone() throws {
        let text = """
        size = [200, 200]
        fps = 10

        [shot.hello]
        kind = "camera"
        length = 1

        [shot.title]
        kind = "scene"
        length = 1
        \(disc("title"))
        """
        let d = try loadDrawing(text: text, at: folder.appendingPathComponent("two.liven"))
        XCTAssertEqual(try ShotExport.plan(d, format: .h264).movies.map(\.file), ["02-title.mp4"])
    }

    /// A pip, a footage shot and a scene, a second each at 10 frames a second.
    func pipAndFootage() throws -> Drawing {
        let text = """
        size = [200, 200]
        fps = 10

        [shot.screen]
        kind = "pip"
        corner = "top-left"
        length = 1
        \(disc("screen"))
        [shot.factory]
        kind = "footage"
        note = "The factory floor"
        length = 1

        [shot.title]
        kind = "scene"
        length = 1
        \(disc("title"))
        """
        return try loadDrawing(text: text, at: folder.appendingPathComponent("pip.liven"))
    }

    func testAPipHasAnOpaqueMovieAndFootageNone() throws {
        let d = try pipAndFootage()
        // H.264 is taken: a pip's movie is the whole scene, opaque.
        let plan = try ShotExport.plan(d, format: .h264)
        XCTAssertEqual(plan.movies.map(\.file), ["01-screen.mp4", "03-title.mp4"])
        XCTAssertEqual(plan.cameras, [])
        XCTAssertEqual(plan.footage, [1])
        XCTAssertEqual(plan.omitted, [])
        // The report says the footage beside the camera's shots.
        var report = ShotsExport.Report(movies: plan.movies.map(\.file), format: .h264, list: [], animatic: nil, cameras: [],
                                        footage: ["2 `factory`"], omitted: [], estimated: false, silence: nil, take: nil)
        XCTAssertEqual(report.lines, ["2 movies in \(MovieFormat.h264.title): 01-screen.mp4, 03-title.mp4",
                                      "1 shot is footage from elsewhere and has no movie: 2 `factory`"])
        report.footage = ["2 `a`", "4 `b`"]
        XCTAssertEqual(report.lines[1], "2 shots are footage from elsewhere and have no movie: 2 `a`, 4 `b`")
    }

    func testAPipsMovieIsTheSceneWithNothingInItsWindow() throws {
        // The window stands at the top left, over where the disc is not: the movie's frame there is the ground.
        let d = try pipAndFootage()
        let image = try d.image(at: 0.5, scale: 1, ground: true)
        let w = image.width
        var data = [UInt8](repeating: 0, count: w * image.height * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: image.height, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: image.height))
        // Every pixel is opaque, the window's among them.
        XCTAssertTrue(stride(from: 3, to: data.count, by: 4).allSatisfy { data[$0] == 255 })
        let ground = d.env.style.ground.color.lowercased()
        let i = (30 * w + 30) * 4
        XCTAssertEqual(String(format: "#%02x%02x%02x", data[i], data[i + 1], data[i + 2]), ground)
    }

    func testRefusesAPlainSceneAndTheCards() throws {
        let plain = try loadDrawing(text: "size = [200, 200]\n", at: folder.appendingPathComponent("plain.liven"))
        XCTAssertThrowsError(try ShotExport.plan(plain, format: .prores)) {
            XCTAssertEqual("\($0)", "the scene is not a breakdown: it has no `[shot.<name>]` tables, so it has no shots to export")
        }
        XCTAssertThrowsError(try ShotExport.plan(try five(cards: true), format: .prores)) {
            XCTAssertEqual("\($0)", "a shot's movie is drawn with the cards off: load the scene without `cards` to export its shots")
        }
    }

    /// The first frame of a movie as straight color and alpha at a pixel, read as 32-bit BGRA.
    func firstFrame(_ url: URL) async throws -> (Int, Int) -> (r: Int, g: Int, b: Int, a: Int) {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        let sample = try XCTUnwrap(output.copyNextSampleBuffer())
        let buffer = try XCTUnwrap(CMSampleBufferGetImageBuffer(sample))
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let row = CVPixelBufferGetBytesPerRow(buffer)
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
        let bytes = Array(UnsafeBufferPointer(start: base, count: row * CVPixelBufferGetHeight(buffer)))
        reader.cancelReading()
        return { x, y in
            let i = y * row + x * 4
            let a = Int(bytes[i + 3])
            func un(_ c: UInt8) -> Int { a == 0 ? 0 : min(255, Int((Double(c) * 255 / Double(a)).rounded())) }
            return (un(bytes[i + 2]), un(bytes[i + 1]), un(bytes[i]), a)
        }
    }

    func testEachKindsAlphaInItsMovie() async throws {
        let d = try five()
        var seen: [Int] = []
        let plan = try ShotExport.writeMovies(d, into: folder.appendingPathComponent("out")) { done, total in
            XCTAssertEqual(total, 30)
            seen.append(done)
            return true
        }
        XCTAssertEqual(seen, Array(1...30))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.appendingPathComponent("out").path).sorted(), plan.movies.map(\.file))
        let out = folder.appendingPathComponent("out")

        // A scene: opaque everywhere, the disc red on the ground.
        let scene = try await firstFrame(out.appendingPathComponent("02-title.mov"))
        XCTAssertEqual(scene(5, 5).a, 255)
        XCTAssertEqual(scene(100, 100).a, 255)
        XCTAssertGreaterThan(scene(100, 100).r, 200)
        XCTAssertLessThan(scene(100, 100).g, 60)

        // A split on the right: its half opaque with the disc, the camera's half clear.
        let split = try await firstFrame(out.appendingPathComponent("03-numbers.mov"))
        XCTAssertEqual(split(150, 100).a, 255)
        XCTAssertGreaterThan(split(150, 100).r, 200)
        XCTAssertEqual(split(50, 100).a, 0)
        XCTAssertEqual(split(10, 190).a, 0)

        // An overlay: the scrim's opacity where only the scrim is, opaque under the disc.
        let overlay = try await firstFrame(out.appendingPathComponent("04-quiet.mov"))
        XCTAssertEqual(Double(overlay(20, 180).a), 128, accuracy: 4)
        XCTAssertLessThan(overlay(20, 180).r, 10)
        XCTAssertEqual(overlay(150, 40).a, 255)
        XCTAssertGreaterThan(overlay(150, 40).r, 200)
    }

    func testAStoppedExportLeavesNoMovie() throws {
        let d = try five()
        let out = folder.appendingPathComponent("out")
        XCTAssertThrowsError(try ShotExport.writeMovies(d, into: out) { done, _ in done < 15 }) {
            XCTAssertTrue($0 is CancellationError)
        }
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path), [])
    }
}
