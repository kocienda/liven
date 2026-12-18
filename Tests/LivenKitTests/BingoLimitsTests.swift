import Darwin
import Foundation
import XCTest
@testable import LivenKit

/// Bingo's runtime under big work: a formula of any size ends with its value or with a refusal in words, never with a
/// crash and never with a hang. Each probe runs the built `liven bingo --eval` as a child process, so a formula that
/// kills its process is a red test here and not a dead shard, and each is held to a bound of the child's processor time
/// (and, for a list, its peak memory) read from `wait4`, never the wall clock.
///
/// The formula `liven bingo --eval` is given with no movie is worked out in a bare scope, which is not marked flat, so
/// each probe here runs on the tree walk.
final class BingoLimitsTests: XCTestCase {
    /// How a child ended: its exit status or the signal that killed it, what it printed, and what it spent.
    struct Run {
        var status: Int32?
        var signal: Int32?
        var text: String
        var cpuSeconds: Double
        var peakBytes: Int

        var said: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
        var ending: String { signal.map { "killed by signal \($0)" } ?? "exit \(status ?? -1)" }
    }

    /// The built `liven`, beside the tests.
    func tool() throws -> URL {
        let tool = Bundle(for: BingoLimitsTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        guard FileManager.default.isExecutableFile(atPath: tool.path) else {
            throw XCTSkip("no liven command is built beside the tests at \(tool.path)")
        }
        return tool
    }

    /// `liven bingo --eval <formula>` run to its end. The formula is handed in a file's place by its text alone, so a
    /// formula of any length passes; what it prints is read off a file, so a child that writes much never blocks.
    func eval(_ formula: String) throws -> Run {
        let tool = try tool()
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("bingo-limits-\(UUID().uuidString).txt")
        FileManager.default.createFile(atPath: out.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: out) }

        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 1, out.path, O_WRONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, 1, 2)
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)

        let arguments = [tool.path, "bingo", "--eval", formula]
        var environment = ProcessInfo.processInfo.environment
        environment["LIVEN_DISK_CACHE"] = "off"
        let env = environment.map { "\($0.key)=\($0.value)" }
        func cStrings(_ strings: [String]) -> [UnsafeMutablePointer<CChar>?] { strings.map { strdup($0) } + [nil] }
        var argv = cStrings(arguments), envp = cStrings(env)
        defer { (argv + envp).forEach { free($0) } }

        var pid = pid_t()
        let spawned = posix_spawn(&pid, tool.path, &actions, nil, &argv, &envp)
        guard spawned == 0 else { throw XCTSkip("could not start liven: \(String(cString: strerror(spawned)))") }
        var status: Int32 = 0
        var usage = rusage()
        while wait4(pid, &status, 0, &usage) < 0 && errno == EINTR {}

        let text = (try? String(contentsOf: out, encoding: .utf8)) ?? ""
        let cpu = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1e6
            + Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1e6
        // `ru_maxrss` is in bytes on macOS.
        let exited = status & 0x7f == 0
        return Run(status: exited ? (status >> 8) & 0xff : nil, signal: exited ? nil : status & 0x7f,
                   text: text, cpuSeconds: cpu, peakBytes: Int(usage.ru_maxrss))
    }

    /// The run ended in a value or a refusal in words, and was not killed.
    func assertEnded(_ run: Run, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(run.signal, "\(what) ended \(run.ending), not in a value or a refusal: \(run.said.prefix(400))", file: file, line: line)
    }

    /// A chain of one operator 30,000 terms long, as a generator writes one, is worked out.
    func testALongChainOfOneOperatorIsWorkedOut() throws {
        let run = try eval("= " + Array(repeating: "1", count: 30_000).joined(separator: " + "))
        assertEnded(run, "a 30,000-term sum")
        XCTAssertEqual(run.status, 0, run.said.prefix(400).description)
        XCTAssertEqual(run.said, "30000")
        XCTAssertLessThan(run.cpuSeconds, 5, "a 30,000-term sum took \(run.cpuSeconds) s of processor time")
    }

    /// A chain of every operator at one precedence, and a written list's items, are worked out as long chains too.
    func testLongChainsOfProductsAndListItemsAreWorkedOut() throws {
        let product = try eval("= 2" + String(repeating: " * 1", count: 20_000) + String(repeating: " / 1", count: 10_000))
        assertEnded(product, "a 30,000-term product")
        XCTAssertEqual(product.said, "2")
        let difference = try eval("= 30000" + String(repeating: " - 1", count: 30_000))
        assertEnded(difference, "a 30,000-term difference")
        XCTAssertEqual(difference.said, "0")
        let items = try eval("= [" + (0 ..< 30_000).map(String.init).joined(separator: ", ") + "][29999]")
        assertEnded(items, "a list written with 30,000 items")
        XCTAssertEqual(items.said, "29999")
    }

    /// Parentheses nested 20,000 deep end in their value or in a refusal that says they are nested too deep, with no
    /// crash: the refusal is said where the stack runs short, by no count chosen in code.
    func testDeepNestingEndsInAValueOrARefusal() throws {
        let run = try eval("= " + String(repeating: "(", count: 20_000) + "1" + String(repeating: ")", count: 20_000))
        assertEnded(run, "parentheses 20,000 deep")
        if run.status == 0 {
            XCTAssertEqual(run.said, "1")
        } else {
            XCTAssertTrue(run.said.contains("nested too deep"), "refused, but not in words that say why: \(run.said.prefix(400))")
        }
    }

    /// Formulas 20,000 deep of every shape that nests, each of which costs the parser, the reading of names, the tree
    /// walk and a tree's release a different stack a level: each ends in its value or in a refusal that says it is
    /// nested too deep.
    static let deepShapes: [(name: String, formula: String, value: String)] = [
        ("a minus sign", "= " + String(repeating: "-", count: 20_000) + "1", "1"),
        ("an if", "= " + String(repeating: "if 1 then ", count: 20_000) + "1" + String(repeating: " else 0", count: 20_000), "1"),
        ("a call", "= " + String(repeating: "abs(", count: 20_000) + "1" + String(repeating: ")", count: 20_000), "1"),
        ("a part by place", "= " + String(repeating: "[", count: 20_000) + "1" + String(repeating: ", 2][0]", count: 20_000), "1"),
        ("a comparison", "= " + String(repeating: "(1 < ", count: 20_000) + "1" + String(repeating: ")", count: 20_000), "0"),
    ]

    func testEveryShapeOfDeepNestingEndsInAValueOrARefusal() throws {
        for shape in Self.deepShapes {
            let run = try eval(shape.formula)
            assertEnded(run, "\(shape.name) 20,000 deep")
            if run.status == 0 {
                XCTAssertEqual(run.said, shape.value, "\(shape.name) 20,000 deep")
            } else {
                XCTAssertTrue(run.said.contains("nested too deep"), "\(shape.name) refused, but not in words that say why: \(run.said.prefix(400))")
            }
        }
    }

    /// The same formulas in a movie's `bingo` block end the load in a drawing or a refusal in words, read on the
    /// load's own thread of eight megabytes, which a load asked for from a thread of half a megabyte runs on, and
    /// worked out there and on the small thread by `Bingo.evaluate` with no load around it.
    func testDeepNestingInAMovieEndsInADrawingOrARefusal() throws {
        let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        let url = package.appendingPathComponent("Examples/hello.toml")
        func onSmallThread(_ body: @escaping () -> Void) {
            let done = DispatchSemaphore(value: 0)
            let thread = Thread { body(); done.signal() }
            thread.stackSize = 512 << 10
            thread.start()
            done.wait()
        }
        for shape in Self.deepShapes {
            let deep = String(shape.formula.dropFirst(2))
            let movie = "size = [400, 300]\nend = 1\nbingo = \"\"\"\nlet deep = \(deep)\n\"\"\"\n\n[[shape]]\nkind = \"disc\"\nfill = \"ink\"\nat = [200, 150]\nradius = \"= 10 + deep\"\n"
            var loaded: Result<Drawing, Error>?
            onSmallThread { loaded = Result { try loadDrawing(text: movie, at: url) } }
            if case .failure(let error) = loaded {
                XCTAssertTrue("\(error)".contains("nested too deep"), "\(shape.name) refused in a movie, but not in words that say why: \("\(error)".prefix(400))")
            }
            var worked: Result<Bingo.Value, Error>?
            onSmallThread { worked = Result { try Bingo.evaluate(shape.formula, in: Bingo.Scope()) } }
            if case .failure(let error) = worked {
                XCTAssertTrue("\(error)".contains("nested too deep"), "\(shape.name) refused on a small thread, but not in words that say why: \("\(error)".prefix(400))")
            }
        }
    }

    /// A `sum` of a hundred million turns ends, and runs at a rate an arithmetic body should.
    func testAHundredMillionTurnSumIsQuick() throws {
        let run = try eval("= sum(k, 100000000, sin(k))")
        assertEnded(run, "a sum of 1e8 turns")
        XCTAssertEqual(run.status, 0, run.said.prefix(400).description)
        XCTAssertNotNil(Double(run.said), "not a number: \(run.said.prefix(400))")
        // 15 ns a turn is 1.5 s; the bound stands three times over it.
        XCTAssertLessThan(run.cpuSeconds, 4.5, "a sum of 1e8 turns took \(run.cpuSeconds) s of processor time")
    }

    /// A list of ten million numbers is made and read, holding about a number's bytes an item.
    func testAListOfTenMillionNumbersIsHeldLean() throws {
        let bare = try eval("= 1")
        let run = try eval("= list(k, 10000000, k)[9999999]")
        assertEnded(run, "a list of ten million numbers")
        XCTAssertEqual(run.status, 0, run.said.prefix(400).description)
        XCTAssertEqual(run.said, "9999999")
        let perItem = Double(run.peakBytes - bare.peakBytes) / 1e7
        XCTAssertLessThan(perItem, 16, "a list of ten million numbers held \(perItem) bytes an item at its peak")
        XCTAssertLessThan(run.cpuSeconds, 5, "a list of ten million numbers took \(run.cpuSeconds) s of processor time")
    }

    func testAListOfPointsIsHeldLean() throws {
        let bare = try eval("= 1")
        let run = try eval("= list(k, 4000000, [k, 2 * k])[3999999]")
        assertEnded(run, "a list of four million points")
        XCTAssertEqual(run.status, 0, run.said.prefix(400).description)
        XCTAssertEqual(run.said, "[3999999, 7999998]")
        let perItem = Double(run.peakBytes - bare.peakBytes) / 4e6
        XCTAssertLessThan(perItem, 24, "a list of four million points held \(perItem) bytes an item at its peak")
    }

    func testAListPastHalfTheMemoryIsRefusedInWords() throws {
        // A count whose numbers would fit under half the memory but whose words, a whole value an item, would not:
        // refused at the first item, which says how wide the list's items are.
        let wide = ProcessInfo.processInfo.physicalMemory / 20
        for formula in ["= list(k, 1e15, k)[0]", "= list(k, \(wide), 'a')[0]"] {
            let run = try eval(formula)
            assertEnded(run, formula)
            XCTAssertNotEqual(run.status, 0, "\(formula) was worked out rather than refused")
            XCTAssertTrue(run.said.contains("a list this Mac can hold"), "\(formula) said \(run.said.prefix(400))")
            XCTAssertTrue(run.said.contains("past half its memory"), "\(formula) said \(run.said.prefix(400))")
            XCTAssertLessThan(run.cpuSeconds, 1, "\(formula) took \(run.cpuSeconds) s before it was refused")
        }
    }

    /// A kept `fn`'s answers are held to a budget in bytes, not a count: past the old 200,000 every answer is still
    /// kept and answered from what is kept.
    func testKeepingPastTheOldCountStillAnswers() {
        let answers = KeptToken.Answers()
        let f = Bingo.Symbol("f")
        for k in 0..<250_000 { answers.keep(.number(Double(k) * 2), for: .init(fn: f, numbers: [Double(k)])) }
        XCTAssertEqual(answers.count, 250_000)
        XCTAssertEqual(answers.answer(.init(fn: f, numbers: [249_999])), .number(499_998))
        XCTAssertEqual(answers.answer(.init(fn: f, numbers: [0])), .number(0))
    }

    /// Past its budget the table drops the least recently used answers, down to three quarters of it, and keeps on
    /// keeping: an answer read lately stays, one neither kept nor read lately goes.
    func testPastItsBudgetTheLeastRecentlyUsedGo() {
        let f = Bingo.Symbol("f")
        func call(_ k: Int) -> KeptToken.Call { .init(fn: f, numbers: [Double(k)]) }
        let each = KeptToken.Answers.bytes(of: call(0), .number(0))
        let answers = KeptToken.Answers(budget: each * 100)
        for k in 0..<100 { answers.keep(.number(Double(k)), for: call(k)) }
        XCTAssertEqual(answers.count, 100, "at the budget nothing is dropped")
        XCTAssertEqual(answers.answer(call(0)), .number(0), "the first, read now, is the most recently used")
        answers.keep(.number(100), for: call(100))
        XCTAssertLessThanOrEqual(answers.bytes, each * 75)
        XCTAssertEqual(answers.count, 75)
        XCTAssertEqual(answers.answer(call(0)), .number(0), "an answer read lately is kept")
        XCTAssertEqual(answers.answer(call(100)), .number(100), "the newest is kept")
        XCTAssertNil(answers.answer(call(1)), "the least recently used went first")
        XCTAssertNil(answers.answer(call(26)))
        XCTAssertEqual(answers.answer(call(27)), .number(27))
        answers.keep(.number(1), for: call(1))
        XCTAssertEqual(answers.answer(call(1)), .number(1), "a dropped answer is kept again when it is worked out again")
    }

    /// A tree far deeper than a small thread's stack, let go of there, is let go of whole: where that thread's stack
    /// runs low its release hands what is left to `Expression.releases`, which goes on a level of stack at a time,
    /// with no crash and nothing left held.
    func testADeepTreeLetGoOfOnASmallThreadIsReleasedWhole() {
        weak var leaf: Bingo.Expression?
        var root: Bingo.Expression? = {
            let first = Bingo.Expression(.number(1), at: 0)
            leaf = first
            var e = first
            for _ in 0..<200_000 { e = Bingo.Expression(.negate(e), at: 0) }
            return e
        }()
        XCTAssertNotNil(leaf, "the tree holds its leaf until it is let go of")
        let done = DispatchSemaphore(value: 0)
        let thread = Thread { root = nil; done.signal() }
        thread.stackSize = 512 << 10
        thread.start()
        done.wait()
        XCTAssertNil(root)
        // Each wave of the queue lets go of what the one before it handed on, so each `sync` reaches a level further.
        var waves = 0
        while leaf != nil, waves < 100_000 {
            Bingo.Expression.releases.sync {}
            waves += 1
        }
        XCTAssertNil(leaf, "a tree 200,000 deep was not let go of whole after \(waves) waves of the release queue")
    }
}
