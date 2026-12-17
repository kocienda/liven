import LivenEngine
import XCTest
@testable import LivenKit

/// A member written as the heaviest members are, tables made by `list` and kept for the use and meshes whose
/// `surface`, `soften` and `cast_offset` name `fn`s sampled over a grid, gives exactly the same on the flat program
/// (`Bingo.Compiled`) as on the tree: every kept `let`, every sampled grid and every refusal's words, read from the
/// scope and from a whole load of `Fixtures/bingo-tables/`.
final class BingoTablesTests: XCTestCase {
    let fixture = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/bingo-tables")

    // MARK: - Helpers

    /// The member's file as values.
    func member() throws -> [String: Any] {
        try TOML.parse(try String(contentsOf: fixture.appendingPathComponent("props/tables.toml"), encoding: .utf8))
    }

    /// The member's shape named `id`, as it is written.
    func shape(_ id: String) throws -> [String: Any] {
        let shapes = try XCTUnwrap(try member()["shape"] as? [[String: Any]])
        return try XCTUnwrap(shapes.first { $0["id"] as? String == id }, id)
    }

    /// A scope of the member's `bingo` block with its kept `let`s, as a use's is, marked for the flat program or
    /// for the tree.
    func scope(flat: Bool) throws -> Bingo.Scope {
        let block = try XCTUnwrap(try member()["bingo"] as? String)
        var scope = Bingo.Scope(program: try Bingo.Program(parsing: block), frame: (400, 200))
        scope.flat = flat
        return scope.keepingLets(flat: flat)
    }

    /// `body` worked out with a scope both ways: on the flat program wherever it can run, and on the tree alone.
    func bothWays<T>(_ body: (Bingo.Scope) throws -> T) throws -> (flat: T, tree: T) {
        let flat = try BingoCompiling.forced { try body(try scope(flat: true)) }
        let tree = try BingoCompiling.withheld { try body(try scope(flat: false)) }
        return (flat, tree)
    }

    /// What `body` gives or the words it is refused in, both ways.
    func outcomes(_ body: @escaping (Bingo.Scope) throws -> String) throws -> (flat: String, tree: String) {
        try bothWays { scope in
            do { return try body(scope) } catch { return "refused: \(error)" }
        }
    }

    static func bits(_ numbers: [Double]) -> String { numbers.map { "\($0.bitPattern)" }.joined(separator: ",") }
    static func bits(_ points: [SIMD3<Double>]) -> String { bits(points.flatMap { [$0.x, $0.y, $0.z] }) }

    /// The fixture's movie `name`, loaded.
    func load(_ name: String) throws -> Scene {
        guard let s = try loadDrawing(scene: fixture.appendingPathComponent(name)) as? Scene else { throw LivenError("\(name) is no scene") }
        return s
    }

    /// Every grid a load of the fixture sampled, exact to the bit: each skin's points and soften map and each
    /// sheet's points as cast, which carry its offsets.
    func grids(_ s: Scene) throws -> [String: String] {
        var out: [String: String] = [:]
        for name in ["front/skin", "front/sheet", "side/skin", "side/sheet"] {
            guard case .shape(let n)? = s.named[name] else { XCTFail("no \(name)"); continue }
            let spec = try XCTUnwrap(s.rootedMeshes[n]?.loft ?? (s.actors[n].shape as? MeshShape)?.loft, name).spec
            out[name] = Self.bits(try XCTUnwrap(spec.free, name).points.points)
            if let map = spec.softenMap { out[name + " soften"] = "\(map.rows)x\(map.around) " + Self.bits(map.distances) }
        }
        return out
    }

    // MARK: - Kept `let`s

