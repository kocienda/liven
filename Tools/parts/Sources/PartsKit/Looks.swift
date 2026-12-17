import Foundation

/// The ledger of looks at a part's maquette, `scratch/<part>/out/aim/looks.txt`, a line a look:
///
///     <date> raw <digest> <construction> <the user's words>
///     <date> cold <digest> <construction> 1=yes 2=no …
///
/// A raw look is the user's, at the first stills of a construction, before any cold look. A cold look is a fresh
/// agent's answers to the list. The ledger is written only by `parts look`, which refuses what the chain forbids.
public struct Looks {
    public struct Entry {
        public var date: String
        public var kind: String
        public var digest: String
        public var construction: String
        public var rest: String

        /// A cold look's answers by statement.
        public var answers: [Int: Bool] {
            var out: [Int: Bool] = [:]
            for word in rest.split(separator: " ") {
                let pair = word.split(separator: "=")
                if pair.count == 2, let number = Int(pair[0]) { out[number] = pair[1] == "yes" }
            }
            return out
        }
    }

    public var entries: [Entry] = []
    let files: PartFiles

    public init(files: PartFiles) {
        self.files = files
        let text = (try? String(contentsOfFile: files.looks, encoding: .utf8)) ?? ""
        for line in text.components(separatedBy: "\n") {
            let words = line.split(separator: " ", maxSplits: 4, omittingEmptySubsequences: true).map(String.init)
            guard words.count >= 4 else { continue }
            entries.append(Entry(
                date: words[0], kind: words[1], digest: words[2], construction: words[3], rest: words.count > 4 ? words[4] : ""))
        }
    }

    /// The statements a cold look answers, `list.txt`, a line each.
    public func statements() throws -> [String] {
        guard let text = try? String(contentsOfFile: files.list, encoding: .utf8) else {
            throw PartsError("no \(files.list): the statements a cold look answers, a line each, eight at most, written before the first look")
        }
        let lines = text.components(separatedBy: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("#") }
        guard (1...8).contains(lines.count) else { throw PartsError("\(files.list): wants one to eight statements, has \(lines.count)") }
        return lines
    }

    public func rawStands() -> Bool {
        let construction = files.construction()
        return entries.contains { $0.kind == "raw" && $0.construction == construction }
    }

    /// The last cold look, where it was of the maquette as it stands.
    public func coldStanding() -> Entry? {
        guard let last = entries.last(where: { $0.kind == "cold" }), last.digest == files.digest() else { return nil }
        return last
    }

    /// The statements that have had two no's on this construction, at two different digests: a third mend of the
    /// same construction is refused.
    public func spent() -> [Int] {
        let construction = files.construction()
        let cold = entries.filter { $0.kind == "cold" && $0.construction == construction }
        var count: [Int: Set<String>] = [:]
        for entry in cold {
            for (number, yes) in entry.answers where !yes { count[number, default: []].insert(entry.digest) }
        }
        return count.filter { $0.value.count >= 2 }.keys.sorted()
    }

    /// Why a cold look may not be asked for now, or nil.
    public func refusal() throws -> String? {
        if !files.checkStands() { return "the contour check has not passed on the maquette as it stands: `just parts check \(files.part)`" }
        if !rawStands() {
            return "the user has not seen this construction raw: show them the stills in \(files.stills)/, with what you see wrong, and record what they say with `just parts look \(files.part) raw \"<their words>\"`"
        }
        if let last = entries.last(where: { $0.kind == "cold" }), last.digest == files.digest() {
            return "a cold look of the maquette as it stands is already recorded; change it before asking again"
        }
        let spent = spent()
        if !spent.isEmpty {
            let list = try statements()
            let names = spent.map { "\($0) (\(list.indices.contains($0 - 1) ? list[$0 - 1] : "?"))" }.joined(separator: "; ")
            return "two mends of this construction did not turn a no: statement \(names). Mending it a third time is refused. Change the construction (the cage's grid or its holes, in \(files.cageSpec)) and show the user the new one raw, or send the baton back: `just parts state \(files.part) back <step> \"<why>\"`"
        }
        return nil
    }

    /// The words a fresh agent is given, whole. Nothing is added to them.
    public func prompt(judge: String) throws -> String {
        let list = try statements().enumerated().map { "\($0.offset + 1). \($0.element)" }.joined(separator: "\n")
        return """
        Read the picture at \(judge). Each row is one view: on the left a rough model of a \(files.part), on the right a photograph of a real one. For each statement below, answer yes or no for the model, judging it against the photograph, and name the row that decided a no. Judge only the large shape; the model is rough on purpose. Give your answers first, one a line, as `<number>=yes` or `<number>=no`, then your reasons.

        \(list)
        """
    }

    public mutating func record(kind: String, rest: String, date: String) throws {
        let line = "\(date) \(kind) \(files.digest()) \(files.construction()) \(rest.replacingOccurrences(of: "\n", with: " "))"
        let text = ((try? String(contentsOfFile: files.looks, encoding: .utf8)) ?? "") + line + "\n"
        try FileManager.default.createDirectory(atPath: files.scratch, withIntermediateDirectories: true)
        try text.write(toFile: files.looks, atomically: true, encoding: .utf8)
        self = Looks(files: files)
    }
}

