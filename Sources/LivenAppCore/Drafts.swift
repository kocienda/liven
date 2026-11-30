// Where a new scene lives before it has a name: File ▸ New and New from Template… write it here, one folder a
// scene, so it opens at once with no Save panel first. The app edits a scene by writing its file, so even an
// untitled scene has one; it is kept in Liven's Application Support folder as the document's backing file, never
// its own file: the document has no file URL, as an untitled document of any Mac app has none, and the first
// Save, or the close that asks for one, puts it where the user says and removes its folder here. A draft left by
// a quit that keeps its windows, a kill or a crash is opened again, untitled, when the app next starts.

import Foundation
import LivenKit

public struct Drafts {
    /// `~/Library/Application Support/Liven/Drafts`, the folder named for the running app (`Product`).
    public let root: URL

    public init(root: URL? = nil) {
        self.root = root ?? Drafts.standardRoot()
    }

    /// The drafts folder of the app named `product`.
    public static func standardRoot(product: String = Product.name) -> URL {
        Product.support(product: product).appendingPathComponent("Drafts", isDirectory: true)
    }

    /// Whether `scene` is a draft: a file in a folder of its own directly under the root.
    public func contains(_ scene: URL) -> Bool {
        scene.standardizedFileURL.deletingLastPathComponent().deletingLastPathComponent().path == root.standardizedFileURL.path
    }

    /// The name of every draft's backing file. The window's name, "Untitled" and then "Untitled 2", is AppKit's
    /// and is written nowhere.
    public static let fileName = "Untitled"

    /// A new draft holding `text`, with the extension `ext`, in a folder of its own.
    public func make(_ text: String, ext: String = SceneFiles.own) throws -> URL {
        let scene = try place(ext: ext)
        try text.write(to: scene, atomically: true, encoding: .utf8)
        return scene
    }

    /// Where a new draft with the extension `ext` is to be written, its folder made and empty.
    public func place(ext: String = SceneFiles.own) throws -> URL {
        let folder = root.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent(Drafts.fileName).appendingPathExtension(ext)
    }

    /// The folder a draft was made in, with everything put beside it, removed. A file that is not a draft is left.
    public func remove(_ scene: URL) {
        guard contains(scene) else { return }
        try? FileManager.default.removeItem(at: scene.deletingLastPathComponent())
    }

    /// Every draft on disk, oldest first: the scene file of each folder under the root. A folder holding no scene
    /// is left out.
    public func all() -> [URL] {
        let files = FileManager.default
        let folders = (try? files.contentsOfDirectory(at: root, includingPropertiesForKeys: [.creationDateKey, .isDirectoryKey])) ?? []
        let dated: [(scene: URL, made: Date)] = folders.compactMap { folder in
            guard (try? folder.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true else { return nil }
            let inside = ((try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                .filter(SceneFiles.isScene)
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            // A draft's file is "Untitled"; an older build numbered them, so any scene there will do.
            guard let scene = inside.first(where: { $0.deletingPathExtension().lastPathComponent == Drafts.fileName }) ?? inside.first else { return nil }
            let made = (try? folder.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
            return (scene, made)
        }
        return dated.sorted { ($0.made, $0.scene.path) < ($1.made, $1.scene.path) }.map(\.scene)
    }

    /// The drafts on disk that none of `held` is and no other running Liven has claimed: those no open document
    /// has, which a launch opens again.
    public func unheld(by held: [URL]) -> [URL] {
        let held = Set(held.map { $0.standardizedFileURL.path })
        return all().filter { !held.contains($0.standardizedFileURL.path) && !isClaimedElsewhere($0) }
    }

    /// The folder a draft was made in moved to the Trash, where it can be had back. A file that is not a draft is left.
    public func trash(_ scene: URL) {
        guard contains(scene) else { return }
        try? FileManager.default.trashItem(at: scene.deletingLastPathComponent(), resultingItemURL: nil)
    }

    /// The file in a draft's folder that says which running app has it open, by process id.
    private func owner(of scene: URL) -> URL {
        scene.deletingLastPathComponent().appendingPathComponent(".owner")
    }

    /// Says the process `pid` has the draft open, so another Liven starting beside it leaves the draft alone.
    public func claim(_ scene: URL, pid: Int32 = ProcessInfo.processInfo.processIdentifier) {
        guard contains(scene) else { return }
        try? String(pid).write(to: owner(of: scene), atomically: true, encoding: .utf8)
    }

    /// Whether a running process other than `pid` has claimed the draft. A claim by a process that has ended, as
    /// a killed app's is, counts for nothing.
    public func isClaimedElsewhere(_ scene: URL, pid: Int32 = ProcessInfo.processInfo.processIdentifier) -> Bool {
        guard let text = try? String(contentsOf: owner(of: scene), encoding: .utf8),
              let other = Int32(text.trimmingCharacters(in: .whitespacesAndNewlines)), other != pid, other > 0 else { return false }
        return kill(other, 0) == 0 || errno == EPERM
    }
}
