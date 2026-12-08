import XCTest
@testable import LivenKit

/// What a kept formula reads, as it holds it, is what a walk of the formula and every `let` and `fn` it reaches gives:
/// whether it is still and reads time, `pose`, `place` or another moment, and the moving params it reads. Held over a
/// member of many formulas over a deep block, every example, and the built-in cast alone in each manner that carries it.
final class KeptReadsTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// Every formula the scene keeps: each thing's `frame` chains and `physics` step, each clock's, and each moving
    /// param's.
    static func kept(_ scene: Scene) -> [(String, Bingo.Kept)] {
        var out: [(String, Bingo.Kept)] = []
        for a in scene.groups + scene.actors {
            for (_, chain) in a.frame { for k in chain { out.append((k.path, k)) } }
            for (_, k) in a.physics?.step ?? [:] { out.append((k.path, k)) }
            if let k = a.clock?.formula { out.append((k.path, k)) }
        }
        for (_, tracks) in scene.paramTracks {
            for (_, track) in tracks { if let k = track.formula { out.append((k.path, k)) } }
        }
        return out
    }

    /// The scene's kept formulas each hold what the walk gives; the count of those compared.
    @discardableResult
    func assertAnswersWalked(_ scene: Scene, _ label: String, file: StaticString = #filePath, line: UInt = #line) -> Int {
        let all = Self.kept(scene)
        for (path, k) in all {
            XCTAssertEqual(k.answers, k.walkedAnswers(), "\(label): \(path) `\(k.text)`", file: file, line: line)
            // A table a program was given, as a template's filled program is, is the one made afresh from it.
            if let given = k.scope.program.reaches {
                var fresh = k.scope.program
                fresh.keepReaches()
                XCTAssertEqual(given, fresh.reaches, "\(label): \(path)'s program's table", file: file, line: line)
            }
        }
        return all.count
    }

    /// The knot: three uses, one moving a param in time, one plain and three by `each`, whose formulas between them
    /// read every question the answers ask, each through the block's `let`s and `fn`s.
    func testTheKnotsAnswersAreWalked() throws {
        let scene = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Tests/LivenKitTests/Fixtures/reads/reads.liven")) as? Scene)
        let all = Self.kept(scene).map(\.1)
        // Thirteen formulas a use, five uses; and a track for each param a use moves, `lift` in four and `spin` in three.
        XCTAssertEqual(assertAnswersWalked(scene, "reads"), 5 * 13 + 4 + 3, "every use's formulas and each moving param's")
        // Each question is answered yes somewhere, so a join that drops one is seen.
        let answers = all.map { $0.walkedAnswers() }
        XCTAssertTrue(answers.contains { $0.still })
        XCTAssertTrue(answers.contains { $0.readsTime && $0.params.isEmpty })
        XCTAssertTrue(answers.contains { $0.params == ["lift"] })
        XCTAssertTrue(answers.contains { $0.params == ["spin"] })
        XCTAssertTrue(answers.contains { $0.readsPose })
        XCTAssertTrue(answers.contains { $0.readsPlace })
        XCTAssertTrue(answers.contains { $0.readsMoment })
        XCTAssertTrue(answers.contains { !$0.readsMoment && $0.readsTime })
    }

    /// A `fn` whose parameter has a `let`'s name reaches that `let` as the walk does, and the `let` calls the `fn`:
    /// a definition that reaches itself, whose table is still what each reaches in all.
    func testADefinitionThatReachesItselfIsAnsweredAsWalked() throws {
        let program = try Bingo.Program(parsing: "fn f(x) = x + 1\nlet x = f(2) + t\nlet y = pose + x")
        XCTAssertNotNil(program.reaches)
        for text in ["= f(1)", "= x", "= y", "= 3"] {
            let k = try Bingo.Kept(text: text, scope: Bingo.Scope(program: program), path: "test")
            XCTAssertEqual(k.answers, k.walkedAnswers(), text)
        }
        let f = try Bingo.Kept(text: "= f(1)", scope: Bingo.Scope(program: program), path: "test")
        XCTAssertTrue(f.readsTime)
        XCTAssertTrue(f.readsPose == false)
        XCTAssertTrue(try Bingo.Kept(text: "= y", scope: Bingo.Scope(program: program), path: "test").readsPose)
    }

    /// Whether a formula reads the clock or other things: `t` and the clocked calls are the clock, the readers of a
    /// pose are things, and a file's own `fn along` replaces the outline reader and reads neither. A file may not name
    /// a `fn` after one of the five readers, so none replaces them. Each answer is the walk's.
    func testAFormulaReadsTheClockOrThingsAsWalked() throws {
        func kept(_ text: String, _ block: String = "") throws -> Bingo.Kept {
            let k = try Bingo.Kept(text: text, scope: Bingo.Scope(program: try Bingo.Program(parsing: block)), path: "test")
            XCTAssertEqual(k.answers, k.walkedAnswers(), text)
            return k
        }
        let cases: [(text: String, block: String, clock: Bool, things: Bool)] = [
            ("= t", "", true, false),
            // `vel` no longer reads the clock: it changes only while the thing it names moves (`Scene.speedStirs`).
            ("= vel('a')", "", false, false),
            ("= stretch('a')", "", false, false),
            ("= world_vel('a')", "", true, false),
            ("= tilt('a')", "", false, true),
            ("= along('a', 0.5)", "", false, true),
            ("= p", "let p = at('a')", false, true),
            ("= along('a', 0.5)", "fn along(x, f) = f * 2", false, false),
            ("= pose + 1", "", false, false),
        ]
        for c in cases {
            let k = try kept(c.text, c.block)
            XCTAssertEqual(k.readsClock, c.clock, "\(c.text) with `\(c.block)`: the clock")
            XCTAssertEqual(k.readsThings, c.things, "\(c.text) with `\(c.block)`: things")
        }
        // A file's own `along` with no clock in its body reads time all the same, as `timed` counts it, and neither.
        XCTAssertTrue(try kept("= along('a', 0.5)", "fn along(x, f) = f * 2").readsTime)
        XCTAssertThrowsError(try Bingo.Program(parsing: "fn at(x) = 3"), "a reader's name is not a file's own")
    }

    /// Whether a formula reads later and whether it calls a reader at all, each kept once when the formula is kept,
    /// are what the walk gives: `hit`, `at_time` and an `ago` not plain and 0 or more read later, through a `let` or a
    /// `fn` too, and a file's own `fn hit` does not; and `reads()` of a formula that calls no reader is empty.
    func testAFormulaReadsLaterAndCallsReadersAsWalked() throws {
        let cases: [(text: String, block: String, later: Bool, readers: Bool)] = [
            ("= hit('a', 'b') - t", "", true, true),
            ("= y(at_time(2, at('a')))", "", true, true),
            ("= y(ago(-1, at('a')))", "", true, true),
            ("= y(ago(0.5, at('a')))", "", false, true),
            ("= y(ago(0.5, t))", "", false, false),
            ("= q", "let q = hit('a', 'b')", true, true),
            ("= g(1)", "fn g(x) = at_time(x + 1, t)", true, false),
            ("= hit(1, 2)", "fn hit(a, b) = a + b + t", false, true),
            ("= sin(t) + pose", "", false, false),
            ("= 3", "", false, false),
        ]
        for c in cases {
            let k = try Bingo.Kept(text: c.text, scope: Bingo.Scope(program: try Bingo.Program(parsing: c.block)), path: "test")
            XCTAssertEqual(k.answers, k.walkedAnswers(), "\(c.text) with `\(c.block)`")
            XCTAssertEqual(k.readsLater, c.later, "\(c.text) with `\(c.block)`: later")
            XCTAssertEqual(k.callsReaders, c.readers, "\(c.text) with `\(c.block)`: readers")
            if !k.callsReaders { XCTAssertTrue(k.reads().isEmpty, c.text) }
        }
    }

    func testEveryExamplesAnswersAreWalked() throws {
        var compared = 0
        for name in ChangeSpanTests.sweep {
            let scene = try XCTUnwrap(try loadDrawing(scene: package.appendingPathComponent("Examples").appendingPathComponent(name)) as? Scene, name)
            compared += assertAnswersWalked(scene, name)
        }
        XCTAssertGreaterThan(compared, 0)
    }

    /// The cast drawn alone keeps whatever its members keep; today they move by acts and poses, so this holds the
    /// answers of any formula a member comes to carry.
    func testTheBuiltInCastsAnswersAreWalked() throws {
        try requireCarried("neomod")
        var members = 0
        // Neomod's carried cast, and Tooled's from the preset it was retired to, drawn in its look by path.
        for (folder, look) in [(try XCTUnwrap(StyleFolder.carried.first { $0.name == "neomod" }), "neomod"), (try TooledPreset.folder, TooledPreset.name)] {
            let style = folder.name
            for name in folder.members {
                let url = try XCTUnwrap(folder.member(name))
                let scene = try loadDrawing(castMember: url, style: look)
                assertAnswersWalked(scene, "\(style)/\(name)")
                members += 1
            }
        }
        XCTAssertGreaterThan(members, 0)
    }
}
