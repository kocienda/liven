// The About panel's credits: the work Liven carries that is not its own, each with its license and where its full
// text is, as THIRD-PARTY-NOTICES.md names it.

import Foundation
import LivenKit

public enum AboutCredits {
    /// One credit: its line, and the words in it that open the full license.
    public struct Credit: Equatable, Sendable {
        public let line: String
        public let link: String
        public let license: URL?
    }

    /// IBM Plex, the faces a scene's text is drawn in by default.
    public static let plex = Credit(
        line: "IBM Plex, © IBM Corp., licensed under the SIL Open Font License 1.1.",
        link: "SIL Open Font License 1.1",
        license: FontCatalog.builtInLicense)

    /// Every credit, in the order the panel shows them.
    public static let all: [Credit] = [plex]

    /// The notices file the app carries in `Contents/Resources`, where there is one.
    public static func notices(in bundle: Bundle = .main) -> URL? {
        bundle.url(forResource: "THIRD-PARTY-NOTICES", withExtension: "md")
    }
}
