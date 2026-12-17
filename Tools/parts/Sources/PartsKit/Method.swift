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
    /// The check: its report, a line each, and whether it passed.
    func check() throws -> (report: [String], passed: Bool)
    /// What the check cannot hold, a line each, printed with every check and at the user's raw look.
    var cannotCheck: [String] { get }
    /// Draws, beside the stills, the pictures the user's raw look shows, and says what it could not draw.
    @discardableResult func drawOverlays() -> [String]
    /// What the user is shown at their raw look, a line each: the pictures by path, what was set aside, what was typed
    /// by eye and what the check cannot hold. It waits on no check.
    func rawShowing() -> [String]
}

public enum Methods {
    public static let names = [CageGridMethod.name]

    public static func make(_ name: String, subject: Subject) -> AimMethod? {
        switch name {
        case CageGridMethod.name: return CageGridMethod(subject: subject)
        default: return nil
        }
    }
}

extension FileManager {
    func modified(_ path: String) -> Date? { (try? attributesOfItem(atPath: path))?[.modificationDate] as? Date }
}
