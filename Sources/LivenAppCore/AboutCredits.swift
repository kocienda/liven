// The About panel's credits: the work Liven carries that is not its own, each with its license and where its full
// text is, as THIRD-PARTY-NOTICES.md names it, and the ideas its laws of motion apply, credited as docs/motion.md's
// Sources section credits them.

import Foundation
import LivenKit

public enum AboutCredits {
    /// One credit: its line, and the words in it that open the full license.
    public struct Credit: Equatable, Sendable {
        public let line: String
        public let link: String?
        public let license: URL?
        /// The words in the line set in italics, a book's title.
        public let italic: String?

        public init(line: String, link: String? = nil, license: URL? = nil, italic: String? = nil) {
            self.line = line
            self.link = link
            self.license = license
            self.italic = italic
        }
    }

    /// IBM Plex, the faces a scene's text is drawn in by default.
    public static let plex = Credit(
        line: "IBM Plex, © IBM Corp., licensed under the SIL Open Font License 1.1.",
        link: "SIL Open Font License 1.1",
        license: FontCatalog.builtInLicense)

    /// The book the laws of motion apply the ideas of. Its studio's name is written inside the title alone.
    public static let motion = Credit(
        line: "Laws of motion after the principles of animation named by Frank Thomas and Ollie Johnston in Disney Animation: The Illusion of Life (1981).",
        italic: "Disney Animation: The Illusion of Life")

    /// Every credit, in the order the panel shows them.
    public static let all: [Credit] = [plex, motion]

    /// The notices file the app carries in `Contents/Resources`, where there is one.
    public static func notices(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "THIRD-PARTY-NOTICES", withExtension: "md")
    }
}
