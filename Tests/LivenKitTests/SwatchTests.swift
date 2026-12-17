import CoreGraphics
import Foundation
import ImageIO
@testable import LivenKit
import XCTest

/// The swatch stage, `liven swatch`: a material drawn flat at a known size in millimeters under the stage's studio
/// light, once a stop of `real`, with a picture beside it at the same scale, read where it is and copied nowhere.
final class SwatchTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-swatch-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// A movie that writes a material of its own, a slate blue far from the stage's light gray ground.
    func movie() throws -> URL {
        let url = scratch.appendingPathComponent("slate.liven")
        try """
        size = [100, 100]

        [material.test-slate]
        like = "stone"
        color = "#33558a"

        [material.test-slate.real]
        highlight = 0.4

        [[shape]]
        kind = "disc"
        color = "blue"
        at = [50, 50]
        size = 20
        """.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// A picture 200 × 100 px, red on its left half and blue on its right.
    func picture() throws -> URL {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let ctx = try XCTUnwrap(CGContext(data: nil, width: 200, height: 100, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
        ctx.setFillColor(red: 0, green: 0, blue: 1, alpha: 1)
        ctx.fill(CGRect(x: 100, y: 0, width: 100, height: 100))
        let url = scratch.appendingPathComponent("photo/sample.png")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try writePNG(try XCTUnwrap(ctx.makeImage()), to: url)
        return url
    }

    func testTheStageIsAMovieOfItsOwnThatNamesThePictureWhereItIs() throws {
        var swatch = Swatch(material: "test-slate")
        swatch.scene = try movie()
        swatch.width = 50
        swatch.height = 50
        swatch.reals = [0, 1]
        swatch.picture = try picture()
        swatch.pictureWidth = 50
        let text = try swatch.movieText()
        // The movie's material is laid in whole, its real end with it, and nothing else of the movie.
        XCTAssertTrue(text.contains("[material.test-slate]\nlike = \"stone\""))
        XCTAssertTrue(text.contains("[material.test-slate.real]\nhighlight = 0.4"))
        XCTAssertFalse(text.contains("kind = \"disc\""))
        // The stage's own light: a sized source, panels, a light from the ground and the tone curve.
        for line in ["size = 25", "bounce = 0.25", "tone = 1", "[[light.panel]]", "[[light.fill]]", "kind = \"orthographic\""] {
            XCTAssertTrue(text.contains(line), line)
        }
        // A use a stop, and the picture named at its own path, never copied beside the stage.
        XCTAssertTrue(text.contains("real = 0\n"))
        XCTAssertTrue(text.contains("real = 1\n"))
        XCTAssertTrue(text.contains("path = \"\(try picture().path)\""))
        // The member is the swatch's size at the density.
        XCTAssertTrue(swatch.memberText().contains("d = \"M -100 -100 L 100 -100 L 100 100 L -100 100 Z\""))
        XCTAssertTrue(swatch.memberText().contains("mm = 4"))
    }

    func testItRefusesWhatCannotBeDrawn() {
        var swatch = Swatch(material: "stone")
        swatch.reals = [1.5]
        XCTAssertThrowsError(try swatch.movieText())
        swatch.reals = [0]
        swatch.width = 0
        XCTAssertThrowsError(try swatch.movieText())
        swatch.width = 100
        swatch.pictureWidth = 40
        XCTAssertThrowsError(try swatch.movieText())
        var unknown = Swatch(material: "no-such-material")
        unknown.reals = [0]
        XCTAssertThrowsError(try unknown.image())
    }

    /// Runs the built `liven` beside the tests, and gives what it printed and its exit status.
    func liven(_ arguments: [String]) throws -> (text: String, status: Int32) {
        let tool = Bundle(for: SwatchTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        let process = Process()
        process.executableURL = tool
        process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
        process.arguments = arguments
        let said = Pipe()
        process.standardOutput = said
        process.standardError = said
        try process.run()
        let text = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (text, process.terminationStatus)
    }

    func testTheCommandWritesASheetOfTheSwatchesAndThePicture() throws {
        let out = scratch.appendingPathComponent("out", isDirectory: true)
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        let sheet = out.appendingPathComponent("sheet.png")
        let photo = try picture()
        let run = try liven(["swatch", "test-slate", "--scene", try movie().path, "--size", "50", "--density", "4", "--real", "0,1",
                             "--picture", photo.path, "--picture-mm", "50", "--out", sheet.path])
        XCTAssertEqual(run.status, 0, run.text)
        XCTAssertTrue(run.text.contains("`test-slate` at 2 stops of real beside sample.png"), run.text)
        // Only the sheet is written: the picture is read where it is.
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path), ["sheet.png"])
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(sheet as CFURL, nil))
        let bitmap = try LookBitmap(try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil)))
        // Two swatches 200 px a side and the picture 200 px across, 40 px apart inside a 40 px margin, under a 64 px
        // head and over a 56 px foot.
        XCTAssertEqual(bitmap.width, 760)
        XCTAssertEqual(bitmap.height, 400)
        func rgb(_ x: Int, _ y: Int) -> [Int] {
            let i = (y * bitmap.width + x) * 4
            return (0 ..< 3).map { Int(bitmap.bytes[i + $0]) }
        }
        let ground = rgb(20, 380)
        XCTAssertEqual(ground, [0xd8, 0xd8, 0xd5].map { $0 }, "the stage's light gray ground")
        // Each swatch is the slate blue, lit, and nothing of the ground.
        for x in [140, 420] {
            let c = rgb(x, 204)
            XCTAssertGreaterThan(c[2], c[0] + 30, "swatch at \(x): \(c)")
        }
        // The picture at the same scale as the swatches: 50 mm across at 4 px a millimeter is 200 px, half of it red
        // and half blue, 100 px tall, and the ground under it.
        XCTAssertEqual(rgb(570, 154), [255, 0, 0])
        XCTAssertEqual(rgb(670, 154), [0, 0, 255])
        XCTAssertEqual(rgb(525, 154), [255, 0, 0])
        XCTAssertEqual(rgb(715, 154), [0, 0, 255])
        XCTAssertEqual(rgb(620, 230), ground)
        XCTAssertEqual(rgb(500, 154), ground)
    }
}
