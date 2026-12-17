import Foundation

/// A fresh agent's reading of its pictures: what it answered, and what the tool saw it do.
public struct AgentReply: Equatable {
    /// Its answer, whole.
    public var text: String
    /// Whether it read every picture it was handed, seen in its own stream of tool calls.
    public var readPictures: Bool
    public var seconds: Double
    public var costUSD: Double
    public var model: String

    public init(text: String, readPictures: Bool, seconds: Double, costUSD: Double, model: String) {
        (self.text, self.readPictures, self.seconds, self.costUSD, self.model) = (text, readPictures, seconds, costUSD, model)
    }
}

/// What runs a look: given the words and the pictures, a fresh agent's reply. Each picture is handed in under a
/// neutral name, `{<name>}` in the words standing for where it is put. The tool's own is `HeadlessAgent`; a test hands
/// in another.
public protocol LookAgent {
    func look(prompt: String, pictures: [(name: String, path: String)]) throws -> AgentReply
}

/// A fresh headless `claude`, started by the tool for one look. Each picture is copied into an empty folder outside the
/// checkout under its neutral name, so its path names no subject, no pass and no order, and no project instructions
/// are read; the agent runs there with the one tool `Read`, and its stream is read for the calls that read the
/// pictures and for its time and cost.
///
/// The binary is found in fixed places and never from the environment, so a session cannot stand a script of its own
/// in the agent's place.
public struct HeadlessAgent: LookAgent {
    public static let places = ["\(NSHomeDirectory())/.local/bin/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]

    public init() {}

    public func look(prompt: String, pictures: [(name: String, path: String)]) throws -> AgentReply {
        guard let binary = Self.places.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            throw PartsError("no `claude` to run a look in \(Self.places.joined(separator: ", "))")
        }
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("parts-look-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        var words = prompt, copied: [String] = []
        for picture in pictures {
            let to = folder.appendingPathComponent("\(picture.name).png").path
            try FileManager.default.copyItem(atPath: picture.path, toPath: to)
            words = words.replacingOccurrences(of: "{\(picture.name)}", with: to)
            copied.append(to)
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.currentDirectoryURL = folder
        process.arguments = [
            "-p", words, "--allowedTools", "Read", "--output-format", "stream-json", "--verbose",
            "--no-session-persistence", "--setting-sources", "user",
        ]
        let output = Pipe(), errors = Pipe()
        process.standardOutput = output
        process.standardError = errors
        process.standardInput = FileHandle.nullDevice
        try process.run()
        let stream = output.fileHandleForReading.readDataToEndOfFile()
        let said = String(decoding: errors.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw PartsError("the look's agent failed: \(said.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return try Self.read(stream: String(decoding: stream, as: UTF8.self), pictures: copied)
    }

    /// Reads an agent's stream-json: its model, whether a `Read` of every picture is among its tool calls, and the
    /// result's text, time and cost.
    public static func read(stream: String, pictures: [String]) throws -> AgentReply {
        var model = "", read: Set<String> = []
        var result: [String: Any]?
        for line in stream.split(separator: "\n") {
            guard let event = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any] else { continue }
            switch event["type"] as? String {
            case "system":
                if let named = event["model"] as? String { model = named }
            case "assistant":
                let content = (event["message"] as? [String: Any])?["content"] as? [[String: Any]] ?? []
                for block in content where block["type"] as? String == "tool_use" && block["name"] as? String == "Read" {
                    if let path = (block["input"] as? [String: Any])?["file_path"] as? String { read.insert(path) }
                }
            case "result":
                result = event
            default:
                break
            }
        }
        guard let result, let text = result["result"] as? String else { throw PartsError("the look's agent gave no result") }
        if result["is_error"] as? Bool == true { throw PartsError("the look's agent ended in an error: \(text)") }
        return AgentReply(
            text: text, readPictures: !pictures.isEmpty && pictures.allSatisfy(read.contains),
            seconds: (result["duration_ms"] as? Double ?? 0) / 1000,
            costUSD: result["total_cost_usd"] as? Double ?? 0, model: model)
    }
}
