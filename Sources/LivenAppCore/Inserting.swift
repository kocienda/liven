// Insert: a new shape of any kind, appended as the last `[[shape]]` so it draws over everything, standing at the
// frame's center. Its keys are written in the order `kind`, the kind's own, `at`, `size`; a color is written even
// where it is the default, so the new table shows what there is to change: a `path`, a tick in a 24-unit box, is
// given the `stroke` in `ink` it would draw with anyway. Sizes are the ones that suit a frame whose
// shorter side is 1080, scaled by the shorter side over 1080 on any other and written whole. A scene in which
// nothing moves is a still, one frame that needs no `end`, and an insert that leaves it one writes none into it. In
// a scene that moves, a shape with no act never leaves, and such a scene with no `end` does not read, so there the
// same edit writes `end` where the file has none: the scene's present length. A shape that moves while it stands (a
// live mark, a wave, a crop) makes a still a scene that moves, so its insert writes `end` too, 4 seconds for one
// frame. The edit that gives a still its first act writes `end` the same way (`Acting.add`).

import Foundation
import LivenKit

public enum Inserting {
    /// A kind's starting size on a frame whose shorter side is 1080: one number or two.
    enum Start {
        case one(Double)
        case pair(Double, Double)
    }

    /// Each kind's own starting keys and its size. A `crop`'s crop and a `picture`'s path and size are given when
    /// the shape is made, since they come from the bindings and from the file chosen.
    static let table: [String: (keys: [(String, Any)], size: Start)] = [
        "pill": ([("color", "blue"), ("word", "Label")], .pair(440, 116)),
        "page": ([("color", "blue")], .pair(300, 380)),
        "mark": ([("state", "working")], .one(160)),
        "wave": ([("color", "white")], .one(200)),
        "crop": ([("span", [0, 1])], .one(600)),
        "window": ([("color", "blue")], .pair(640, 420)),
        "laptop": ([], .pair(860, 600)),
        "rect": ([("color", "blue")], .pair(400, 240)),
        "disc": ([("color", "blue")], .pair(300, 300)),
        "path": ([("d", "M 3 12 L 9 18 L 21 6"), ("box", [24, 24]), ("stroke", "ink")], .pair(300, 300)),
        "symbol": ([("name", "star.fill"), ("color", "white")], .pair(240, 240)),
        "text": ([("text", "Text"), ("color", "white")], .pair(400, 120)),
        "picture": ([], .one(0)),
        "line": ([("stroke", "ink")], .pair(300, 300)),
        "limb": ([("width", [80, 50]), ("color", "blue")], .pair(300, 300)),
        "arc": ([("angles", [-90, 90]), ("stroke", "ink")], .pair(300, 300)),
        "polygon": ([("sides", 6), ("color", "blue")], .pair(300, 300)),
        "star": ([("points", 5), ("color", "yellow")], .pair(300, 300)),
    ]

    /// What a kind needs from outside the table.
    public struct Given: Equatable {
        /// For a `crop`: the bindings' crop it shows.
        public var crop: String?
        /// For a `picture`: the path as the scene writes it, and the picture's width in pixels.
        public var path: String?
        public var pixels: Double?
        /// For a `text`: the face it is set in, by the name its `font` takes; the style's where nil.
        public var font: String?
        /// Where the shape stands, in the frame; the frame's center where nil.
        public var at: (x: Double, y: Double)?

        public init(crop: String? = nil, path: String? = nil, pixels: Double? = nil, font: String? = nil, at: (x: Double, y: Double)? = nil) {
            self.crop = crop
            self.path = path
            self.pixels = pixels
            self.font = font
            self.at = at
        }

        public static func == (a: Given, b: Given) -> Bool {
            a.crop == b.crop && a.path == b.path && a.pixels == b.pixels && a.font == b.font && a.at?.x == b.at?.x && a.at?.y == b.at?.y
        }
    }

    /// The kind as a menu and an edit name it: "Rect".
    public static func title(_ kind: String) -> String { kind.prefix(1).uppercased() + kind.dropFirst() }

    /// The kinds the window's toolbar gives a button of their own, in its order, as Keynote's toolbar has Text and
    /// Media beside its Shape pull-down. Path's starts the pen (`Pen`) rather than inserting a shape.
    public static let ownButtons = ["path", "text", "symbol", "picture"]

    /// The kinds the toolbar's Shape pull-down lists: every other kind of `ShapeKinds.all`, in the engine's order,
    /// so a kind added to the engine is offered without another edit, less those Insert places none of
    /// (`ShapeKinds.uninserted`): the forms that stand only in a part of a member in depth, and a route. What is
    /// shown of them follows the installed presets (`Offering`).
    public static var shapeKinds: [String] {
        ShapeKinds.all.map(\.name).filter { !ownButtons.contains($0) && !ShapeKinds.uninserted.contains($0) }
    }

    /// The SF Symbol a kind is shown with, in the toolbar and its pull-down; a kind with none of its own yet has a
    /// plain square.
    public static func symbol(_ kind: String) -> String {
        switch kind {
        case "pill": return "capsule"
        case "page": return "doc"
        case "mark": return "smallcircle.filled.circle"
        case "wave": return "waveform"
        case "crop": return "crop"
        case "window": return "macwindow"
        case "laptop": return "laptopcomputer"
        case "rect": return "rectangle"
        case "disc": return "circle"
        case "path": return "scribble"
        case "symbol": return "star"
        case "text": return "textformat"
        case "picture": return "photo"
        case "line": return "line.diagonal"
        case "limb": return "figure.arms.open"
        case "arc": return "rainbow"
        case "polygon": return "hexagon"
        case "star": return "star.leadinghalf.filled"
        case "ball": return "circle.circle"
        case "block": return "cube"
        case "mesh": return "oval.portrait"
        case "relief": return "mountain.2"
        case "region": return "lasso"
        case "route": return "point.topleft.down.curvedto.point.bottomright.up"
        default: return "square"
        }
    }

