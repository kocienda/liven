import XCTest

/// The hooks run the tool only where it is the source's (`Scripts/parts-digest.sh`): the live hooks once ran a tool
/// built before the commit that taught it the user's word, so `/part nose approved` would have recorded nothing and told
/// nobody, and with the tool moved aside both let a ledger's edit through. Each script is run here as the hooks run it,
/// in a checkout whose tool is a stand-in that says it was reached, against a tool that is the source's, one that is
/// stale and one that is missing.
final class StaleToolTests: XCTestCase {
    /// This checkout's root, four folders above this file.
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path

    var root = ""
    var tool: String { "\(root)/Tools/parts/.build/release/parts" }

    override func setUpWithError() throws {
        let fm = FileManager.default
        root = fm.temporaryDirectory.appendingPathComponent("parts-stale-\(UUID().uuidString)").path
        for folder in ["Scripts", "parts", "props", "Tools/parts/Sources/PartsKit", "Tools/parts/.build/release"] {
            try fm.createDirectory(atPath: "\(root)/\(folder)", withIntermediateDirectories: true)
        }
        for script in ["parts-digest.sh", "parts-hook.sh", "parts-word.sh"] {
            try fm.copyItem(atPath: "\(Self.repo)/Scripts/\(script)", toPath: "\(root)/Scripts/\(script)")
        }
        try "let package = 1\n".write(toFile: "\(root)/Tools/parts/Package.swift", atomically: true, encoding: .utf8)
        try "let a = 1\n".write(toFile: "\(root)/Tools/parts/Sources/PartsKit/A.swift", atomically: true, encoding: .utf8)
        try "#!/bin/sh\ncat > /dev/null\necho \"tool $*\"\n".write(toFile: tool, atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool)
        try (run("Scripts/parts-digest.sh", input: "") + "\n").write(toFile: "\(tool).source", atomically: true, encoding: .utf8)
    }

    override func tearDownWithError() throws { try? FileManager.default.removeItem(atPath: root) }

    /// What a script prints, run by `sh` from the checkout's root with an event on its input.
    func run(_ script: String, input: String) throws -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["\(root)/\(script)"]
        process.currentDirectoryURL = URL(fileURLWithPath: root)
        let into = Pipe(), out = Pipe()
        process.standardInput = into
        process.standardOutput = out
        try process.run()
        into.fileHandleForWriting.write(Data(input.utf8))
        try into.fileHandleForWriting.close()
        let said = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0, script)
        return said.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func json(_ object: [String: Any]) -> String { String(decoding: try! JSONSerialization.data(withJSONObject: object), as: UTF8.self) }
    func write(_ path: String) -> String { json(["tool_name": "Write", "tool_input": ["file_path": path, "content": "x"]]) }
    func bash(_ command: String) -> String { json(["tool_name": "Bash", "tool_input": ["command": command]]) }
    func prompt(_ text: String) -> String { json(["hook_event_name": "UserPromptSubmit", "prompt": text]) }
    func hook(_ event: String) throws -> String { try run("Scripts/parts-hook.sh", input: event) }
    func word(_ event: String) throws -> String { try run("Scripts/parts-word.sh", input: event) }

    func testATheSourcesToolIsRun() throws {
        XCTAssertEqual(try hook(write("\(root)/parts/knob.ledger")), "tool hook \(root)")
        XCTAssertEqual(try word(prompt("/part knob approved")), "tool word \(root)")
    }

    func testAStaleToolIsNotRunWhereTheChainIsUsed() throws {
        try "let a = 2\n".write(toFile: "\(root)/Tools/parts/Sources/PartsKit/A.swift", atomically: true, encoding: .utf8)
        refusedWhereUsed(because: "is stale")
        // The edit that made it stale is the tool's own source, handed to the stale tool, whose rule holds it to Close.
        XCTAssertEqual(try hook(write("\(root)/Tools/parts/Sources/PartsKit/A.swift")), "tool hook \(root)")
        XCTAssertEqual(try hook(bash("swift test --package-path Tools/parts")), "tool hook \(root)")
    }

    func testAToolWithNoStampIsStale() throws {
        try FileManager.default.removeItem(atPath: "\(tool).source")
        refusedWhereUsed(because: "is stale")
    }

    func testAMissingToolIsNotPassed() throws {
        try FileManager.default.removeItem(atPath: tool)
        refusedWhereUsed(because: "is not built")
        XCTAssertTrue(try hook(write("\(root)/Tools/parts/Sources/PartsKit/A.swift")).contains("\"deny\""))
    }

    /// A call that reaches the chain is refused, saying to run `just parts`; one that does not passes with no word.
    func refusedWhereUsed(because why: String) {
        for event in [
            write("\(root)/parts/knob.ledger"), write("parts/knob.md"),
            bash("cp /tmp/x \(root)/parts/knob.ledger"), bash("cat parts/knob.md"), bash("rm ./parts/knob.ledger"),
        ] {
            let said = (try? hook(event)) ?? ""
            XCTAssertTrue(said.contains("\"deny\"") && said.contains(why) && said.contains("just parts"), "\(event) → \(said)")
        }
        for event in [write("\(root)/props/knob.toml"), bash("ls props"), bash("swift build"), json(["tool_name": "Read", "tool_input": ["file_path": "\(root)/parts/knob.md"]])] {
            XCTAssertEqual((try? hook(event)) ?? "?", "", event)
        }
        for text in ["/part knob approved", "  /part knob raw: it reads as a nose", "/part"] {
            let said = (try? word(prompt(text))) ?? ""
            XCTAssertTrue(said.contains("\"block\"") && said.contains(why) && said.contains("just parts"), "\(text) → \(said)")
        }
        for text in ["approved", "/parts knob", "draw the knob"] {
            XCTAssertEqual((try? word(prompt(text))) ?? "?", "", text)
        }
    }
}
