import Darwin
import Foundation
import XCTest
@testable import LivenKit

/// A load can be stopped: a formula of ten billion turns, on the tree, as a flat program or as a `fn` on bare numbers,
/// ends promptly once another thread stops the load it works for, a movie's load throws `LoadStopped` and never a
/// drawing, a load with no stop runs as before, and the command ends on an interrupt. Each cost is bounded by processor
/// time (`cpuSeconds`): unstopped, every one of these would take minutes.
final class LoadStopTests: XCTestCase {
    /// Ten billion turns: about eighteen minutes on the tree, so a run that ends in seconds was stopped.
    static let huge = "1e10"

    /// `body` under a stop that another thread sets once `body` has had a twentieth of a second to start: what it
    /// threw, and the processor time the process spent meanwhile.
    func stopped<T>(_ body: @escaping () throws -> T) -> (error: Error?, seconds: Double) {
        let stop = LoadStop()
        let stopper = Thread {
            usleep(50_000)
            stop.stop()
        }
        stopper.start()
        let (error, seconds) = cpuSeconds { () -> Error? in
            do {
                _ = try LoadStop.during(stop) { try body() }
                return nil
            } catch {
                return error
            }
        }
        return (error, seconds)
    }

    func assertStopped(_ run: (error: Error?, seconds: Double), _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(run.error is LoadStopped, "\(what) ended with \(run.error.map { "\($0)" } ?? "a value"), not stopped", file: file, line: line)
        XCTAssertLessThan(run.seconds, 3, "\(what) took \(run.seconds) s of processor time to stop", file: file, line: line)
    }

    func testASumOnTheTreeStops() {
        assertStopped(stopped { try Bingo.evaluate("= sum(k, \(Self.huge), sin(k))", in: Bingo.Scope()) }, "a sum on the tree")
        // A list past half the Mac's memory is refused before it starts, so this one is as long as fits in an eighth
        // of it: far longer than a stop takes to arrive.
        let long = ProcessInfo.processInfo.physicalMemory / 64
        assertStopped(stopped { try Bingo.evaluate("= list(k, \(long), k)[3]", in: Bingo.Scope()) }, "a list on the tree")
    }

    /// A flat scope: a formula's loop as a flat program, and a `fn`'s as a bare one, each of which yields to the tree on
    /// a stop, which throws it.
    func testASumInBothCompiledFormsStops() throws {
        func scope() throws -> Bingo.Scope {
            var scope = Bingo.Scope(program: try Bingo.Program(parsing: "fn big(c) = sum(k, c, sin(k))"), frame: (400, 200))
            scope.flat = true
            return scope.keepingLets(flat: true)
        }
        let flat = try scope()
        assertStopped(stopped { try BingoCompiling.forced { try Bingo.evaluate("= sum(k, \(Self.huge), sin(k) * 2)", in: flat) } }, "a flat program's sum")
        assertStopped(stopped { try BingoCompiling.forced { try Bingo.evaluate("= big(\(Self.huge))", in: flat) } }, "a bare fn's sum")
    }

    /// A movie whose `let` and whose shape each loop ten billion times, stopped as it loads: the load throws
    /// `LoadStopped`, whatever the readers on the way made of the stop, and the same load with no stop is untouched.
    func testAMovieLoadIsStopped() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Examples/hello.toml")
        func movie(_ count: String) -> String {
            "size = [400, 300]\nend = 1\nbingo = \"\"\"\nlet big = sum(k, \(count), sin(k)) * 0\n\"\"\"\n\n[[shape]]\nkind = \"rect\"\ncolor = \"ink\"\nat = [200, 150]\nsize = \"= [10 + big + sum(k, \(count), 0), 10]\"\n"
        }
        assertStopped(stopped { try loadDrawing(text: movie(Self.huge), at: url) }, "a movie's load")
        // A stop handed to the load itself, set from another thread.
        let stop = LoadStop()
        let stopper = Thread {
            usleep(50_000)
            stop.stop()
        }
        stopper.start()
        let handed = cpuSeconds { Result { try loadDrawing(text: movie(Self.huge), at: url, stop: stop) } }
        XCTAssertThrowsError(try handed.value.get()) { XCTAssertTrue($0 is LoadStopped, "\($0)") }
        XCTAssertLessThan(handed.seconds, 3)
        // A stop never set changes nothing.
        XCTAssertNoThrow(try loadDrawing(text: movie("1000"), at: url, stop: LoadStop()))
        XCTAssertNoThrow(try loadDrawing(text: movie("1000"), at: url))
    }

    /// The stop reaches a load's workers: a split started under it carries it to every thread.
    func testTheStopReachesEveryWorker() {
        let stop = LoadStop()
        let seen = LoadStop.during(stop) { Cores.each(8, workers: 4) { _ in LoadStop.current === stop } }
        XCTAssertEqual(seen, Array(repeating: true, count: 8))
        XCTAssertNil(LoadStop.current)
        XCTAssertEqual(Cores.each(4, workers: 4) { _ in LoadStop.current == nil }, Array(repeating: true, count: 4))
    }

    /// `liven bingo --eval` of ten billion turns, interrupted, ends at once with exit 130 and says so.
    func testTheCommandStopsOnAnInterrupt() throws {
        let tool = Bundle(for: LoadStopTests.self).bundleURL.deletingLastPathComponent().appendingPathComponent("liven")
        guard FileManager.default.isExecutableFile(atPath: tool.path) else { throw XCTSkip("no liven command is built beside the tests at \(tool.path)") }
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("load-stop-\(UUID().uuidString).txt")
        FileManager.default.createFile(atPath: out.path, contents: nil)
        defer { try? FileManager.default.removeItem(at: out) }
        var actions: posix_spawn_file_actions_t?
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        posix_spawn_file_actions_addopen(&actions, 1, out.path, O_WRONLY, 0)
        posix_spawn_file_actions_adddup2(&actions, 1, 2)
        posix_spawn_file_actions_addopen(&actions, 0, "/dev/null", O_RDONLY, 0)
        let arguments = [tool.path, "bingo", "--eval", "sum(k, \(Self.huge), sin(k))"]
        var environment = ProcessInfo.processInfo.environment
        environment["LIVEN_DISK_CACHE"] = "off"
        func cStrings(_ strings: [String]) -> [UnsafeMutablePointer<CChar>?] { strings.map { strdup($0) } + [nil] }
        var argv = cStrings(arguments), envp = cStrings(environment.map { "\($0.key)=\($0.value)" })
        defer { (argv + envp).forEach { free($0) } }
        var pid = pid_t()
        let spawned = posix_spawn(&pid, tool.path, &actions, nil, &argv, &envp)
        guard spawned == 0 else { throw XCTSkip("could not start liven: \(String(cString: strerror(spawned)))") }
        // Half a second for the command to start and reach its loop, then the interrupt.
        usleep(500_000)
        kill(pid, SIGINT)
        var status: Int32 = 0
        var usage = rusage()
        while wait4(pid, &status, 0, &usage) < 0 && errno == EINTR {}
        let cpu = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1e6 + Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1e6
        let said = (try? String(contentsOf: out, encoding: .utf8)) ?? ""
        XCTAssertEqual(status & 0x7f, 0, "killed by signal \(status & 0x7f): \(said)")
        XCTAssertEqual((status >> 8) & 0xff, 130, said)
        XCTAssertTrue(said.contains("interrupted"), said)
        XCTAssertLessThan(cpu, 5, "the interrupted command spent \(cpu) s of processor time")
    }
}
