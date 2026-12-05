import CoreText
import XCTest
@testable import LivenKit

/// The looks check: two pictures compared by how they look, passing a pixel or two and failing what a viewer would see.
final class LooksTests: XCTestCase {
    /// What may change between two drawings of the test picture.
    struct Variant {
        var shift = 0.0
        var antialias = true
        var discShift = 0.0
        var rectColor: (Double, Double, Double) = (0x1f, 0x3a, 0x6b)
        var ground = 255.0
        var dot: (x: Int, y: Int, side: Int)? = nil
    }

    /// The test picture, 400 × 300 from the top left: a white ground, a filled navy rect, a red disc, a 2 px black line
    /// on a diagonal, a line of 18 pt text and a rect with a soft shadow.
    func picture(_ v: Variant = Variant(), width: Int = 400, height: Int = 300) throws -> LookBitmap {
        let ctx = try makeCanvas(Double(width), Double(height))
        ctx.setShouldAntialias(v.antialias)
        ctx.setFillColor(red: v.ground / 255, green: v.ground / 255, blue: v.ground / 255, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.translateBy(x: v.shift, y: v.shift)

        ctx.setFillColor(red: v.rectColor.0 / 255, green: v.rectColor.1 / 255, blue: v.rectColor.2 / 255, alpha: 1)
        ctx.fill(CGRect(x: 30, y: 30, width: 120, height: 80))

        ctx.setFillColor(red: 0.85, green: 0.15, blue: 0.15, alpha: 1)
        ctx.fillEllipse(in: CGRect(x: 280 + v.discShift, y: 60, width: 40, height: 40))

        ctx.setStrokeColor(red: 0, green: 0, blue: 0, alpha: 1)
        ctx.setLineWidth(2)
        ctx.move(to: CGPoint(x: 30, y: 280))
        ctx.addLine(to: CGPoint(x: 230, y: 150))
        ctx.strokePath()

        let font = CTFontCreateUIFontForLanguage(.system, 18, nil)!
        let attributed = NSAttributedString(string: "Looks, not bytes", attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
        let line = CTLineCreateWithAttributedString(attributed)
        ctx.saveGState()
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: 200, y: 260)
        CTLineDraw(line, ctx)
        ctx.restoreGState()

        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 10, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.5))
        ctx.setFillColor(red: 0.95, green: 0.8, blue: 0.3, alpha: 1)
        ctx.fill(CGRect(x: 280, y: 160, width: 80, height: 50))
        ctx.restoreGState()