/// A step's gate: what must be true before the state moves on from it. A gate's answer is a list of what is not.
public enum Gate {
    public static func faults(step: Step, files: PartFiles, baton: Baton) -> [String] {
        var out = baton.faults(in: step)
        let fm = FileManager.default
        switch step {
        case .look:
            let pairs = "scratch/\(files.part)/pairs"
            if ((try? fm.contentsOfDirectory(atPath: pairs)) ?? []).isEmpty { out.append("no chosen photograph in \(pairs)/") }
        case .measure:
            let views = ((try? fm.contentsOfDirectory(atPath: "scratch/\(files.part)/pairs")) ?? [])
                .map { ($0 as NSString).deletingPathExtension }.filter { !$0.hasPrefix(".") }
            for view in Set(views).sorted() {
                let path = "\(files.contours)/\(view).txt"
                guard let text = try? String(contentsOfFile: path, encoding: .utf8) else {
                    out.append("the view `\(view)` has a photograph and no contour file \(path)")
                    continue
                }
                do {
                    if try ContourFile(text: text, file: path).curves.isEmpty { out.append("\(path): traces no curve") }
                } catch { out.append("\(error)") }
            }
        case .visualize:
            let looks = Looks(files: files)
            if !files.checkStands() { out.append("the contour check has not passed on the maquette as it stands: `just parts check \(files.part)`") }
            if !looks.rawStands() { out.append("the user has not seen this construction raw") }
            if let cold = looks.coldStanding() {
                let count = (try? looks.statements().count) ?? 0
                let answers = cold.answers
                for number in 1...max(count, 1) where answers[number] != true {
                    out.append("the last cold look did not say yes to statement \(number)")
                }
            } else {
                out.append("no cold look is recorded of the maquette as it stands: `just parts look \(files.part) ask`")
            }
            if !fm.fileExists(atPath: "\(files.scratch)/judge.png") { out.append("no judge sheet \(files.scratch)/judge.png") }
        default:
            break
        }
        if step.builds, let line = try? String(contentsOfFile: "scratch/building.txt", encoding: .utf8),
           !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, !line.hasPrefix("\(files.part),") {
            out.append("another part holds the model file: \(line.trimmingCharacters(in: .whitespacesAndNewlines))")
        }
        return out
    }

    /// The one next thing to do, from what is on disk.
    public static func next(files: PartFiles) throws -> [String] {
        let baton = try Baton(files: files)
        switch try baton.standing() {
        case .done:
            return ["\(files.part): done."]
        case .forUser(let step):
            return [
                "\(files.part): \(step.title), waiting on the user. Run nothing.",
                "Their answer is `just parts state \(files.part) approved`, or `just parts state \(files.part) faults` and the step again.",
            ]
        case .at(let step):
            var out = ["\(files.part): \(step.title). Its page: \(step.page)"]
            if step == .visualize, let action = visualize(files: files) {
                out.append("Next: \(action)")
                return out
            }
            let faults = Gate.faults(step: step, files: files, baton: baton)
            if faults.isEmpty {
                out.append("Next: its gate passes. `just parts state \(files.part) pass`, then stop.")
            } else {
                out.append("Next: carry out the page. Its gate, `just parts state \(files.part) pass`, now refuses for:")
                out += faults.map { "  - \($0)" }
            }
            return out
        }
    }

    static func visualize(files: PartFiles) -> String? {
        let fm = FileManager.default
        for path in [files.contoursSpec, files.cageSpec, files.viewsSpec, files.member] where !fm.fileExists(atPath: path) {
            return "write \(path) (parts/tools.md, \"The maquette\"), then `just parts lists \(files.part)` and `just parts cage \(files.part)`."
        }
        func date(_ path: String) -> Date? { (try? fm.attributesOfItem(atPath: path))?[.modificationDate] as? Date }
        let stills = ((try? fm.contentsOfDirectory(atPath: files.stills)) ?? []).filter { $0.hasSuffix(".png") }
        let oldest = stills.compactMap { date("\(files.stills)/\($0)") }.min()
        if stills.isEmpty || (date(files.member).map { member in oldest.map { $0 < member } ?? true } ?? true) {
            return "draw the stills: `sh \(files.folder)/draw.sh`."
        }
        let looks = Looks(files: files)
        if !files.checkStands() { return "`just parts check \(files.part)`, and mend the maquette until it passes." }
        if !looks.rawStands() {
            return "STOP for the user's raw look. Show the stills in \(files.stills)/ by path, say plainly what you see wrong, and ask nothing else. Record their words with `just parts look \(files.part) raw \"<their words>\"`."
        }
        if !fm.fileExists(atPath: files.list) { return "write the list, \(files.list): eight statements at most, a line each." }
        if !fm.fileExists(atPath: "\(files.scratch)/judge.png") { return "draw the judge sheet, \(files.scratch)/judge.png." }
        if looks.coldStanding() == nil { return "`just parts look \(files.part) ask`, give its words to one fresh agent, and record the answers." }
        return nil
    }
}
