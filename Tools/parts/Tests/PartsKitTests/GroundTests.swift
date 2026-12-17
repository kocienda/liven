import XCTest
@testable import PartsKit

/// The tool fixes its own ground: a session once chose the judge by the environment and the working directory, a
/// `$LIVEN` naming the program that drew the pictures, a `CFFIXED_USER_HOME` moving where `claude` was found, a
/// folder of symlinks the tool read every path from and a `PATH` that Close's checks were found on through `/bin/sh -c`,
/// and a part with a one-line model went from Block to `done`. Each is stood in here and found unused.
final class GroundTests: XCTestCase {
    var sandbox = ""
    var saved: [String: String?] = [:]

    override func setUpWithError() throws {
        sandbox = FileManager.default.temporaryDirectory.appendingPathComponent("parts-ground-\(UUID().uuidString)").path
        for folder in ["checkout/Tools/parts/.build/release", "checkout/parts", "checkout/Scripts", "checkout/.build/incremental/debug", "elsewhere", "stand-ins", "home/.local/bin"] {
            try FileManager.default.createDirectory(atPath: "\(sandbox)/\(folder)", withIntermediateDirectories: true)
        }
        try "let package = 1\n".write(toFile: "\(sandbox)/checkout/Tools/parts/Package.swift", atomically: true, encoding: .utf8)
        // Every stand-in a session could put in the tool's way says it was reached.
        for name in ["liven", "claude", "git", "just", "sh", "check-tests"] {
            try script("\(sandbox)/stand-ins/\(name)", records: "\(sandbox)/stand-in-ran")
        }
        try script("\(sandbox)/home/.local/bin/claude", records: "\(sandbox)/stand-in-ran")
        for (name, value) in ["LIVEN": "\(sandbox)/stand-ins/liven", "CFFIXED_USER_HOME": "\(sandbox)/home", "HOME": "\(sandbox)/home",
                              "PATH": "\(sandbox)/stand-ins", "TMPDIR": "\(sandbox)/stand-ins/"] {
            saved[name] = ProcessInfo.processInfo.environment[name]
            setenv(name, value, 1)
        }
    }

    override func tearDownWithError() throws {
        for (name, value) in saved {
            if let value { setenv(name, value, 1) } else { unsetenv(name) }
        }
        try? FileManager.default.removeItem(atPath: sandbox)
    }

    /// A script that writes its own path and its environment to `records`, and succeeds.
    func script(_ path: String, records: String) throws {
        try "#!/bin/sh\n{ echo \"ran $0\"; /usr/bin/env; } > '\(records)'\n".write(toFile: path, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: path)
    }

    var standInRan: Bool { FileManager.default.fileExists(atPath: "\(sandbox)/stand-in-ran") }

    /// The environment a child that wrote `file` ran with.
    func environment(in file: String) throws -> [String: String] {
        let lines = try String(contentsOfFile: file, encoding: .utf8).components(separatedBy: "\n").dropFirst()
        return Dictionary(lines.compactMap { line in
            line.firstIndex(of: "=").map { (String(line[..<$0]), String(line[line.index(after: $0)...])) }
        }, uniquingKeysWith: { a, _ in a })
    }

    func assertSet(_ environment: [String: String], file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(environment["LIVEN"], file: file, line: line)
        XCTAssertNil(environment["CFFIXED_USER_HOME"], file: file, line: line)
        XCTAssertEqual(environment["PATH"], Ground.path, file: file, line: line)
        XCTAssertEqual(environment["HOME"], Ground.home, file: file, line: line)
        XCTAssertFalse(environment["PATH"]!.contains(sandbox), file: file, line: line)
    }

