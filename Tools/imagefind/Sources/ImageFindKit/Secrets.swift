import Foundation

/// Keys kept in a `.secrets` file on the user's disk, one `NAME=value` a line, `#` starting a comment, a value in
/// quotes unwrapped. The file is never tracked; the environment wins over it, so a key can be set for one run.
public enum Secrets {
    public static let fileName = ".secrets"

    public static func parse(_ text: String) -> [String: String] {
        var out: [String: String] = [:]
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("#"), let eq = line.firstIndex(of: "=") else { continue }
            var name = String(line[..<eq]).trimmingCharacters(in: .whitespaces)
            if name.hasPrefix("export ") { name = String(name.dropFirst(7)).trimmingCharacters(in: .whitespaces) }
            var value = String(line[line.index(after: eq)...]).trimmingCharacters(in: .whitespaces)
            if value.count >= 2, let q = value.first, q == "\"" || q == "'", value.last == q {
                value = String(value.dropFirst().dropLast())
            }
            if !name.isEmpty { out[name] = value }
        }
        return out
    }

    /// The nearest `.secrets` from `folder` up to the root, if any.
    public static func find(from folder: URL) -> URL? {
        var dir = folder.standardizedFileURL
        while true {
            let file = dir.appendingPathComponent(fileName)
            if FileManager.default.isReadableFile(atPath: file.path) { return file }
            let up = dir.deletingLastPathComponent()
            if up.path == dir.path { return nil }
            dir = up
        }
    }

    /// The environment with the nearest `.secrets` laid under it.
    public static func environment(_ env: [String: String], from folder: URL) -> [String: String] {
        guard let file = find(from: folder), let text = try? String(contentsOf: file, encoding: .utf8) else { return env }
        return parse(text).merging(env) { _, fromEnv in fromEnv }
    }
}
