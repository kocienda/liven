// What a file dragged onto a movie's window does: one table, decided by where it lands and whether the movie is blank
// (`Development.isBlank`). The prompt's strip and its text are the two places a user aims at, so a file there is
// attached or linked; everywhere else is the window, and the window imports. A movie under way places what is already
// a cast file where it is dropped, and the Cast takes a picture, a font or a drawing into the part it lands on.
// No view inside the window refuses a file the window would import, and only an export refuses a drop at all.
import Foundation
import LivenKit

public enum DropRouting {
    /// Where in the window a file lands.
    public enum Surface: Equatable, Sendable {
        /// The Stage, the Score, the Storyboard, the inspector, the toolbar: the window itself.
        case window
        /// The assistant's transcript, or anywhere in the assistant but the prompt.
        case transcript
        /// The strip of attachments under the prompt.
        case strip
        /// The prompt's text.
        case promptText
        /// The Cast, over one of its parts.
        case castPart
        /// The Cast, off its parts.
        case cast
        /// The Breakdown tab.
        case breakdown
        /// The Script.
        case script
    }

    /// What becomes of one dropped file.
    public enum Fate: Equatable, Sendable {
        /// Imported, with the rest of the drop, by the one door a file comes in by.
        case imported
        /// Placed where it was dropped: a cast member used, a picture drawn, a style named.
        case placed
        /// Copied into the Cast part it landed on.
        case joinsPart
        /// Attached to the prompt.
        case attached
        /// Linked in the prompt's text.
        case linked
    }

    /// What `file` does dropped on `surface` of a movie that is `blank` or under way. `placement` says whether the file
    /// is a cast file of the movie or the library (`Importing.isPlacement`) and `joinsPart` whether it is a picture, a
    /// font or a drawing a Cast part takes. A file Liven writes is placed even on a blank movie, since importing can
    /// only refuse it.
    public static func fate(on surface: Surface, blank: Bool, placement: Bool, liven: Bool, joinsPart: Bool) -> Fate {
        switch surface {
        case .strip: return .attached
        case .promptText: return .linked
        case .transcript, .breakdown, .script: return .imported
        case .castPart:
            if blank { return liven ? .placed : .imported }
            if joinsPart { return .joinsPart }
            return placement ? .placed : .imported
        case .window, .cast:
            if blank { return liven ? .placed : .imported }
            return placement ? .placed : .imported
        }
    }

    /// `fate` for a file on disk, read from what it is.
    public static func fate(of file: URL, on surface: Surface, blank: Bool, scene: URL, library: Library?) -> Fate {
        let placement = Importing.isPlacement(file, scene: scene, library: library)
        return fate(on: surface, blank: blank, placement: placement, liven: isLivenFile(file),
                    joinsPart: Cast.isFont(file) || Cast.isImage(file))
    }

    /// A file Liven itself writes or carries: a built-in member's file, a movie, or a cast member's or style's `.toml`.
    static func isLivenFile(_ file: URL) -> Bool {
        Cast.builtInName(of: file) != nil || ["toml", SceneFiles.own].contains(file.pathExtension.lowercased())
    }

    /// Whether a drop is taken at all: always, but while the movie is exporting.
    public static func takes(exporting: Bool) -> Bool { !exporting }

    /// The words over a blank movie's window while files are dragged over it.
    public static let dropToImport = "Drop to import"
}
