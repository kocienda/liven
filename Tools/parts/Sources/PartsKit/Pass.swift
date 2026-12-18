import CryptoKit
import Foundation

/// The passes of a building step, the `pass` lines of a subject's ledger (`Ledger`), oldest first:
///
///     <date> pass begin <pass> <step> before=<pass> model=<digest>
///     <date> pass keep <pass> -- fault: <the paired look's first fault of the kept model>
///     <date> pass drop <pass> look -- fault: <the paired look's first fault of the model it kept>
///     <date> pass drop <pass> session -- <why the session gave it up>
///     <date> pass diagnosis -- <the session's diagnosis, whole>
///
/// A pass is one idea tried on the model file. `begin` takes the lock and copies the file; the session edits it; `keep`
/// draws the pass's sheets and, from the copy, the sheets of the model as it was before, pairs them, runs the paired
/// look and follows its answer: kept where the look picked the pass in both orders, else dropped and the file put back.
/// A look that picks the pass is asked again of a second fresh agent with the two sheets changed over, so a looker
/// that favors the first picture or the second keeps nothing by it. Both sheets the lookers see are drawn in that one
/// call under the spec as it stands. `drop` gives a pass up with no look and puts the file back.
/// Because the ledger records each, `next` names the pass in flight after a compaction.
///
/// The stall rules are counted here: three passes dropped in a row, or the same first fault on three kept passes in a
/// row, and `begin` refuses another pass and says "diagnose" until a diagnosis line is recorded after them.
public struct Passes {
    public struct Pass: Equatable {
        public var name: String
        public var step: String
        public var before: String
        public var model: String
        public var begun: String
        /// `keep`, `drop`, or nil while it is in flight.
        public var end: String?
        /// The first fault its paired look named, or why the session dropped it.
        public var fault: String?
        /// The index of its begin line among all the ledger's lines.
        public var line: Int
    }

    /// The passes in the order they began, and the diagnoses, each after the pass that came before it.
    public private(set) var passes: [Pass] = []
    /// For each diagnosis, how many passes had ended when it was recorded.
    public private(set) var diagnosedAfter: [Int] = []
    let subject: Subject

    public init(subject: Subject) {
        self.subject = subject
        var ended = 0
        for (index, line) in Ledger(subject: subject).lines.enumerated() where line.kind == "pass" {
            let (head, tail) = Self.split(line.rest)
            let words = head.split(separator: " ").map(String.init)
            guard let verb = words.first else { continue }
            switch verb {
            case "begin" where words.count >= 5:
                passes.append(Pass(name: words[1], step: words[2], before: Self.field(words, "before") ?? "start",
                                   model: Self.field(words, "model") ?? "", begun: line.date, end: nil, fault: nil, line: index))
            case "keep" where words.count >= 2, "drop" where words.count >= 2:
                guard let index = passes.lastIndex(where: { $0.name == words[1] && $0.end == nil }) else { continue }
                passes[index].end = verb
                passes[index].fault = tail.hasPrefix("fault: ") ? String(tail.dropFirst(7)) : tail
                ended += 1
            case "diagnosis":
                diagnosedAfter.append(ended)
            default:
                continue
            }
        }
    }

    static func split(_ rest: String) -> (String, String) {
        guard let range = rest.range(of: " -- ") else { return (rest, "") }
        return (String(rest[..<range.lowerBound]), String(rest[range.upperBound...]))
    }

    static func field(_ words: [String], _ key: String) -> String? {
        words.first { $0.hasPrefix("\(key)=") }.map { String($0.dropFirst(key.count + 1)) }
    }

    /// The pass begun and not yet kept or dropped.
    public var inFlight: Pass? { passes.last.flatMap { $0.end == nil ? $0 : nil } }

    /// The last pass kept, which the next pass is judged against.
    public var lastKept: Pass? { passes.last { $0.end == "keep" } }

    /// The passes begun in the subject's present stay at a step.
    public func passes(in step: Step) -> [Pass] {
        let start = Ledger(subject: subject).start(of: step, kind: subject.kind)
        return passes.filter { $0.line > start && $0.step == step.name }
    }

    /// Where a pass's copy of the model file as it began is kept.
    public func saved(_ pass: String) -> String { "\(Sheets(subject: subject).folder(pass))/model-before.toml" }

    /// A fault as the stall rule compares it: its words in lower case, with no punctuation.
    static func same(_ fault: String) -> String {
        fault.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ")
    }

    /// Why another pass may not begin until a diagnosis is recorded, or nil: three passes dropped in a row, or the same
    /// first fault on the last three kept passes, counted since the last diagnosis.
    public var stall: String? {
        let ended = passes.filter { $0.end != nil }
        let counted = Array(ended.dropFirst(diagnosedAfter.last ?? 0))
        if counted.count >= 3, counted.suffix(3).allSatisfy({ $0.end == "drop" }) {
            return "three passes dropped in a row (\(counted.suffix(3).map(\.name).joined(separator: ", ")))"
        }
        let kept = counted.filter { $0.end == "keep" }.suffix(3)
        if kept.count == 3, Set(kept.map { Self.same($0.fault ?? "") }).count == 1, let fault = kept.last?.fault {
            return "the same first fault on three kept passes (\(kept.map(\.name).joined(separator: ", "))): \(fault)"
        }
        return nil
    }

