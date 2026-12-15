import XCTest
import simd
@testable import LivenKit

/// `liven measure`'s measure file and its settings, over the fixtures of `Fixtures/measure/`: each setting a load of
/// the member, a row a setting, and every refusal naming the file and the key.
final class MeasureFileTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func run(_ spec: MeasureSpec) throws -> [MeasureRow] {
        try spec.run { setting in try loadDrawing(castMember: try XCTUnwrap(spec.member), size: spec.size, with: setting.with) }
    }

    /// Settings loaded at once give the rows they give loaded in turn, in the order written, and a setting that
    /// fails to load is named in the refusal however many are loading beside it.
    func testSettingsLoadedAtOnceGiveTheRowsOfSettingsLoadedInTurn() throws {
        var spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("fold.measure.toml"))
        spec.sweep = try Sweep("fold=0..1/3")
        let member = try XCTUnwrap(spec.member)
        let load: (MeasureSpec.Setting) throws -> Drawing = { try loadDrawing(castMember: member, size: spec.size, with: $0.with) }
        let turnRows = try spec.run(atOnce: 1, load: load)
        XCTAssertEqual(turnRows.map(\.setting), spec.swept.map(\.name))
        let inTurn = spec.lines(turnRows)
        for atOnce in [2, 6] {
            let rows = try spec.run(atOnce: atOnce, load: load)
            XCTAssertEqual(rows.map(\.setting), spec.swept.map(\.name), "\(atOnce) at once")
            XCTAssertEqual(spec.lines(rows), inTurn, "\(atOnce) at once")
        }
        let broken = spec.swept[4].name
        XCTAssertThrowsError(try spec.run(atOnce: 6) { setting in
            if setting.name == broken { throw LivenError("no such member") }
            return try load(setting)
        }) { error in
            XCTAssertEqual("\(error)", "setting `\(broken ?? "")`: no such member")
        }
    }

    /// The ball's file measures it dipped and level, in the order written: -2 px in its dip and 4 px off it level.
    func testTheBallIsMeasuredInBothSettings() throws {
        let spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("ball.measure.toml"))
        XCTAssertEqual(spec.member?.lastPathComponent, "measure-ball.toml")
        XCTAssertEqual(spec.over, ["ball"])
        XCTAssertEqual(spec.settings.map(\.name), ["dipped", "level"])
        let rows = try run(spec)
        XCTAssertEqual(rows.map(\.setting), ["dipped", "level"])
        let dipped = try XCTUnwrap(rows[0].clearance), level = try XCTUnwrap(rows[1].clearance)
        XCTAssertEqual(dipped.least, -2, accuracy: 0.1)
        XCTAssertGreaterThan(dipped.under, 0)
        XCTAssertEqual(level.least, 4, accuracy: 0.1)
        XCTAssertEqual(level.under, 0)
        // The table is a row a setting under its head, then each setting's places under its name.
        let lines = spec.lines(rows)
        XCTAssertTrue(lines[0].hasPrefix("setting"), lines[0])
        XCTAssertTrue(lines[1].hasPrefix("dipped") && lines[1].contains("-2."), lines[1])
        XCTAssertTrue(lines[2].hasPrefix("level") && lines[2].contains("4.0"), lines[2])
        XCTAssertTrue(lines.contains("dipped:") && lines.contains("level:"))
    }

    /// The tube's file gives `fold` to every setting by `[with]` and takes it back in `straight`'s own.
    func testTheTubeFoldsInOneSettingAndNotTheOther() throws {
        let spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("fold.measure.toml"))
        let rows = try run(spec)
        XCTAssertNil(rows[0].clearance)
        XCTAssertGreaterThan(rows[0].folds.sharpest, 150)
        XCTAssertGreaterThan(rows[0].folds.crossings, 0)
        XCTAssertEqual(rows[1].folds.edges, 0)
        XCTAssertEqual(rows[1].folds.crossings, 0)
    }

    /// `--with` flags name settings of their own, which replace the file's and keep its `[with]`; a plain param is
    /// given in every setting; and a lone setting with no name prints as the measures alone.
    func testWithFlagsNameSettings() throws {
        var spec = try MeasureSpec(contentsOf: fixtures.appendingPathComponent("fold.measure.toml"))
        try spec.apply(withFlags: ["bent:height=240", "flat:fold=0,height=240"])
        XCTAssertEqual(spec.settings.map(\.name), ["bent", "flat"])
        XCTAssertEqual(spec.settings[0].with["fold"] as? Int, 1)
        XCTAssertEqual(spec.settings[1].with["fold"] as? Int, 0)
        try spec.apply(withFlags: ["fold=0.5"])
        XCTAssertEqual(spec.settings.map { $0.with["fold"] as? Double }, [0.5, 0.5])

        var plain = MeasureSpec(member: fixtures.appendingPathComponent("props/measure-ball.toml"), surface: "skin")
        try plain.apply(withFlags: ["dip=0"])
        XCTAssertEqual(plain.settings.count, 1)
        XCTAssertNil(plain.settings[0].name)
        let lines = plain.lines(try run(plain))
        XCTAssertTrue(lines[0].hasPrefix("folds of"), lines[0])

        XCTAssertThrowsError(try MeasureSpec.settings(flags: ["a:x=1", "a:x=2"])) { XCTAssertTrue("\($0)".contains("twice"), "\($0)") }
        XCTAssertThrowsError(try MeasureSpec.settings(flags: [":x=1"]))
        XCTAssertThrowsError(try MeasureSpec.settings(flags: ["a:x=1,y"]))
    }

    /// `places` and `except` over the folded tube: a sphere over the hairpin leaves its sharp turns out of the count
    /// and the list, and of the crossings only those outside it are counted; `places` holds each list to its number.
    func testPlacesAndExceptLeaveAKnownPlaceOut() throws {
        var spec = MeasureSpec(member: fixtures.appendingPathComponent("props/measure-fold.toml"), surface: "tube")
        spec.angle = 60
        let all = try XCTUnwrap(run(spec).first).folds
        XCTAssertGreaterThan(all.edges, 0)
        XCTAssertTrue(all.turns.allSatisfy { abs($0.member.x - 100) < 1 }, "\(all.turns.map(\.member))")
        XCTAssertEqual(all.crossed.count, SurfaceMeasures.places)

        let hairpin = PlaceRule.Sphere(at: SIMD3(100, 12, 0), radius: 40)
        spec.places = PlaceRule(count: 2, except: [hairpin])
        let rows = try run(spec)
        let left = rows[0].folds
        XCTAssertEqual(left.edges, 0)
        XCTAssertTrue(left.turns.isEmpty)
        XCTAssertGreaterThan(left.crossings, 0)
        XCTAssertLessThan(left.crossings, all.crossings)
        XCTAssertEqual(left.crossed.count, 2)
        XCTAssertTrue(left.crossed.allSatisfy { simd_distance($0.member, hairpin.at) > hairpin.radius })
        XCTAssertTrue(rows[0].tones.map { $0.rough.count <= 2 } ?? true)
    }

    /// `--grid` prints the straight tube's block of rings and places round, each where its `surface` function puts it,
    /// in px and in mm; a block past the grid, and a surface that is no mesh of rings in space, are refused.
    func testTheGridPrintsABlockOfTheRings() throws {
        var spec = MeasureSpec(member: fixtures.appendingPathComponent("props/measure-fold.toml"), surface: "tube")
        try spec.apply(withFlags: ["fold=0"])
        spec.grid = try GridBlock(rings: "0..1", round: "0..2")
        spec.mm = 4
        let rows = try run(spec)
        let grid = try XCTUnwrap(rows[0].grid)
        XCTAssertEqual(grid.map { [$0.ring, $0.round] }, [[0, 0], [0, 1], [0, 2], [1, 0], [1, 1], [1, 2]])
        for g in grid {
            let turn = 2 * Double.pi * Double(g.round) / 64
            let want = SIMD3(-100 + 5 * Double(g.ring), 30 * cos(turn), 30 * sin(turn))
            XCTAssertLessThan(simd_distance(g.member, want), 0.01, "ring \(g.ring) round \(g.round): \(g.member)")
        }
        let lines = spec.lines(rows)
        let head = try XCTUnwrap(lines.firstIndex { $0.hasPrefix("grid of ") })
        XCTAssertTrue(lines[head].hasSuffix("6 vertices"), lines[head])
        XCTAssertEqual(lines[head + 4], "  ring 1 round 0: -95.00, 30.00, 0.00 px (-23.75, 7.50, 0.00 mm)")

        spec.grid = try GridBlock(rings: "40..41", round: "0..1")
        XCTAssertThrowsError(try run(spec)) { XCTAssertTrue("\($0)".contains("passes"), "\($0)") }
        var ball = MeasureSpec(member: fixtures.appendingPathComponent("props/measure-ball.toml"), surface: "ball")
        ball.grid = try GridBlock(rings: "0..1", round: "0..1")
        XCTAssertThrowsError(try run(ball)) { XCTAssertTrue("\($0)".contains("not one"), "\($0)") }
        for (rings, round) in [("1..0", "0..1"), ("a..b", "0..1"), ("0..1", "2"), ("-1..1", "0..1")] {
            XCTAssertThrowsError(try GridBlock(rings: rings, round: round), "\(rings) \(round)")
        }
    }

    /// `--every` lists every drawn vertex inside the block, those between the written rings and places too, each at
    /// its own fractional address and on the tube there, in order; the whole places are among them, and a line of one
    /// between them prints its address to four places.
    func testTheGridListsEveryVertexBetweenTheRings() throws {
        var spec = MeasureSpec(member: fixtures.appendingPathComponent("props/measure-fold.toml"), surface: "tube")
        try spec.apply(withFlags: ["fold=0"])
        spec.grid = try GridBlock(rings: "0..1", round: "0..2")
        let whole = try XCTUnwrap(try run(spec)[0].grid)
        spec.grid?.every = true
        spec.mm = 4
        let rows = try run(spec)
        let every = try XCTUnwrap(rows[0].grid)
        XCTAssertGreaterThan(every.count, whole.count)
        XCTAssertTrue(every.contains { $0.at != SIMD2(Double($0.ring), Double($0.round)) })
        for w in whole { XCTAssertTrue(every.contains { $0.at == SIMD2(Double(w.ring), Double(w.round)) }, "ring \(w.ring) round \(w.round)") }
        XCTAssertEqual(every.map(\.at), every.map(\.at).sorted { ($0.x, $0.y) < ($1.x, $1.y) })
        for g in every {
            XCTAssertTrue((0 ... 1).contains(g.at.x) && (0 ... 2).contains(g.at.y), "\(g.at)")
            let turn = 2 * Double.pi * g.at.y / 64
            let want = SIMD3(-100 + 5 * g.at.x, 30 * cos(turn), 30 * sin(turn))
            XCTAssertLessThan(simd_distance(g.member, want), 0.05, "ring \(g.at.x) round \(g.at.y): \(g.member)")
        }
        let between = try XCTUnwrap(spec.lines(rows).first { $0.hasPrefix("  ring 0.") })
        XCTAssertNotNil(between.range(of: #"^  ring 0\.\d{4} round \d\.\d{4}: "#, options: .regularExpression), between)
    }

    /// A measure file that says anything else, or says a thing wrongly, is refused with its path and the key.
    func testAMeasureFileIsReadStrictly() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("measure-file-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let member = fixtures.appendingPathComponent("props/measure-ball.toml").path
        func refusal(_ text: String) -> String {
            let url = folder.appendingPathComponent("t.measure.toml")
            try? text.write(to: url, atomically: true, encoding: .utf8)
            do { _ = try MeasureSpec(contentsOf: url); return "read" } catch { return "\(error)" }
        }
        let head = "member = \"\(member)\"\nsurface = \"skin\"\n"
        for (text, key) in [
            (head + "colour = 1\n", "`colour`"),
            ("surface = \"skin\"\n", "`member`"),
            ("member = \"nowhere.toml\"\nsurface = \"skin\"\n", "`member`"),
            ("member = \"\(member)\"\n", "`surface`"),
            (head + "over = 3\n", "`over`"),
            (head + "angle = 200\n", "`angle`"),
            (head + "floor = 1\n", "`floor`"),
            (head + "mm = 0\n", "`mm`"),
            (head + "[[setting]]\nwith = { dip = 0 }\n", "`name`"),
            (head + "[[setting]]\nname = \"a\"\n[[setting]]\nname = \"a\"\n", "`name`"),
            (head + "[[setting]]\nname = \"a\"\ndip = 0\n", "`dip`"),
            (head + "places = 0\n", "`places`"),
            (head + "also = 3\n", "`also`"),
            (head + "also = [\"a\", \"\"]\n", "`also`"),
            (head + "places = 2.5\n", "`places`"),
            (head + "except = [[0, 0, 0, 4]]\n", "`except`"),
            (head + "except = [{ at = [0, 0], radius = 4 }]\n", "`except`"),
            (head + "except = [{ at = [0, 0, 0], radius = 0 }]\n", "`except`"),
            (head + "except = [{ at = [0, 0, 0], radius = 4, depth = 1 }]\n", "`except`"),
            (head + "map = 3\n", "`map`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0], [1, 1, 1]]\nlook = 1\n", "`map.look`"),
            (head + "[map]\nbox = [[0, 0, 0], [1, 1, 1]]\n", "`map.from`"),
            (head + "[map]\nfrom = [0, 0, 0]\nbox = [[0, 0, 0], [1, 1, 1]]\n", "`map.from`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0]]\n", "`map.box`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[1, 1, 1], [1, 1, 1]]\n", "`map.box`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0], [1, 1, 1]]\nstep = 0\n", "`map.step`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0], [10000, 10000, 1]]\nstep = 1\n", "`map.step`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0], [1, 1, 1]]\ntongue = -1\n", "`map.tongue`"),
            (head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0], [1, 1, 1]]\ncolumns = 2\n", "`map.columns`"),
        ] {
            let why = refusal(text)
            XCTAssertTrue(why.contains("t.measure.toml") && why.contains(key), "\(key): \(why)")
        }
        XCTAssertEqual(refusal(head + "over = [\"ball\"]\nfloor = 1\n"), "read")
        XCTAssertEqual(refusal(head + "also = \"ball\"\n"), "read")
        XCTAssertEqual(refusal(head + "[map]\nfrom = [0, 0, 1]\nbox = [[0, 0, 0], [1, 1, 1]]\nstep = 0.5\ntongue = 2\ncolumns = 40\n"), "read")
        let url = folder.appendingPathComponent("places.measure.toml")
        try (head + "places = 3\nexcept = [{ at = [1, 2, 3], radius = 4 }, { at = [0, 0, -5], radius = 0.5 }]\n").write(to: url, atomically: true, encoding: .utf8)
        let spec = try MeasureSpec(contentsOf: url)
        XCTAssertEqual(spec.places.count, 3)
        XCTAssertEqual(spec.places.except.map(\.at), [SIMD3(1, 2, 3), SIMD3(0, 0, -5)])
        XCTAssertEqual(spec.places.except.map(\.radius), [4, 0.5])
        XCTAssertNil(MeasureSpec(surface: "skin").places.count)
    }
}