    func testEveryKeptLetIsTheSameFlatOrOnTheTree() throws {
        let tables = try bothWays { scope in
            Dictionary(uniqueKeysWithValues: scope.kept.map { ($0.key.text, BingoCompiledTests.bits($0.value)) })
        }
        XCTAssertEqual(Set(tables.tree.keys), ["radii", "spine", "gaps", "widest", "reach"], "`broken` fails, and is kept by neither")
        XCTAssertEqual(tables.flat, tables.tree)
        // The flat side is the flat program's: every table but `widest`, whose list function reads a worked-out list.
        let flat = try self.scope(flat: true)
        XCTAssertEqual(try XCTUnwrap(flat.keptToken).compiled(flat).flatLets, 4)
        // The tables are what they are written to be: twelve radii, twelve points, and a table read from a table.
        let scope = try scope(flat: false)
        guard case .list(let radii)? = scope.kept["radii"], case .list(let spine)? = scope.kept["spine"], case .list(let gaps)? = scope.kept["gaps"] else {
            return XCTFail("the tables are lists")
        }
        XCTAssertEqual([radii.count, spine.count, gaps.count], [12, 12, 12])
        XCTAssertEqual(gaps[0], .number(0))
        guard case .point3 = spine[5], case .number(let gap) = gaps[5] else { return XCTFail("a spine of points and gaps of numbers") }
        XCTAssertGreaterThan(gap, 0)
    }

    func testAFormulaThatReadsTheTablesIsTheSame() throws {
        for text in ["= reach", "= gaps[3] + widest", "= spine[4]", "= rad(0.37)", "= skinAt(0.25, 0.5)", "= softAt(0.4, 0.9)", "= puffAt(0.6, 0.2)",
                     "= sum(k, 12, radii[k] * gaps[k])", "= list(k, 3, spine[k * 4])"] {
            let got = try outcomes { BingoCompiledTests.bits(try Bingo.evaluate(text, in: $0)) }
            XCTAssertEqual(got.flat, got.tree, text)
            XCTAssertFalse(got.tree.hasPrefix("refused"), "\(text): \(got.tree)")
        }
    }

    func testALetThatFailsIsRefusedInTheSameWords() throws {
        for text in ["= broken", "= broken[1]", "= 2 * broken[3] + reach"] {
            let got = try outcomes { BingoCompiledTests.bits(try Bingo.evaluate(text, in: $0)) }
            XCTAssertEqual(got.flat, got.tree, text)
            XCTAssertTrue(got.tree.hasPrefix("refused"), "\(text): \(got.tree)")
        }
    }

    // MARK: - Grids

    func testEverySampledGridIsTheSame() throws {
        let skin = try shape("skin"), sheet = try shape("sheet")
        let surface = try outcomes { Self.bits(try XCTUnwrap(try BingoValues.surfaceGrid(skin, at: "shape[1]", in: $0)).points) }
        XCTAssertEqual(surface.flat, surface.tree)
        XCTAssertEqual(surface.tree.split(separator: ",").count, 9 * 16 * 3, surface.tree)
        let soften = try outcomes { Self.bits(try XCTUnwrap(try BingoValues.softenGrid(skin, at: "shape[1]", in: $0)).distances) }
        XCTAssertEqual(soften.flat, soften.tree)
        XCTAssertEqual(soften.tree.split(separator: ",").count, 9 * 16, soften.tree)
        let offsets = try outcomes { Self.bits(try XCTUnwrap(try BingoValues.castOffsets(sheet, at: "shape[2]", in: $0)).distances) }
        XCTAssertEqual(offsets.flat, offsets.tree)
        XCTAssertEqual(offsets.tree.split(separator: ",").count, 7 * 24, offsets.tree)
        // The flat side is the flat program's: each grid sampled whole by its `fn`'s routine, with no call kept.
        try BingoCompiling.forced {
            let flat = try self.scope(flat: true)
            let compiled = try XCTUnwrap(flat.keptToken).compiled(flat)
            _ = try BingoValues.surfaceGrid(skin, at: "shape[1]", in: flat)
            _ = try BingoValues.softenGrid(skin, at: "shape[1]", in: flat)
            _ = try BingoValues.castOffsets(sheet, at: "shape[2]", in: flat)
            XCTAssertEqual(compiled.flatGrids, 3)
            // And each of those `fn`s ran on bare numbers, with every `fn` it calls.
            for name in ["skinAt", "softAt", "puffAt"] { XCTAssertTrue(compiled.hasBare(name, [1, 1]), name) }
        }
    }