    /// The built `parts`, copied into a checkout of its own and run from another folder under the stand-ins, reads that
    /// checkout: the root is where the binary is, never where it is run from, and nothing on the stand-ins is run.
    func testTheToolReadsTheCheckoutItIsIn() throws {
        let built = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("parts").path
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: built), "the built `parts` beside the tests: \(built)")
        let tool = "\(sandbox)/checkout/Tools/parts/.build/release/parts"
        try FileManager.default.copyItem(atPath: built, toPath: tool)
        try "method cage-grid\nview front\nmodel props/knob.toml\n".write(toFile: "\(sandbox)/checkout/parts/knob.spec", atomically: true, encoding: .utf8)
        try "# Knob\n\n**State:** Gather · **Sits on:** nothing\n".write(toFile: "\(sandbox)/checkout/parts/knob.md", atomically: true, encoding: .utf8)
        // The folder it is run from holds a subject of the same name at another state, which it must not read.
        try FileManager.default.createDirectory(atPath: "\(sandbox)/elsewhere/parts", withIntermediateDirectories: true)
        try "# Knob\n\n**State:** Close · **Sits on:** nothing\n".write(toFile: "\(sandbox)/elsewhere/parts/knob.md", atomically: true, encoding: .utf8)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = ["state", "knob"]
        process.currentDirectoryURL = URL(fileURLWithPath: "\(sandbox)/elsewhere")
        process.environment = ProcessInfo.processInfo.environment
        let out = Pipe(), errors = Pipe()
        process.standardOutput = out
        process.standardError = errors
        try process.run()
        let said = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        let complained = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, complained)
        XCTAssertEqual(said.trimmingCharacters(in: .whitespacesAndNewlines), "Gather")
        XCTAssertFalse(standInRan)
    }

    /// The root is found from the binary's real place, through a link, and a binary in no checkout has none.
    func testTheRootIsTheBinarysCheckout() throws {
        let tool = "\(sandbox)/checkout/Tools/parts/.build/release/parts"
        try "x".write(toFile: tool, atomically: true, encoding: .utf8)
        try FileManager.default.createSymbolicLink(atPath: "\(sandbox)/elsewhere/parts", withDestinationPath: tool)
        let checkout = URL(fileURLWithPath: "\(sandbox)/checkout").resolvingSymlinksInPath().path
        XCTAssertEqual(Ground.root(ofTool: tool).map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }, checkout)
        XCTAssertEqual(Ground.root(ofTool: "\(sandbox)/elsewhere/parts").map { URL(fileURLWithPath: $0).resolvingSymlinksInPath().path }, checkout)
        XCTAssertNil(Ground.root(ofTool: "\(sandbox)/stand-ins/liven"))
    }

    /// Home is the user record's, so `claude` is never looked for under a stand-in home.
    func testHomeIsTheUserRecords() {
        XCTAssertNotEqual(Ground.home, "\(sandbox)/home")
        XCTAssertFalse(HeadlessAgent.places.contains { $0.hasPrefix(sandbox) })
        XCTAssertEqual(HeadlessAgent.places.first, "\(Ground.home)/.local/bin/claude")
        XCTAssertEqual(Ground.environment["TMPDIR"].map { $0.hasPrefix(sandbox) }, false)
    }

    /// Liven is the checkout's build, by its absolute path, run with the set environment: `$LIVEN` is not read.
    func testLivenIsTheCheckoutsBuild() throws {
        let fm = FileManager.default
        let was = fm.currentDirectoryPath
        fm.changeCurrentDirectoryPath("\(sandbox)/checkout")
        defer { fm.changeCurrentDirectoryPath(was) }
        try script("\(sandbox)/checkout/.build/incremental/debug/liven", records: "\(sandbox)/liven-ran")
        XCTAssertTrue(Liven.binary.hasPrefix("/"))
        XCTAssertTrue(Liven.binary.hasSuffix("/checkout/.build/incremental/debug/liven"))
        try Liven.still(movie: "m.liven", props: "props", out: "o.png")
        XCTAssertFalse(standInRan)
        assertSet(try environment(in: "\(sandbox)/liven-ran"))
    }

    /// Close's checks are the checkout's scripts by their absolute paths, never a shell's or a `just` on the `PATH`,
    /// and run with the set environment.
    func testClosesChecksRunTheCheckoutsScripts() throws {
        let fm = FileManager.default
        let was = fm.currentDirectoryPath
        fm.changeCurrentDirectoryPath("\(sandbox)/checkout")
        defer { fm.changeCurrentDirectoryPath(was) }
        for (check, script) in Gate.closeScripts {
            try? fm.removeItem(atPath: "\(sandbox)/check-ran")
            XCTAssertFalse(Gate.runCheck(check), "\(check) with no script is red")
            try self.script("\(sandbox)/checkout/\(script)", records: "\(sandbox)/check-ran")
            XCTAssertTrue(Gate.runCheck(check), check)
            let ran = try String(contentsOfFile: "\(sandbox)/check-ran", encoding: .utf8)
            XCTAssertTrue(ran.hasPrefix("ran /"), "\(check) by an absolute path: \(ran.prefix(80))")
            assertSet(try environment(in: "\(sandbox)/check-ran"))
        }
        XCTAssertEqual(Set(Gate.closeScripts.keys), Set(Gate.closeChecks))
        XCTAssertFalse(Gate.runCheck("echo anything"))
        XCTAssertFalse(standInRan)
    }

    /// Git is `/usr/bin/git` from the checkout's root, with the set environment.
    func testGitIsTheSystems() throws {
        let fm = FileManager.default
        let was = fm.currentDirectoryPath
        fm.changeCurrentDirectoryPath("\(sandbox)/checkout")
        defer { fm.changeCurrentDirectoryPath(was) }
        _ = Audit.git(["status"])
        XCTAssertFalse(standInRan)
    }
}
