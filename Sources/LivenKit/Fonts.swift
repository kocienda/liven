import AppKit
import CoreText

/// The fonts a scene may name: the font files in `fonts/` beside the scene, then those in a library's `fonts/`, then
/// the faces installed on the Mac, an earlier place's face winning over a later one's of the same name. A font file
/// in either folder is registered for this process alone, so nothing is installed on the Mac, and its faces are
/// made from the file itself, so the nearest file is the one drawn whatever else the process has registered.
public final class FontCatalog {
    /// Where a face was found, nearest first.
    public enum Place: String, CaseIterable {
        case scene, library, mac

        /// The heading `liven fonts` lists a place's faces under.
        public var heading: String {
            switch self {
            case .scene: return "beside the scene"
            case .library: return "the library"
            case .mac: return "this Mac"
            }
        }
    }

    /// One face: its PostScript name, which is what a `font` key and an `&name` write, its family, the name a
    /// person reads ("Snell Roundhand Bold"), and where it was found.
    public struct Face {
        public let name: String
        public let family: String
        public let display: String
        public let place: Place
        /// The font file, for a face carried in a `fonts/` folder; nil for one of the Mac's.
        public let file: URL?
        /// The face's style name within its family: "Regular", "Bold Italic".
        public let style: String
        let descriptor: CTFontDescriptor
        /// True for the system's own bold, which is made as a style's is and not from a descriptor.
        var system = false

        public func font(_ size: Double) -> NSFont {
            system ? NSFont.boldSystemFont(ofSize: size) : CTFontCreateWithFontDescriptor(descriptor, size, nil) as NSFont
        }

        init?(_ descriptor: CTFontDescriptor, place: Place, file: URL?) {
            func word(_ key: CFString) -> String? { CTFontDescriptorCopyAttribute(descriptor, key) as? String }
            guard let name = word(kCTFontNameAttribute) else { return nil }
            self.name = name
            family = word(kCTFontFamilyNameAttribute) ?? name
            display = word(kCTFontDisplayNameAttribute) ?? name
            style = word(kCTFontStyleNameAttribute) ?? ""
            self.place = place
            self.file = file
            self.descriptor = descriptor
        }
    }

    /// The file extensions a `fonts/` folder's fonts have.
    public static let extensions: Set<String> = ["ttf", "otf", "ttc", "otc"]

    /// The name a `font` may give for the system's own bold, as a style's `[type] font` may.
    public static let system = Style.systemFont

    /// `fonts/` beside the scene, and a library's `fonts/`.
    public let beside: URL?
    public let library: URL?
    /// The faces of the two folders' files, the scene's first, each PostScript name once.
    public let carried: [Face]

    public init(beside: URL? = nil, library: URL? = nil) {
        self.beside = beside
        self.library = library
        var faces: [Face] = []
        var seen: Set<String> = []
        for (folder, place) in [(beside, Place.scene), (library, Place.library)] {
            guard let folder else { continue }
            let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
            for name in names.sorted() where FontCatalog.extensions.contains((name as NSString).pathExtension.lowercased()) {
                let file = folder.appendingPathComponent(name).standardizedFileURL
                FontCatalog.register(file)
                let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
                for d in descriptors {
                    guard let face = Face(d, place: place, file: file), seen.insert(face.name.lowercased()).inserted else { continue }
                    faces.append(face)
                }
            }
        }
        carried = faces
    }

    /// The faces a font file holds, read from the file and registered nowhere: what a `font` may name once the file
    /// is in a `fonts/` folder. None for a file that is no font.
    public static func faces(in file: URL, place: Place = .scene) -> [Face] {
        let descriptors = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as? [CTFontDescriptor] ?? []
        return descriptors.compactMap { Face($0, place: place, file: file) }
    }

    private static var registered: Set<String> = []
    private static let lock = NSLock()

    /// Registers a font file for this process, once. A file the process already has is left as it is.
    private static func register(_ file: URL) {
        lock.lock()
        defer { lock.unlock() }
        guard registered.insert(file.resolvingSymlinksInPath().path).inserted else { return }
        CTFontManagerRegisterFontsForURL(file as CFURL, .process, nil)
    }

    /// Whether a descriptor is no face of the Mac's: one of a file this process registered from a `fonts/` folder,
    /// since another scene's carried font is not this scene's to name, or one whose file is gone, which is a font
    /// registered from a folder since removed (Core Text keeps those for the life of the process).
    private static func isCarried(_ descriptor: CTFontDescriptor) -> Bool {
        isCarried(CTFontDescriptorCopyAttribute(descriptor, kCTFontURLAttribute) as? URL)
    }

