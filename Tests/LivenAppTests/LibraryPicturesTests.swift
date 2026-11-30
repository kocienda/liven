import CoreGraphics
import ImageIO
import LivenAppCore
import UniformTypeIdentifiers
import LivenKit
import XCTest

/// The pictures the Cast panel shows: a cast member drawn by the engine, and a picture member as its file reads, each fitted
/// into one frame.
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

    func testACastMemberIsDrawnWholeInThePicturesFrame() throws {
        let phone = package.appendingPathComponent("Examples/props/phone.toml")
        let picture = try XCTUnwrap(LibraryPictures.castMember(phone))
        XCTAssertEqual(picture.width, LibraryPictures.width)
        XCTAssertEqual(picture.height, LibraryPictures.height)
        // A phone is taller than it is wide: fitted whole, it leaves the frame's sides clear.
        let bytes = pixels(picture)
        XCTAssertEqual(pixel(bytes, 2, LibraryPictures.height / 2)[3], 0)
        XCTAssertEqual(pixel(bytes, LibraryPictures.width / 2, LibraryPictures.height / 2)[3], 255)
    }

    func testAPictureIsDrawnAtTheSizeAskedFor() throws {
        // A cell 150 pt wide on a 2x screen is drawn 300 px wide, 8 to 5.
        let size = LibraryPictures.Size(points: 150, scale: 2)
        XCTAssertEqual([size.width, size.height], [300, 188])
        XCTAssertEqual(LibraryPictures.Size(points: 96, scale: 2), .standard)
        XCTAssertEqual(LibraryPictures.Size(points: 64, scale: 1), LibraryPictures.Size(width: 64))

        // A cast member at that size is fitted whole as at the standard one: a phone leaves the frame's sides clear.
        let phone = package.appendingPathComponent("Examples/props/phone.toml")
        let picture = try XCTUnwrap(LibraryPictures.castMember(phone, size: size))
        XCTAssertEqual([picture.width, picture.height], [300, 188])
        let bytes = pixels(picture)
        func alpha(_ x: Int, _ y: Int) -> UInt8 { bytes[(y * 300 + x) * 4 + 3] }
        XCTAssertEqual(alpha(3, 94), 0)
        XCTAssertEqual(alpha(150, 94), 255)

        // A picture member at a small size fills the frame's width and leaves its top clear.
        let file = scratch.appendingPathComponent("pictures/wide.png")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))
        let small = try XCTUnwrap(LibraryPictures.picture(file, size: LibraryPictures.Size(width: 64)))
        XCTAssertEqual([small.width, small.height], [64, 40])
        let smallBytes = pixels(small)
        XCTAssertEqual(smallBytes[(20 * 64 + 32) * 4 + 3], 255)
        XCTAssertEqual(smallBytes[(1 * 64 + 32) * 4 + 3], 0)
    }

    func testACastMemberIsDrawnInTheStyleNamedAndInTheBuiltInLookWhereThatDoesNotRead() throws {
        let styles = library.folder(.styles)
        try write("[ground]\ncolor = \"#ffffff\"\npattern = \"none\"\n\n[palette]\nblue = \"#ff0000\"\n", to: styles.appendingPathComponent("plain.toml"))
        let dot = scratch.appendingPathComponent("props/dot.toml")
        try write("[[shape]]\nkind = \"rect\"\nat = [0, 0]\nsize = [200, 120]\ncolor = \"blue\"\n", to: dot)
        let plain = try XCTUnwrap(LibraryPictures.castMember(dot, style: "plain", styles: styles))
        let builtIn = try XCTUnwrap(LibraryPictures.castMember(dot))
        XCTAssertNotEqual(pixels(plain), pixels(builtIn))
        let missing = try XCTUnwrap(LibraryPictures.castMember(dot, style: "nowhere", styles: styles))
        XCTAssertEqual(pixels(missing), pixels(builtIn))
        XCTAssertNil(LibraryPictures.castMember(scratch.appendingPathComponent("props/none.toml")))
    }

    func testAPictureMemberIsItsImageFittedWholeAndNothingWhereItDoesNotRead() throws {
        // A wide red image, twice as wide as it is tall: fitted, it fills the frame's width and leaves its top clear.
        let file = scratch.appendingPathComponent("pictures/wide.jpg")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let context = try XCTUnwrap(CGContext(data: nil, width: 40, height: 20, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 40, height: 20))
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(file as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))

        let picture = try XCTUnwrap(LibraryPictures.picture(file))
        XCTAssertEqual(picture.width, LibraryPictures.width)
        XCTAssertEqual(picture.height, LibraryPictures.height)
        let bytes = pixels(picture)
        let middle = pixel(bytes, LibraryPictures.width / 2, LibraryPictures.height / 2)
        XCTAssertGreaterThan(middle[0], 240)
        XCTAssertLessThan(middle[1], 16)
        XCTAssertEqual(pixel(bytes, LibraryPictures.width / 2, 2)[3], 0)

        try write("not an image", to: scratch.appendingPathComponent("pictures/broken.png"))
        XCTAssertNil(LibraryPictures.picture(scratch.appendingPathComponent("pictures/broken.png")))
        XCTAssertNil(LibraryPictures.picture(scratch.appendingPathComponent("pictures/none.png")))
    }
}
