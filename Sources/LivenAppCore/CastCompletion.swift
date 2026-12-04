// The cast's names as a completion offers them, each under its part with its kind and its note and a picture of it as
// the Cast panel draws it. It is read by the prompt's `#` (`MentionCompletion`, which lists it beside the script and
// the shots) and by the Script's `cast:` annotations, and is never registered on the entry itself. The cast is held
// as one snapshot in memory, read from its folders off the main thread: a keystroke reads the snapshot and never a
// file. Every half second at most, a keystroke's ask also has the folders' listings looked at off the main thread, and
// where a member was added, renamed, changed or removed the snapshot is read again and `onChange` says so; what a sent
// prompt makes of each `#name` is `CastList.named(inHash:shots:)`, read from the folders as it is sent.
import CoreGraphics
import Foundation
import LivenKit
import Underling

/// The cast's names over a scene's cast, Shared's and the cast members Liven carries, read after `#`.
public final class CastCompletion: UnderlingCompletionProvider {
    /// The scene whose folder is This Scene; nil for a window with no scene, which offers Shared alone.
    public let scene: URL?
    public let library: Library?
    /// The style a cast member's picture is drawn in, and where styles are looked up, as the Cast panel draws them.
    public let style: String?
    public let styles: URL?

    /// Called on the main thread when a fresh read of the folders changed the cast, so a list or chips showing it
    /// are drawn again.
    public var onChange: (() -> Void)?

    /// The cast as last read: each member once, and their names.
    struct Snapshot {
        let stamp: String
        let entries: [CastList.Entry]
        let names: Set<String>
    }

    /// How long a snapshot is used before a keystroke's ask has the folders looked at again.
    static let recheck: TimeInterval = 0.5

    /// Where the folders are read, one read at a time, so an ask waiting for the first read waits on the one running.
    private let reading = DispatchQueue(label: "liven.cast-completion", qos: .userInitiated)
    private let lock = NSLock()
    private var snapshot: Snapshot?
    private var checked = Date.distantPast
    private var checking = false
    /// How many times the members' files were read, for tests: a keystroke reads none.
    private(set) var reads = 0

    /// `earlier`, a completion over the same scene and library, gives its snapshot, so a completion made again as the
    /// scene reloads answers at once and reads the folders off the main thread.
    public init(scene: URL?, library: Library?, style: String? = nil, styles: URL? = nil, carrying earlier: CastCompletion? = nil) {
        self.scene = scene
        self.library = library
        self.style = style
        self.styles = styles
        if let earlier, earlier.scene == scene, earlier.library?.folder == library?.folder {
            snapshot = earlier.current()
        }
        lock.withLock { checking = true }
        refresh()
    }

    public var trigger: Character { "#" }
    public var sections: [String] { [CastList.Entry.Part.scene.title, CastList.Entry.Part.shared.title, CastList.Entry.Part.builtIn.title] }

    /// The cast as it was last read, each name once: This Scene's member where both parts have one.
    func entries() -> [CastList.Entry] { cast().entries }

    /// One item a member, under its part, with its kind and its note.
    public func items() -> [UnderlingCompletionItem] {
        entries().map { UnderlingCompletionItem(name: $0.name, detail: Self.detail($0), section: $0.part.title) }
    }

    static func detail(_ entry: CastList.Entry) -> String {
        entry.note.map { "\(entry.kind.word) · \($0)" } ?? entry.kind.word
    }

    /// The cast's names as last read: what `knows` asks of every `#` token each time the entry redraws its chips,
    /// so a keystroke reads no file.
    func names() -> Set<String> { cast().names }

    private func current() -> Snapshot? { lock.withLock { snapshot } }

    /// The snapshot, with the folders looked at again off the main thread where it is due; read now only where none
    /// was ever read, waiting on a read already running.
    private func cast() -> Snapshot {
        if let shot = current() {
            let due: Bool = lock.withLock {
                guard !checking, Date().timeIntervalSince(checked) >= Self.recheck else { return false }
                checking = true
                return true
            }
            if due { refresh() }
            return shot
        }
        return reading.sync { read() }
    }

