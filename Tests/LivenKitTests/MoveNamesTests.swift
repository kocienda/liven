import XCTest
@testable import LivenKit

/// The built-in moves' names and what they hold to: six took new names and a movie written in the old ones is read
/// in today's, `spin-in` loads and is offered nowhere, and each move Liven carried before the laws of motion draws,
/// at `jaunt` 0, what its successor draws. `Fixtures/moves-before-jaunt/` is those moves' files as they stood, one
/// a move under the name it had; it is never edited. These tests write the old names on purpose.
final class MoveNamesTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/moves-before-jaunt")
    let url = URL(fileURLWithPath: "/tmp/move-names.toml")

    /// The name a move of before goes by today.
    func successor(of name: String) -> String { Upgrade.moveNames.first { $0.old == name }?.new ?? name }

    /// A fresh folder of moves.
    func folder() throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("move-names-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    /// A one-thing movie at `jaunt` 0 whose thing uses `move` under `role` at 1 s: a text for a move that writes
    /// letters, else a rect with a stroke for a `draw` to reveal.
    func movie(_ role: String, _ move: String, letters: Bool) -> String {
        let thing = letters ? "kind = \"text\"\ntext = \"Hi\"\ncolor = \"ink\"\nsize = 90\nat = [200, 200]"
            : "kind = \"rect\"\ncolor = \"blue\"\nstroke = \"ink\"\nat = [200, 200]\nsize = [100, 60]"
        return "size = [400, 400]\nfps = 30\nend = 4\njaunt = 0\n\n[[shape]]\n\(thing)\n\(role) = { move = \"\(move)\", at = 1 }\n"
    }

    func testTheFixtureHoldsTheTwentyOneMovesOfBefore() throws {
        let files = try FileManager.default.contentsOfDirectory(atPath: fixtures.path).filter { $0.hasSuffix(".toml") }
        XCTAssertEqual(files.count, 21)
        // Every one has a successor among the built-ins, of its own role.
        for file in files {
            let name = String(file.dropLast(5))
            let was = try Move(name: name, text: String(contentsOf: fixtures.appendingPathComponent(file), encoding: .utf8), at: nil)
            let now = try XCTUnwrap(MotionCatalog.builtIn.first { $0.name == successor(of: name) }, name)
            XCTAssertEqual(now.role, was.role, name)
        }
    }

    func testEachMoveOfBeforeDrawsAsItsSuccessorAtJauntZero() throws {
        // The moves of before are read from a folder under names no built-in has.
        let moves = try folder()
        let files = try FileManager.default.contentsOfDirectory(atPath: fixtures.path).filter { $0.hasSuffix(".toml") }.sorted()
        for file in files {
            try FileManager.default.copyItem(at: fixtures.appendingPathComponent(file), to: moves.appendingPathComponent("was-\(file)"))
        }
        for file in files {
            let name = String(file.dropLast(5))
            let was = try Move(name: name, text: String(contentsOf: fixtures.appendingPathComponent(file), encoding: .utf8), at: nil)
            let letters = name == "handwrite" || name == "write-on"
            let before = try loadDrawing(text: movie(was.role.rawValue, "was-\(name)", letters: letters), at: url, moves: moves)
            let after = try loadDrawing(text: movie(was.role.rawValue, successor(of: name), letters: letters), at: url, moves: moves)
            // Before the move, through it at eight moments, and after it.
            let times = [0.5] + (0...8).map { 1 + was.dur * Double($0) / 8 } + [1 + was.dur + 0.5]
            for t in times {
                let a = try XCTUnwrap(before.image(at: t, scale: 0.5, ground: true).dataProvider?.data) as Data
                let b = try XCTUnwrap(after.image(at: t, scale: 0.5, ground: true).dataProvider?.data) as Data
                XCTAssertEqual(a, b, "\(name) as \(successor(of: name)) at \(t) s")
            }
        }
    }

    /// Each way a thing may write an old name under its role is renamed, in the file and in the values read, and the
    /// same word anywhere else is left: under another role, as a curve, as a behavior, as a param.
    func testAnOldNameIsRenamedWhereAThingUsesItUnderItsRole() throws {
        let old = """
        size = [400, 400]
        end = 4

        [[shape]]
        kind = "disc"
        enter = "move-in"
        leave = { move = "move-out", at = 3, side = "top" }
        accent = "bounce"

        [[shape]]
        kind = "disc"
        enter = { move = "scale-up", from = 0.4 }
        leave = { move = "scale-down", at = 3 }
        accent = ["bounce", { move = "bounce", at = 2, height = 12 }, "pulse"]

        [group.g]
        leave = { move = "pop-out", at = 3 }
        accent = { move = "bounce", at = 1 }

        [template.t]
        kind = "disc"
        enter = "scale-up"

        [[shape]]
        kind = "disc"
        behave = "bounce"
        fly = { land = 1, from = [0, -200], ease = "bounce" }
        leave = { move = "fade-out", at = 3, ease = "bounce" }
        note = "move-in"
        """
        var file = try SceneFile(text: old)
        let report = try Upgrade.apply(&file)
        XCTAssertEqual(file.text, old
            .replacingOccurrences(of: "\"move-in\"\nleave", with: "\"slide-in\"\nleave")
            .replacingOccurrences(of: "\"move-out\"", with: "\"slide-out\"")
            .replacingOccurrences(of: "accent = \"bounce\"", with: "accent = \"jump\"")
            .replacingOccurrences(of: "\"scale-up\"", with: "\"grow\"")
            .replacingOccurrences(of: "\"scale-down\"", with: "\"shrink\"")
            .replacingOccurrences(of: "[\"bounce\", { move = \"bounce\"", with: "[\"jump\", { move = \"jump\"")
            .replacingOccurrences(of: "\"pop-out\"", with: "\"burst\"")
            .replacingOccurrences(of: "accent = { move = \"bounce\"", with: "accent = { move = \"jump\""))
        XCTAssertTrue(file.text.contains("behave = \"bounce\""))
        XCTAssertTrue(file.text.contains("ease = \"bounce\" }\nleave = { move = \"fade-out\", at = 3, ease = \"bounce\" }\nnote = \"move-in\""))
        XCTAssertEqual(report.renamed.count, 10)
        XCTAssertTrue(report.renamed.contains(Upgrade.Report.Renamed(address: "shape[1].accent[1]", old: "move = \"bounce\"", new: "move = \"jump\"")))
        XCTAssertTrue(report.renamed.contains(Upgrade.Report.Renamed(address: "shape[1].accent[0]", old: "accent = \"bounce\"", new: "accent = \"jump\"")))
        // The values read come out the same, and the file written needs nothing more.
        XCTAssertEqual(try Upgrade.values(SceneFile(text: old).values) as NSDictionary, try SceneFile(text: file.text).values as NSDictionary)
        XCTAssertTrue(try Upgrade.report(SceneFile(text: file.text).values).isEmpty)
    }

    func testAMovieWrittenInTheOldNamesDrawsAsTheSameMovieInTheNew() throws {
        func text(_ enter: String, _ leave: String, _ accent: String) -> String {
            "size = [400, 400]\nfps = 30\nend = 4\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"\(enter)\"\nleave = { move = \"\(leave)\", at = 3 }\naccent = { move = \"\(accent)\", at = 1.5 }\n"
        }
        let old = try XCTUnwrap(try loadDrawing(text: text("move-in", "pop-out", "bounce"), at: url) as? Scene)
        let new = try loadDrawing(text: text("slide-in", "burst", "jump"), at: url)
        // Each act remembers the move by today's name.
        XCTAssertEqual(old.schedule.items.first?.acts.compactMap { $0.named?.move }.sorted(), ["burst", "jump", "slide-in"])
        for t in [0.2, 0.4, 1.6, 1.9, 3.1, 3.3] {
            XCTAssertEqual(try XCTUnwrap(old.image(at: t, scale: 0.5, ground: true).dataProvider?.data) as Data,
                           try XCTUnwrap(new.image(at: t, scale: 0.5, ground: true).dataProvider?.data) as Data, "t = \(t)")
        }
    }

    func testSpinInLoadsAndIsOfferedNowhere() throws {
        let scene = "size = [400, 400]\nfps = 30\nend = 2\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"spin-in\"\n"
        let drawing = try XCTUnwrap(try loadDrawing(text: scene, at: url) as? Scene)
        XCTAssertEqual(drawing.schedule.items.first?.acts.first?.named?.move, "spin-in")
        let catalog = MotionCatalog(folders: [])
        XCTAssertNotNil(try catalog.move(named: "spin-in"))
        XCTAssertFalse(catalog.moves.contains { $0.name == "spin-in" })
        XCTAssertFalse(MotionCatalog.text(moves: catalog.moves).contains { $0.contains("spin-in") })
        // An error that lists the moves to enter by leaves it out.
        XCTAssertThrowsError(try loadDrawing(text: scene.replacingOccurrences(of: "spin-in", with: "nope"), at: url)) { error in
            XCTAssertTrue("\(error)".contains("fade-in, slide-in, swing-in, pop, grow"), "\(error)")
            XCTAssertFalse("\(error)".contains("spin-in"), "\(error)")
        }
        // A folder's own move of the name is offered as any of its moves is.
        let moves = try folder()
        try FileManager.default.copyItem(at: fixtures.appendingPathComponent("spin-in.toml"), to: moves.appendingPathComponent("spin-in.toml"))
        XCTAssertTrue(MotionCatalog(folders: [moves]).moves.contains { $0.name == "spin-in" })
    }

    /// A movie's own move file under a name a built-in once had is still the move its old uses mean.
    func testAFoldersMoveUnderAnOldNameStillAnswers() throws {
        let moves = try folder()
        let mine = try String(contentsOf: fixtures.appendingPathComponent("move-in.toml"), encoding: .utf8).replacingOccurrences(of: "dur = 0.6", with: "dur = 1.5")
        try mine.write(to: moves.appendingPathComponent("move-in.toml"), atomically: true, encoding: .utf8)
        let scene = "size = [400, 400]\nfps = 30\nend = 4\n\n[[shape]]\nkind = \"rect\"\ncolor = \"blue\"\nat = [200, 200]\nsize = [100, 60]\nenter = \"move-in\"\n"
        let drawing = try XCTUnwrap(try loadDrawing(text: scene, at: url, moves: moves) as? Scene)
        XCTAssertEqual(try XCTUnwrap(drawing.schedule.items.first?.acts.first).end, 1.5, accuracy: 1e-12)
        // A file under the new name wins over it.
        try mine.replacingOccurrences(of: "dur = 1.5", with: "dur = 2").write(to: moves.appendingPathComponent("slide-in.toml"), atomically: true, encoding: .utf8)
        let again = try XCTUnwrap(try loadDrawing(text: scene, at: url, moves: moves) as? Scene)
        XCTAssertEqual(try XCTUnwrap(again.schedule.items.first?.acts.first).end, 2, accuracy: 1e-12)
    }
}
