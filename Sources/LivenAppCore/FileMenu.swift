// The File menu as a table: its commands in order, each with its title and key equivalent, and the exports its Export
// submenu holds. The app builds the menu from this, one item a case, so what the menu holds is said, and counted, where
// a test can read it. Open Recent is not here: AppKit puts its own in after Open… for a document-based app.

import Foundation

public enum FileMenu {
    public static let title = "File"

    /// The File menu's own items, in the menu's order.
    public enum Command: CaseIterable, Sendable {
        case new, newCastMember
        case open, close, save, saveAs
        case importFile
        case export

        public var title: String {
            switch self {
            case .new: return "New"
            case .newCastMember: return "New Cast Member…"
            case .open: return "Open…"
            case .close: return "Close"
            case .save: return "Save…"
            case .saveAs: return "Save As…"
            case .importFile: return Importing.title
            case .export: return Export.menuTitle
            }
        }

        /// The key pressed with Command, or none.
        public var key: String {
            switch self {
            case .new: return "n"
            case .open: return "o"
            case .close: return "w"
            case .save, .saveAs: return "s"
            case .importFile: return "i"
            default: return ""
            }
        }

        public var shift: Bool {
            switch self {
            case .saveAs, .importFile: return true
            default: return false
            }
        }

        public var option: Bool { self == .importFile }

        /// Whether a rule stands above the item: the items between two rules are one group.
        public var startsGroup: Bool {
            switch self {
            case .open, .save, .importFile, .export: return true
            default: return false
            }
        }
    }

    /// The Export submenu's items, in its order.
    public enum Export: CaseIterable, Sendable {
        case video, frames, frame, stills, shots, storyboard, folder

        /// The submenu's own title, which is the File item's.
        public static let menuTitle = "Export"

        public var title: String {
            switch self {
            case .video: return "Video…"
            case .frames: return "Frames…"
            case .frame: return "Frame…"
            case .stills: return "Stills…"
            case .shots: return "Shots…"
            case .storyboard: return "Storyboard…"
            case .folder: return "Folder…"
            }
        }

        /// The key pressed with Command, or none.
        public var key: String {
            switch self {
            case .video, .frames, .frame: return "e"
            default: return ""
            }
        }

        public var shift: Bool { self == .frames }
        public var option: Bool { self == .frame }
    }
}
