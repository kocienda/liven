import XCTest

/// No command writes a state, a look or a word from a file. `carry` once did: it took a made-up part to `done` from a
/// template baton and an empty file, and wrote a raw word and a cold look from a typed file, so it is gone, and these
/// hold that nothing takes its place.
final class LedgerWritersTests: XCTestCase {
    static let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent()

    func testTheToolHasNoCarry() throws {
        let tool = Bundle(for: Self.self).bundleURL.deletingLastPathComponent().appendingPathComponent("parts")
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: tool.path), "no built tool at \(tool.path)")
        let process = Process()
        process.executableURL = tool
        process.arguments = ["carry", "knob", "looks.txt"]
        let said = Pipe()
        process.standardError = said
        process.standardOutput = said
        try process.run()
        let text = String(decoding: said.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 1)
        XCTAssertTrue(text.contains("no command `carry`"), text)
    }

    /// Every function in the tool's source that appends to a ledger, each found by its text: none reads text from a
    /// file it is handed, a path that arrives as a value or its input, so what it writes is what it observed or what the
    /// user's own prompt said, never what a file was made to say. A fixed file the tool keeps, as the lock
    /// `scratch/building.txt`, is named by a literal and is not counted.
    func testNoLedgerWriteIsFedFromAFile() throws {
        let sources = Self.package.appendingPathComponent("Sources")
        let files = try FileManager.default.subpathsOfDirectory(atPath: sources.path).filter { $0.hasSuffix(".swift") }
        var writers: [String] = []
        for file in files {
            let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
            for chunk in Self.functions(text) where chunk.body.contains("ledger.append(") {
                writers.append("\(file) \(chunk.name)")
                for reading in [#"String\(contentsOf(File)?:\s*[^"\s]"#, "readDataToEndOfFile", #"readLine\("#] {
                    XCTAssertNil(chunk.body.range(of: reading, options: .regularExpression), "\(file) \(chunk.name) writes the ledger and reads `\(reading)`")
                }
            }
        }
        XCTAssertFalse(writers.isEmpty, "no ledger writer found; the search is wrong")
        XCTAssertFalse(writers.contains { $0.lowercased().contains("carry") }, "\(writers)")
    }

    /// A source's functions, each from its `func` line to the next one's.
    static func functions(_ text: String) -> [(name: String, body: String)] {
        var out: [(name: String, body: String)] = []
        var name: String?, body = ""
        for line in text.components(separatedBy: "\n") {
            if let range = line.range(of: #"\bfunc\s+[A-Za-z_][A-Za-z0-9_]*"#, options: .regularExpression) {
                if let name { out.append((name, body)) }
                name = String(line[range].dropFirst(4)).trimmingCharacters(in: .whitespaces)
                body = ""
            }
            body += line + "\n"
        }
        if let name { out.append((name, body)) }
        return out
    }
}
