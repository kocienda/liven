import XCTest
@testable import LivenKit

/// `liven measure`'s measure file and its settings, over the fixtures of `Fixtures/measure/`: each setting a load of
/// the member, a row a setting, and every refusal naming the file and the key.
final class MeasureFileTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/measure")

    func run(_ spec: MeasureSpec) throws -> [MeasureRow] {
        try spec.run { setting in try loadDrawing(castMember: try XCTUnwrap(spec.member), size: spec.size, with: setting.with) }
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
        ] {
            let why = refusal(text)
            XCTAssertTrue(why.contains("t.measure.toml") && why.contains(key), "\(key): \(why)")
        }
        XCTAssertEqual(refusal(head + "over = [\"ball\"]\nfloor = 1\n"), "read")
    }
}
