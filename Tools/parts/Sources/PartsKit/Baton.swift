import Foundation

/// The chain's steps, in order, and where the user is asked.
public enum Step: String, CaseIterable {
    case gather, look, measure, visualize, design, block, refine, vary, close

    public var title: String { rawValue.prefix(1).uppercased() + rawValue.dropFirst() }
    public var number: Int { Step.allCases.firstIndex(of: self)! + 1 }
    public var asksUser: Bool { [.visualize, .design, .block, .vary].contains(self) }
    public var builds: Bool { [.block, .refine, .vary, .close].contains(self) }
    public var next: Step? { number < Step.allCases.count ? Step.allCases[number] : nil }
    public var page: String { "parts/steps/\(rawValue).md" }

    public init?(named name: String) { self.init(rawValue: name.lowercased()) }
}

/// Where a part stands: at a step, at a step waiting on the user, or done.
public enum Standing: Equatable {
    case at(Step)
    case forUser(Step)
    case done

    public init?(_ text: String) {
        let words = text.trimmingCharacters(in: .whitespaces)
        if words == "done" { self = .done; return }
        if words.hasSuffix(", for the user"), let step = Step(named: String(words.dropLast(14))) { self = .forUser(step); return }
        guard let step = Step(named: words) else { return nil }
        self = .at(step)
    }

    public var text: String {
        switch self {
        case .at(let step): return step.title
        case .forUser(let step): return "\(step.title), for the user"
        case .done: return "done"
        }
    }
}

/// A part's baton, read for its state and its sections. The state line is written here and nowhere else.
public struct Baton {
    public var path: String
    public var text: String

    public init(files: PartFiles) throws {
        path = files.baton
        guard let read = try? String(contentsOfFile: path, encoding: .utf8) else { throw PartsError("no baton \(path)") }
        text = read
    }

    static let marker = "**State:** "

    public func standing() throws -> Standing {
        guard let from = text.range(of: Self.marker) else { throw PartsError("\(path): has no `**State:**`") }
        let rest = text[from.upperBound...]
        let end = rest.range(of: " · ")?.lowerBound ?? rest.firstIndex(of: "\n") ?? rest.endIndex
        guard let standing = Standing(String(rest[..<end])) else {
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

    /// One dated line under "Sent back".
    public mutating func sendBack(from: Step, to: Step, why: String, date: String) throws {
        guard let head = text.range(of: "\n## Sent back\n") else { throw PartsError("\(path): has no `## Sent back`") }
        let after = text[head.upperBound...]
        let end = after.range(of: "\n## ")?.lowerBound ?? after.endIndex
        var body = String(after[..<end]).trimmingCharacters(in: .newlines)
        if body.hasPrefix("<") { body = "" }
        body += (body.isEmpty ? "" : "\n") + "- \(date): from \(from.title) to \(to.title): \(why)"
        text.replaceSubrange(head.upperBound..<end, with: "\n" + body + "\n")
    }

    public func write() throws { try text.write(toFile: path, atomically: true, encoding: .utf8) }

    /// A step's section, from its heading to the next.
    public func section(_ step: Step) -> String? {
        guard let head = text.range(of: "\n## \(step.number). \(step.title)\n") else { return nil }
        let after = text[head.upperBound...]
        let end = after.range(of: "\n## ")?.lowerBound ?? after.endIndex
        return String(after[..<end])
    }

    /// What is wrong with a step's section as a finished one: a blank left from the template, a table row with
    /// nothing in it, or a path it names that is not there.
    public func faults(in step: Step) -> [String] {
        guard let section = section(step) else { return ["\(path): has no section \(step.number), \(step.title)"] }
        var out: [String] = []
        if section.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return ["section \(step.number) is empty"] }
        for (number, line) in section.components(separatedBy: "\n").enumerated() {
            var bare = "", inTick = false, ticked: [String] = [], now = ""
            for character in line {
                if character == "`" {
                    if inTick { ticked.append(now); now = "" }
                    inTick.toggle()
                } else if inTick { now.append(character) } else { bare.append(character) }
            }
            if let open = bare.firstIndex(of: "<"), let close = bare[open...].firstIndex(of: ">"),
               bare.distance(from: open, to: close) > 3 {
                out.append("section \(step.number), line \(number + 1): a blank left from the template, `\(bare[open...close])`")
            }
            let cells = bare.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces) }
            if bare.hasPrefix("|"), cells.count > 2, ticked.isEmpty, cells.allSatisfy({ $0.isEmpty }) {
                out.append("section \(step.number), line \(number + 1): a table row with nothing in it")
            }
            for item in ticked {
                let roots = ["scratch/", "notebooks/", "parts/", "notes/", "reels/", "Tests/", "Tools/"]
                guard roots.contains(where: item.hasPrefix), !item.contains("<"), !item.contains("…"), !item.contains("*"),
                      !item.contains(" ")
                else { continue }
                var file = item
                while let last = file.last, ".,;:".contains(last) { file.removeLast() }
                if !FileManager.default.fileExists(atPath: file) {
                    out.append("section \(step.number), line \(number + 1): names `\(file)`, which is not there")
                }
            }
        }
        return out
    }
}