    private static func isCarried(_ file: URL?) -> Bool {
        guard let file else { return false }
        if !FileManager.default.fileExists(atPath: file.path) { return true }
        lock.lock()
        defer { lock.unlock() }
        return registered.contains(file.resolvingSymlinksInPath().path)
    }

    /// The Mac's face whose `attribute` is `name` exactly; nil where it has none.
    private static func installed(_ attributes: [CFString: String]) -> Face? {
        let asked = CTFontDescriptorCreateWithAttributes(attributes as CFDictionary)
        guard let found = CTFontDescriptorCreateMatchingFontDescriptor(asked, Set(attributes.keys.map { $0 as String }) as CFSet), !isCarried(found) else { return nil }
        guard let face = Face(found, place: .mac, file: nil) else { return nil }
        // Core Text answers a name it does not have with a face it does: only the very one asked for is a find.
        for (key, value) in attributes {
            let has = key == kCTFontNameAttribute ? face.name : key == kCTFontFamilyNameAttribute ? face.family : face.style
            guard has.caseInsensitiveCompare(value) == .orderedSame else { return nil }
        }
        return face
    }

    /// The face a `font` names: a PostScript name, or a family's name, which gives the family's regular face (its
    /// first where it has no regular). The scene's folder is asked first, then the library's, then the Mac. Nil
    /// where none has it.
    public func face(named name: String) -> Face? {
        if name == FontCatalog.system {
            var face = Face(NSFont.boldSystemFont(ofSize: 12).fontDescriptor as CTFontDescriptor, place: .mac, file: nil)
            face?.system = true
            return face
        }
        func same(_ a: String) -> Bool { a.caseInsensitiveCompare(name) == .orderedSame }
        for place in [Place.scene, .library] {
            let faces = carried.filter { $0.place == place }
            if let face = faces.first(where: { same($0.name) }) { return face }
            let family = faces.filter { same($0.family) }
            if let face = family.first(where: { $0.style == "Regular" }) ?? family.first { return face }
        }
        return FontCatalog.installed([kCTFontNameAttribute: name])
            ?? FontCatalog.installed([kCTFontFamilyNameAttribute: name, kCTFontStyleNameAttribute: "Regular"])
            ?? FontCatalog.installed([kCTFontFamilyNameAttribute: name])
    }

    /// A style's face at a size: the carried face of that name where a folder has one, else the Mac's exactly as
    /// `Style.type` makes it, and nil where neither has it, which is drawn in the system's bold. A face the process
    /// registered from another scene's folder is not this scene's, so it is not found.
    public func styleFont(_ style: Style, _ size: Double) -> NSFont? {
        if style.font == Style.systemFont { return NSFont.boldSystemFont(ofSize: size) }
        if let face = carried.first(where: { $0.name.caseInsensitiveCompare(style.font) == .orderedSame }) { return face.font(size) }
        guard let font = NSFont(name: style.font, size: size), !FontCatalog.isCarried(CTFontCopyAttribute(font as CTFont, kCTFontURLAttribute) as? URL) else { return nil }
        return font
    }

    /// Every face a scene may name, each PostScript name once: the scene's, the library's, then the Mac's by family
    /// and name. The system's own hidden faces are left out.
    public var faces: [Face] {
        var seen = Set(carried.map { $0.name.lowercased() })
        let all = CTFontCollectionCreateMatchingFontDescriptors(CTFontCollectionCreateFromAvailableFonts(nil)) as? [CTFontDescriptor] ?? []
        var mac: [Face] = []
        for d in all where !FontCatalog.isCarried(d) {
            guard let face = Face(d, place: .mac, file: nil), !face.name.hasPrefix("."), seen.insert(face.name.lowercased()).inserted else { continue }
            mac.append(face)
        }
        mac.sort { ($0.family.lowercased(), $0.name.lowercased()) < ($1.family.lowercased(), $1.name.lowercased()) }
        return carried + mac
    }

    /// `liven fonts`' lines: the faces under where each was found, nearest first, each with the name a `font` takes
    /// and the name a person reads, a folder's with its folder on the heading; then what `font` takes.
    public static func text(fonts faces: [Face]) -> [String] {
        var lines: [String] = []
        for place in Place.allCases {
            let here = faces.filter { $0.place == place }
            guard !here.isEmpty else { continue }
            let folder = here.first?.file.map { "  (\($0.deletingLastPathComponent().path))" } ?? ""
            lines.append(place.heading + folder)
            for face in here {
                lines.append("  \(face.name.padding(toLength: max(34, face.name.count), withPad: " ", startingAt: 0)) \(face.display)")
            }
        }
        lines.append("a text shape's `font` takes a name of the first column, or a family's name for its regular face, or `\(system)`; with none it is set in the style's `[type] font`")
        return lines
    }
}