    func testAGridThatFailsIsRefusedInTheSameWords() throws {
        let bad = try shape("bad")
        let surface = try outcomes { Self.bits(try BingoValues.surfaceGrid(bad, at: "shape[4]", in: $0)?.points ?? []) }
        XCTAssertEqual(surface.flat, surface.tree)
        XCTAssertTrue(surface.tree.contains("at ring 2, place 0 round, badAt(0, 0.5) fails"), surface.tree)
        // A `fn` that gives the wrong kind at a place, and one that gives a distance below none.
        var wrong = try shape("skin")
        wrong["surface"] = "softAt"
        wrong["soften"] = "puffAt"
        wrong["cast"] = [["mesh": "ball", "depth": 4.0]]
        wrong["cast_offset"] = "skinAt"
        let kinds = try outcomes { scope in
            [{ _ = try BingoValues.surfaceGrid(wrong, at: "shape[1]", in: scope) }, { _ = try BingoValues.softenGrid(wrong, at: "shape[1]", in: scope) },
             { _ = try BingoValues.castOffsets(wrong, at: "shape[1]", in: scope) }].map { sample in
                do { try sample(); return "no refusal" } catch { return "\(error)" }
            }.joined(separator: "\n")
        }
        XCTAssertEqual(kinds.flat, kinds.tree)
        XCTAssertTrue(kinds.tree.contains("gives a number where a surface gives a point in depth"), kinds.tree)
        XCTAssertTrue(kinds.tree.contains("a number of 0 or more"), kinds.tree)
        XCTAssertTrue(kinds.tree.contains("it gives a distance in px there, a number"), kinds.tree)
        XCTAssertFalse(kinds.tree.contains("no refusal"), kinds.tree)
    }

    // MARK: - Whole loads

    func testALoadIsTheSameFlatOrOnTheTree() throws {
        let tree = try BingoCompiling.withheld { try load("tables.liven") }
        let reference = try grids(tree), swept = BingoCompiledTests.sweep(tree)
        XCTAssertEqual(reference.count, 6)
        XCTAssertFalse(swept.isEmpty, "the skin's part turns by a kept table in each frame")
        for (way, make) in [("flat", { try BingoCompiling.forced { try self.load("tables.liven") } }), ("as loaded", { try self.load("tables.liven") })] {
            let s = try make()
            XCTAssertEqual(try grids(s), reference, way)
            XCTAssertEqual(BingoCompiledTests.sweep(s), swept, way)
        }
        // Both uses give the member the same params, so they share its tables and its grids.
        XCTAssertEqual(reference["front/skin"], reference["side/skin"])
        XCTAssertEqual(reference["front/sheet"], reference["side/sheet"])
    }

    func testALoadIsRefusedInTheSameWords() {
        func refusal(_ name: String, _ way: (() throws -> Scene) throws -> Scene) -> String {
            do { _ = try way { try self.load(name) }; return "no refusal" } catch { return "\(error)" }
        }
        for (name, says) in [("broken-let.liven", "shape[3].hide` is `= if 1 > 0 then broken[1] else 1`: in `let broken`"), ("broken-surface.liven", "at ring 2, place 0 round, badAt(0, 0.5) fails")] {
            let flat = refusal(name) { try BingoCompiling.forced($0) }, tree = refusal(name) { try BingoCompiling.withheld($0) }
            XCTAssertEqual(flat, tree, name)
            XCTAssertTrue(tree.contains(says), "\(name): \(tree)")
        }
    }

    // MARK: - Cost

    /// The fixture's load is bounded by its processor time, many times over what it takes alone (about 0.01 s),
    /// so a sampler or a table that came to cost by another order fails here.
    func testTheLoadCostsWhatItShould() throws {
        _ = try load("tables.liven")
        let cold = try cpuSeconds { try self.load("tables.liven") }
        XCTAssertLessThan(cold.seconds, 0.5, "the fixture's load took \(cold.seconds) s of processor time")
    }
}
