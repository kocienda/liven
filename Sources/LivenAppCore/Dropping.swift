// What a drop writes. A cast member dropped on the canvas is one use of it: a `[[shape]]` entry with `cast-member` and `at`, the
// drop point in the frame, appended last so it draws over everything. The cast member is the scene's own copy by then
// (`Library.take`). An image dropped on the canvas is a picture: copied into `pictures/` beside the scene unless it
// is in the scene's folder already, and used by one `picture` shape where it fell, last and so on top. A style
// dropped on the window is the edit the Style pop-up makes: `style.name`, with the scene's own `[style]` overrides
// left as they are. A template is not dropped into a scene, since two scenes' beats, groups, names and sizes have no
// rule to meet by; it is refused with a line that points at New from Template…. An image dropped on a part of the
// Cast panel joins that part: it is copied into the part's `pictures/`. A font file dropped on the window is copied
// into `fonts/` beside the scene, and one dropped on a part of the Cast panel into that part's `fonts/`; either way
// a `text` shape's `font` may then name its faces. An SVG drawing is converted once into paths
// (`SVGImport`): dropped on the canvas, or taken by File ▸ Import SVG…, it lands in the scene as one group of its
// shapes where it fell, as one undo step; dropped on a part of the Cast panel, it is written into that part's
// `props/` as a cast member. Either way the import ends with its report of what it could not carry.

import Foundation
import LivenKit

public enum Dropping {
    /// What a dropped file is.
    public enum Dropped: Equatable {
        case castMember(URL)
        case style(URL)
        /// An SVG drawing, converted into paths.
        case drawing(URL)
        /// An image, which a `picture` shape draws.
        case picture(URL)
        /// A font file, which a `text` shape's `font` names a face of.
        case font(URL)
        /// Nothing a scene takes, with the line to show.
        case refused(String)
    }

    /// What the file at `file` is to a scene it is dropped on. An image file is a picture and a font file a font. A file in the library's
    /// `templates/` is a template. Otherwise a file with `[params]`, or one in a folder named `props`, is a cast member; a
    /// file holding only a style's tables is a style; a file of bare `[[shape]]` entries is a cast member; and any other
    /// scene is refused. A member of a style's cast, Built In (`Cast.builtInName(of:)`), is a cast member.
    public static func read(_ file: URL, library: Library?) -> Dropped {
        let name = file.lastPathComponent
        // A Built In member dragged from the Cast is its file in its style's cast: a cast member, used by name.
        if Cast.builtInName(of: file) != nil { return .castMember(file) }
        if isDrawing(file) { return .drawing(file) }
        if Cast.isImage(file) { return .picture(file) }
        if Cast.isFont(file) { return .font(file) }
        if file.pathExtension.lowercased() == SceneFiles.own {
            return .refused("\(name) is a scene, and a scene is not added to another: File ▸ New from Template… starts one from a template.")
        }
        guard file.pathExtension == "toml" else { return .refused("\(name) is not a cast member or a style: each is a `.toml` file.") }
        if let library, file.standardizedFileURL.deletingLastPathComponent().path == library.folder(.templates).standardizedFileURL.path {
            return .refused("A template starts a new scene and is not added to one: File ▸ New from Template….")
        }
        guard let values = (try? SceneFile(contentsOf: file))?.values else { return .refused("\(name) does not read as a cast member or a style.") }
        func castMember() -> Dropped {
            do {
                _ = try CastMemberFile(contentsOf: file)
                return .castMember(file)
            } catch {
                return .refused("\(error)")
            }
        }
        if values["params"] != nil || file.deletingLastPathComponent().lastPathComponent == "props" { return castMember() }
        let tables = Set(StyleSection.allCases.map(\.rawValue))
        if !tables.isDisjoint(with: values.keys), (try? Style.load(name: file.path, dir: nil, overrides: [:])) != nil { return .style(file) }
        if (try? CastMemberFile(contentsOf: file)) != nil { return .castMember(file) }
        if FolderExport.notAScene(file) == nil {
            return .refused("\(name) is a scene, and a scene is not added to another. A template starts a new one: File ▸ New from Template….")
        }
        return .refused("\(name) is not a cast member or a style.")
    }

