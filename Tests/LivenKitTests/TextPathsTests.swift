import CoreText
import XCTest
@testable import LivenKit

/// A font file's embedding permission read from `OS/2` table bytes, and a text written as a group of paths: where
/// the paths stand, what they and the group carry, the frames beside the text's own, and what is refused.
final class TextPathsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    /// An `OS/2` table as far as `fsType`: version, xAvgCharWidth, usWeightClass, usWidthClass, fsType.
    private func os2(version: UInt16 = 4, _ fsType: UInt16, length: Int = 78) -> Data {
        var bytes = [UInt8](repeating: 0, count: max(length, 10))
        bytes[0] = UInt8(version >> 8); bytes[1] = UInt8(version & 0xff)
        bytes[5] = 0x90
        bytes[8] = UInt8(fsType >> 8); bytes[9] = UInt8(fsType & 0xff)
        return Data(bytes.prefix(length))
    }

    func testEachEmbeddingPermissionIsReadFromFsType() {
        XCTAssertEqual(FontEmbedding(os2: os2(0x0000)), .installable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0002)), .restricted)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0004)), .previewAndPrint)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0008)), .editable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0200)), .bitmapOnly)
        // No subsetting restricts nothing here, alone or beside a permission.
        XCTAssertEqual(FontEmbedding(os2: os2(0x0100)), .installable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0108)), .editable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0104)), .previewAndPrint)
        // Bitmaps only beside a permission that allows outlines still allows none of them.
        XCTAssertEqual(FontEmbedding(os2: os2(0x0208)), .bitmapOnly)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0202)), .restricted)
    }

    func testMoreThanOnePermissionIsTheLeastRestrictiveAndTheReservedBitIsNothing() {
        XCTAssertEqual(FontEmbedding(os2: os2(version: 1, 0x000c)), .editable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x000a)), .editable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0006)), .previewAndPrint)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0001)), .installable)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0003)), .restricted)
        // Bits 4 to 15 mean nothing in a table of version 0 or 1.
        XCTAssertEqual(FontEmbedding(os2: os2(version: 1, 0x0200)), .installable)
        XCTAssertEqual(FontEmbedding(os2: os2(version: 0, 0x0208)), .editable)
        XCTAssertEqual(FontEmbedding(os2: os2(version: 2, 0x0200)), .bitmapOnly)
    }

    func testAFontWithNoTableDeclaresNothing() {
        XCTAssertEqual(FontEmbedding(os2: nil), .undeclared)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0002, length: 9)), .undeclared)
        XCTAssertEqual(FontEmbedding(os2: os2(0x0002, length: 10)), .restricted)
    }

    func testOnlyInstallableEditableAndUndeclaredAreConverted() {
        let allowed = FontEmbedding.allCases.filter { $0.refusal == nil }
        XCTAssertEqual(allowed, [.undeclared, .installable, .editable])
        XCTAssertEqual(FontEmbedding.restricted.refusal, "its file declares Restricted License embedding, under which the font is not modified, embedded or exchanged without its owner's permission")
        XCTAssertEqual(FontEmbedding.previewAndPrint.refusal, "its file allows Preview & Print embedding at most, which is for a document opened read-only, and paths in a movie are there to be edited")
        XCTAssertEqual(FontEmbedding.bitmapOnly.refusal, "its file allows only its bitmaps to be embedded, and none of its outline data")
    }

    // MARK: the conversion

    private let head = "size = [800, 300]\nend = 3\n\n[[shape]]\nkind = \"rect\"\nat = [400, 150]\nsize = [600, 200]\n"
    private let tail = "\n[[shape]]\nkind = \"disc\"\nat = [560, 170]\nsize = [60, 60]\n"

    private func word(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"text\"\ntext = \"Hi it\"\nfont = \"Helvetica-Bold\"\n\(keys)\nsize = [500, 120]\n"
    }

    private func scene(_ text: String) throws -> Scene { try XCTUnwrap(try loadDrawing(text: text, at: url) as? Scene) }

    /// The text at `shape[1]` converted with every font allowed, whatever this Mac's files say.
    private func converted(_ text: String, embedding: FontEmbedding = .installable) throws -> (paths: TextPaths, file: SceneFile) {
        var file = try SceneFile(text: text)
        let paths = try TextPaths("shape[1]", in: file, drawing: try scene(text), embedding: { _ in embedding })
        try paths.apply(to: &file)
        return (paths, file)
    }

    func testTheGroupStandsWhereTheTextStoodAndTakesItsName() throws {
        let text = head + "\n# The title.\n" + String(word("id = \"title\"\ncolor = \"#ff0000\"\nstroke = \"white\"\nstroke_width = 3\ntilt = -4\nat = [400, 150]\nappear = { at = 0.2, dur = 0.5 }  \nindex = 7\nshadow = false").dropFirst()) + tail
        let (paths, file) = try converted(text)
        XCTAssertEqual(paths.group, "title")
        XCTAssertEqual(paths.count, 4)
        XCTAssertEqual(paths.dropped, [])
        XCTAssertEqual(paths.report, "Converted `Hi it` to the group `title`: 4 paths, one a glyph.")
        XCTAssertEqual(paths.address, "group.title")
        // The group is written at the end, under the text's note, with the text's keys as they were written.
        XCTAssertTrue(file.text.hasSuffix("\n# The title.\n[group.title]\nat = [400, 150]\ntilt = -4\nappear = { at = 0.2, dur = 0.5 }\n"), file.text)
        // The paths stand in the text's place among the shapes, each with its paint, shadow and index.
        let shapes = try XCTUnwrap(file.value(at: "shape") as? [[String: Any]])
        XCTAssertEqual(shapes.map { $0["kind"] as? String }, ["rect", "path", "path", "path", "path", "disc"])
        for shape in shapes[1...4] {
            XCTAssertEqual(shape["in"] as? String, "title")
            XCTAssertEqual(shape["color"] as? String, "#ff0000")
            XCTAssertEqual(shape["stroke"] as? String, "white")
            XCTAssertEqual(shape["stroke_width"] as? Int, 3)
            XCTAssertEqual(shape["shadow"] as? Bool, false)
            XCTAssertEqual(shape["index"] as? Int, 7)
            XCTAssertNil(shape["id"])
            XCTAssertNil(shape["text"])
            XCTAssertNil(shape["font"])
        }
        XCTAssertNoThrow(try scene(file.text))
    }

    func testATextsFrameIsCarriedToItsGroupWithoutItsSize() throws {
        let text = head + word("id = \"title\"\nat = [400, 150]\nframe = { at = \"= pose + [t, 0]\", size = \"= pose\" }") + tail
        XCTAssertNoThrow(try scene(text))
        let (paths, file) = try converted(text)
        XCTAssertEqual(paths.dropped, ["frame.size"], "a group is sized by `scale`")
        let frame = try XCTUnwrap(file.value(at: "group.title.frame") as? [String: Any])
        XCTAssertEqual(frame.keys.sorted(), ["at"])
        XCTAssertEqual(frame["at"] as? String, "= pose + [t, 0]")
        XCTAssertNoThrow(try scene(file.text), "the converted scene loads")
    }

    /// A text kept true by a style's hand is converted to a group kept true, so its paths stay true.
    func testATextKeptTrueGivesAGroupKeptTrue() throws {
        let text = head + word("id = \"title\"\nat = [400, 150]\nwobble = false") + tail
        let (_, file) = try converted(text)
        XCTAssertEqual(file.value(at: "group.title.wobble") as? Bool, false)
        XCTAssertNoThrow(try scene(file.text), "the converted scene loads")
    }

    func testThePathsAreTheTextsGlyphsWhereItSetThem() throws {
        let text = head + word("id = \"title\"\ncolor = \"#ff0000\"\nstroke = \"white\"\nstroke_width = 3\ntilt = -4\nat = [400, 150]\nshadow = false") + tail
        let before = try scene(text)
        let after = try scene(try converted(text).file.text)
        // Each glyph's outline in the frame, tilt and all, against the path made from it.
        let glyphs = try XCTUnwrap(before.actors[1].shape as? Word).glyphs(h: 120)
        let made = after.actors.indices.filter { after.actors[$0].kind == "path" }
        XCTAssertEqual(made.count, glyphs.count)
        let whole = try XCTUnwrap(before.frameOutline(1, 1)).path.boundingBoxOfPath
        var union = CGRect.null
        var length = 0.0
        for n in made {
            let path = try XCTUnwrap(after.frameOutline(n, 1)).path
            union = union.union(path.boundingBoxOfPath)
            length += PathMeasure(path).length
        }
        for (a, b) in [(union.minX, whole.minX), (union.minY, whole.minY), (union.maxX, whole.maxX), (union.maxY, whole.maxY)] {
            XCTAssertEqual(a, b, accuracy: 0.05)
        }
        XCTAssertEqual(length, PathMeasure(try XCTUnwrap(before.frameOutline(1, 1)).path).length, accuracy: 0.5)
        // And the frame itself: the same picture, but for the rounding of a point to a hundredth of a pixel.
        let a = try bytes(before, 1), b = try bytes(after, 1)
        XCTAssertEqual(a.count, b.count)
        let far = zip(a, b).filter { abs(Int($0) - Int($1)) > 24 }.count
        XCTAssertLessThan(Double(far) / Double(a.count), 0.0005, "\(far) of \(a.count) bytes differ")
        // A frame with no text is a different picture, so the comparison above saw the letters.
        let bare = try bytes(try scene(head + tail), 1)
        XCTAssertGreaterThan(Double(zip(a, bare).filter { abs(Int($0) - Int($1)) > 24 }.count) / Double(a.count), 0.01)
    }

    func testACasedTextIsConvertedToItsCasedGlyphsAndNamedFromItsWords() throws {
        let cased = head + word("case = \"upper\"\ncolor = \"#ff0000\"\nat = [400, 150]\nshadow = false") + tail
        let capitals = (head + word("color = \"#ff0000\"\nat = [400, 150]\nshadow = false") + tail).replacingOccurrences(of: "Hi it", with: "HI IT")
        let (paths, file) = try converted(cased)
        XCTAssertEqual(paths.group, "hi-it")
        XCTAssertEqual(paths.report, "Converted `Hi it` to the group `hi-it`: 4 paths, one a glyph.")
        XCTAssertFalse(file.text.contains("case ="), file.text)
        let d = { (f: SceneFile) in ((f.value(at: "shape") as? [[String: Any]]) ?? []).compactMap { $0["d"] as? String } }
        XCTAssertEqual(d(file).count, 4)
        XCTAssertEqual(d(file), d(try converted(capitals).file))
    }

    private func bytes(_ d: Drawing, _ t: Double) throws -> [UInt8] {
        let image = try d.image(at: t, panels: [])
        var data = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return data
    }

    func testATextWithNoIdIsNamedFromItsWordsAndWithNoColorIsWrittenWhite() throws {
        let text = head + word("corner = [150, 90]\ntype = { at = 0.5 }") + tail + "\n[group.hi-it]\nat = [0, 0]\n"
        let (paths, file) = try converted(text)
        XCTAssertEqual(paths.group, "hi-it-2")
        XCTAssertEqual(paths.dropped, ["type"])
        XCTAssertEqual(paths.report, "Converted `Hi it` to the group `hi-it-2`: 4 paths, one a glyph; not carried: `type`.")
        // A corner is written as the center it gave.
        XCTAssertTrue(file.text.hasSuffix("\n[group.hi-it-2]\nat = [400, 150]\n"), file.text)
        let shapes = try XCTUnwrap(file.value(at: "shape") as? [[String: Any]])
        XCTAssertEqual(Set(shapes[1...4].compactMap { $0["color"] as? String }), ["white"])
        XCTAssertNoThrow(try scene(file.text))

        XCTAssertEqual(TextPaths.name(for: "Simon & Sons, 2026!", taken: []), "simon-sons-2026")
        XCTAssertEqual(TextPaths.name(for: "…", taken: ["text"]), "text-2")
    }

    func testARestrictedFontIsRefusedByNameAndNothingIsWritten() throws {
        let text = head + word("id = \"title\"\nat = [400, 150]") + tail
        for (embedding, why) in [(FontEmbedding.restricted, "Restricted License"), (.previewAndPrint, "Preview & Print"), (.bitmapOnly, "only its bitmaps")] {
            XCTAssertThrowsError(try converted(text, embedding: embedding)) { error in
                let message = "\(error)"
                XCTAssertTrue(message.hasPrefix("Convert to Paths is refused for the font Helvetica Bold (`Helvetica-Bold`): its file "), message)
                XCTAssertTrue(message.contains(why), message)
                XCTAssertTrue(message.hasSuffix("The text draws, draws on, writes by hand and traces as it is; what is refused is writing the font's outlines, or a line worked out from them, into the movie"), message)
            }
        }
        // The same text still draws from its outline, and draws on: only the writing out is refused.
        XCTAssertNoThrow(try scene(head + word("at = [400, 150]\nstroke = \"white\"\ndraw = { at = 0.2 }") + tail))
        for embedding in [FontEmbedding.undeclared, .installable, .editable] {
            XCTAssertNoThrow(try converted(text, embedding: embedding))
        }
    }

    func testOnlyATextOfTheSceneIsConverted() throws {
        let text = head + word("at = [400, 150]") + tail
        let file = try SceneFile(text: text)
        let drawing = try scene(text)
        func message(_ address: SceneFile.Address) -> String {
            do { _ = try TextPaths(address, in: file, drawing: drawing); return "" } catch { return "\(error)" }
        }
        XCTAssertEqual(message("shape[0]"), "`shape[0]` is a `rect`: Convert to Paths takes a `text`")
        XCTAssertEqual(message("shape[9]"), "Convert to Paths takes a `text` among the movie's own `[[shape]]` entries, and `shape[9]` is not one")
        XCTAssertEqual(message("size"), "Convert to Paths takes a `text` among the movie's own `[[shape]]` entries, and `size` is not one")
        // A text of spaces has no contours.
        let blank = head + "\n[[shape]]\nkind = \"text\"\ntext = \"  \"\nat = [400, 150]\nsize = [500, 120]\n"
        XCTAssertThrowsError(try TextPaths("shape[1]", in: try SceneFile(text: blank), drawing: try scene(blank), embedding: { _ in .installable })) { error in
            XCTAssertEqual("\(error)", "`shape[1]` has no outline to convert: none of the characters of its `text` has contours")
        }
    }

    func testATextChangedSinceIsNotConverted() throws {
        let text = head + word("at = [400, 150]") + tail
        let paths = try TextPaths("shape[1]", in: try SceneFile(text: text), drawing: try scene(text), embedding: { _ in .installable })
        var other = try SceneFile(text: text.replacingOccurrences(of: "Hi it", with: "Hello"))
        XCTAssertThrowsError(try paths.apply(to: &other)) { XCTAssertEqual("\($0)", "`shape[1]` is no longer the text `Hi it`") }
    }
}
