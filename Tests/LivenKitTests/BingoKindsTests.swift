import XCTest
@testable import LivenKit

/// Every `frame` formula gets one kind when the movie is read (`Bingo.KindReading`, `Scene.formulaKinds`): the kinds
/// and their widths, the kinds hand-written formulas give, a formula with no one kind noted by `liven check`, and every
/// kind found in the examples and the reels held to the kind of the value its link gives in the frame.
final class BingoKindsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var url: URL { package.appendingPathComponent("Examples/hello.toml") }

    private func scene(_ text: String) throws -> Scene {
        try XCTUnwrap(try loadDrawing(text: "size = [400, 300]\nend = 4\n" + text, at: url) as? Scene)
    }

    /// The kind of the one formula `key` = `formula` gives on a rect, with `bingo` its movie's block.
    private func kind(_ key: String, _ formula: String, bingo: String = "") throws -> Bingo.Kind? {
        let block = bingo.isEmpty ? "" : "bingo = '''\n\(bingo)\n'''\n"
        let s = try scene(block + "\n[[shape]]\nkind = \"rect\"\nid = \"box\"\nat = [100, 100]\nsize = [20, 20]\n\n[[shape]]\nkind = \"rect\"\nid = \"post\"\nat = [200, 100]\nsize = [20, 20]\nframe.\(key) = \"= \(formula)\"\n")
        let found = s.formulaKinds()
        XCTAssertEqual(found.count, 1, formula)
        return found.first?.kind
    }

    func testKindsHaveFixedWidthsButWords() {
        XCTAssertEqual(Bingo.Kind.of(.number(1)).width, 1)
        XCTAssertEqual(Bingo.Kind.of(.point(1, 2)).width, 2)
        XCTAssertEqual(Bingo.Kind.of(.point3(1, 2, 3)).width, 3)
        XCTAssertEqual(Bingo.Kind.turn.width, 4)
        XCTAssertEqual(Bingo.Kind.transform.width, 16)
        XCTAssertNil(Bingo.Kind.word.width)
        // A 2×2 matrix is a list of two lists of two numbers, a fixed shape of four doubles.
        let matrix = Bingo.Kind.of(.list([.list([.number(1), .number(0)]), .list([.number(0), .number(1)])]))
        XCTAssertEqual(matrix, .list([.list([.number, .number]), .list([.number, .number])]))
        XCTAssertEqual(matrix.width, 4)
        XCTAssertNil(Bingo.Kind.list([.number, .word]).width)
        XCTAssertEqual(Bingo.Kind.list([.point, .point]).element, .point)
        XCTAssertNil(Bingo.Kind.list([.point, .number]).element)
    }

    func testHandWrittenFormulasGiveTheirKinds() throws {
        XCTAssertEqual(try kind("opacity", "0.5 + 0.5 * sin(t * 90)"), .number)
        XCTAssertEqual(try kind("at", "pose + [10 * t, 0]"), .point)
        XCTAssertEqual(try kind("at", "polar(40, t * 90) + at('box')"), .point)
        XCTAssertEqual(try kind("at", "pose * (1 + t)"), .point)
        XCTAssertEqual(try kind("tilt", "if t < 2 then 10 else heading('box', 0.5)"), .number)
        XCTAssertEqual(try kind("color", "if t < 2 then 'red' else 'blue'"), .word)
        XCTAssertEqual(try kind("opacity", "sum(k, 4, k) / 10"), .number)
        XCTAssertEqual(try kind("opacity", "x(project(rotx([1, 2, 3], t), 0)) / 100"), .number)
        XCTAssertEqual(try kind("opacity", "impact()[1] + count(list(k, 3, k))"), .number)
        // A file's own `fn`, called with a point, gives what its body gives of one.
        XCTAssertEqual(try kind("at", "pose + doubled([t, 1])", bingo: "fn doubled(p) = p * 2"), .point)
        // A `let` that reads the time is read through its body; one that is kept, through its value.
        XCTAssertEqual(try kind("at", "pose + step", bingo: "let step = [t, 0]"), .point)
        XCTAssertEqual(try kind("opacity", "half", bingo: "let half = 0.5"), .number)
    }

    func testAFormulaWithNoOneKindRunsAndIsNoted() throws {
        // A list whose length is worked out in each frame has no fixed shape.
        let text = "\n[[shape]]\nkind = \"rect\"\nid = \"box\"\nat = [100, 100]\nsize = [20, 20]\nframe.opacity = \"= count(list(k, 1 + floor(t), k)) / 10\"\n"
        let s = try scene(text)
        XCTAssertNil(s.formulaKinds().first?.kind)
        XCTAssertEqual(s.untypedFormulas.count, 1)
        let summary = s.summary.joined(separator: "\n")
        XCTAssertTrue(summary.contains("`frame` formulas with no one kind"), summary)
        XCTAssertTrue(summary.contains("count(list(k, 1 + floor(t), k)) / 10"), summary)
        // It still draws, on the tree.
        XCTAssertEqual(s.chainValue(s.actors[0], key: "opacity", through: 0, at: 2.5), .number(0.3))
        // Branches of two kinds have none either.
        XCTAssertNil(try kind("opacity", "if t < 9 then 1 else [1, 2]"))
    }

    func testAFormulaThatReadsNothingHasItsValuesKind() throws {
        // Worked out where it is read, it has one value whatever its branches could give, and is never noted.
        XCTAssertEqual(try kind("opacity", "if 1 < 2 then 0.5 else [1, 2]"), .number)
        let s = try scene("\n[[shape]]\nkind = \"rect\"\nid = \"box\"\nat = [100, 100]\nsize = [20, 20]\nframe.opacity = \"= if 1 < 2 then 0.5 else [1, 2]\"\n")
        XCTAssertTrue(s.untypedFormulas.isEmpty)
    }

    /// Every link's kind, where it has one, is the kind its value has in the frame, at three times: over the examples
    /// the change spans are swept on and the three reels the arc's readings are taken on.
    func testKindsAreTheKindsTheFormulasGive() throws {
        let movies = ChangeSpanTests.sweep.map { package.appendingPathComponent("Examples").appendingPathComponent($0) }
            + ["ground", "jaunt-moves", "jaunt-behaviors"].map { package.appendingPathComponent("reels/\($0).liven") }
        var typed = 0
        for url in movies {
            let s = try XCTUnwrap(try loadDrawing(scene: url) as? Scene, url.lastPathComponent)
            // Each formula read alone, with nothing shared, which the walk's shared reading must give link for link.
            var alone: [Bingo.Kind?] = []
            for a in s.groups + s.actors {
                for key in a.frame.keys.sorted() {
                    guard let chain = a.frame[key] else { continue }
                    var pose: Bingo.Kind? = Bingo.Kind.of(s.actsValue(a, key: key, at: 0))
                    XCTAssertEqual(s.restingKind(a, key: key), pose, "\(url.lastPathComponent) `\(a.name)` `\(key)`")
                    for (k, kept) in chain.enumerated() {
                        let param: (Bingo.Symbol) -> Bingo.Kind? = { sym in
                            guard let use = a.paramUse, let v = try? s.paramValue(use: use, symbol: sym, at: 0, strict: false) else { return nil }
                            return Bingo.Kind.of(v)
                        }
                        var reading = Bingo.KindReading(scope: kept.scope, pose: pose, param: param)
                        let found = reading.kind(kept.expression)
                        pose = found
                        alone.append(found)
                        guard let found else { continue }
                        typed += 1
                        for t in [0, s.until * 0.37, s.until * 0.71] {
                            let v = s.chainValue(a, key: key, through: k, at: t)
                            XCTAssertEqual(Bingo.Kind.of(v), found, "\(url.lastPathComponent) `\(kept.path)` is `\(kept.text)` at \(t)")
                        }
                    }
                }
            }
            XCTAssertEqual(s.formulaKinds().map(\.kind), alone, url.lastPathComponent)
        }
        XCTAssertGreaterThan(typed, 100)
    }
}
