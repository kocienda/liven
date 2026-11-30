import Foundation
import LivenKit

/// The Data section of the Document pane: one row per list the scene draws from, its name and a line saying how
/// many items of which kind and where they came from.
public enum DataListing {
    public struct Row: Equatable {
        /// The data's name, as `each` and the list functions name it.
        public let name: String
        /// `4 rows · team.csv`, `3 numbers · in the scene`, `5 rows · s.data.json`, `2 points · handed in`.
        public let detail: String
    }

    /// The scene's lists, by name; none for a drawing that has no data, a pile among them.
    public static func rows(of drawing: Drawing) -> [Row] {
        guard drawing is Scene else { return [] }
        let given = drawing.env.referral?.given ?? [:]
        return drawing.env.data.entries.map { entry in
            // A list a referred file gives says which file it is in.
            let from: String
            if case .scene = entry.source, let url = given["data.\(entry.name)"] { from = "in \(url.lastPathComponent)" } else { from = source(entry.source) }
            return Row(name: entry.name, detail: "\(counted(entry.list)) · \(from)")
        }
    }

    /// How many items of which kind: `4 rows`, `1 number`, `0 items` for an empty list of no kind.
    static func counted(_ list: DataList) -> String {
        let word: String
        switch list.kind {
        case .rows?: word = "row"
        case .numbers?: word = "number"
        case .points?: word = "point"
        case .words?: word = "word"
        case nil: word = "item"
        }
        return "\(list.count) \(word)\(list.count == 1 ? "" : "s")"
    }

    /// Where the list came from: `in the scene`, a file's name, or `handed in`.
    static func source(_ source: SceneData.Source) -> String {
        switch source {
        case .scene: return "in the scene"
        case .file(let url), .beside(let url): return url.lastPathComponent
        case .handed: return "handed in"
        }
    }
}
