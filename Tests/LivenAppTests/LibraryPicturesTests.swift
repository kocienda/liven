import CoreGraphics
import LivenAppCore
import LivenKit
import XCTest

/// The pictures the library panel shows: a prop, a style and a template, each drawn by the engine into one frame.
final class LibraryPicturesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!
    var library: Library { Library(scratch.appendingPathComponent("library", isDirectory: true)) }

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-pictures-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    private func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// The picture's pixels, as RGBA bytes, top row first.
    private func pixels(_ image: CGImage) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &bytes, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return bytes
    }

    private func pixel(_ bytes: [UInt8], _ x: Int, _ y: Int) -> [UInt8] {
        let i = (y * LibraryPictures.width + x) * 4
        return Array(bytes[i ..< i + 4])
    }

    func testAPropIsDrawnWholeInThePicturesFrame() throws {
        let phone = package.appendingPathComponent("Examples/props/phone.toml")
        let picture = try XCTUnwrap(LibraryPictures.prop(phone))
        XCTAssertEqual(picture.width, LibraryPictures.width)
        XCTAssertEqual(picture.height, LibraryPictures.height)
        // A phone is taller than it is wide: fitted whole, it leaves the frame's sides clear.
        let bytes = pixels(picture)
        XCTAssertEqual(pixel(bytes, 2, LibraryPictures.height / 2)[3], 0)
        XCTAssertEqual(pixel(bytes, LibraryPictures.width / 2, LibraryPictures.height / 2)[3], 255)
    }

    func testAPropIsDrawnInTheStyleNamedAndInTheBuiltInLookWhereThatDoesNotRead() throws {
        let styles = library.folder(.styles)
        try write("[ground]\ncolor = \"#ffffff\"\npattern = \"none\"\n\n[palette]\nblue = \"#ff0000\"\n", to: styles.appendingPathComponent("plain.toml"))
        let dot = scratch.appendingPathComponent("props/dot.toml")
        try write("[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [200, 120]\ncolor = \"blue\"\n", to: dot)
        let plain = try XCTUnwrap(LibraryPictures.prop(dot, style: "plain", styles: styles))
        let builtIn = try XCTUnwrap(LibraryPictures.prop(dot))
        XCTAssertNotEqual(pixels(plain), pixels(builtIn))
        let missing = try XCTUnwrap(LibraryPictures.prop(dot, style: "nowhere", styles: styles))
        XCTAssertEqual(pixels(missing), pixels(builtIn))
        XCTAssertNil(LibraryPictures.prop(scratch.appendingPathComponent("props/none.toml")))
    }

    func testAStyleIsItsGroundWithADotOfEachPaletteColour() throws {
        let styles = library.folder(.styles)
        try write("[ground]\ncolor = \"#ffffff\"\nline = \"#ffffff\"\n\n[palette]\nblue = \"#ff0000\"\n", to: styles.appendingPathComponent("plain.toml"))
        let picture = try XCTUnwrap(LibraryPictures.style(named: "plain", styles: styles))
        let bytes = pixels(picture)
        XCTAssertEqual(pixel(bytes, 4, 4), [255, 255, 255, 255])
        // The first dot is the palette's first role, blue, which this style makes red.
        let roles = Styling.palette(of: try Style.load(name: "plain", dir: styles, overrides: [:])).count
        let shown = min(roles, 12)
        let first = (LibraryPictures.width - shown * 12 - (shown - 1) * 3) / 2 + 6
        XCTAssertEqual(pixel(bytes, first, LibraryPictures.height - 16), [255, 0, 0, 255])
        // The built-in look draws with no folder at all, and is not this one.
        let builtIn = try XCTUnwrap(LibraryPictures.style(named: "tug", styles: nil))
        XCTAssertNotEqual(pixels(builtIn), bytes)
        XCTAssertNil(LibraryPictures.style(named: "nowhere", styles: styles))
    }

    func testATemplateIsItsPosterStillAndOtherwiseItsLastFrame() throws {
        let scene = """
        size = [320, 200]
        fps = 30
        end = 2

        [[shape]]
        kind = "rect"
        at = [160, 100]
        size = [300, 180]
        color = "blue"
        exit = { at = 1, by = [0, -900], dur = 0.2 }
        """
        let last = library.folder(.templates).appendingPathComponent("last.toml")
        let poster = library.folder(.templates).appendingPathComponent("poster.toml")
        try write(scene, to: last)
        try write(scene.replacingOccurrences(of: "end = 2\n", with: "end = 2\n\n[stills]\nposter = 0.5\n"), to: poster)
        let atEnd = try XCTUnwrap(LibraryPictures.template(last, library: library))
        let atPoster = try XCTUnwrap(LibraryPictures.template(poster, library: library))
        // By the end the rect has left; at the poster it fills the frame.
        XCTAssertNotEqual(pixels(atEnd), pixels(atPoster))
        XCTAssertEqual(pixel(pixels(atEnd), 96, 60), pixel(pixels(atEnd), 4, 4))
        XCTAssertNotEqual(pixel(pixels(atPoster), 96, 60), pixel(pixels(atPoster), 4, 4))
    }

    func testATemplateDrawsWithTheLibrarysProps() throws {
        try FileManager.default.createDirectory(at: library.folder(.props), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: package.appendingPathComponent("Examples/props/phone.toml"), to: library.folder(.props).appendingPathComponent("phone.toml"))
        let template = library.folder(.templates).appendingPathComponent("chirp.toml")
        try write(String(contentsOf: package.appendingPathComponent("Examples/chirp.toml"), encoding: .utf8), to: template)
        XCTAssertNotNil(LibraryPictures.template(template, library: library))
        // With no prop of the name in the library, the template does not draw, and has no picture.
        try FileManager.default.removeItem(at: library.folder(.props).appendingPathComponent("phone.toml"))
        XCTAssertNil(LibraryPictures.template(template, library: library))
    }
}
