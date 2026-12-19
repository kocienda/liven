import XCTest
@testable import LivenKit

/// A use's kept `let`s are worked out in waves across the cores (`Program.keptWaves`, `Scope.keptTable`): each `let`
/// one wave past the kept `let`s before it that it reaches, and the table the waves make is the one one thread makes,
/// on a small block and on the individual, loaded with one worker and with many as `LoadSplitTests` loads.
final class KeptWavesTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static let block = """
    let a = 1 + 2
    let b = a * 3
    let c = sin(4)
    let d = b + c
    let e = 5
    fn twice(k) = k * 2
    let f = twice(d) + e
    """

    func testEachLetStandsPastWhatItReaches() throws {
        let program = try Bingo.Program(parsing: Self.block)
        let names = program.keepable(beats: [], frame: true)
        XCTAssertEqual(Set(names), ["a", "b", "c", "d", "e", "f"])
        XCTAssertEqual(program.keptWaves(names), [["a", "c", "e"], ["b"], ["d"], ["f"]])
        XCTAssertNil(program.keptWaves(["a", "b"]), "one `let` a wave gains nothing")
    }

    func testTheWavesMakeOneThreadsTable() throws {
        let scope = Bingo.Scope(program: try Bingo.Program(parsing: Self.block), beats: [:], frame: (1920, 1080))
        let one = scope.keptTable(workers: 1), many = scope.keptTable(workers: 8)
        XCTAssertEqual(one.count, 6)
        XCTAssertEqual(one.mapValues { "\($0)" }, many.mapValues { "\($0)" })
    }

    /// The individual's uses, loaded with one worker and with eight: every kept table the same.
    func testTheIndividualOnManyWorkersIsTheIndividualOnOne() throws {
        let scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-kept-waves-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: scratch) }
        let url = scratch.appendingPathComponent("individuals.liven")
        try KeptSharingTests.individuals(package: package).write(to: url, atomically: true, encoding: .utf8)
        let one = try XCTUnwrap(try Cores.splitting(workers: 1) { try loadDrawing(scene: url) } as? Scene)
        let many = try XCTUnwrap(try Cores.splitting(workers: 8, ignoringFloors: true) { try loadDrawing(scene: url) } as? Scene)
        XCTAssertEqual(one.env.keptWorkers, 1)
        XCTAssertEqual(many.env.keptWorkers, 8)
        let a = KeptSharingTests.tables(one), b = KeptSharingTests.tables(many)
        XCTAssertEqual(Set(a.keys), Set(b.keys))
        XCTAssertGreaterThan(a.values.reduce(0) { $0 + $1.count }, 0)
        for (path, table) in a { XCTAssertEqual(table, b[path], path) }
    }
}
