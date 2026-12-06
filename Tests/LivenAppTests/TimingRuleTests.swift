import Foundation
import XCTest

/// No test bounds a cost by the wall clock. `./check-tests` runs a test process per performance core, so a test's
/// wall time depends on what the other shards are doing, and a bound on it fails on a busy Mac with nothing wrong
/// (`ScriptChangeTests.testALongRewriteKeepsItsShotsAndHeardTimes` took 12 s alone and 75 s in a loaded run). A cost
/// is bounded by `cpuSeconds`, the process's processor time, which each test target carries in `CPUTime.swift`.
final class TimingRuleTests: XCTestCase {
    private static let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

    func testNoTestBoundsTheWallClock() throws {
        let forbidden = ["Date().timeIntervalSince(", ".timeIntervalSinceNow", "ContinuousClock()", "DispatchTime.now().uptimeNanoseconds",
                         "CFAbsoluteTimeGetCurrent()", "mach_absolute_time()"]
        let walker = try XCTUnwrap(FileManager.default.enumerator(at: Self.tests, includingPropertiesForKeys: nil))
        var found: [String] = []
        for case let file as URL in walker where file.pathExtension == "swift" && file.lastPathComponent != "TimingRuleTests.swift" {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: "\n")
            for (n, line) in lines.enumerated() where forbidden.contains(where: line.contains) {
                found.append("\(file.path.replacingOccurrences(of: Self.tests.path + "/", with: "")):\(n + 1): \(line.trimmingCharacters(in: .whitespaces))")
            }
        }
        XCTAssertEqual(found, [], "a test measures cost with cpuSeconds, never the wall clock:\n" + found.joined(separator: "\n"))
    }
}