    /// How long the cast member at `cast-member` moves, drawn alone in `scene`: nil where nothing in it moves, and otherwise
    /// until its last act is over and half a second more. It throws where the cast member does not draw there.
    public static func motion(of castMember: URL, in scene: URL, styles: URL?, behaviors: URL? = nil, bingo: URL? = nil) throws -> Double? {
        let alone = try loadDrawing(castMember: castMember, scene: scene, styles: styles, behaviors: behaviors, bingo: bingo)
        return alone.isStill ? nil : alone.until
    }

    /// The edit that adds a use of the cast member named `name` at a point of the frame, named "Insert Cast Member", and where
    /// the use will be written. `until`, `frames` and `still` are the scene as it is drawn now, as Insert takes
    /// them, and `motion` is what `motion(of:in:styles:)` says of the cast member. `end` is written by Insert's rule where
    /// the file has none: nothing into a still the cast member leaves one, the scene's length into a scene that moves, and
    /// into a still the cast member sets moving, 4 seconds or the cast member's own length where that is longer. The use goes into
    /// `list`, the scene's own or a shot's, where `point` is in the shot's space and no `end` is written.
    public static func use(of name: String, at point: (x: Double, y: Double), in file: SceneFile, until: Double, frames: Int,
                           still: Bool, motion: Double?, list: ShapeList = .root) -> (Edit, SceneFile.Address) {
        let count = list.count(in: file)
        let keys: [(String, Any)] = [("cast-member", name), ("at", [Int(point.x.rounded()), Int(point.y.rounded())])]
        let end = still ? Inserting.end(until: max(4, motion ?? 0), frames: 2) : Inserting.end(until: until, frames: frames)
        let stays = list.shot != nil || (still && motion == nil)
        let edit = Edit("Insert Cast Member") { file in
            if !stays, file.value(at: "end") == nil { try file.set(end, at: "end") }
            try file.append(keys, to: list.address)
        }
        return (edit, list.entry(count))
    }

    /// The edit a dropped style makes: the Style pop-up's, naming the style by its bare name where it is in the
    /// styles folder and by a path where it is not.
    public static func style(_ style: URL, in scene: URL, styles: URL?) -> Edit {
        Styling.choose(Styling.reference(to: style, from: scene, styles: styles))
    }

    // MARK: drawings

    /// Whether a file is an SVG drawing, which is imported as paths rather than drawn as a picture.
    public static func isDrawing(_ file: URL) -> Bool { file.pathExtension.lowercased() == "svg" }

    /// A name for what the drawing at `file` becomes: its file's name in lower case, each run of anything but a
    /// letter or a digit a hyphen, and a number after it where `taken` has it already.
    public static func name(forDrawing file: URL, taken: Set<String>) -> String {
        var words = ""
        for ch in file.deletingPathExtension().lastPathComponent.lowercased() {
            if ch.isASCII, ch.isLetter || ch.isNumber { words.append(ch) } else if !words.hasSuffix("-") { words.append("-") }
        }
        let trimmed = words.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        let base = trimmed.isEmpty ? "drawing" : trimmed
        var name = base
        var n = 2
        while taken.contains(name) {
            name = "\(base)-\(n)"
            n += 1
        }
        return name
    }

    /// The line the bar shows when an import ends: what was made, and what was not carried.
    public static func report(of drawing: SVGImport, from file: URL, as what: String) -> String {
        "Imported \(file.lastPathComponent) as \(what): " + drawing.report.joined(separator: "; ") + "."
    }

