import XCTest
@testable import LivenKit

/// The font catalog (`fonts/` beside the scene, then the library's, then the Mac's) and a `text` shape's `font`,
/// `tracking` and `align`, with what `liven check` says of a font nothing has.
final class FontTests: XCTestCase {
    /// Font files the Mac carries inside Terminal and does not install: a face only a `fonts/` folder can give.
    static let terminal = URL(fileURLWithPath: "/System/Applications/Utilities/Terminal.app/Contents/Resources/Fonts")

    private var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-fonts-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// Copies Terminal's font files into a folder under the test's own, and gives the folder.
    private func carry(_ files: [String], into name: String) throws -> URL {
        let dir = folder.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        for file in files {
            let from = FontTests.terminal.appendingPathComponent(file)
            guard FileManager.default.fileExists(atPath: from.path) else { throw XCTSkip("this Mac has no \(from.path)") }
            try FileManager.default.copyItem(at: from, to: dir.appendingPathComponent(file))
        }
        return dir
    }

    private func scene(_ shapes: String, in sub: String = "scene", head: String = "", fonts: URL? = nil) throws -> Drawing {
        let dir = folder.appendingPathComponent(sub, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return try loadDrawing(text: "size = [600, 200]\n" + head + shapes, at: dir.appendingPathComponent("scene.toml"), fonts: fonts)
    }

    private func word(_ keys: String) -> String {
        "\n[[shape]]\nkind = \"text\"\ntext = \"Hand\"\ncolor = \"#ff0000\"\nshadow = false\nat = [300, 100]\nsize = [300, 60]\n\(keys)"
    }

    private func bytes(_ d: Drawing) throws -> Data {
        try XCTUnwrap(try d.image(at: 0, panels: []).dataProvider?.data as Data?)
    }

    /// The first and last column of the frame with red ink in it.
    private func ink(_ d: Drawing) throws -> ClosedRange<Int> {
        let image = try d.image(at: 0, panels: [])
        let w = image.width, h = image.height
        var data = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = try XCTUnwrap(CGContext(data: &data, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var columns: [Int] = []
        for x in 0..<w where (0..<h).contains(where: { y in data[(y * w + x) * 4] > 200 && data[(y * w + x) * 4 + 1] < 60 }) { columns.append(x) }
        return try XCTUnwrap(columns.first)...XCTUnwrap(columns.last)
    }

    private func message(_ body: () throws -> Void) -> String {
        do { try body() } catch { return "\(error)" }
        return ""
    }

    func testAFaceIsFoundBesideTheSceneThenInTheLibraryThenOnTheMac() throws {
        let beside = try carry(["SF-Mono-Bold.otf"], into: "fonts")
        let library = try carry(["SF-Mono-Bold.otf", "SF-Mono-Regular.otf"], into: "library")
        let catalog = FontCatalog(beside: beside, library: library)

        // The scene's own file wins over the library's of the same face.
        let bold = try XCTUnwrap(catalog.face(named: "SFMono-Bold"))
        XCTAssertEqual(bold.place, .scene)
        XCTAssertEqual(bold.file?.deletingLastPathComponent().lastPathComponent, "fonts")
        XCTAssertEqual(bold.family, "SF Mono")
        XCTAssertEqual(bold.display, "SF Mono Bold")
        XCTAssertEqual(bold.font(40).fontName, "SFMono-Bold")
        XCTAssertEqual(bold.font(40).pointSize, 40)

        let regular = try XCTUnwrap(catalog.face(named: "SFMono-Regular"))
        XCTAssertEqual(regular.place, .library)
        // A family's name gives a face of it from the nearest place that has the family.
        XCTAssertEqual(catalog.face(named: "SF Mono")?.name, "SFMono-Bold")
        XCTAssertEqual(FontCatalog(library: library).face(named: "SF Mono")?.name, "SFMono-Regular")

        let helvetica = try XCTUnwrap(catalog.face(named: "Helvetica-Bold"))
        XCTAssertEqual(helvetica.place, .mac)
        XCTAssertNil(helvetica.file)
        XCTAssertEqual(catalog.face(named: "Helvetica")?.name, "Helvetica")
        XCTAssertEqual(catalog.face(named: FontCatalog.system)?.font(20).fontName, NSFont.boldSystemFont(ofSize: 20).fontName)
        XCTAssertNil(catalog.face(named: "NoSuchFace-Bold"))

        // The listing has each name once, in that order, and the lines `liven fonts` prints say where.
        let faces = catalog.faces
        XCTAssertEqual(faces.prefix(2).map(\.name), ["SFMono-Bold", "SFMono-Regular"])
        XCTAssertEqual(faces.prefix(2).map(\.place), [.scene, .library])
        XCTAssertEqual(faces.filter { $0.name == "SFMono-Bold" }.count, 1)
        let builtIn = faces.dropFirst(2).prefix { $0.place == .builtIn }
        XCTAssertEqual(builtIn.count, 64)
        XCTAssertTrue(faces.dropFirst(2 + builtIn.count).allSatisfy { $0.place == .mac && !$0.name.hasPrefix(".") })
        XCTAssertTrue(faces.contains { $0.name == "Helvetica-Bold" })
        let lines = FontCatalog.text(fonts: faces)
        XCTAssertEqual(lines[0], "beside the movie  (\(beside.standardizedFileURL.path))")
        XCTAssertEqual(lines[1], "  SFMono-Bold                        SF Mono Bold")
        XCTAssertEqual(lines[2], "the library  (\(library.standardizedFileURL.path))")
        XCTAssertEqual(lines[4], "built in")
        XCTAssertEqual(lines[5 + builtIn.count], "this Mac")
        XCTAssertTrue(try XCTUnwrap(lines.last).contains("`font` takes a name of the first column"))
    }

    /// Every built-in face may be written out as paths, IBM's license stands beside them, and a built-in file is
    /// known by its name and its bytes, which is what makes a copy of one carry the license.
    func testEveryBuiltInFaceMayBeWrittenOutAsPathsAndCarriesIBMsLicense() throws {
        let folder = try XCTUnwrap(FontCatalog.builtInFolder)
        let files = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { $0.hasSuffix(".otf") }.sorted()
        XCTAssertEqual(files.count, 64)
        // The Open Font License allows outlines to be written out: each file is Installable, so Convert to Paths and
        // Convert to Pen Path both take it.
        for face in FontCatalog.builtIn {
            let font = face.font(12)
            XCTAssertNil(FontEmbedding(font: font).refusal, face.name)
            XCTAssertEqual(FontEmbedding(font: font), .installable, face.name)
        }
        XCTAssertEqual(FontCatalog.builtIn.count, 64)
        // IBM's license, unedited, beside the files.
        let license = try String(contentsOf: try XCTUnwrap(FontCatalog.builtInLicense), encoding: .utf8)
        XCTAssertTrue(license.hasPrefix("Copyright © 2017 IBM Corp. with Reserved Font Name \"Plex\""))
        XCTAssertTrue(license.contains("SIL OPEN FONT LICENSE Version 1.1"))
        // A built-in file is known by its name and its bytes, wherever it stands.
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-builtin-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: scratch) }
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        let copy = scratch.appendingPathComponent("IBMPlexSans-Bold.otf")
        try FileManager.default.copyItem(at: folder.appendingPathComponent("IBMPlexSans-Bold.otf"), to: copy)
        XCTAssertTrue(FontCatalog.isBuiltIn(file: copy))
        let changed = scratch.appendingPathComponent("IBMPlexSans-Regular.otf")
        try FileManager.default.copyItem(at: folder.appendingPathComponent("IBMPlexSans-Bold.otf"), to: changed)
        XCTAssertFalse(FontCatalog.isBuiltIn(file: changed), "the name alone is not enough")
        XCTAssertFalse(FontCatalog.isBuiltIn(file: scratch.appendingPathComponent("Nope.otf")))
    }

    /// IBM Plex is built in: its four families, every weight with its italic, found by PostScript name or by family
    /// from the engine's own bundle, between the library and the Mac, with IBM's license beside the files.
    func testPlexIsBuiltInBetweenTheLibraryAndTheMac() throws {
        let folder = try XCTUnwrap(FontCatalog.builtInFolder)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("LICENSE.txt").path))
        XCTAssertEqual(FontCatalog.builtIn.count, 64)
        XCTAssertEqual(Set(FontCatalog.builtIn.map(\.family)), ["IBM Plex Sans", "IBM Plex Sans Condensed", "IBM Plex Serif", "IBM Plex Mono"])
        XCTAssertTrue(FontCatalog.builtIn.allSatisfy { $0.place == .builtIn && $0.file?.deletingLastPathComponent() == folder })

