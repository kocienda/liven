import LivenKit
import XCTest
@testable import LivenAppCore

/// What an export writes: the size choices and their arithmetic, the names it offers, the options remembered, and
/// the files, held to the engine's own.
final class ExportingTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var helloURL: URL { package.appendingPathComponent("Examples/hello.toml") }
    var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("liven-export-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() { try? FileManager.default.removeItem(at: folder) }

    /// A small scene with two stills, so its pictures are quick to draw.
    private func small() throws -> Drawing {
        let text = """
        size = [160, 90]
        end = 2
        [stills]
        late = 1.5
        first = 0.5
        [[shape]]
        kind = "rect"
        color = "blue"
        at = [80, 45]
        size = [60, 30]
        fly = { land = 1, from = [-100, 0] }
        """
        return try loadDrawing(text: text + "\n", at: folder.appendingPathComponent("small.toml"))
    }

    private func size(of url: URL) throws -> (Int, Int) {
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(url as CFURL, nil))
        let image = try XCTUnwrap(CGImageSourceCreateImageAtIndex(source, 0, nil))
        return (image.width, image.height)
    }

    func testTheSizeChoicesAndTheirPixels() throws {
        typealias Options = Exporting.Options
        XCTAssertEqual(Options.Size.allCases.map(\.title), ["1×", "2×", "Custom"])
        XCTAssertEqual(Options.Side.allCases.map(\.title), ["Width", "Height"])
        XCTAssertEqual(Options(), Options(size: .one, side: .width, pixels: nil, ground: true))
        func px(_ o: Options) throws -> [Int] {
            let p = try Exporting.pixels(o, width: 1080, height: 1920)
            return [p.width, p.height]
        }
        XCTAssertEqual(try px(Options(size: .one)), [1080, 1920])
        XCTAssertEqual(try px(Options(size: .two)), [2160, 3840])
        // A set size keeps the frame's shape: one side typed, the other following to the nearest pixel.
        XCTAssertEqual(try px(Options(size: .custom, side: .width, pixels: 540)), [540, 960])
        XCTAssertEqual(try px(Options(size: .custom, side: .height, pixels: 1000)), [563, 1000])
        XCTAssertEqual(try px(Options(size: .custom, side: .width, pixels: 1)), [1, 2])
        // Custom with nothing typed yet is the frame's own size, by either side.
        XCTAssertEqual(try px(Options(size: .custom, side: .width)), [1080, 1920])
        XCTAssertEqual(try px(Options(size: .custom, side: .height)), [1080, 1920])
        // Typed pixels wait behind 1× and 2× without changing them.
        XCTAssertEqual(try px(Options(size: .two, side: .width, pixels: 540)), [2160, 3840])
        // Up to 16,384 a side, the following side included.
        XCTAssertEqual(try px(Options(size: .custom, side: .height, pixels: 16384)), [9216, 16384])
        XCTAssertThrowsError(try px(Options(size: .custom, side: .width, pixels: 16384)))
        XCTAssertThrowsError(try Exporting.pixels(Options(size: .two), width: 9000, height: 9000))
        XCTAssertEqual(Exporting.label(Options(size: .two), width: 1080, height: 1920), "2160 × 3840")
        XCTAssertTrue(Exporting.label(Options(size: .custom, side: .width, pixels: 16384), width: 1080, height: 1920).contains("at most 16384 pixels a side"))
        XCTAssertEqual(Options(size: .custom, side: .height, pixels: 720).stillSize(width: 1920, height: 1080), .height(720))
        XCTAssertEqual(Options(size: .two).stillSize(width: 1920, height: 1080), .scale(2))
    }

    func testATypedSideIsAWholeNumberOfPixels() throws {
        XCTAssertEqual(try Exporting.pixels(typed: " 1920 "), 1920)
        XCTAssertEqual(try Exporting.pixels(typed: "1"), 1)
        XCTAssertEqual(try Exporting.pixels(typed: "16384"), 16384)
        for bad in ["", "0", "16385", "-4", "12.5", "2x", "1e3", "wide"] {
            XCTAssertThrowsError(try Exporting.pixels(typed: bad), bad)
        }
    }

    func testAFrameIsOfferedItsStillsNameOrItsNumber() {
        let stills: [SceneSchedule.Still] = [.init(name: "first", time: 0.5), .init(name: "late", time: 1.5)]
        XCTAssertEqual(Exporting.name(scene: "hello", still: "late"), "hello late.png")
        XCTAssertEqual(Exporting.name(scene: "hello", frame: 45, stills: stills, fps: 30), "hello late.png")
        XCTAssertEqual(Exporting.name(scene: "hello", frame: 44, stills: stills, fps: 30), "hello 44.png")
        XCTAssertEqual(Exporting.name(scene: "hello", frame: 0, stills: [], fps: 30), "hello 0.png")
    }

    func testTheOptionsAreRememberedBetweenExports() throws {
        let name = "liven-export-\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let settings = Settings(defaults)
        XCTAssertEqual(settings.exportOptions, Exporting.Options())
        let chosen = Exporting.Options(size: .custom, side: .height, pixels: 720, ground: false)
        settings.exportOptions = chosen
        XCTAssertEqual(Settings(defaults).exportOptions, chosen)
        settings.exportOptions = Exporting.Options(size: .two)
        XCTAssertEqual(Settings(defaults).exportOptions, Exporting.Options(size: .two))
        // What is not an option is read as the default.
        defaults.set(["size": "huge", "side": 3, "pixels": 99999, "ground": "yes"], forKey: "ExportFrame")
        XCTAssertEqual(settings.exportOptions, Exporting.Options())
    }

    func testWhatThereIsToExport() throws {
        let moving = try small()
        XCTAssertTrue(Exporting.moves(moving))
        XCTAssertEqual(Exporting.stills(of: moving).map(\.name), ["first", "late"])
        let still = try loadDrawing(text: "size = [160, 90]\n", at: folder.appendingPathComponent("still.toml"))
        XCTAssertFalse(Exporting.moves(still))
        XCTAssertEqual(Exporting.stills(of: still), [])
        XCTAssertTrue(Exporting.hasGround(still.env.style))
        let bare = try loadDrawing(text: "size = [160, 90]\n[style]\nground = { pattern = \"none\" }\n", at: folder.appendingPathComponent("bare.toml"))
        XCTAssertFalse(Exporting.hasGround(bare.env.style))
    }

    func testAnExportIsTheEnginesFrameWithTheSameOptions() throws {
        let drawing = try small()
        // At 1× with the ground it is the frame `writeFrame` writes.
        let plain = folder.appendingPathComponent("plain.png"), engine = folder.appendingPathComponent("engine.png")
        try Exporting.write(drawing, at: 0.5, options: Exporting.Options(), to: plain)
        try drawing.writeFrame(at: 0.5, to: engine)
        XCTAssertEqual(try Data(contentsOf: plain), try Data(contentsOf: engine))
        // At a set width without the ground it is the engine's frame at that scale.
        let options = Exporting.Options(size: .custom, side: .width, pixels: 400, ground: false)
        let sized = folder.appendingPathComponent("sized.png"), scaled = folder.appendingPathComponent("scaled.png")
        try Exporting.write(drawing, at: 1.5, options: options, to: sized)
        try drawing.writeFrame(at: 1.5, scale: try drawing.scale(for: .width(400)), ground: false, to: scaled)
        XCTAssertEqual(try Data(contentsOf: sized), try Data(contentsOf: scaled))
        let (w, h) = try size(of: sized)
        XCTAssertEqual([w, h], [400, 225])
        // A size past the limit writes nothing.
        let huge = folder.appendingPathComponent("huge.png")
        XCTAssertThrowsError(try Exporting.write(drawing, at: 0, options: Exporting.Options(size: .custom, side: .height, pixels: 16384), to: huge))
        XCTAssertFalse(FileManager.default.fileExists(atPath: huge.path))
    }

    /// Runs the built `liven` beside the tests with these arguments, failing on a non-zero exit.
    private func liven(_ arguments: [String]) throws {
        let tool = Bundle(for: ExportingTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        let process = Process()
        process.executableURL = tool
        process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
        process.arguments = arguments
        process.standardOutput = Pipe()
        let errors = Pipe()
        process.standardError = errors
        try process.run()
        let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, "liven \(arguments.joined(separator: " ")): \(said)")
    }

    /// The app's export and `liven still` with the same options are the same file, byte for byte: at each size, with
    /// the ground and without, at a time and at a still's name.
    func testAnExportIsTheFileLivenStillWrites() throws {
        // The command reads the scene from a file, so the same scene is drawn from one on both sides.
        let scene = folder.appendingPathComponent("small.toml").path
        try Data("size = [160, 90]\nend = 2\n[stills]\nlate = 1.5\nfirst = 0.5\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [80, 45]\nsize = [60, 30]\nfly = { land = 1, from = [-100, 0] }\n".utf8).write(to: URL(fileURLWithPath: scene))
        let drawing = try loadDrawing(scene: URL(fileURLWithPath: scene))
        let cases: [(Exporting.Options, [String])] = [
            (.init(), []),
            (.init(size: .two), ["--scale", "2"]),
            (.init(size: .custom, side: .width, pixels: 400), ["--width", "400"]),
            (.init(size: .custom, side: .height, pixels: 50, ground: false), ["--height", "50", "--no-ground"]),
            (.init(size: .two, ground: false), ["--scale", "2", "--no-ground"]),
        ]
        for (i, (options, arguments)) in cases.enumerated() {
            let app = folder.appendingPathComponent("app-\(i).png"), command = folder.appendingPathComponent("command-\(i).png")
            try Exporting.write(drawing, at: 0.5, options: options, to: app)
            try liven(["still", scene, "--at", "0.5", "--out", command.path] + arguments)
            XCTAssertEqual(try Data(contentsOf: app), try Data(contentsOf: command), arguments.joined(separator: " "))
        }
        // Export Stills writes, for each still, what `--still <name>` writes.
        let out = folder.appendingPathComponent("named")
        try Exporting.writeStills(drawing, scene: "small", options: .init(size: .custom, side: .width, pixels: 240, ground: false), to: out)
        for name in ["first", "late"] {
            let command = folder.appendingPathComponent("command-\(name).png")
            try liven(["still", scene, "--still", name, "--width", "240", "--no-ground", "--out", command.path])
            XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent("small \(name).png")), try Data(contentsOf: command), name)
        }
    }

    func testExportStillsWritesEachUnderItsName() throws {
        let drawing = try small()
        let out = folder.appendingPathComponent("stills")
        var told: [[Int]] = []
        try Exporting.writeStills(drawing, scene: "small", options: Exporting.Options(size: .two), to: out) { done, total in
            told.append([done, total])
            return true
        }
        XCTAssertEqual(told, [[1, 2], [2, 2]])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path).sorted(), ["small first.png", "small late.png"])
        let late = folder.appendingPathComponent("late.png")
        try drawing.writeFrame(at: 1.5, scale: 2, ground: true, to: late)
        XCTAssertEqual(try Data(contentsOf: out.appendingPathComponent("small late.png")), try Data(contentsOf: late))
        let (w, h) = try size(of: out.appendingPathComponent("small first.png"))
        XCTAssertEqual([w, h], [320, 180])

        // Canceled, a folder this call made goes; in a folder that was there, only what it wrote goes.
        let canceled = folder.appendingPathComponent("canceled")
        XCTAssertThrowsError(try Exporting.writeStills(drawing, scene: "small", options: Exporting.Options(), to: canceled) { _, _ in false }) {
            XCTAssertTrue($0 is CancellationError)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: canceled.path))
        XCTAssertThrowsError(try Exporting.writeStills(drawing, scene: "other", options: Exporting.Options(), to: out) { _, _ in false })
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: out.path).sorted(), ["small first.png", "small late.png"])

        // A scene with no stills writes nothing and says so.
        let none = try loadDrawing(text: "size = [160, 90]\n", at: folder.appendingPathComponent("none.toml"))
        let empty = folder.appendingPathComponent("empty")
        XCTAssertThrowsError(try Exporting.writeStills(none, scene: "none", options: Exporting.Options(), to: empty)) {
            XCTAssertTrue("\($0)".contains("no stills"))
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: empty.path))
    }
}