    /// Looks at the folders off the main thread and reads them again where they changed, saying so on the main thread.
    private func refresh() {
        reading.async { [weak self] in
            guard let self else { return }
            let before = self.current()?.stamp
            let shot = self.read()
            self.lock.withLock {
                self.checking = false
                self.checked = Date()
            }
            guard before != nil, shot.stamp != before else { return }
            DispatchQueue.main.async { [weak self] in self?.onChange?() }
        }
    }

    /// The snapshot as the folders now stand: the one held where their stamp has not moved, else read again. Runs on
    /// `reading` alone.
    private func read() -> Snapshot {
        let stamp = Self.stamp(scene: scene, library: library)
        if let shot = current(), shot.stamp == stamp { return shot }
        var seen = Set<String>()
        let entries = CastList.read(scene: scene, library: library).entries.filter { seen.insert($0.name).inserted }
        let shot = Snapshot(stamp: stamp, entries: entries, names: Set(entries.map(\.name)))
        lock.withLock {
            snapshot = shot
            reads += 1
        }
        return shot
    }

    /// What says the cast changed, read from listings and dates alone: the movie file, which names its style and
    /// pictures, and each file of the folders its members come from, with when each was last written.
    static func stamp(scene: URL?, library: Library?) -> String {
        var folders: [URL] = []
        if let scene { folders += [Library.propsFolder(of: scene), Cast.picturesFolder(of: scene), Cast.fontsFolder(of: scene)] }
        if let library {
            folders += [library.folder(.props), library.folder(.pictures), library.folder(.fonts), library.folder(.styles)]
            let styles = library.folder(.styles)
            let looks = (try? FileManager.default.contentsOfDirectory(atPath: styles.path)) ?? []
            folders += looks.sorted().map { styles.appendingPathComponent($0).appendingPathComponent("props") }
        }
        func written(_ url: URL) -> String {
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            return "\(url.path) \(date?.timeIntervalSinceReferenceDate ?? 0)"
        }
        var lines = scene.map { [written($0)] } ?? []
        for folder in folders {
            let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { !$0.hasPrefix(".") }
            lines += names.sorted().map { written(folder.appendingPathComponent($0)) }
        }
        return lines.joined(separator: "\n")
    }

    public func knows(_ name: String) -> Bool { names().contains(name) }

    /// A member's name is its file's, so a letter of any case, a digit, a hyphen, an underscore or a dot may stand in
    /// it; a space may not, since the word ends there.
    public func isNameCharacter(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.alphanumerics.contains(scalar) || c == 0x2D || c == 0x5F || c == 0x2E
    }

    /// One frame: the member's picture as the Cast panel draws it, fitted whole into the square.
    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        guard let entry = entries().first(where: { $0.name == item.name }), let file = entry.file else { return [] }
        let picture: CGImage?
        switch entry.kind {
        case .castMember: picture = LibraryPictures.castMember(file, style: style, styles: styles)
        case .picture: picture = LibraryPictures.picture(file)
        case .font: picture = LibraryPictures.font(file)
        }
        guard let picture, let square = Self.square(picture, pixels: Int((side * scale).rounded())) else { return [] }
        return [square]
    }

    /// `image` drawn whole at the middle of a clear square of `pixels` a side, as large as fits.
    static func square(_ image: CGImage, pixels: Int) -> CGImage? {
        guard pixels > 0, image.width > 0, image.height > 0,
              let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let scale = min(Double(pixels) / Double(image.width), Double(pixels) / Double(image.height))
        let w = Double(image.width) * scale, h = Double(image.height) * scale
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (Double(pixels) - w) / 2, y: (Double(pixels) - h) / 2, width: w, height: h))
        return context.makeImage()
    }
}
