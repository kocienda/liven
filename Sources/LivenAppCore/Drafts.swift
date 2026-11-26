// Where a new scene lives before it has a name: File ▸ New and New from Template… write it here, one folder a
// scene, so it opens at once with no Save panel first. The app edits a scene by writing its file, so even an
// untitled scene has one; it is kept in Liven's Application Support folder, the document is an AppKit draft, and
// the first Save, or the close that asks for one, puts it where the user says and removes its folder here.

import Foundation
import LivenKit

public struct Drafts {
    /// `~/Library/Application Support/Liven/Drafts`.
    public let root: URL

    public init(root: URL? = nil) {
        if let root {
            self.root = root
            return
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support")
        self.root = support.appendingPathComponent("Liven/Drafts", isDirectory: true)
    }

    /// Whether `scene` is a draft: a file in a folder of its own directly under the root.
    public func contains(_ scene: URL) -> Bool {
        scene.standardizedFileURL.deletingLastPathComponent().deletingLastPathComponent().path == root.standardizedFileURL.path
    }

    /// The name a new draft takes: "Untitled", then "Untitled 2" and up, the first that no open document shows.
    public static func name(taken: [String]) -> String {
        let taken = Set(taken)
        if !taken.contains("Untitled") { return "Untitled" }
        var n = 2
        while taken.contains("Untitled \(n)") { n += 1 }
        return "Untitled \(n)"
    }

    /// A new draft holding `text`, named `name` with the extension `ext`, in a folder of its own.
    public func make(_ text: String, name: String, ext: String = SceneFiles.own) throws -> URL {
        let scene = try place(name: name, ext: ext)
        try text.write(to: scene, atomically: true, encoding: .utf8)
        return scene
    }

    /// Where a new draft named `name` with the extension `ext` is to be written, its folder made and empty.
    public func place(name: String, ext: String = SceneFiles.own) throws -> URL {
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(name).appendingPathExtension(ext)
    }

    /// The folder a draft was made in, with everything put beside it, removed. A file that is not a draft is left.
    public func remove(_ scene: URL) {
        guard contains(scene) else { return }
        try? FileManager.default.removeItem(at: scene.deletingLastPathComponent())
    }
}