        let catalog = FontCatalog()
        let mono = try XCTUnwrap(catalog.face(named: "IBMPlexMono-Bold"))
        XCTAssertEqual(mono.place, .builtIn)
        XCTAssertEqual(mono.font(30).fontName, "IBMPlexMono-Bold")
        XCTAssertEqual(catalog.face(named: "IBM Plex Mono")?.name, "IBMPlexMono")
        XCTAssertEqual(catalog.face(named: "IBM Plex Serif")?.name, "IBMPlexSerif-Regular")
        XCTAssertEqual(catalog.face(named: "IBMPlexSansCond-SmBldItalic")?.place, .builtIn)

        // A style naming a built-in face is drawn in it, from the bundle's file.
        let style = try Style.load(name: "liven", dir: nil, overrides: ["type": ["font": "IBMPlexSerif-Bold"]])
        let serif = try XCTUnwrap(catalog.styleFont(style, 24))
        XCTAssertEqual(serif.fontName, "IBMPlexSerif-Bold")
        XCTAssertEqual((CTFontCopyAttribute(serif as CTFont, kCTFontURLAttribute) as? URL)?.deletingLastPathComponent().standardizedFileURL, folder)
    }

    /// The built-in Plex beats a copy of the same face installed on the Mac, so a scene draws the same everywhere; a
    /// scene's or a library's own file of that face beats the built-in one.
    func testAFolderBeatsTheBuiltInPlexAndTheBuiltInPlexBeatsTheMac() throws {
        let bundled = try XCTUnwrap(FontCatalog.builtInFolder).appendingPathComponent("IBMPlexSans-Bold.otf")
        let installed = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Fonts/IBMPlexSans-Bold.otf")
        let bold = try XCTUnwrap(FontCatalog().face(named: "IBMPlexSans-Bold"))
        XCTAssertEqual(bold.place, .builtIn)
        XCTAssertEqual(bold.file, bundled)
        if FileManager.default.fileExists(atPath: installed.path) {
            // The Mac has it too, and it is listed once, as built in.
            XCTAssertEqual(FontCatalog().faces.filter { $0.name == "IBMPlexSans-Bold" }.map(\.place), [.builtIn])
        }

        for (sub, place) in [("fonts", FontCatalog.Place.scene), ("library", .library)] {
            let dir = folder.appendingPathComponent(sub, isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: bundled, to: dir.appendingPathComponent("IBMPlexSans-Bold.otf"))
            let catalog = place == .scene ? FontCatalog(beside: dir) : FontCatalog(library: dir)
            let face = try XCTUnwrap(catalog.face(named: "IBMPlexSans-Bold"))
            XCTAssertEqual(face.place, place)
            XCTAssertEqual(face.file?.deletingLastPathComponent(), dir.standardizedFileURL)
            XCTAssertEqual(catalog.faces.filter { $0.name == "IBMPlexSans-Bold" }.map(\.place), [place])
        }
    }

    /// A font file beside one scene is that scene's: another scene in the same process, with no such file, does not
    /// have the face, though the process has registered it.
    func testACarriedFontIsDrawnAndIsNotAnotherScenesToName() throws {
        _ = try carry(["SF-Mono-Bold.otf"], into: "with/fonts")
        let carried = try scene(word("font = \"SFMono-Bold\"\n"), in: "with")
        XCTAssertNotEqual(try bytes(carried), try bytes(try scene(word(""), in: "with")))
        XCTAssertNil(FontCatalog().face(named: "SFMono-Bold"))
        XCTAssertTrue(message { _ = try self.scene(self.word("font = \"SFMono-Bold\"\n"), in: "without") }.contains("no font `SFMono-Bold`"))
        // The library's folder gives it to a scene that carries none.
        let library = folder.appendingPathComponent("with/fonts")
        XCTAssertEqual(try bytes(carried), try bytes(try scene(word("font = \"SFMono-Bold\"\n"), in: "without", fonts: library)))
    }

    /// Core Text keeps a font registered for the life of the process after its folder is gone, under the path it
    /// had; such a face is still no face of the Mac's.
    func testACarriedFontWhoseFolderIsGoneIsNotTheMacs() throws {
        let gone = FileManager.default.temporaryDirectory.appendingPathComponent("liven-fonts-gone-\(UUID().uuidString)/fonts", isDirectory: true)
        try FileManager.default.createDirectory(at: gone, withIntermediateDirectories: true)
        let from = FontTests.terminal.appendingPathComponent("SF-Mono-Bold.otf")
        guard FileManager.default.fileExists(atPath: from.path) else { throw XCTSkip("this Mac has no \(from.path)") }
        try FileManager.default.copyItem(at: from, to: gone.appendingPathComponent("Moved.otf"))
        XCTAssertEqual(FontCatalog(beside: gone).face(named: "SFMono-Bold")?.place, .scene)
        try FileManager.default.removeItem(at: gone.deletingLastPathComponent())
        XCTAssertNil(FontCatalog().face(named: "SFMono-Bold"))
        XCTAssertFalse(FontCatalog().faces.contains { $0.name == "SFMono-Bold" })
    }

    func testFontTrackingAndAlignEachChangeTheLineAndTheirDefaultsDoNot() throws {
        let plain = try scene(word(""))
        XCTAssertEqual(try bytes(plain), try bytes(try scene(word("tracking = 0\nalign = \"center\"\n"))))
        XCTAssertNotEqual(try bytes(plain), try bytes(try scene(word("font = \"Courier-Bold\"\n"))))
        XCTAssertEqual(try bytes(try scene(word("font = \"Courier-Bold\"\n"))), try bytes(try scene(word("font = \"courier-bold\"\n"))))

        // Centered, the line's ink is about the shape's place; tracking widens it and keeps it there.
        let centered = try ink(plain)
        XCTAssertEqual(Double(centered.lowerBound + centered.upperBound) / 2, 300, accuracy: 4)
        let tracked = try ink(try scene(word("tracking = 200\n")))
        // Three gaps of 200 thousandths of 60.
        XCTAssertEqual(Double(tracked.count - centered.count), 36, accuracy: 3)
        XCTAssertEqual(Double(tracked.lowerBound + tracked.upperBound) / 2, 300, accuracy: 4)

        // `left` starts the line at the shape's place and `right` ends it there.
        let left = try ink(try scene(word("align = \"left\"\n")))
        XCTAssertEqual(Double(left.lowerBound), 300, accuracy: 6)
        XCTAssertEqual(left.count, centered.count)
        let right = try ink(try scene(word("align = \"right\"\n")))
        XCTAssertEqual(Double(right.upperBound), 300, accuracy: 6)

        XCTAssertTrue(message { _ = try self.scene(self.word("align = \"middle\"\n")) }.contains("`shape[0].align` is one of center, left, right"))
    }

    /// A line that is typing on keeps each letter where the whole line has it, whatever its alignment and tracking.
    func testATypingLineStartsWhereTheWholeLineDoes() throws {
        let keys = "font = \"Courier-Bold\"\ntracking = 100\nalign = \"right\"\ntype = { at = 0, dur = 1 }\n"
        let typing = try scene(word(keys), head: "end = 2\n")
        let whole = try ink(try scene(word("font = \"Courier-Bold\"\ntracking = 100\nalign = \"right\"\n")))
        let image = try typing.image(at: 0.5, panels: [])
        let half = try ink(StillFrame(image: image, env: typing.env))
        XCTAssertEqual(half.lowerBound, whole.lowerBound)
        XCTAssertLessThan(half.upperBound, whole.upperBound - 20)
    }

    func testAFontNothingHasIsRefusedOnAShapeAndNotedForTheStyle() throws {
        let refused = message { _ = try self.scene(self.word("font = \"NoSuchFace-Bold\"\n")) }
        XCTAssertEqual(refused, "`shape[0].font`: no font `NoSuchFace-Bold` in `fonts/` beside the movie, in the library's `fonts/`, built in or on this Mac (`liven fonts` lists them)")

        // A style's face found nowhere is drawn in the built-in Plex Sans Bold, never Apple's system face, and
        // `check` says so; `system` still draws SF, for a style that names it.
        let styled = try scene(word(""), head: "[style]\ntype = { font = \"NoSuchFace-Bold\" }\n")
        XCTAssertEqual(styled.summary.last, "note: no font `NoSuchFace-Bold`, the style's, in `fonts/` beside the movie, in the library's `fonts/`, built in or on this Mac; its type is drawn in IBM Plex Sans Bold (the movie draws as it is)")
        XCTAssertEqual(try bytes(styled), try bytes(try scene(word(""), head: "[style]\ntype = { font = \"IBMPlexSans-Bold\" }\n")))
        XCTAssertNotEqual(try bytes(styled), try bytes(try scene(word(""), head: "[style]\ntype = { font = \"system\" }\n")))
        XCTAssertFalse(try scene(word(""), head: "[style]\ntype = { font = \"system\" }\n").summary.contains { $0.contains("no font") })
        XCTAssertFalse(try scene(word(""), head: "[style]\ntype = { font = \"Helvetica-Bold\" }\n").summary.contains { $0.contains("no font") })
    }

    /// A style's face may be a file the scene carries: it is registered before the scene is drawn.
    func testTheStylesFaceMayBeACarriedFont() throws {
        _ = try carry(["SF-Mono-Bold.otf"], into: "styled/fonts")
        let head = "[style]\ntype = { font = \"SFMono-Bold\" }\n"
        let styled = try scene(word(""), in: "styled", head: head)
        XCTAssertFalse(styled.summary.contains { $0.contains("no font") })
        // The carried file is the one drawn, as a shape that names the face draws it.
        XCTAssertEqual(try bytes(styled), try bytes(try scene(word("font = \"SFMono-Bold\"\n"), in: "styled")))
        XCTAssertNotEqual(try bytes(styled), try bytes(try scene(word(""), in: "styled", head: "[style]\ntype = { font = \"system\" }\n")))
    }
}

/// One image standing as a drawing, so the ink reader can read a frame drawn at a time other than 0.
private struct StillFrame: Drawing {
    let image: CGImage
    let env: Env
    var until: Double { 0 }
    var summary: [String] { [] }
    func image(at t: Double, panels: [Panel]) throws -> CGImage { image }
    func image(at t: Double, scale: Double, ground: Bool) throws -> CGImage { image }
}