    /// The edit that brings the drawing at `drawing` into the scene as one group of its shapes, its origin (the
    /// drawing's center) at a point of the frame, named "Import SVG"; the group's address, which the window selects;
    /// and the line to show. The group is named after the file, and a clipping outline's `id` after the group, so
    /// neither meets a name the scene has. `end` is written as Insert writes it, where the file has none and the
    /// scene moves. In a shot's `list` the shapes and the group are the shot's, the point is in the shot's space and
    /// no `end` is written.
    public static func use(ofDrawing drawing: URL, at point: (x: Double, y: Double), in file: SceneFile, until: Double, frames: Int,
                           still: Bool, list: ShapeList = .root) throws -> (Edit, SceneFile.Address, String) {
        let imported = try SVGImport(contentsOf: drawing)
        let groups = Set(list.groups(in: file))
        let ids = Set(list.shapes(in: file).compactMap { $0["id"] as? String })
        let clips = Set(imported.entries.compactMap { e in e.first { $0.0 == "id" }?.1 as? String })
        // The group's name, and every clipping outline's `id` made from it, each a name the scene does not have.
        var taken = groups.union(ids)
        var group = name(forDrawing: drawing, taken: taken)
        while clips.contains(where: { taken.contains("\(group)-\($0)") }) {
            taken.insert(group)
            group = name(forDrawing: drawing, taken: taken)
        }
        let entries: [[(String, Any)]] = imported.entries.map { e in
            var out: [(String, Any)] = []
            for (k, v) in e {
                if k == "id" || k == "clip", let s = v as? String, clips.contains(s) { out.append((k, "\(group)-\(s)")) } else { out.append((k, v)) }
                if k == "kind" { out.append(("in", group)) }
            }
            return out
        }
        let at = [Int(point.x.rounded()), Int(point.y.rounded())]
        let end = Inserting.end(until: until, frames: frames)
        let stays = still || list.shot != nil
        let edit = Edit("Import SVG") { file in
            if !stays, file.value(at: "end") == nil { try file.set(end, at: "end") }
            for e in entries { try file.append(e, to: list.address) }
            // A shot's group is written with the shot, after everything it holds, so its section stays in one piece.
            if let shot = list.shot {
                try file.insertTable(list.group(group), pairs: [("at", at)], after: SceneFile.Address([.key("shot"), .key(shot)]))
                return
            }
            let text = file.text
            try file.setText(text + (text.hasSuffix("\n") ? "\n" : "\n\n") + "[group.\(group)]\nat = [\(at[0]), \(at[1])]\n")
        }
        return (edit, list.group(group), report(of: imported, from: drawing, as: "the group `\(group)`"))
    }

    /// What an SVG drawing dropped on a part of the Cast panel writes.
    public enum PanelDrawing: Equatable {
        /// The cast member's text, the file it is written to in the part's `props/`, and the line to show.
        case castMember(text: String, file: URL, report: String)
        /// Nothing, with the line to show: the drawing could not be read.
        case nothing(String)
    }

