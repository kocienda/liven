// What the app does with a file written in names Liven no longer writes. The engine draws such a file as it stands
// (`Upgrade`); the app, which saves every edit at once, would write the new names on the first edit, so it never
// edits one before the user has said what becomes of it. A document opened from an old file holds the upgraded file
// and a pending upgrade, and a sheet offers Save, Save As… or Close. Until one is chosen nothing is written.

import Foundation
import LivenKit

public enum Upgrading {
    /// An upgrade the document holds and has not saved: what was renamed, and the file's text as it was read, which
    /// is what the disk holds until the user chooses.
    public struct Pending: Equatable {
        public let report: Upgrade.Report
        public let asRead: String

        public init(report: Upgrade.Report, asRead: String) {
            self.report = report
            self.asRead = asRead
        }
    }

    /// The upgrade `loaded` waits on; nil for a file already in today's names, and for one the app cannot write.
    public static func pending(_ loaded: LoadedScene) -> Pending? {
        guard !loaded.upgrade.isEmpty, let asRead = loaded.asRead else { return nil }
        return Pending(report: loaded.upgrade, asRead: asRead)
    }

    /// The most addresses a line lists before it counts the rest.
    static let listed = 6

    /// The sheet's title for the file named `name`.
    public static func title(_ name: String) -> String { "\(name) uses names Liven no longer writes" }

    /// One line for each old key renamed, in the order first met, with the tables it was renamed in.
    public static func lines(_ report: Upgrade.Report) -> [String] {
        var order: [String] = [], groups: [String: (new: String, addresses: [String])] = [:]
        for r in report.renamed {
            if groups[r.old] == nil { order.append(r.old) }
            groups[r.old, default: (r.new, [])].addresses.append(r.address)
        }
        return order.map { old in
            let group = groups[old]!
            let more = group.addresses.count - listed
            let shown = group.addresses.prefix(listed).joined(separator: ", ") + (more > 0 ? ", and \(more) more" : "")
            return "`\(old)` is now `\(group.new)` (\(shown))"
        }
    }

    /// The sheet's text: what was renamed, then what the buttons do.
    public static func text(_ report: Upgrade.Report) -> String {
        (lines(report) + ["", "Save writes the new names over the file. Close leaves it as it is."]).joined(separator: "\n")
    }

    public static let save = "Save"
    public static let saveAs = "Save As…"
    public static let close = "Close"

    /// The sheet's buttons in order. Save As… is a scene's: the app has none for a cast member, and an untitled
    /// scene is saved to a place of its own by Save.
    public static func buttons(saveAs offered: Bool) -> [String] { offered ? [save, saveAs, close] : [save, close] }

    /// Save: the upgraded file written over the bytes it was read from, refused where the disk has changed since.
    /// Answers the file as now held.
    public static func save(_ file: SceneFile) throws -> SceneFile {
        var file = file
        try file.save()
        return file
    }

    /// Save As…: the scene at `scene` copied to `to` as the app's Save As… copies it, its cast members, pictures and
    /// bindings beside the copy, and the copy then written in today's names. The old file is untouched. `replace` is
    /// asked about the files beside the copy that are there already and differ; declining writes nothing and answers
    /// nil. Answers the copy and what could not be carried.
    public static func saveAs(_ scene: URL, to: URL, styles: URL?, replace: ([URL]) -> Bool = { _ in true }) throws -> (file: SceneFile, left: [String])? {
        let copy = try TemplateCopy.saveAs(scene, to: to, styles: styles)
        guard replace(copy.differing) else { return nil }
        try copy.perform()
        var (file, _) = try SceneFile.upgraded(contentsOf: to)
        try file.save()
        return (file, copy.left)
    }

    /// What a change seen on disk means to a document holding a pending upgrade: the disk is compared with the text
    /// as read, never with the upgraded text the document holds, so the file standing as it was is nothing new.
    public static func seen(sceneOnDisk: String?, pending: Pending, othersChanged: Bool) -> Editing.Seen {
        guard let sceneOnDisk, sceneOnDisk == pending.asRead else { return .outside }
        return othersChanged ? .others : .nothing
    }

    /// The values of a file other than the open document, in today's names, the file left as written (`Upgrade`). A
    /// file the step refuses is read as written.
    public static func values(of file: SceneFile) -> [String: Any] {
        (try? Upgrade.values(of: file)) ?? file.values
    }

    /// Parsed values, a `.json` scene's, in today's names.
    public static func values(_ values: [String: Any]) -> [String: Any] {
        (try? Upgrade.values(values)) ?? values
    }
}
