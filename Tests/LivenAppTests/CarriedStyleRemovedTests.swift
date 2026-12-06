import LivenAppCore
import LivenKit
import XCTest

/// No list in the engine requires a carried style but Neomod's, which holds the one carried cast since Tooled was
/// retired to a preset: with any other carried folder taken out of a copy of the carried styles, which `liven` is
/// pointed at by `StyleFolder.rootVariable`, every remaining look draws the whole cast and its people in each skin, a
/// scene in the look taken out opens in the fallback look with its note, and the scene New writes opens with no note.
final class CarriedStyleRemovedTests: XCTestCase {
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-removed-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    /// `liven` run with the carried styles at `root`: its output and its exit status.
    private func liven(_ arguments: [String], root: URL) throws -> (text: String, status: Int32) {
        let tool = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        try XCTSkipUnless(FileManager.default.isExecutableFile(atPath: tool.path), "no liven command is built beside the tests")
        let process = Process()
        process.executableURL = tool
        process.arguments = arguments
        process.environment = ProcessInfo.processInfo.environment.merging([StyleFolder.rootVariable: root.path]) { $1 }
        let said = Pipe()
        process.standardOutput = said
        process.standardError = said
        try process.run()
        let text = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        return (text, process.terminationStatus)
    }

    private func write(_ text: String, _ name: String, in folder: URL) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    /// A still of `look`: a person in each skin at the three sizes that choose its forms, and an animal.
    private func people(in look: String) -> String {
        var text = "size = [900, 500]\nend = 1\n\n[style]\nname = \"\(look)\"\n"
        for (i, skin) in ["skin", "skin-gray", "skin-yellow"].enumerated() {
            for (j, size) in [240, 48, 24].enumerated() {
                text += "\n[[shape]]\nprop = \"lady\"\nid = \"lady-\(skin)-\(size)\"\nwith = { skin = \"\(skin)\" }\nat = [\(150 + 250 * i), \(130 + 150 * j)]\nsize = \(size)\n"
            }
        }
        return text + "\n[[shape]]\nprop = \"horse\"\nid = \"standing-horse\"\nat = [800, 400]\nsize = 96\n"
    }

    func testNoCarriedFolderIsRequired() throws {
        let carried = try XCTUnwrap(StyleFolder.carriedRoot, "the carried styles")
        let names = StyleFolder.carried.map(\.name)
        XCTAssertEqual(Set(names), ["liven", "neomod"])
        for removed in names where removed != "neomod" {
            let place = scratch.appendingPathComponent("without-\(removed)", isDirectory: true)
            let root = place.appendingPathComponent("Styles", isDirectory: true)
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            for name in names where name != removed {
                try FileManager.default.copyItem(at: carried.appendingPathComponent(name), to: root.appendingPathComponent(name))
            }
            let left = StyleFolder.folders(in: root)
            // The fallback look the copy has: the first folder of the chain still carried that holds a cast, else `tug`.
            let fallback = StyleCast(folders: StyleCast.fallbacks.compactMap { n in left.first { $0.name == n } }).folders.first?.name ?? "tug"
            XCTAssertNotEqual(fallback, removed)

            for folder in left {
                for look in folder.looks {
                    let label = "\(look) without \(removed)"
                    let sheet = try liven(["sheet", "--style", look, "--out", place.appendingPathComponent("\(look).png").path], root: root)
                    XCTAssertEqual(sheet.status, 0, "\(label): \(sheet.text)")
                    XCTAssertTrue(sheet.text.contains("read the styles of \(root.path)"), "\(label): the sheet reads the copy: \(sheet.text)")
                    let scene = try write(people(in: look), "\(look).liven", in: place)
                    let still = try liven(["still", scene.path, "--out", place.appendingPathComponent("\(look)-people.png").path], root: root)
                    XCTAssertEqual(still.status, 0, "\(label): \(still.text)")
                    let check = try liven(["check", scene.path], root: root)
                    XCTAssertEqual(check.status, 0, "\(label): \(check.text)")
                    XCTAssertFalse(check.text.contains("no style"), "\(label): \(check.text)")
                }
            }

            // A scene in the look taken out opens, in the fallback look, saying so.
            let gone = try write(people(in: removed), "gone.liven", in: place)
            let check = try liven(["check", gone.path], root: root)
            XCTAssertEqual(check.status, 0, "\(removed): \(check.text)")
            XCTAssertTrue(check.text.contains("note: no style `\(removed)` was found (no styles folder given); the movie is drawn in `\(fallback)`"), "\(removed): \(check.text)")
            XCTAssertTrue(check.text.contains("style \(fallback),"), "\(removed): \(check.text)")

            // New writes the fallback look, which opens with no note.
            let new = try write(SceneText.new(width: 400, height: 400, style: fallback), "new.liven", in: place)
            let opened = try liven(["check", new.path], root: root)
            XCTAssertEqual(opened.status, 0, "New without \(removed): \(opened.text)")
            XCTAssertFalse(opened.text.contains("no style"), "New without \(removed): \(opened.text)")
        }
    }

    func testNewWritesTheFallbackLook() {
        let defaults = UserDefaults(suiteName: "liven-new-look-\(UUID().uuidString)")!
        let settings = Settings(defaults)
        XCTAssertEqual(settings.newSceneStyle, Style.fallbackLook)
        XCTAssertEqual(Style.fallbackLook, "neomod", "with every folder carried, the fallback look is Neomod's")
    }
}
