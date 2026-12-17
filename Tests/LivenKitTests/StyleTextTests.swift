import Foundation
import XCTest
@testable import LivenKit

/// What `liven style` prints: a style's every value as the TOML file that would say them, for a built-in, a library
/// style, a style file, or the style a scene is drawn in.
final class StyleTextTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-style-\(UUID().uuidString)").resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch.appendingPathComponent("styles"), withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, _ name: String) throws -> URL {
        let url = scratch.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    func message(_ body: () throws -> Void) -> String {
        do { try body(); return "" } catch { return "\(error)" }
    }

    /// The text reads back as the same style, value for value, and writes every key a style file can take.
    func testTheTextIsAStyleFileThatReadsBackAsTheSameStyle() throws {
        for name in Style.builtIn {
            let style = try Style.load(name: name, dir: nil, overrides: [:])
            let text = style.toml
            let back = try Style(Table(try TOML.parse(text), path: "style"))
            XCTAssertEqual(back.name, name)
            XCTAssertEqual(back.twin, style.twin, name)
            XCTAssertEqual(back.palette, style.palette, name)
            XCTAssertEqual(back.ground.color, style.ground.color)
            XCTAssertEqual(back.ground.pattern, style.ground.pattern)
            XCTAssertEqual(back.ground.pitch, style.ground.pitch)
            XCTAssertEqual(back.ground.lineAlpha, style.ground.lineAlpha)
            XCTAssertEqual(back.shadow.blur, style.shadow.blur)
            XCTAssertEqual(back.shadow.dx, style.shadow.dx)
            XCTAssertEqual(back.motion.spin, style.motion.spin)
            XCTAssertEqual(back.font, style.font)
            XCTAssertEqual(back.drawing, style.drawing, name)
            XCTAssertEqual(back.label, style.label, name)
            XCTAssertEqual(back.pen, style.pen, name)
            for header in ["[ground]", "[palette]", "[shadow]", "[motion]", "[type]", "[drawing]", "[[drawing.size]]", "[label]", "[[label.size]]", "[pen]"] { XCTAssertTrue(text.contains(header + "\n"), header) }
        }
        let tug = try Style.load(name: "tug", dir: nil, overrides: [:]).toml
        XCTAssertTrue(tug.hasPrefix("name = \"tug\"\n\n[ground]\ncolor = \"#16181c\"\n"))
        XCTAssertTrue(tug.contains("\nblue = \"#3b82f6\"\nblue-dark = \"#1d4fb8\"\n"))
        XCTAssertTrue(tug.contains("\n[shadow]\ndx = 0.0\ndy = -10.0\nblur = 30.0\nalpha = 0.55\n"))
        XCTAssertTrue(tug.contains("\n[type]\nfont = \"IBMPlexSans-Bold\"\n\n[drawing]\nheight = 240.0\nline = 6.0\ndetail = 4.0\nfine = 3.0\nedge = 4.0\nedge_offset = [3.0, 3.5]\nedge_tone = 1.0\n"))
        XCTAssertTrue(tug.contains("\n[[drawing.size]]\nheight = 24.0\nline = 1.0\nedge = 0.75\nedge_offset = [0.5, 0.75]\nedge_tone = 0.6\n\n[label]\n"))
        // The label's table follows the drawing's rows, every key written, and the pen's follows it, every key written
        // and a color it lacks written `none`.
        XCTAssertTrue(tug.contains("\n[label]\ncase = \"upper\"\ntracking = 180.0\ncolor = \"letter\"\nleast = 96.0\n\n[[label.size]]\nheight = 240.0\ntype = 19.0\n\n[[label.size]]\nheight = 96.0\ntype = 10.0\n\n[pen]\n"))
        XCTAssertTrue(tug.hasSuffix("\n[pen]\nband = \"#24272d\"\ncell = \"white\"\nchip = \"white\"\nname = \"white\"\nsub = \"gray\"\ntext = \"ink\"\ncell_sub = \"#5b616b\"\nrule = \"#3a3f47\"\nconnector = \"gray\"\ncore = \"none\"\noutline = \"none\"\nedge = false\nshadow = false\ngood = \"green\"\nbad = \"red\"\ncaution = \"amber\"\noutside = \"#3a3f47\"\naccent = \"blue\"\nseries = [\"blue\", \"amber\", \"green\", \"pink\", \"teal\", \"violet\", \"orange\", \"red\"]\n"))
        // A style's own drawing reads back as it was written, a row's left-out values left out.
        let own = try Style(Table(try TOML.parse("[drawing]\nline = 8\n[[drawing.size]]\nheight = 100\nline = 5\n"), path: "style"))
        XCTAssertEqual(try Style(Table(try TOML.parse(own.toml), path: "style")).drawing, own.drawing)
        XCTAssertFalse(tug.contains("to = "), "a ground with one color writes no `to`")
        // A wobble is written only where a look has one.
        XCTAssertFalse(tug.contains("wobble"))
        XCTAssertFalse(try Style.load(name: "liven", dir: nil, overrides: [:]).toml.contains("wobble"))
        XCTAssertTrue(try TooledPreset.style().toml.contains("\nedge_tone = 0.85\nwobble = 3.0\n"))
    }

    func testAStyleIsNamedByAFileByALibraryNameOrByTheSceneDrawnInIt() throws {
        let styles = scratch.appendingPathComponent("styles")
        _ = try write("name = \"paper\"\n[ground]\ncolor = \"#f4efe6\"\nto = \"#e8e0d0\"\n[palette]\n\"odd key\" = \"#010203\"\n", "styles/paper.toml")
        // With no argument, the built-in `tug`; with a name, a built-in or a library style.
        XCTAssertEqual(try Style.resolve(nil, styles: nil).name, "tug")
        XCTAssertEqual(try Style.resolve("liven", styles: nil).ground.pattern, "dots")
        let paper = try Style.resolve("paper", styles: styles)
        XCTAssertEqual(paper.ground.color, "#f4efe6")
        XCTAssertTrue(paper.toml.contains("\nto = \"#e8e0d0\"\n"))
        XCTAssertTrue(paper.toml.contains("\n\"odd key\" = \"#010203\"\n"))
        XCTAssertTrue(message { _ = try Style.resolve("paper", styles: nil) }.contains("no style `paper`"))

        // A file of only a style's keys is that style.
        let file = try Style.resolve(scratch.appendingPathComponent("styles/paper.toml").path, styles: nil)
        XCTAssertEqual(file.ground.to, "#e8e0d0")
        XCTAssertEqual(file.file?.lastPathComponent, "paper.toml")

        // A scene is the style it is drawn in, under its own overrides; `--style` draws it in another.
        let scene = try write("size = [100, 100]\n[style]\nname = \"paper\"\nshadow.blur = 7\nshadow.dx = 12\n", "scene.liven")
        let drawn = try Style.resolve(scene.path, styles: styles)
        XCTAssertEqual(drawn.name, "paper")
        XCTAssertEqual(drawn.shadow.blur, 7)
        // The shadow stands to the right by the `dx` the movie writes, and straight down where none is written.
        XCTAssertEqual(drawn.shadow.dx, 12)
        XCTAssertEqual(drawn.toml.components(separatedBy: "\n[shadow]\n")[1].hasPrefix("dx = 12.0\n"), true)
        XCTAssertEqual(file.shadow.dx, 0)
        XCTAssertEqual(drawn.ground.color, "#f4efe6")
        XCTAssertEqual(try Style.resolve(scene.path, style: "liven", styles: styles).ground.pattern, "dots")
        XCTAssertTrue(message { _ = try Style.resolve("paper", style: "liven", styles: styles) }.contains("--style is for a movie"))
    }

    /// The command prints the text and nothing else, and draws nothing.
    func testTheCommandPrintsTheStyle() throws {
        let tool = Bundle(for: StyleTextTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        func run(_ arguments: [String]) throws -> (out: String, status: Int32) {
            let process = Process()
            process.executableURL = tool
            process.environment = ProcessInfo.processInfo.environment.merging(["LIVEN_DISK_CACHE": "off"]) { $1 }
            process.arguments = arguments
            process.currentDirectoryURL = scratch
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (String(decoding: data, as: UTF8.self), process.terminationStatus)
        }
        let tug = try run(["style"])
        XCTAssertEqual(tug.status, 0)
        XCTAssertEqual(tug.out, try Style.load(name: "tug", dir: nil, overrides: [:]).toml)
        XCTAssertEqual(try run(["style", "liven"]).out, try Style.load(name: "liven", dir: nil, overrides: [:]).toml)
        XCTAssertEqual(try run(["style", "liven", "--out", "/tmp/x.png"]).status, 2)
        XCTAssertEqual(try run(["style", "nothing-by-this-name"]).status, 1)
    }

    /// A style's gradients are printed by name, each as the table a style file writes, and read back the same; a
    /// scene's own gradient is among them.
    func testTheTextHoldsTheGradientsAndReadsThemBack() throws {
        let styles = scratch.appendingPathComponent("styles")
        try "[gradient.sky]\nfrom = \"blue\"\nto = \"white\"\nangle = 90\n\n[gradient.glow]\nstops = [[0, \"#ffffff\"], [0.25, \"yellow\"], [1, \"orange\"]]\nradial = true\n"
            .write(to: styles.appendingPathComponent("lit.toml"), atomically: true, encoding: .utf8)
        let style = try Style.load(name: "lit", dir: styles, overrides: ["gradient": ["dusk": ["from": "violet", "to": "ink"]]])
        let text = style.toml
        XCTAssertTrue(text.hasSuffix("""
        [gradient.dusk]
        from = "violet"
        to = "ink"
        angle = 0.0

        [gradient.glow]
        stops = [[0.0, "#ffffff"], [0.25, "yellow"], [1.0, "orange"]]
        radial = true

        [gradient.sky]
        from = "blue"
        to = "white"
        angle = 90.0

        """), text)
        let back = try Style(Table(try TOML.parse(text), path: "style"))
        XCTAssertEqual(back.gradients, style.gradients)
        XCTAssertEqual(back.gradients.count, 3)
        // A style file with gradients is still told from a scene.
        let file = try write(text, "lit-printed.toml")
        XCTAssertEqual(try Style.resolve(file.path, styles: nil).gradients, style.gradients)
    }
}
