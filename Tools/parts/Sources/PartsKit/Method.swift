import Foundation

/// How one kind of subject makes its aim: the files it wants, how they are drawn, what of the aim it can check and,
/// as plainly, what it cannot. The core asks a method these things and knows nothing else of contours, cages or
/// views' movies.
public protocol AimMethod {
    /// The name a subject's spec gives it.
    var name: String { get }
    /// The folder of the aim's tracked files.
    var folder: String { get }
    /// Where the aim's stills are drawn, a `<view>.png` each.
    var stills: String { get }
    /// The movie of the aim in one declared view, which the tool draws into its still (`Sheets.drawAim`), read with
    /// the method's folder as its props.
    func movie(_ view: String) -> String
    /// Every file the aim is made of, read into the subject's digest.
    func digestFiles() -> [String]
    /// A digest of the construction alone, less what a mend changes.
    func construction() -> String
    /// Where to change the construction, said when the same construction has been mended too often.
    var constructionHint: String { get }
    /// The next thing to make or draw before the aim can be checked, or nil when it is made and drawn.
    func nextRung() -> String?
    /// The commands the method adds, besides `check`.
    var commands: [String] { get }
    func run(_ command: String) throws -> [String]
    /// The check: its report, a line each, whether it passed by the method's own measure, and what it held.
    func check() throws -> MethodCheck
    /// What the aim as written holds the check to, read from its files and drawing nothing, so the user's raw look can
    /// record it before any check is run.
    func holding() -> Holding
    /// What the check cannot hold, a line each, printed with every check and at the user's raw look.
    var cannotCheck: [String] { get }
    /// Draws, beside the stills, the pictures the user's raw look shows, and says what it could not draw.
    @discardableResult func drawOverlays() -> [String]
    /// What the user is shown at their raw look, a line each: the pictures by path, what was set aside, what was typed
    /// by eye and what the check cannot hold. It waits on no check.
    func rawShowing() -> [String]
}

/// How much of the aim a check holds it to, said through any method: what was held, what was set aside, and which
/// declared views went unchecked. A check that held nothing does not pass, whatever the method says.
public struct Holding: Equatable {
    /// Each thing held, a short line each, in the method's own words.
    public var held: [String]
    /// Each thing set aside, with the reason written for it.
    public var setAside: [String]
    /// The declared views whose shape the check did not hold.
    public var unchecked: [String]

    public init(held: [String], setAside: [String], unchecked: [String]) {
        self.held = held
        self.setAside = setAside
        self.unchecked = unchecked
    }

    /// The fields a check's or a raw look's ledger line carries.
    public var fields: String {
        "held=\(held.count) aside=\(setAside.count) unchecked=\(unchecked.isEmpty ? "none" : unchecked.joined(separator: ","))"
    }
}

/// A method's check: its report, its own verdict and what it held.
public struct MethodCheck {
    public var report: [String]
    public var passed: Bool
    public var holding: Holding

    public init(report: [String], passed: Bool, holding: Holding) {
        self.report = report
        self.passed = passed
        self.holding = holding
    }
}

extension Subject {
    /// Runs the subject's check and records it in the ledger with what it held: the lines to print, and the verdict,
    /// a fail where the method's own measure failed or where the check held nothing.
    public func runCheck(date: String) throws -> (lines: [String], passed: Bool) {
        let method = try requireMethod()
        try FileManager.default.createDirectory(atPath: scratch, withIntermediateDirectories: true)
        let result = try method.check()
        let holding = result.holding
        var lines = result.report
        if holding.held.isEmpty {
            lines.append("FAIL the check held nothing of the aim: with every curve set aside and no view's shape checked, there is no check")
        }
        let passed = result.passed && !holding.held.isEmpty
        var ledger = Ledger(subject: self)
        try ledger.recordCheck(passed: passed, digest: digest(), fields: holding.fields, date: date)
        lines.append("held \(holding.held.count):")
        lines += holding.held.map { "  - \($0)" }
        lines.append("set aside \(holding.setAside.count):")
        lines += holding.setAside.map { "  - \($0)" }
        lines.append("views not checked: \(holding.unchecked.isEmpty ? "none" : holding.unchecked.joined(separator: ", "))")
        lines.append("cannot check, by the method \(method.name):")
        lines += method.cannotCheck.map { "  - \($0)" }
        lines.append(passed ? "check: pass" : "check: FAIL")
        return (lines, passed)
    }
}

public enum Methods {
    public static let names = [CageGridMethod.name, TargetMethod.name]

    public static func make(_ name: String, subject: Subject) -> AimMethod? {
        switch name {
        case CageGridMethod.name: return CageGridMethod(subject: subject)
        case TargetMethod.name: return TargetMethod(subject: subject)
        default: return nil
        }
    }
}

extension FileManager {
    func modified(_ path: String) -> Date? { (try? attributesOfItem(atPath: path))?[.modificationDate] as? Date }
}
