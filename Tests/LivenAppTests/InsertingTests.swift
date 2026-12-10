import AppKit
import CoreGraphics
import ImageIO
import LivenAppCore
import LivenKit
import UniformTypeIdentifiers
import XCTest

/// What Insert writes: each kind's starting keys appended to File ▸ New's scene, which must then read and draw.
final class InsertingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-insert-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // A picture 300 pixels wide beside the scene.
        let context = try XCTUnwrap(CGContext(data: nil, width: 300, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                                              space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 1, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 300, height: 200))
        let out = try XCTUnwrap(CGImageDestinationCreateWithURL(folder.appendingPathComponent("art.png") as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(out, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(out))
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    /// Bindings with a capture and two crops, as a `crop` needs.
    var bindings: Bindings {
        var b = Bindings()
        b.source = "/nowhere/frame-%04d.png"
        b.crops = ["popup": [0, 0, 100, 80], "bar": [0, 0, 400, 40]]
        return b
    }

    func given(_ kind: String) -> Inserting.Given {
        switch kind {
        case "crop": return Inserting.Given(crop: Inserting.firstCrop(bindings))
        case "picture": return Inserting.Given(path: "art.png", pixels: 300)
        default: return Inserting.Given()
        }
    }

    /// The text an insert of `kind` leaves on `text`, with the scene's length as it is drawn before and whether it
    /// is a still.
    func inserted(_ kind: String, on text: String, width: Double, height: Double, until: Double = 0, frames: Int = 1, still: Bool = true) throws -> (String, SceneFile.Address) {
        var file = try SceneFile(text: text)
        let (edit, address) = try XCTUnwrap(Inserting.edit(kind, in: file, width: width, height: height, until: until, frames: frames, still: still, given: given(kind)))
        XCTAssertEqual(edit.name, "Insert " + Inserting.title(kind))
        try edit.make(&file)
        return (file.text, address)
    }

    func testEveryKindInsertedInANewSceneReadsAndDraws() throws {
        for (width, height) in [(960, 1080), (1920, 1080)] {
            for kind in ShapeKinds.all where !ShapeKinds.uninserted.contains(kind.name) {
                let (text, address) = try inserted(kind.name, on: SceneText.new(width: width, height: height), width: Double(width), height: Double(height))
                XCTAssertEqual(address, "shape[0]")
                let url = folder.appendingPathComponent("\(kind.name)-\(width).toml")
                try text.write(to: url, atomically: true, encoding: .utf8)
                let scene: LoadedScene
                switch SceneLoad.load(url, bindings: bindings) {
                case .success(let s): scene = s
                case .failure(let f): XCTFail("\(kind.name) at \(width): \(f)\n\(text)"); continue
                }
                // The keys are the kind's own and the ones every shape takes, in the order kind, its own, at, size;
                // a line's own end with its two ends, which place it.
                let file = try XCTUnwrap(scene.file)
                let keys = try XCTUnwrap(Inserting.keys(of: kind.name, width: Double(width), height: Double(height), given: given(kind.name))).map(\.0)
                XCTAssertEqual(keys.first, "kind")
                if TwoEndedKinds.names.contains(kind.name) {
                    XCTAssertEqual(Array(keys.suffix(2)), ["from", "to"])
                    XCTAssertTrue(keys.dropFirst().allSatisfy(kind.keys.contains), "\(kind.name): \(keys)")
                } else {
                    XCTAssertEqual(Array(keys.suffix(2)), ["at", "size"])
                    XCTAssertTrue(keys.dropFirst().dropLast(2).allSatisfy(kind.keys.contains), "\(kind.name): \(keys)")
                    XCTAssertEqual(file.value(at: "shape[0].at") as? [Int], [width / 2, 540])
                }
                if ["mark", "wave", "crop"].contains(kind.name) {
                    // A live mark, a wave and a crop move while they stand: the scene plays, and is given its `end`.
                    XCTAssertEqual(file.value(at: "end") as? Int, 4, kind.name)
                    XCTAssertFalse(scene.drawing.isStill, kind.name)
                    XCTAssertEqual(scene.drawing.until, 4, kind.name)
                } else {
                    // The new scene is a still, one frame, and is given no `end`.
                    XCTAssertNil(file.value(at: "end"), kind.name)
                    XCTAssertTrue(scene.drawing.isStill, kind.name)
                    XCTAssertEqual(scene.drawing.frames, 1, kind.name)
                }
                // A crop reads its capture when a frame is drawn, and the fixture has none.
                if kind.name != "crop" { XCTAssertNoThrow(try scene.drawing.image(at: 0, panels: []), kind.name) }
            }
        }
    }

    func testTheKeysAreWrittenInOrderAndSizesScaleWithTheShorterSide() throws {
        let (rect, _) = try inserted("rect", on: SceneText.new(width: 960, height: 1080), width: 960, height: 1080)
        XCTAssertEqual(rect, "size = [960, 1080]\nfps = 30\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [480, 540]\nsize = [356, 213]\n")
        let (pill, _) = try inserted("pill", on: SceneText.new(width: 1920, height: 1080), width: 1920, height: 1080)
        XCTAssertEqual(pill, "size = [1920, 1080]\nfps = 30\n\n[[shape]]\nkind = \"pill\"\ncolor = \"blue\"\nword = \"Label\"\nat = [960, 540]\nsize = [440, 116]\n")
        let (mark, _) = try inserted("mark", on: SceneText.new(width: 2160, height: 3840), width: 2160, height: 3840)
        XCTAssertTrue(mark.hasSuffix("[[shape]]\nkind = \"mark\"\nstate = \"working\"\nat = [1080, 1920]\nsize = 320\n"), mark)
        let (path, _) = try inserted("path", on: SceneText.new(width: 1080, height: 1080), width: 1080, height: 1080)
        XCTAssertTrue(path.hasSuffix("[[shape]]\nkind = \"path\"\nd = \"M 3 12 L 9 18 L 21 6\"\nbox = [24, 24]\nstroke = \"ink\"\nat = [540, 540]\nsize = [300, 300]\n"), path)
        let (crop, _) = try inserted("crop", on: SceneText.new(width: 1080, height: 1080), width: 1080, height: 1080)
        XCTAssertTrue(crop.hasSuffix("[[shape]]\nkind = \"crop\"\ncrop = \"bar\"\nspan = [0, 1]\nat = [540, 540]\nsize = 600\n"), crop)
        // A picture stands at its own pixels, or at six tenths of the frame's width where it is wider.
        let (picture, _) = try inserted("picture", on: SceneText.new(width: 1080, height: 1080), width: 1080, height: 1080)
        XCTAssertTrue(picture.hasSuffix("[[shape]]\nkind = \"picture\"\npath = \"art.png\"\nat = [540, 540]\nsize = 300\n"), picture)
        let narrow = try XCTUnwrap(Inserting.keys(of: "picture", width: 400, height: 1080, given: Inserting.Given(path: "art.png", pixels: 300)))
        XCTAssertEqual(narrow.last?.1 as? Int, 240)
        // A kind given nothing it needs, or not a kind, makes no keys.
        XCTAssertNil(Inserting.keys(of: "crop", width: 1080, height: 1080))
        XCTAssertNil(Inserting.keys(of: "picture", width: 1080, height: 1080))
        XCTAssertNil(Inserting.keys(of: "hexagon", width: 1080, height: 1080))
    }

    func testInsertingALineWritesItsEnds() throws {
        let keys = try XCTUnwrap(Inserting.keys(of: "line", width: 1080, height: 1920, given: Inserting.Given(at: (540, 960))))
        XCTAssertEqual(keys.map(\.0), ["kind", "stroke", "from", "to"])
        XCTAssertEqual(keys[2].1 as? [Int], [390, 960])
        XCTAssertEqual(keys[3].1 as? [Int], [690, 960])
        let (text, _) = try inserted("line", on: SceneText.new(width: 1080, height: 1920), width: 1080, height: 1920)
        XCTAssertFalse(text.contains("at = "), text)
        let url = folder.appendingPathComponent("line.toml")
        try text.write(to: url, atomically: true, encoding: .utf8)
        if case .failure(let f) = SceneLoad.load(url, bindings: bindings) { XCTFail("\(f)") }
    }

    func testAnInsertGoesAfterTheLastShapeAndLeavesAnEndTheFileSays() throws {
        let url = package.appendingPathComponent("Examples/hello.toml")
        let original = try String(contentsOf: url, encoding: .utf8)
        let (text, address) = try inserted("disc", on: original, width: 1080, height: 1920, until: 4.2, frames: 127, still: false)
        XCTAssertEqual(address, "shape[5]")
        XCTAssertEqual(text, original + "\n[[shape]]\nkind = \"disc\"\ncolor = \"blue\"\nat = [540, 960]\nsize = [300, 300]\n")
        XCTAssertNoThrow(try loadDrawing(text: text, at: url))

        // A scene that moves, says no `end` and has a length is given that length as its `end`, since the new shape
        // never leaves: every shape of this one leaves by 4 s.
        let endless = original.replacingOccurrences(of: "\nend = 4.2\n", with: "\n")
        let length = try loadDrawing(text: endless, at: url)
        XCTAssertFalse(length.isStill)
        let (kept, _) = try inserted("disc", on: endless, width: 1080, height: 1920, until: length.until, frames: length.frames, still: false)
        XCTAssertNotNil(try SceneFile(text: kept).value(at: "end"))
        let after = try loadDrawing(text: kept, at: url)
        XCTAssertEqual(after.until, length.until)
        XCTAssertEqual(after.frames, length.frames)
        XCTAssertEqual(Inserting.end(until: 4.2, frames: 127) as? Double, 4.2)
        XCTAssertEqual(Inserting.end(until: 3, frames: 91) as? Int, 3)
        XCTAssertEqual(Inserting.end(until: 0, frames: 1) as? Int, 4)
    }

    func testAnInsertIntoAStillWritesNoEndAndLeavesOneTheFileSays() throws {
        let new = SceneText.new(width: 1080, height: 1080)
        let (one, _) = try inserted("rect", on: new, width: 1080, height: 1080)
        let (two, address) = try inserted("disc", on: one, width: 1080, height: 1080)
        XCTAssertEqual(address, "shape[1]")
        XCTAssertNil(try SceneFile(text: two).value(at: "end"))
        let drawing = try loadDrawing(text: two, at: folder.appendingPathComponent("still.toml"))
        XCTAssertTrue(drawing.isStill)
        XCTAssertEqual(drawing.frames, 1)
        // A still that holds for a time keeps the `end` it says.
        let held = "end = 3\n" + new
        let (kept, _) = try inserted("rect", on: held, width: 1080, height: 1080, until: 3, frames: 91)
        XCTAssertTrue(kept.hasPrefix(held))
        XCTAssertEqual(try loadDrawing(text: kept, at: folder.appendingPathComponent("held.toml")).until, 3)
    }

    func testACropIsOfferedOnlyWithACaptureAndANamedCrop() {
        XCTAssertNil(Inserting.refusal("crop", bindings: bindings))
        XCTAssertEqual(Inserting.refusal("crop", bindings: Bindings()), "A crop shows a piece of a capture: it needs bindings beside the movie, with a capture and a named crop.")
        var noCrops = bindings
        noCrops.crops = [:]
        XCTAssertNotNil(Inserting.refusal("crop", bindings: noCrops))
        var noCapture = bindings
        noCapture.source = nil
        XCTAssertNotNil(Inserting.refusal("crop", bindings: noCapture))
        XCTAssertNil(Inserting.refusal("rect", bindings: Bindings()))
        XCTAssertEqual(Inserting.firstCrop(bindings), "bar")
        XCTAssertEqual(Inserting.title("rect"), "Rect")
    }

    /// The toolbar offers every kind once but the forms of a member in depth, which stand only in its parts: Path,
    /// Text, Symbol and Picture as buttons, the rest in Shape's pull-down, each with a symbol of its own that the
    /// system has.
    func testTheToolbarOffersEveryKindOnceEachWithASymbolOfItsOwn() {
        let all = ShapeKinds.all.map(\.name)
        let placed = all.filter { !ShapeKinds.uninserted.contains($0) }
        XCTAssertEqual(ShapeKinds.inDepth, ["ball", "block", "mesh", "relief", "region"])
        XCTAssertEqual(ShapeKinds.uninserted, ["ball", "block", "mesh", "relief", "region", "route"])
        XCTAssertEqual(Inserting.ownButtons, ["path", "text", "symbol", "picture"])
        XCTAssertTrue(Inserting.ownButtons.allSatisfy(all.contains))
        XCTAssertEqual(Set(Inserting.shapeKinds + Inserting.ownButtons), Set(placed))
        XCTAssertEqual(Inserting.shapeKinds.count + Inserting.ownButtons.count, placed.count)
        XCTAssertEqual(Inserting.shapeKinds.first, "pill")
        let symbols = all.map(Inserting.symbol)
        XCTAssertFalse(symbols.contains("square"), "a kind has no symbol of its own")
        XCTAssertEqual(Set(symbols).count, all.count)
        for (kind, name) in zip(all, symbols) {
            XCTAssertNotNil(NSImage(systemSymbolName: name, accessibilityDescription: nil), "\(kind)'s symbol \(name)")
        }
    }
}
