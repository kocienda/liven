// `&` in the prompt: the faces a scene may name, offered as the user types, each under where it was found, with its
// family beside it and its name set in the face itself. What is written is the PostScript name, which is what a text
// shape's `font` takes and holds no space; the row and the chip show the name a person reads. The folders are read
// again as they change, so a font file added meanwhile is offered; the Mac's faces are read once.
import CoreGraphics
import Foundation
import LivenKit
import Underling

/// The `&` provider over the scene's `fonts/`, the library's, the faces built in and the Mac's.
public final class FontCompletion: UnderlingCompletionProvider {
    /// `fonts/` beside the scene; nil for a window with no scene, which offers Shared and the Mac alone.
    public let beside: URL?
    /// The library's `fonts/`.
    public let library: URL?

    public init(scene: URL?, library: Library?) {
        beside = scene.map { Cast.fontsFolder(of: $0) }
        self.library = library?.folder(.fonts)
    }

    public var trigger: Character { "&" }
    public var sections: [String] { FontCatalog.Place.allCases.map(Self.section) }

    /// The heading a place's faces are listed under.
    public static func section(_ place: FontCatalog.Place) -> String {
        switch place {
        case .scene: return Cast.internalPart
        case .library: return Cast.externalPart
        case .builtIn: return Cast.builtInPart
        case .mac: return "On This Mac"
        }
    }

    /// The built-in faces and the Mac's, read once: there are a great many, and they do not change under a window.
    private static let mac: [FontCatalog.Face] = FontCatalog().faces.filter { named($0.name) }

    private let lock = NSLock()
    private var stamp = ""
    private var carried: [FontCatalog.Face] = []
    /// What the faces give the list and the chips, worked out once for each reading of the folders: every face, its
    /// item and its ranking key, and each face by name.
    private var listed: (all: [FontCatalog.Face], items: [UnderlingCompletionItem], keys: [UnderlingCompletion.RankKey],
                         byName: [String: FontCatalog.Face])?

    /// The font files of the two folders with when each was last written, which says whether to read them again.
    private func folders() -> String {
        [beside, library].compactMap { $0 }.map { folder in
            let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted()
            return names.filter { FontCatalog.extensions.contains(($0 as NSString).pathExtension.lowercased()) }.map { name in
                let file = folder.appendingPathComponent(name)
                let date = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
                return "\(file.path) \(date?.timeIntervalSinceReferenceDate ?? 0)"
            }.joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    /// Every face `&` may name, each PostScript name once: the scene's, Shared's, the built-in, then the Mac's, a
    /// nearer place's face standing for a later one's of the same name, as the engine finds it.
    public func faces() -> [FontCatalog.Face] { listing().all }

    private func listing() -> (all: [FontCatalog.Face], items: [UnderlingCompletionItem], keys: [UnderlingCompletion.RankKey],
                               byName: [String: FontCatalog.Face]) {
        lock.lock()
        defer { lock.unlock() }
        let now = folders()
        if now != stamp || (carried.isEmpty && !now.isEmpty) {
            carried = FontCatalog(beside: beside, library: library).carried.filter { Self.named($0.name) }
            stamp = now
            listed = nil
        }
        if let listed { return listed }
        let have = Set(carried.map { $0.name.lowercased() })
        let all = carried + Self.mac.filter { !have.contains($0.name.lowercased()) }
        let items = all.map { UnderlingCompletionItem(name: $0.name, detail: $0.family, section: Self.section($0.place), title: $0.display) }
        let made = (all, items, items.map(UnderlingCompletion.RankKey.init),
                    Dictionary(all.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first }))
        listed = made
        return made
    }

    /// The face a typed name is, by its PostScript name exactly.
    public func face(named name: String) -> FontCatalog.Face? { listing().byName[name] }

    /// One item a face: its PostScript name written, the name a person reads shown, its family beside it.
    public func items() -> [UnderlingCompletionItem] { listing().items }

    /// The faces ranked for a query with keys worked out once, since there are a great many.
    public func ranked(for query: String) -> [UnderlingCompletionItem]? {
        let listed = listing()
        return UnderlingCompletion.rank(listed.items, keys: listed.keys, query: query)
    }

    public func knows(_ name: String) -> Bool { face(named: name) != nil }

    public func title(of name: String) -> String? { face(named: name)?.display }

    /// A PostScript name holds no space; a letter of any case, a digit, a hyphen or an underscore may stand in one
    /// here. A dot may not, so that a sentence may end on a name.
    public func isNameCharacter(_ c: unichar) -> Bool { Self.isNameCharacter(c) }

    static func isNameCharacter(_ c: unichar) -> Bool {
        (c >= 0x61 && c <= 0x7A) || (c >= 0x41 && c <= 0x5A) || (c >= 0x30 && c <= 0x39) || c == 0x2D || c == 0x5F
    }

    /// Whether a name can be typed whole after `&`; a face whose name holds anything else is not offered.
    static func named(_ name: String) -> Bool { !name.isEmpty && name.utf16.allSatisfy(isNameCharacter) }

    /// One frame: the face's readable name set in the face itself, as much of it as reads in a square that small,
    /// which is its first two letters; the row beside it says the name whole.
    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        guard let face = face(named: item.name), let picture = LibraryPictures.name(of: face, words: String(face.display.prefix(2))),
              let square = CastCompletion.square(picture, pixels: Int((side * scale).rounded())) else { return [] }
        return [square]
    }
}

/// What the AI is told of each `&name` a prompt mentions.
public enum FontMentions {
    /// Each distinct known `&name` in the prompt, in the order it first appears, as one line saying which face it
    /// is, its family, where it was found and how a scene writes it.
    public static func definitions(in prompt: String, fonts: FontCompletion) -> [String] {
        let ranges = UnderlingCompletion.chips(in: prompt, trigger: fonts.trigger, knows: fonts.knows, names: fonts.isNameCharacter)
        var seen: Set<String> = []
        var out: [String] = []
        for range in ranges {
            let name = String((prompt as NSString).substring(with: range).dropFirst())
            guard seen.insert(name).inserted, let face = fonts.face(named: name) else { continue }
            out.append(line(face))
        }
        return out
    }

    static func line(_ face: FontCatalog.Face) -> String {
        let file = face.file?.lastPathComponent
        let found: String
        switch face.place {
        case .scene:
            found = "found beside the movie, in `fonts/\(file ?? "")`"
        case .library:
            found = "found in Shared, in the library's `fonts/\(file ?? "")`, where the movie finds it too; take the font beside the movie for the movie to carry it"
        case .builtIn:
            found = "built into Liven, so the movie draws in it on every Mac"
        case .mac:
            found = "found on this Mac, so the movie draws in it only on a Mac that has it"
        }
        return "`&\(face.name)` is the face \(face.display), of the family \(face.family), \(found). Write it on a text shape as `font = \"\(face.name)\"`."
    }
}
