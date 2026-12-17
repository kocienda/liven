import Foundation

/// A subject's baton, read for its state and its sections. The state line is written here and nowhere else.
public struct Baton {
    public var path: String
    public var text: String
    public var kind: Kind

    public init(subject: Subject) throws {
        path = subject.baton
        kind = subject.kind
        guard let read = try? String(contentsOfFile: path, encoding: .utf8) else { throw PartsError("no baton \(path)") }
        text = read
    }

    static let marker = "**State:** "

    public func standing() throws -> Standing {
        guard let from = text.range(of: Self.marker) else { throw PartsError("\(path): has no `**State:**`") }
        let rest = text[from.upperBound...]
        let end = rest.range(of: " · ")?.lowerBound ?? rest.firstIndex(of: "\n") ?? rest.endIndex
        guard let standing = Standing(String(rest[..<end]), kind: kind) else {
            throw PartsError("\(path): its state `\(rest[..<end])` is no step, `<step>, for the user` or `done`")
        }
        return standing
    }

    public mutating func set(_ standing: Standing) throws {
        guard let from = text.range(of: Self.marker) else { throw PartsError("\(path): has no `**State:**`") }
        let rest = text[from.upperBound...]
        let end = rest.range(of: " · ")?.lowerBound ?? rest.firstIndex(of: "\n") ?? rest.endIndex
        text.replaceSubrange(from.upperBound..<end, with: standing.text)
    }

    /// One dated line under "Sent back", or under a map's "Changed since approval".
    public mutating func sendBack(from: Step, to: Step, why: String, date: String) throws {
        let heading = kind == .map ? "## Changed since approval" : "## Sent back"
        guard let head = text.range(of: "\n\(heading)\n") else { throw PartsError("\(path): has no `\(heading)`") }
        let after = text[head.upperBound...]
        let end = after.range(of: "\n## ")?.lowerBound ?? after.endIndex
        var body = String(after[..<end]).trimmingCharacters(in: .newlines)
        if body.hasPrefix("<") { body = "" }
        body += (body.isEmpty ? "" : "\n") + "- \(date): from \(from.title) to \(to.title): \(why)"
        text.replaceSubrange(head.upperBound..<end, with: "\n" + body + "\n")
    }

    public func write() throws { try text.write(toFile: path, atomically: true, encoding: .utf8) }

    /// A step's section, from its heading to the next.
    public func section(_ step: Step) -> String? { section(titled: "\(step.number). \(step.title)") }

    /// The section under `## <title>`, to the next.
    public func section(titled title: String) -> String? {
        guard let head = text.range(of: "\n## \(title)\n") else { return nil }
        let after = text[head.upperBound...]
        let end = after.range(of: "\n## ")?.lowerBound ?? after.endIndex
        return String(after[..<end])
    }

    /// What is wrong with a step's section as a finished one: a blank left from the template, a table row with
    /// nothing in it, or a path it names that is not there.
    public func faults(in step: Step) -> [String] {
        guard let section = section(step) else { return ["\(path): has no section \(step.number), \(step.title)"] }
        return faults(of: section, called: "section \(step.number)")
    }

    /// The same, of a section's text, each fault named by what it is `called`.
    public func faults(of section: String, called: String) -> [String] {
        var out: [String] = []
        if section.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return ["\(called) is empty"] }
        for (number, line) in section.components(separatedBy: "\n").enumerated() {
            let (bare, ticked) = Self.split(line)
            if let open = bare.firstIndex(of: "<"), let close = bare[open...].firstIndex(of: ">"),
               bare.distance(from: open, to: close) > 3 {
                out.append("\(called), line \(number + 1): a blank left from the template, `\(bare[open...close])`")
            }
            let cells = bare.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            if bare.hasPrefix("|"), cells.count > 2, ticked.isEmpty, cells.allSatisfy({ $0.isEmpty }) {
                out.append("\(called), line \(number + 1): a table row with nothing in it")
            }
            for file in ticked.compactMap(Self.path) {
                var folder: ObjCBool = false
                if !FileManager.default.fileExists(atPath: file, isDirectory: &folder) {
                    out.append("\(called), line \(number + 1): names `\(file)`, which is not there")
                } else if folder.boolValue {
                    let inside = ((try? FileManager.default.contentsOfDirectory(atPath: file)) ?? []).filter { !$0.hasPrefix(".") }
                    if inside.isEmpty { out.append("\(called), line \(number + 1): names `\(file)`, which holds nothing") }
                } else if ((try? FileManager.default.attributesOfItem(atPath: file))?[.size] as? Int ?? 0) == 0 {
                    out.append("\(called), line \(number + 1): names `\(file)`, which is empty")
                }
            }
        }
        return out
    }

    /// The paths a step's section names in backticks, under the checkout's roots, as written.
    public func named(in step: Step) -> [String] {
        (section(step) ?? "").components(separatedBy: "\n").flatMap { Self.split($0).ticked.compactMap(Self.path) }
    }

    /// A line's text outside backticks, and what it holds in them.
    static func split(_ line: String) -> (bare: String, ticked: [String]) {
        var bare = "", inTick = false, ticked: [String] = [], now = ""
        for character in line {
            if character == "`" {
                if inTick { ticked.append(now); now = "" }
                inTick.toggle()
            } else if inTick { now.append(character) } else { bare.append(character) }
        }
        return (bare, ticked)
    }

    /// A backticked item as a path under one of the checkout's roots, or nil where it is a pattern or not a path.
    static func path(_ item: String) -> String? {
        let roots = ["scratch/", "notebooks/", "parts/", "notes/", "reels/", "Tests/", "Tools/"]
        guard roots.contains(where: item.hasPrefix), !item.contains("<"), !item.contains("…"), !item.contains("*"),
              !item.contains(" ")
        else { return nil }
        var file = item
        while let last = file.last, ".,;:".contains(last) { file.removeLast() }
        return file
    }
}