        if let dot = v.dot {
            ctx.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
            ctx.fill(CGRect(x: dot.x, y: dot.y, width: dot.side, height: dot.side))
        }
        return try LookBitmap(try XCTUnwrap(ctx.makeImage()))
    }

    func testAPictureIsIdenticalToItself() throws {
        XCTAssertEqual(LookComparison.compare(try picture(), try picture()), .identical)
    }

    func testAHalfPixelAndAOnePixelShiftPass() throws {
        let reference = try picture()
        for shift in [0.5, 1] {
            let result = LookComparison.compare(reference, try picture(Variant(shift: shift)))
            XCTAssertTrue(result.passes, "shifted \(shift) px: \(result)")
            guard case .within = result else { return XCTFail("shifted \(shift) px: \(result) is not within") }
        }
    }

    func testAntialiasingOffPasses() throws {
        let result = LookComparison.compare(try picture(), try picture(Variant(antialias: false)))
        XCTAssertTrue(result.passes, "\(result)")
    }

    func testTheDiscMovedSixPixelsIsVisibleWhereItWasAndIs() throws {
        let result = LookComparison.compare(try picture(), try picture(Variant(discShift: 6)))
        guard case let .visible(_, _, box) = result else { return XCTFail("\(result)") }
        // The disc stood at 280…320 across and now at 286…326, centered at 80 down.
        for point in [CGPoint(x: 281, y: 80), CGPoint(x: 300, y: 80), CGPoint(x: 306, y: 80), CGPoint(x: 325, y: 80)] {
            XCTAssertTrue(box.contains(point), "\(box) holds \(point)")
        }
    }

    func testAChangedColorIsVisible() throws {
        let result = LookComparison.compare(try picture(), try picture(Variant(rectColor: (0x1f, 0x6b, 0x3a))))
        XCTAssertFalse(result.passes, "\(result)")
        guard case .visible = result else { return XCTFail("\(result)") }
    }

    func testAFourPixelDotIsVisibleAndASinglePixelPasses() throws {
        let reference = try picture()
        let dot = LookComparison.compare(reference, try picture(Variant(dot: (100, 180, 4))))
        guard case .visible = dot else { return XCTFail("a 4 × 4 dot: \(dot)") }
        let speck = LookComparison.compare(reference, try picture(Variant(dot: (100, 180, 1))))
        XCTAssertTrue(speck.passes, "a 1 × 1 dot: \(speck)")
    }

    func testAMissingDotIsVisible() throws {
        let result = LookComparison.compare(try picture(Variant(dot: (100, 180, 4))), try picture())
        guard case .visible = result else { return XCTFail("\(result)") }
    }

    func testAGroundTenLevelsOffIsVisibleByTone() throws {
        let reference = try picture(), now = try picture(Variant(ground: 0xf5))
        let result = LookComparison.compare(reference, now)
        guard case .visible = result else { return XCTFail("\(result)") }
        // No pixel is off by count: the ground is 10 levels from white, well inside a pixel's tolerance.
        let counted = LookComparison.analyze(reference, now, tolerance: LookTolerance(radius: 2, color: 40, tile: 16, count: 6, toneTile: 64, tone: 255))
        XCTAssertTrue(counted.failing.isEmpty, "\(counted.failing)")
    }

    func testPicturesOfDifferentSizesAreNotCompared() throws {
        let result = LookComparison.compare(try picture(), try picture(width: 401))
        XCTAssertEqual(result, .sized(reference: (400, 300), now: (401, 300)))
        XCTAssertFalse(result.passes)
    }

    func testTheDiffPictureMarksTheOffPixelsInRed() throws {
        let reference = try picture(), now = try picture(Variant(discShift: 6))
        let diff = LookComparison.diffPicture(reference, now)
        XCTAssertEqual(diff.width, reference.width)
        XCTAssertEqual(diff.height, reference.height)
        let analysis = LookComparison.analyze(reference, now, tolerance: .standard)
        XCTAssertGreaterThan(analysis.offCount, 0)
        for i in 0 ..< diff.width * diff.height where analysis.off[i] {
            XCTAssertEqual(Array(diff.bytes[i * 4 ..< i * 4 + 4]), [255, 0, 0, 255])
        }
        // A pixel far from any difference is the reference faded toward white: the navy rect reads light.
        let p = (70 * diff.width + 90) * 4
        XCTAssertGreaterThan(Int(diff.bytes[p]), 150)
        XCTAssertNotEqual(Array(diff.bytes[p ..< p + 4]), [255, 0, 0, 255])
    }

    func testABitmapRoundTripsThroughItsImage() throws {
        let bitmap = try picture()
        XCTAssertEqual(try LookBitmap(bitmap.image), bitmap)
    }

    // MARK: The set

    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// A manifest of `text` written to a temporary folder, read.
    func manifest(_ text: String) throws -> LookSet {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("looks-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("looks.toml")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return try LookSet(contentsOf: url)
    }

    /// The manifest refused, its message holding each of `words`.
    func assertRefused(_ text: String, _ words: [String], file: StaticString = #filePath, line: UInt = #line) {
        do {
            _ = try manifest(text)
            XCTFail("refused nothing", file: file, line: line)
        } catch {
            let message = "\(error)"
            XCTAssertTrue(message.contains("looks.toml"), "names the file: \(message)", file: file, line: line)
            for word in words { XCTAssertTrue(message.contains(word), "says \(word): \(message)", file: file, line: line) }
        }
    }

    func testTheManifestsRefusalsNameTheFileTheEntryAndTheKey() {
        let hello = package.appendingPathComponent("Examples/hello.toml").path
        assertRefused("[[look]]\nname = \"a\"\nsheet = \"neomod\"\ncolor = 1\n", ["look 1 (a)", "`color`"])
        assertRefused("[[look]]\nsheet = \"neomod\"\n", ["look 1", "`name`", "missing"])
        assertRefused("[[look]]\nname = \"Big One\"\nsheet = \"neomod\"\n", ["look 1", "`name`"])
        assertRefused("[[look]]\nname = \"a\"\nsheet = \"neomod\"\n[[look]]\nname = \"a\"\nsheet = \"tooled\"\n", ["look 2 (a)", "`name`", "twice"])
        assertRefused("[[look]]\nname = \"a\"\n", ["look 1 (a)", "neither"])
        assertRefused("[[look]]\nname = \"a\"\nsheet = \"neomod\"\nmovie = \"\(hello)\"\n", ["look 1 (a)", "not both"])
        assertRefused("[[look]]\nname = \"a\"\nsheet = \"neomod\"\nat = 1\n", ["look 1 (a)", "`at`", "sheet"])
        assertRefused("[[look]]\nname = \"a\"\nmovie = \"\(hello)\"\nat = 1\nstate = \"focus\"\n", ["look 1 (a)", "`state`"])
        assertRefused("[[look]]\nname = \"a\"\nmovie = \"\(hello)\"\nat = \"soon\"\n", ["look 1 (a)", "`at`"])
        assertRefused("[[look]]\nname = \"a\"\nmovie = \"\(hello)\"\ncards = 1\n", ["look 1 (a)", "`cards`"])
        assertRefused("[[look]]\nname = \"a\"\nmovie = \"nowhere.liven\"\n", ["look 1 (a)", "`movie`", "does not exist"])
        assertRefused("[[look]]\nname = \"a\"\nmovie = \"\(hello)\"\nstyles = \"nowhere\"\n", ["look 1 (a)", "`styles`", "does not exist"])
        assertRefused("[[look]]\nname = \"a\"\nmovie = \"\(hello)\"\nbind = \"nowhere.json\"\n", ["look 1 (a)", "`bind`", "does not exist"])
        assertRefused("title = \"x\"\n", ["`title`"])
    }

    func testAManifestReadsWhatItSays() throws {
        let hello = package.appendingPathComponent("Examples/hello.toml")
        let set = try manifest("[[look]]\nname = \"hello\"\nmovie = \"\(hello.path)\"\nat = 2\nstyle = \"paper\"\ncards = true\n[[look]]\nname = \"cast\"\nsheet = \"neomod\"\n")
        XCTAssertEqual(set.looks.map(\.name), ["hello", "cast"])
        XCTAssertEqual(set.looks[0].source, .movie(LookEntry.Movie(file: hello.standardizedFileURL, at: 2, state: nil, style: "paper", styles: nil, bind: nil, cards: true)))
        XCTAssertEqual(set.looks[1].source, .sheet("neomod"))
    }

    /// Every movie file of the examples has exactly one look, so a new example cannot slip out of the check.
    func testEveryExampleHasALook() throws {
        let set = try LookSet(contentsOf: package.appendingPathComponent("Looks/looks.toml"))
        let examples = package.appendingPathComponent("Examples").standardizedFileURL
        var movies: [URL] = []
        let walk = FileManager.default.enumerator(at: examples, includingPropertiesForKeys: [.isDirectoryKey], options: [.skipsHiddenFiles])!
        for case let url as URL in walk {
            if url.lastPathComponent == "props" { walk.skipDescendants(); continue }
            guard ["liven", "toml"].contains(url.pathExtension), !CastMemberFile.isCastMember(url) else { continue }
            movies.append(url.standardizedFileURL)
        }
        XCTAssertGreaterThan(movies.count, 30)
        for movie in movies {
            let named = set.looks.filter { if case let .movie(m) = $0.source { m.file == movie } else { false } }
            XCTAssertEqual(named.count, 1, "\(movie.path) has \(named.count) looks in Looks/looks.toml")
        }
    }

    func testHelloDrawsAtItsOwnSize() throws {
        let set = try LookSet(contentsOf: package.appendingPathComponent("Looks/looks.toml"))
        let image = try XCTUnwrap(set.look(named: "hello")).draw()
        XCTAssertEqual(image.width, 1080)
        XCTAssertEqual(image.height, 1920)
    }

    // MARK: The run

    /// A run over two looks, `hello` as the set writes it and the `neomod` cast sheet, with `hello` drawn at `at`, its
    /// references in a temporary folder of its own.
    func twoLooks(at: Double = 2.6, references: URL? = nil) throws -> LookRun {
        let set = try manifest("""
        [[look]]
        name = "hello"
        movie = "\(package.appendingPathComponent("Examples/hello.toml").path)"
        at = \(at)
        style = "paper"
        styles = "\(package.appendingPathComponent("Looks/shorts").path)"

        [[look]]
        name = "cast-neomod"
        sheet = "neomod"
        """)
        let folder = references ?? FileManager.default.temporaryDirectory.appendingPathComponent("looks-references-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return LookRun(set: set, references: folder)
    }

    /// A temporary out folder, removed after the test.
    func outFolder() -> URL {
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("looks-out-\(UUID().uuidString)", isDirectory: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: out) }
        return out
    }

    func testAnAcceptedSetChecksAsPassing() throws {
        let run = try twoLooks()
        var accepted: [String] = []
        XCTAssertEqual(try run.accept { accepted.append($0) }, 0)
        XCTAssertEqual(accepted.filter { $0.hasPrefix("accepted ") }, ["accepted hello 1080×1920", accepted[1]])
        XCTAssertTrue(accepted[1].hasPrefix("accepted cast-neomod "), accepted[1])
        XCTAssertTrue(accepted.last!.hasPrefix("references: \(run.references.path), drawn from "), accepted.last!)
        for name in ["hello", "cast-neomod"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: run.references.appendingPathComponent("\(name).png").path))
        }
        let stamp = try XCTUnwrap(run.stamp())
        XCTAssertEqual(stamp.sizes["hello"], LookRun.Stamp.Size(width: 1080, height: 1920))
        XCTAssertNotNil(stamp.sizes["cast-neomod"])
        XCTAssertEqual(stamp.commit, "unknown", "a set in a temporary folder is in no checkout")
        XCTAssertFalse(stamp.dirty)
        XCTAssertNotEqual(LookRun.tree(of: package).commit, "unknown", "the tree's own set is in this checkout")

        var lines: [String] = []
        let out = outFolder()
        XCTAssertEqual(try run.check(out: out) { lines.append($0) }, 0)
        XCTAssertTrue(lines[0].hasPrefix("references: \(run.references.path), drawn from \(stamp.commit)"), lines[0])
        XCTAssertEqual(Array(lines.dropFirst()), ["pass hello", "pass cast-neomod", "2 looks, 0 differ"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path), "a pass writes no picture")
    }

    func testAReferenceThatLooksOtherwiseFailsWithItsThreePictures() throws {
        let run = try twoLooks()
        XCTAssertEqual(try run.accept(only: ["hello"]) { _ in }, 0)
        let earlier = try twoLooks(at: 0.5, references: run.references)
        try writePNG(XCTUnwrap(earlier.set.look(named: "hello")).draw(), to: run.references.appendingPathComponent("hello.png"))

        var lines: [String] = []
        let out = outFolder()
        XCTAssertEqual(try run.check(only: ["hello"], out: out) { lines.append($0) }, 1)
        XCTAssertTrue(lines[1].hasPrefix("FAIL hello visible: "), lines[1])
        XCTAssertEqual(lines.suffix(2), ["1 looks, 1 differ", "the pictures are in \(out.path)"])
        for kind in ["reference", "now", "diff"] {
            XCTAssertTrue(FileManager.default.fileExists(atPath: out.appendingPathComponent("hello.\(kind).png").path), kind)
        }
    }

    func testWithNoReferencesTheCheckSaysHowToDrawThem() throws {
        let run = try twoLooks()
        var lines: [String] = []
        XCTAssertEqual(try run.check(out: outFolder()) { lines.append($0) }, 1)
        XCTAssertEqual(lines, ["no references at \(run.references.path): draw them with ./check-looks --accept from a tree whose looks are right"])
    }

    func testAStaleReferenceIsNamedAndAMissingOneFails() throws {
        let run = try twoLooks()
        XCTAssertEqual(try run.accept(only: ["hello"]) { _ in }, 0)
        try FileManager.default.copyItem(at: run.references.appendingPathComponent("hello.png"), to: run.references.appendingPathComponent("gone.png"))

        var lines: [String] = []
        XCTAssertEqual(try run.check(only: ["hello"], out: outFolder()) { lines.append($0) }, 0)
        XCTAssertEqual(Array(lines.dropFirst()), ["pass hello", "stale gone", "1 looks, 0 differ"])

        lines = []
        XCTAssertEqual(try run.check(only: ["cast-neomod"], out: outFolder()) { lines.append($0) }, 1)
        XCTAssertEqual(lines[1], "FAIL cast-neomod missing: no reference")
    }

    func testABrokenLookFailsAndPointsAtNoPictures() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("looks-broken-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        try "size = [\n".write(to: folder.appendingPathComponent("bad.liven"), atomically: true, encoding: .utf8)
        let set = try manifest("[[look]]\nname = \"bad\"\nmovie = \"\(folder.appendingPathComponent("bad.liven").path)\"\n")
        let run = LookRun(set: set, references: folder.appendingPathComponent("references", isDirectory: true))
        XCTAssertEqual(try run.accept { _ in }, 1, "a broken look is not accepted")

        var lines: [String] = []
        let out = outFolder()
        XCTAssertEqual(try run.check(out: out) { lines.append($0) }, 1)
        XCTAssertTrue(lines[1].hasPrefix("FAIL bad broken: "), lines[1])
        XCTAssertEqual(lines.last, "1 looks, 1 differ", "nothing was drawn, so no folder of pictures is named")
        XCTAssertFalse(FileManager.default.fileExists(atPath: out.path))
    }

    func testAnOnlyNamingNoLookIsRefusedBeforeAnythingIsDrawn() throws {
        let run = try twoLooks()
        XCTAssertThrowsError(try run.accept(only: ["nope"]) { _ in XCTFail("drew") }) { error in
            XCTAssertTrue("\(error)".contains("`nope`"), "\(error)")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: run.references.path))
    }
}