    /// A digest of a file's bytes.
    static func digest(_ path: String) -> String {
        let data = FileManager.default.contents(atPath: path) ?? Data()
        return SHA256.hash(data: data).prefix(6).map { String(format: "%02x", $0) }.joined()
    }

    /// The model file, and the building step the subject stands at; else why a pass does not apply.
    func building() throws -> (model: String, step: Step) {
        guard case .at(let step) = try Ledger.agreeing(subject).1, step.builds else {
            throw PartsError("a pass belongs to a building step (\(subject.kind.steps.filter(\.builds).map(\.title).joined(separator: ", "))); \(subject.name) stands elsewhere")
        }
        guard let model = subject.model else { throw PartsError("\(subject.spec) names no model: add `model <member>`") }
        guard FileManager.default.fileExists(atPath: model) else { throw PartsError("no model file \(model)") }
        return (model, step)
    }

    /// Begins a pass: refused while one is in flight, while a stall wants a diagnosis, or while another part holds the
    /// model file. Takes the lock, copies the model file, and writes the begin line. The pass is named `p<n>`, n one
    /// more than the passes begun.
    @discardableResult
    public mutating func begin(date: String) throws -> Pass {
        let (model, step) = try building()
        if let pass = inFlight { throw PartsError("the pass `\(pass.name)` is in flight; keep it or drop it first: `just parts pass keep \(subject.name)` or `just parts pass drop \(subject.name) \"<why>\"`") }
        if let stall { throw PartsError("diagnose: \(stall). No pass begins until a diagnosis is recorded: `just parts pass diagnose \(subject.name) \"<what is wrong at the root, and what the next pass will try>\"`") }
        let held = ((try? String(contentsOfFile: "scratch/building.txt", encoding: .utf8)) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if !held.isEmpty, !held.hasPrefix("\(subject.name),") { throw PartsError("another part holds the model file: \(held)") }
        try FileManager.default.createDirectory(atPath: "scratch", withIntermediateDirectories: true)
        try "\(subject.name), \(step.title), \(date)\n".write(toFile: "scratch/building.txt", atomically: true, encoding: .utf8)
        let before = lastKept?.name ?? "start"
        let name = "p\(passes.count + 1)"
        let folder = Sheets(subject: subject).folder(name)
        try FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(atPath: saved(name))
        try FileManager.default.copyItem(atPath: model, toPath: saved(name))
        var ledger = Ledger(subject: subject)
        try ledger.append("pass", "begin \(name) \(step.name) before=\(before) model=\(Self.digest(model))", date: date)
        self = Passes(subject: subject)
        return passes.last!
    }

    /// Ends the pass in flight by the paired look: draws its sheets, and the sheets of the model as it was when the pass
    /// began from the pass's copy (`<pass>-before`), pairs the two in an order the tool chooses, runs the look, and keeps
    /// the pass where the look picked it and, paired again the other way round, a second look picked it too, else drops
    /// it and puts the file back. The second look is run only where the first picked the pass, since no answer of its
    /// own could keep a pass the first did not pick. Refused where the model file is as it was when the pass began, and
    /// where its judge sheet is the same pixels as the one before, a change that shows nothing. Returns whether it was
    /// kept and the fault of the model that stands: the first look's of a kept pass, else the fault of the look that
    /// did not pick it.
    @discardableResult
    public mutating func keep(agent: LookAgent, date: String, draw: (String) throws -> Void,
                              afterFirst: Bool = .random()) throws -> (kept: Bool, fault: String) {
        let (model, _) = try building()
        guard let pass = inFlight else { throw PartsError("no pass is in flight: `just parts pass begin \(subject.name)`") }
        if Self.digest(model) == pass.model {
            throw PartsError("the model file \(model) is as it was when the pass `\(pass.name)` began: change it, or drop the pass")
        }
        try draw(pass.name)
        let before = "\(pass.name)-before"
        try drawBefore(pass, model: model, as: before, draw: draw)
        let sheets = Sheets(subject: subject)
        if Sheets.samePixels("\(sheets.folder(before))/judge.png", "\(sheets.folder(pass.name))/judge.png") {
            throw PartsError("the judge sheet of `\(pass.name)` is the same pixels as the model's before it: the change shows nothing. Make a change that shows, or drop the pass: `just parts pass drop \(subject.name) \"<why>\"`")
        }
        _ = try sheets.pair(before: before, after: pass.name, date: date, afterFirst: afterFirst)
        var looks = Looks(subject: subject)
        var entry = try looks.paired(pass: pass.name, agent: agent, date: date)
        if entry.field("better") == "after" {
            _ = try sheets.pair(before: before, after: pass.name, date: date, afterFirst: !afterFirst)
            let again = try looks.paired(pass: pass.name, agent: agent, date: date)
            if again.field("better") != "after" { entry = again }
        }
        let fault = entry.fault ?? ""
        var ledger = Ledger(subject: subject)
        if entry.field("better") == "after" {
            try ledger.append("pass", "keep \(pass.name) -- fault: \(fault)", date: date)
            self = Passes(subject: subject)
            return (true, fault)
        }
        try restore(pass, model: model)
        try ledger.append("pass", "drop \(pass.name) look -- fault: \(fault)", date: date)
        self = Passes(subject: subject)
        return (false, fault)
    }

    /// What the paired looks of a pass said, in words for the session: one look that did not pick it, two that did, or
    /// two that disagreed, and of those whether the lookers picked the same place both times, which is a pick of the
    /// place and says nothing of the model.
    public func said(of pass: String) -> String {
        let looks = Looks(subject: subject).entries.filter { $0.kind == "paired" && $0.field("pass") == pass }
        guard let first = looks.first else { return "no paired look of `\(pass)` is recorded" }
        guard looks.count > 1, let second = looks.last else {
            return "the paired look did not pick this pass (it picked the one before, neither, or objected)"
        }
        if second.field("better") == "after" { return "the paired look picked this pass in both orders" }
        if let place = second.field("pick"), place != "none", place == first.field("pick") {
            return "the paired look picked this pass in one order and not in the other, choosing picture \(place.uppercased()) both times: a pick of the place, which says nothing of the model"
        }
        return "the paired look picked this pass in one order and not in the other (there it picked the one before, neither, or objected)"
    }

    /// Draws the model as it was when the pass began, from the pass's copy, as the pass `as`: the model file is set
    /// aside as `model-after.toml` in the pass's folder, the copy put in its place for the drawing, and the file put
    /// back after, whatever the drawing does.
    func drawBefore(_ pass: Pass, model: String, as name: String, draw: (String) throws -> Void) throws {
        let fm = FileManager.default
        let after = "\(Sheets(subject: subject).folder(pass.name))/model-after.toml"
        try? fm.removeItem(atPath: after)
        try fm.copyItem(atPath: model, toPath: after)
        try restore(pass, model: model)
        defer {
            try? fm.removeItem(atPath: model)
            try? fm.copyItem(atPath: after, toPath: model)
        }
        try draw(name)
    }

    /// Gives up the pass in flight with no look, putting the model file back as it was when the pass began.
    public mutating func drop(why: String, date: String) throws {
        let (model, _) = try building()
        guard let pass = inFlight else { throw PartsError("no pass is in flight") }
        guard why.trimmingCharacters(in: .whitespaces).count > 3 else { throw PartsError("usage: parts pass drop <part> \"<why>\"") }
        try restore(pass, model: model)
        var ledger = Ledger(subject: subject)
        try ledger.append("pass", "drop \(pass.name) session -- \(why)", date: date)
        self = Passes(subject: subject)
    }

    /// Records a diagnosis, which a stall wants before another pass; refused where nothing has stalled.
    public mutating func diagnose(_ words: String, date: String) throws {
        _ = try building()
        guard let stall else { throw PartsError("nothing has stalled; a diagnosis is recorded when `begin` asks for one") }
        guard words.split(separator: " ").count >= 6 else {
            throw PartsError("a diagnosis says what is wrong at the root and what the next pass will try, in a sentence or more; \(stall)")
        }
        var ledger = Ledger(subject: subject)
        try ledger.append("pass", "diagnosis -- \(words)", date: date)
        self = Passes(subject: subject)
    }

    func restore(_ pass: Pass, model: String) throws {
        let copy = saved(pass.name)
        guard FileManager.default.fileExists(atPath: copy) else { throw PartsError("the copy of the model file \(copy) is gone; nothing is put back") }
        try FileManager.default.removeItem(atPath: model)
        try FileManager.default.copyItem(atPath: copy, toPath: model)
    }

    /// What `next` says of the passes in a building step: the pass in flight, or a stall that wants a diagnosis.
    public func status() -> [String] {
        if let pass = inFlight {
            return ["The pass `\(pass.name)` is in flight since \(pass.begun), judged against `\(pass.before)`; its model file as it began is \(saved(pass.name)).",
                    "Next: make the one change of this pass to \(subject.model ?? "the model file"), then `just parts pass keep \(subject.name)`, which draws, runs the paired look and keeps or drops it; or `just parts pass drop \(subject.name) \"<why>\"`."]
        }
        if let stall {
            return ["Next: diagnose. \(stall). `just parts pass diagnose \(subject.name) \"<what is wrong at the root, and what the next pass will try>\"`; no pass begins until it is recorded."]
        }
        let last = passes.last.map { " The last pass, `\($0.name)`, was \($0.end == "keep" ? "kept" : "dropped"): \($0.fault ?? "")" } ?? ""
        return ["No pass is in flight.\(last)"]
    }
}