    /// The keys a new shape of `kind` starts with on a frame of this size, in the order they are written; nil for a
    /// kind the table does not know, a `crop` given no crop, or a `picture` given no path.
    public static func keys(of kind: String, width: Double, height: Double, given: Given = Given()) -> [(String, Any)]? {
        guard let start = table[kind] else { return nil }
        let k = min(width, height) / 1080
        func whole(_ x: Double) -> Int { max(1, Int((x * k).rounded())) }
        var keys: [(String, Any)] = [("kind", kind)]
        var size: Any
        switch start.size {
        case .one(let w): size = whole(w)
        case .pair(let w, let h): size = [whole(w), whole(h)]
        }
        switch kind {
        case "crop":
            guard let crop = given.crop else { return nil }
            keys.append(("crop", crop))
        case "picture":
            guard let path = given.path else { return nil }
            keys.append(("path", path))
            // The picture at its own pixels, or six tenths of the frame's width where it is wider than that.
            let most = 0.6 * width
            size = max(1, Int(min(given.pixels ?? most, most).rounded()))
        default:
            break
        }
        keys += start.keys
        if kind == "text", let font = given.font { keys.append(("font", font)) }
        let at = given.at ?? (x: width / 2, y: height / 2)
        if TwoEndedKinds.names.contains(kind) {
            // A line and a limb are placed by their two ends, level, as long as the box is wide, about where `at` would be.
            let half = Double(whole(150))
            keys.append(("from", [Int((at.x - half).rounded()), Int(at.y.rounded())]))
            keys.append(("to", [Int((at.x + half).rounded()), Int(at.y.rounded())]))
            return keys
        }
        keys.append(("at", [Int(at.x.rounded()), Int(at.y.rounded())]))
        keys.append(("size", size))
        return keys
    }

    /// The `end` written where the file says none: the scene's length where it is more than one frame, and 4 seconds
    /// otherwise.
    public static func end(until: Double, frames: Int) -> Any {
        guard frames > 1, until > 0 else { return 4 }
        let t = (until * 1000).rounded() / 1000
        return t == t.rounded() ? Int(t) as Any : t as Any
    }

    /// Why a kind cannot be inserted with these bindings; nil when it can. A `crop` shows a piece of a capture, so it
    /// needs bindings with a capture and a crop to name.
    public static func refusal(_ kind: String, bindings: Bindings) -> String? {
        guard kind == "crop" else { return nil }
        if bindings.source == nil || bindings.crops.isEmpty {
            return "A crop shows a piece of a capture: it needs bindings beside the movie, with a capture and a named crop."
        }
        return nil
    }

    /// What a `crop` starts on: the bindings' first crop by name.
    public static func firstCrop(_ bindings: Bindings) -> String? { bindings.crops.keys.sorted().first }

    /// The edit that inserts a shape of `kind`, named "Insert Rect", and where the new shape will be written; nil
    /// where `keys` gives none. `until` and `frames` are the scene's length as it is drawn now, and `still` whether
    /// it is a still, which is given no `end` unless the new shape moves while it stands. The shape goes into `list`,
    /// the scene's own or a shot's, at `center` of the list's space where one is given; a shot's writes no `end`,
    /// since a movie's end is its shots'.
    public static func edit(_ kind: String, in file: SceneFile, width: Double, height: Double, until: Double, frames: Int,
                            still: Bool, given: Given = Given(), list: ShapeList = .root,
                            center: (x: Double, y: Double)? = nil) -> (Edit, SceneFile.Address)? {
        guard var keys = keys(of: kind, width: width, height: height, given: given) else { return nil }
        if let center, let at = keys.firstIndex(where: { $0.0 == "at" }) {
            keys[at].1 = [Int(center.x.rounded()), Int(center.y.rounded())]
        }
        let count = list.count(in: file)
        let end = self.end(until: until, frames: frames)
        let stays = list.shot != nil || (still && !ShapeKinds.moves(kind, Dictionary(keys, uniquingKeysWith: { $1 })))
        let made = keys
        let edit = Edit("Insert \(title(kind))") { file in
            if !stays, file.value(at: "end") == nil { try file.set(end, at: "end") }
            try file.append(made, to: list.address)
        }
        return (edit, list.entry(count))
    }
}

// MARK: Insert ▸ Cast Member

public extension Inserting {
    /// A cast member Insert ▸ Cast Member offers: its name and the file a use of it is taken from, a member's file in its style's
    /// cast for one of Built In.
    struct CastMemberChoice: Equatable {
        public let name: String
        public let file: URL
    }

    /// Insert ▸ Cast Member's cast members in its three parts, each in its own run and none empty: the scene's own, then Shared's
    /// the scene has none of by name, then the cast of the scene's style, read with `styles` (the library's `styles/`
    /// where none is given), the scene has none of by name, as the Cast lists them.
    static func castMembers(scene: URL?, library: Library?, styles: URL? = nil) -> [[CastMemberChoice]] {
        let own = scene.map { Library.castMembers(of: $0) } ?? []
        let shared = (library?.castMembers ?? []).filter { castMember in !own.contains { $0.name == castMember.name } }
        let parts = [own.map { CastMemberChoice(name: $0.name, file: $0.file) },
                     shared.map { CastMemberChoice(name: $0.name, file: $0.file) },
                     Cast.builtIns(besides: scene, styles: styles ?? library?.folder(.styles)).map { CastMemberChoice(name: $0.name, file: $0.file) }]
        return parts.filter { !$0.isEmpty }
    }
}