    /// The drawing at `drawing` dropped on a part whose `props/` is `folder`: a cast member named after the file, beside
    /// the part's cast members without replacing one.
    public static func onPanel(drawing: URL, intoProps folder: URL, part: String) -> PanelDrawing {
        do {
            let imported = try SVGImport(contentsOf: drawing)
            let have = Set(((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? [])
                .filter { $0.pathExtension == "toml" }.map { $0.deletingPathExtension().lastPathComponent })
            let name = name(forDrawing: drawing, taken: have)
            return .castMember(text: imported.text, file: folder.appendingPathComponent("\(name).toml"),
                         report: report(of: imported, from: drawing, as: "the cast member `\(name)` in the \(part)"))
        } catch {
            return .nothing("\(error)")
        }
    }

    // MARK: pictures

    /// How a scene comes by a picture it is about to use.
    public enum PictureTaking: Equatable {
        /// The image the scene uses as it is, and a line to say where it is not the one dropped: the image dropped
        /// where it is already in the scene's folder, or the scene's own picture of that name.
        case own(URL, notice: String)
        /// The image is to be copied into `pictures/` beside the scene first.
        case copy(PictureCopy)

        /// The image the use names once it is taken.
        public var file: URL {
            switch self {
            case .own(let url, _): return url
            case .copy(let copy): return copy.destination
            }
        }
    }

    /// What using the image at `image` in `scene` takes: nothing where it is in the scene's folder already, the
    /// scene's own picture where `pictures/` has one of that name, and otherwise a copy into `pictures/`.
    public static func take(picture image: URL, into scene: URL) throws -> PictureTaking {
        let folder = scene.deletingLastPathComponent().standardizedFileURL.path + "/"
        if image.standardizedFileURL.path.hasPrefix(folder) { return .own(image, notice: "") }
        let name = image.deletingPathExtension().lastPathComponent
        if let own = Cast.pictures(in: Cast.picturesFolder(of: scene)).first(where: { $0.name == name })?.file {
            let same = FileManager.default.contentsEqual(atPath: image.path, andPath: own.path)
            return .own(own, notice: same ? "" : "The scene has its own picture `\(name)`, which is the one used. Update from Shared replaces it.")
        }
        return .copy(try PictureCopy(of: image, into: Cast.picturesFolder(of: scene)))
    }

    /// The edit that adds one `picture` shape naming the image at `image` at a point of the frame, named "Insert
    /// Picture", and where it will be written: Insert's picture, with its size from `pixels`, the image's width,
    /// standing where it was dropped. `until`, `frames` and `still` are the scene as it is drawn now.
    public static func use(ofPicture image: URL, pixels: Double?, at point: (x: Double, y: Double), in file: SceneFile, scene: URL,
                           width: Double, height: Double, until: Double, frames: Int, still: Bool, list: ShapeList = .root) -> (Edit, SceneFile.Address)? {
        let given = Inserting.Given(path: FieldValue.path(to: image, fromSceneAt: scene), pixels: pixels, at: point)
        return Inserting.edit("picture", in: file, width: width, height: height, until: until, frames: frames, still: still, given: given,
                              list: list, center: list.shot == nil ? nil : point)
    }

    /// What a file dropped on a part of the Cast panel does.
    public enum PanelDrop: Equatable {
        /// The image is copied into the part's `pictures/`, or the font file into its `fonts/`.
        case copy(PictureCopy)
        /// Nothing to do, with the line to show: the image is that part's already, or something the panel does not take.
        case nothing(String)
    }

    /// The file at `file` dropped on the part whose `pictures/` is `folder`, which `part` names as the panel heads it.
    public static func onPanel(_ file: URL, into folder: URL, part: String) -> PanelDrop {
        guard Cast.isImage(file) else {
            return .nothing("\(file.lastPathComponent) is not a picture. An image file dropped here joins the cast; a cast member is saved with Save Selection as Cast Member….")
        }
        do {
            let copy = try PictureCopy(of: file, into: folder)
            return copy.isCurrent ? .nothing("`\(copy.name)` is in the \(part) already.") : .copy(copy)
        } catch {
            return .nothing("\(error)")
        }
    }

    // MARK: fonts

    /// The font file at `font` dropped on the part whose `fonts/` is `folder`, which `part` names as the panel heads
    /// it; or dropped on a scene's window, with `folder` the `fonts/` beside the scene and `part` "This Scene".
    public static func onPanel(font: URL, into folder: URL, part: String) -> PanelDrop {
        do {
            let copy = try PictureCopy(font: font, into: folder)
            return copy.isCurrent ? .nothing("`\(copy.name)` is in the \(part) already. " + Cast.fontUse(copy.destination)) : .copy(copy)
        } catch {
            return .nothing("\(error)")
        }
    }

    /// The edit that adds one `text` shape set in the face named `font` at a point of the frame or its center, named
    /// "Insert Text", and where it will be written. `until`, `frames` and `still` are the scene as it is drawn now.
    public static func use(ofFont font: String, at point: (x: Double, y: Double)?, in file: SceneFile, width: Double, height: Double,
                           until: Double, frames: Int, still: Bool, list: ShapeList = .root) -> (Edit, SceneFile.Address)? {
        Inserting.edit("text", in: file, width: width, height: height, until: until, frames: frames, still: still, given: Inserting.Given(font: font, at: point),
                       list: list, center: list.shot == nil ? nil : point)
    }

    /// The line the bar shows once a font file has joined a part: that it did, and the names its faces go by.
    public static func added(font copy: PictureCopy, to part: String) -> String {
        "Added the font `\(copy.name)` to the \(part). " + Cast.fontUse(copy.destination)
    }
}
