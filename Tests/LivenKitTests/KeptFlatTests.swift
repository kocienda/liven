import XCTest
@testable import LivenKit

/// The pass that makes a use's kept table works each `let` out as the flat program first (`Bingo.Compiled.work`,
/// `Scope.keepingLets(flat:workers:)`), in one thread's order or in waves across the cores, and on the tree where that
/// yields, so the table is the tree's value for value: on a small block and on the individual's uses, loaded flat and with
/// the flat program withheld (`BingoCompiling.withheld`).
final class KeptFlatTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static let block = """
    let a = 1 + 2
    let b = a * 3
    let c = sin(4)
    let d = b + c
    let e = 5
    fn twice(k) = k * 2
    let f = twice(d) + e
    let g = [a, b] + [1, 2]
    let h = if a > 2 then "big" else "small"
    let p = [a, b, c]
    let q = p[1] + f
    let r = sqrt(0 - a)
    """

    func scope() throws -> Bingo.Scope {
        Bingo.Scope(program: try Bingo.Program(parsing: Self.block), beats: [:], frame: (1920, 1080))
    }

    func testTheFlatPassMakesTheTreesTable() throws {
        let scope = try scope()
        let tree = scope.keptTable(), flat = scope.keptTable(flat: true), waves = scope.keptTable(workers: 8, flat: true)
        XCTAssertGreaterThanOrEqual(tree.count, 10)
        XCTAssertEqual(tree.mapValues { "\($0)" }, flat.mapValues { "\($0)" })
        XCTAssertEqual(tree.mapValues { "\($0)" }, waves.mapValues { "\($0)" })
    }

    /// The flat program itself works out the `let`s it can do exactly, in waves as in order, reading the kept `let`s
    /// of the waves before from its own table; what it cannot do exactly, the root of a negative number, is the
    /// tree's, which the test above holds equal.
    func testTheFlatProgramWorksTheLetsInWaves() throws {
        let scope = try scope()
        for workers in [1, 8] {
            let kept = scope.keepingLets(flat: true, workers: workers)
            let compiled = try XCTUnwrap(kept.keptToken).compiled(kept)
            XCTAssertGreaterThanOrEqual(compiled.flatLets, 6, "workers \(workers)")
        }
    }

    /// The individual's uses, loaded flat and on the tree: every kept table the same.
    func testTheIndividualFlatIsTheIndividualOnTheTree() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-kept-flat-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: scratch) }
        let url = scratch.appendingPathComponent("individuals.liven")
        try KeptSharingTests.individuals(package: package).write(to: url, atomically: true, encoding: .utf8)
        let flat = try XCTUnwrap(try loadDrawing(scene: url) as? Scene)
        let tree = try XCTUnwrap(try BingoCompiling.withheld { try loadDrawing(scene: url) } as? Scene)
        XCTAssertTrue(flat.env.compiles)
        XCTAssertFalse(tree.env.compiles)
        let a = KeptSharingTests.tables(flat), b = KeptSharingTests.tables(tree)
        XCTAssertEqual(Set(a.keys), Set(b.keys))
        XCTAssertGreaterThan(a.values.reduce(0) { $0 + $1.count }, 500)
        for (path, table) in a { XCTAssertEqual(table, b[path], path) }
    }
}
