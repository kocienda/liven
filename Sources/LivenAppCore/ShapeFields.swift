// What the inspector shows for one shape: each kind's own keys with a label, a control and the default the engine
// gives the key when the file does not say it, as one table; what a field reads, from the shape or from its
// template; and what a field writes, always on the shape. The engine lists a kind's keys (`ShapeKinds.all`) and
// nothing more, so each default here is written a second time, after the shape's `init`; a test draws every optional
// key both ways to hold the two together.

import Foundation
import LivenKit

/// One key of a shape's kind, as the inspector shows it.
public struct ShapeField {
    public enum Control: Equatable {
        /// A role of the style's palette, or six hex digits.
        case color
        /// One of these words. With `none`, the pop-up also offers None, which removes the key.
        case choice([String], none: Bool)
        /// A word or a line of text, always written as a string.
        case word
        /// A number in a field with a stepper.
        case number(ClosedRange<Double>, step: Double, places: Int)
        /// A number on a slider beside its field.
        case slider(ClosedRange<Double>, step: Double, places: Int)
        /// A crop: a name in the bindings' crops, or four numbers.
        case crop
        /// Two seconds of the capture, from and to.
        case span
        /// A file, typed or chosen.
        case path
        /// A width and a height, both more than 0.
        case box
        /// Two numbers of any sign within the range, as a line's ends or an arc's angles are.
        case pair(ClosedRange<Double>)
        /// On or off, written as true or false.
        case flag
        /// A list of lengths, as a dash is.
        case lengths
        /// A list of points, as a path's `through` is, typed `x y, x y, …`.
        case points
        /// A list of points in depth, as a route's `through` is, typed `x y z, x y z, …`.
        case points3
        /// A direction in depth, three numbers not all 0: `[x, y, z]`.
        case direction
        /// A mesh's rings, each typed `at w d` for an ellipse or `at r0 r1 r2 …` for radii, then `+ x d` for a
        /// shift, apart by semicolons.
        case rings
        /// A mesh's pattern, typed `kind count color` and then a turn in degrees, as `stripes 4 red 45`.
        case pattern
        /// A mesh's edge line, typed `width`, then its color, `always` and `outline` where it says them, as
        /// `0.35 ink always outline`.
        case edgeLine
        /// A shell's swells, each typed `x y rise reach`, apart by semicolons.
        case swells
        /// The meshes a mesh wraps, each typed `mesh depth`, apart by semicolons.
        case wraps
        /// A mesh's cage, its points and faces, shown by their counts and written in its member's file.
        case cage
        /// The rings a mesh of rings in space lands on other meshes, each typed `first` or `last`, then `mesh depth`
        /// for each mesh, then `reach` and a share where it gives one, apart by semicolons.
        case landings
        /// How a path passes each of its points: one join for all, or one for each, typed comma-separated.
        case joins
        /// A list of things' names, as a boolean path's `of` is.
        case names
        /// A paint (`Painting`): a color, a gradient the style names, or a gradient written in place. With no
        /// default, None too, which removes the key.
        case paint
        /// A font: a face's PostScript name, chosen by family and typeface in the Font section (`FontFields`).
        /// None removes the key, and the style's face stands.
        case font
    }

    public let key: String
    public let label: String
    public let control: Control
    /// What the engine reads when the file does not say the key, as the field shows it; nil where it reads nothing.
    public let fallback: String?
    /// Whether a shape of the kind does not read without the key.
    public let required: Bool

    init(_ key: String, _ label: String, _ control: Control, fallback: String? = nil, required: Bool = false) {
        self.key = key
        self.label = label
        self.control = control
        self.fallback = fallback
        self.required = required
    }
}

public enum ShapeFields {
    static let radius = ShapeField.Control.number(0...10000, step: 1, places: 0)

    /// The paint keys `rect`, `disc` and `path` share, after the kind's own: the fill's paint (`color`, whose
    /// default is the kind's: none for a path, which is then a line in `ink`), the stroke's, and the light edge and
    /// the core.
    static func paint(color: String?) -> [ShapeField] {
        [
            ShapeField("color", "Color", .paint, fallback: color),
            ShapeField("fill", "Fill", .flag, fallback: "true"),
            ShapeField("stroke", "Stroke", .paint),
            ShapeField("stroke_width", "Stroke Width", .number(0.1...1000, step: 1, places: 1), fallback: "6"),
            ShapeField("cap", "Cap", .choice(["butt", "round", "square"], none: false), fallback: "round"),
            ShapeField("join", "Join", .choice(["miter", "round", "bevel"], none: false), fallback: "round"),
            ShapeField("dash", "Dash", .lengths),
            ShapeField("edge", "Edge", .flag, fallback: "false"),
            ShapeField("core", "Core", .paint),
            ShapeField("core_width", "Core Width", .number(0.1...1000, step: 1, places: 1)),
        ]
    }

    /// Every kind's fields, in the order the inspector shows them.
    public static let table: [String: [ShapeField]] = [
        "pill": [
            ShapeField("color", "Color", .color, fallback: "blue"),
            ShapeField("glyph", "Glyph", .choice(["session", "commit"], none: true)),
            ShapeField("word", "Word", .word),
        ],
        "page": [ShapeField("color", "Color", .color, fallback: "blue")],
        "mark": [
            ShapeField("state", "State", .choice(["working", "awaiting", "done", "background", "idle", "error"], none: false), required: true),
        ],
        "wave": [ShapeField("color", "Color", .color, fallback: "white")],
        "crop": [
            ShapeField("crop", "Crop", .crop, required: true),
            ShapeField("span", "Span", .span, required: true),
            ShapeField("radius", "Radius", radius, fallback: "16"),
            ShapeField("grow_up", "Grow Up", .number(0...10000, step: 1, places: 0), fallback: "0"),
        ],
        "window": [
            ShapeField("color", "Color", .color, fallback: "blue"),
            ShapeField("radius", "Radius", radius, fallback: "30"),
            ShapeField("numeral", "Numeral", .word),
            ShapeField("ink", "Ink", .color, fallback: "ink"),
        ],
        "laptop": [
            ShapeField("color", "Color", .color, fallback: "gray"),
            ShapeField("screen", "Screen", .color, fallback: "ink"),
            ShapeField("tip", "Tip", .slider(0...0.6, step: 0.01, places: 2), fallback: "0.24"),
        ],
        "rect": [paint(color: "blue")[0], ShapeField("radius", "Radius", radius, fallback: "24")] + paint(color: "blue").dropFirst(),
        "disc": paint(color: "blue"),
        "path": [
            // A path is written with `d`, built with `op`, or written through points, so no one of them is required.
            ShapeField("d", "Path Data", .word),
            ShapeField("through", "Through", .points),
            ShapeField("joins", "Joins", .joins, fallback: "corner"),
            ShapeField("closed", "Closed", .flag, fallback: "true"),
            ShapeField("box", "Box", .box),
            ShapeField("rule", "Fill Rule", .choice(["nonzero", "evenodd"], none: false), fallback: "nonzero"),
            ShapeField("op", "Operation", .choice(["union", "subtract", "intersect", "exclude"], none: true)),
            ShapeField("of", "Of", .names),
            ShapeField("cast", "Cast By", .word),
            ShapeField("onto", "Onto", .word),
            ShapeField("reach", "Reach", .number(0.1...100000, step: 1, places: 1)),
            ShapeField("radius", "Radius", radius, fallback: "0"),
        ] + paint(color: nil),
        "symbol": [
            ShapeField("name", "Name", .word, required: true),
            ShapeField("color", "Color", .color, fallback: "white"),
            ShapeField("weight", "Weight", .choice(["regular", "medium", "semibold", "bold", "heavy", "black"], none: false), fallback: "bold"),
        ],
        "text": [
            ShapeField("text", "Text", .word, required: true),
            paint(color: "white")[0],
            ShapeField("font", "Font", .font),
            ShapeField("case", "Case", .choice(["upper", "lower", "title"], none: true)),
            ShapeField("tracking", "Tracking", .number(-200...1000, step: 10, places: 0), fallback: "0"),
            ShapeField("align", "Align", .choice(["center", "left", "right"], none: false), fallback: "center"),
            ShapeField("wrap", "Wrap", .number(1...100000, step: 10, places: 0)),
            ShapeField("leading", "Leading", .number(0.5...4, step: 0.05, places: 2), fallback: "1.4"),
            ShapeField("bullet", "Bullet", .color),
            ShapeField("hang", "Hang", .number(0...1000, step: 1, places: 0)),
            ShapeField("below", "Below", .word),
            ShapeField("gap", "Gap", .number(-1000...10000, step: 1, places: 0)),
        ] + paint(color: "white").dropFirst(),
        "picture": [ShapeField("path", "Path", .path, required: true)],
        "line": [
            ShapeField("from", "From", .pair(-100000...100000), required: true),
            ShapeField("to", "To", .pair(-100000...100000), required: true),
        ] + paint(color: nil).filter { $0.key != "color" && $0.key != "fill" },
        "limb": [
            ShapeField("from", "From", .pair(-100000...100000), required: true),
            ShapeField("to", "To", .pair(-100000...100000), required: true),
            ShapeField("width", "Width", .pair(0...100000), required: true),
            ShapeField("swell", "Swell", .pair(-100000...100000)),
            ShapeField("belly", "Belly", .slider(0.05...0.95, step: 0.05, places: 2), fallback: "0.4"),
            ShapeField("flat", "Flat End", .choice(["from", "to", "both"], none: true)),
            ShapeField("lit", "Lit", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("shade", "Shade", .color),
            ShapeField("far", "Far", .number(0...100000, step: 1, places: 0)),
        ] + paint(color: "blue"),
        "arc": [
            ShapeField("angles", "Angles", .pair(-720...720), required: true),
            ShapeField("close", "Close", .choice(["none", "chord", "pie"], none: false), fallback: "none"),
        ] + paint(color: nil),
        "polygon": [
            ShapeField("sides", "Sides", .number(3...64, step: 1, places: 0), required: true),
            ShapeField("radius", "Radius", radius, fallback: "0"),
        ] + paint(color: "blue"),
        "star": [
            ShapeField("points", "Points", .number(2...64, step: 1, places: 0), required: true),
            ShapeField("inner", "Inner", .slider(0.05...0.95, step: 0.05, places: 2), fallback: "0.4"),
            ShapeField("radius", "Radius", radius, fallback: "0"),
        ] + paint(color: "blue"),
        // The forms of a member in depth, which stand only in its parts.
        "ball": [ShapeField("radius", "Radius", radius, required: true)] + tones + paint(color: "blue"),
        "block": [ShapeField("radius", "Radius", radius, fallback: "0")] + tones + paint(color: "blue"),
        "mesh": [
            // A mesh is extruded from `d` by `thick` or lofted along `axis` through `rings`, so none of them is required.
            ShapeField("d", "Path Data", .word),
            ShapeField("thick", "Thickness", .number(0...100000, step: 1, places: 0)),
            ShapeField("rule", "Fill Rule", .choice(["nonzero", "evenodd"], none: false), fallback: "nonzero"),
            ShapeField("axis", "Axis", .points3),
            ShapeField("rings", "Rings", .rings),
            // A mesh that wraps others takes its rings from them in place of `rings`.
            ShapeField("wrap", "Wrap", .wraps),
            // A cage writes its points and faces in place of rings, shown by their counts.
            ShapeField("cage", "Cage", .cage),
            ShapeField("bridge", "Bridge", .number(0...100000, step: 1, places: 1), fallback: "0"),
            ShapeField("stations", "Stations", .number(4...128, step: 1, places: 0), fallback: "32"),
            // A mesh of rings in space takes its rings from a function of its member's `bingo` block.
            ShapeField("surface", "Surface", .word),
            ShapeField("land", "Land", .landings),
            // A mesh of rings in space set down whole on other meshes, written as a wrap's meshes are.
            ShapeField("cast", "Cast", .wraps),
            ShapeField("behind", "Cast Behind", .number(0...100000, step: 1, places: 1)),
            ShapeField("cast_rows", "Cast Rings", .pair(0...127)),
            ShapeField("cast_round", "Cast Round", .pair(0...256)),
            ShapeField("cast_reach", "Cast Reach", .pair(0...127)),
            ShapeField("cast_round_reach", "Cast Round Reach", .pair(0...255)),
            ShapeField("cast_offset", "Cast Offset", .word),
            ShapeField("around", "Around", .number(8...256, step: 1, places: 0), fallback: "32"),
            ShapeField("steps", "Steps", .number(1...64, step: 1, places: 0), fallback: "8"),
            ShapeField("blend", "Blend", .slider(0.01...1, step: 0.01, places: 2), fallback: "1"),
            ShapeField("lit", "Lit", .slider(0...1, step: 0.01, places: 2), fallback: "0.5"),
            ShapeField("shade", "Shade", .color),
            ShapeField("far", "Far", .number(0...100000, step: 1, places: 0)),
            ShapeField("over", "Over", .word),
            ShapeField("address", "Address", .pair(-100000...100000)),
            // A mesh grown from another is shaded into it over `meld` px from its foot.
            ShapeField("meld", "Meld", .number(0...100000, step: 1, places: 1), fallback: "0"),
            // A mesh that crosses another of its part is shaded into it there, over `meld` px, by naming it.
            ShapeField("into", "Into", .word),
            // The way its front faces, which its degrees round are counted from, and the color of its inside.
            ShapeField("front", "Front", .direction),
            ShapeField("cut", "Cut", .direction),
            ShapeField("cut_at", "Cut At", .number(-100000...100000, step: 1, places: 1), fallback: "0"),
            ShapeField("cut_and", "Cut And", .direction),
            ShapeField("cut_and_at", "Cut And At", .number(-100000...100000, step: 1, places: 1), fallback: "0"),
            ShapeField("rim", "Rim", .number(0...1000, step: 0.5, places: 1), fallback: "0"),
            ShapeField("inside", "Inside", .color),
            ShapeField("hollow", "Hollow", .number(0...1000, step: 0.5, places: 1), fallback: "0"),
            ShapeField("soften", "Soften", .number(0...1000, step: 0.5, places: 1), fallback: "0"),
            // A mesh with `over`, `address` and a region is a shell, raised off the mesh it lies on.
            ShapeField("rise", "Rise", .number(0...100000, step: 1, places: 2)),
            ShapeField("lip", "Lip", .number(0...100000, step: 1, places: 2)),
            ShapeField("swell", "Swells", .swells),
            // A shell's region written through points, as a path's is.
            ShapeField("through", "Through", .points),
            ShapeField("joins", "Joins", .joins, fallback: "corner"),
            ShapeField("closed", "Closed", .flag, fallback: "true"),
            ShapeField("op", "Operation", .choice(["union", "subtract", "intersect", "exclude"], none: true)),
            ShapeField("of", "Of", .names),
            ShapeField("tones", "Tones", .number(2...12, step: 1, places: 0), fallback: "2"),
            ShapeField("tone", "Tone", .number(0...11, step: 1, places: 0), fallback: "0"),
            ShapeField("tone_reach", "Tone Reach", .color),
            ShapeField("shaded", "Shaded", .number(0...2, step: 1, places: 0), fallback: "0"),
            ShapeField("smooth", "Smooth", .flag, fallback: "false"),
            ShapeField("shine", "Shine", .slider(0...1, step: 0.01, places: 2), fallback: "0"),
            ShapeField("pattern", "Pattern", .pattern),
            // The lit finish: smooth in linear light from its one color, in place of its stepped tones.
            ShapeField("finish", "Finish", .choice(["toned", "lit"], none: false), fallback: "toned"),
            ShapeField("highlight", "Highlight", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("highlight_size", "Highlight Size", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("scatter", "Scatter", .slider(0...1, step: 0.01, places: 2), fallback: "0"),
            ShapeField("scatter_color", "Scatter Color", .color),
            ShapeField("occlusion", "Occlusion", .slider(0...1, step: 0.01, places: 2), fallback: "0"),
            ShapeField("occlusion_reach", "Occlusion Reach", .number(0...100000, step: 1, places: 0), fallback: "16"),
            ShapeField("bands", "Bands", .number(0...64, step: 1, places: 0), fallback: "0"),
            ShapeField("band_soft", "Band Softness", .slider(0...1, step: 0.01, places: 2), fallback: "0"),
            // Its color varied where it stands at rest: blotches and streaks, each else its material's.
            ShapeField("mottle", "Mottle", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("mottle_size", "Mottle Size", .number(0...100000, step: 1, places: 1)),
            ShapeField("grain", "Grain", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("grain_size", "Grain Size", .number(0...100000, step: 1, places: 1)),
            ShapeField("grain_way", "Grain Way", .direction),
            ShapeField("sheen", "Sheen", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("sheen_color", "Sheen Color", .color),
            ShapeField("wet", "Wet", .slider(0...1, step: 0.01, places: 2)),
            // The real end's terms: a highlight drawn out across its way, a clear coat, Fresnel and a reflection.
            ShapeField("anisotropy", "Anisotropy", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("coat", "Coat", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("coat_size", "Coat Size", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("fresnel", "Fresnel", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("reflection", "Reflection", .slider(0...1, step: 0.01, places: 2)),
            // Wear where it stands proud and grime in its hollows, and the tone a worn place eases toward.
            ShapeField("wear", "Wear", .slider(0...1, step: 0.01, places: 2)),
            ShapeField("wear_color", "Wear Color", .color),
            ShapeField("press", "Press", .number(0...100000, step: 1, places: 0), fallback: "0"),
            ShapeField("edge_line", "Edge Line", .edgeLine),
            // A mesh takes no light edge, paint's `edge`: on a mesh the key is how a shell's edge comes down.
        ] + paint(color: "blue").map { $0.key == "edge" ? ShapeField("edge", "Edge", .choice(["wall", "round", "taper"], none: true)) : $0 },
        // A route, drawn nowhere, through points in depth.
        "route": [ShapeField("through", "Through", .points3, required: true), ShapeField("radius", "Radius", radius, fallback: "0")],
        // A relief, part of a lofted mesh's own surface, drawn nowhere and painted as that surface.
        "relief": [
            ShapeField("over", "Over", .word, required: true),
            ShapeField("address", "Address", .pair(-100000...100000), required: true),
            ShapeField("d", "Path Data", .word),
            // Its region written through points, as a path's is, closed unless it is a line by `width`.
            ShapeField("through", "Through", .points),
            ShapeField("joins", "Joins", .joins, fallback: "corner"),
            ShapeField("closed", "Closed", .flag),
            ShapeField("rule", "Fill Rule", .choice(["nonzero", "evenodd"], none: false), fallback: "nonzero"),
            ShapeField("width", "Width", .number(0...100000, step: 1, places: 2)),
            ShapeField("op", "Operation", .choice(["union", "subtract", "intersect", "exclude"], none: true)),
            ShapeField("of", "Of", .names),
            ShapeField("rise", "Rise", .number(-100000...100000, step: 1, places: 2), required: true),
            // A relief that is open leaves its host out where it has come to its full rise: a hole through it.
            ShapeField("open", "Open", .flag, fallback: "false"),
            ShapeField("rim", "Rim", .number(0...1000, step: 0.5, places: 1), fallback: "0"),
            ShapeField("edge", "Edge", .choice(["wall", "round", "taper"], none: true)),
            ShapeField("lip", "Lip", .number(0...100000, step: 1, places: 2)),
            ShapeField("swell", "Swells", .swells),
        ],
        "region": [
            ShapeField("over", "Over", .word, required: true),
            ShapeField("address", "Address", .pair(-100000...100000), required: true),
            ShapeField("d", "Path Data", .word),
            // Its region written through points, as a relief's is, closed unless it is a line by `width`.
            ShapeField("through", "Through", .points),
            ShapeField("joins", "Joins", .joins, fallback: "corner"),
            ShapeField("closed", "Closed", .flag),
            ShapeField("rule", "Fill Rule", .choice(["nonzero", "evenodd"], none: false), fallback: "nonzero"),
            ShapeField("width", "Width", .number(0...100000, step: 1, places: 2)),
            ShapeField("op", "Operation", .choice(["union", "subtract", "intersect", "exclude"], none: true)),
            ShapeField("of", "Of", .names),
            ShapeField("edge", "Edge", .choice(["wall", "round", "taper"], none: true)),
            ShapeField("lip", "Lip", .number(0...100000, step: 1, places: 2)),
            // The part of its member that carries it, and the open relief whose hole its edge may run through.
            ShapeField("carrier", "Carrier", .word, required: true),
            ShapeField("seam", "Seam", .word),
        ],
    ]

    /// A form's tones: lit and shade, and how far behind its use's root joint it takes its far tone.
    static let tones = [
        ShapeField("lit", "Lit", .slider(0...1, step: 0.01, places: 2)),
        ShapeField("shade", "Shade", .color),
        ShapeField("far", "Far", .number(0...100000, step: 1, places: 0)),
    ]

    /// The fields of a kind; none for a kind the table does not know.
    public static func of(_ kind: String) -> [ShapeField] { table[kind] ?? [] }

    /// A shape's glow, which every kind takes but those Insert places none of, the forms of a member in depth and a
    /// route: its color, a role or hex, its blur in px and its amount, written as the keys of its `glow` table
    /// (`Scene.readGlow`). The color says there is a glow, so taking it away takes the whole glow away.
    public static let glow: [ShapeField] = [
        ShapeField("glow.color", "Glow", .color),
        ShapeField("glow.blur", "Glow Blur", .number(0.5...400, step: 1, places: 1), fallback: "16"),
        ShapeField("glow.amount", "Glow Amount", .slider(0...1, step: 0.01, places: 2), fallback: "1"),
    ]

    /// Whether a shape of `kind` takes a glow: a kind the engine knows, and not one Insert places none of.
    public static func glows(_ kind: String) -> Bool {
        ShapeKinds.all.contains { $0.name == kind } && !ShapeKinds.uninserted.contains(kind)
    }

    /// What a thing is made of: the one key every kind of shape takes and every group and cast member's use takes too
    /// (`Scene.shapeKeys`, `Scene.groupKeys`), so it is declared once here, as the glow is, and not in each kind's row
    /// of the table. The Arrange pane shows it as a pop-up of the materials the movie's style may name, "None" taking
    /// the key out, so the thing is made of the nearest group's above it.
    public static let material = ShapeField("material", "Material", .word)

    /// Whether a thing takes a material: a shape of a kind the engine knows, or, with no kind, a group or a use.
    public static func takesMaterial(kind: String?) -> Bool {
        guard let kind else { return Scene.groupKeys.contains(material.key) }
        return ShapeKinds.all.contains { $0.name == kind } && Scene.shapeKeys.contains(material.key)
    }

    /// The materials the pop-up offers, in name order: the style's own and those laid under every style, or with no
    /// style read, the ones laid under every style alone.
    public static func materials(in style: Style?) -> [String] {
        style?.materialNames ?? Style.underlayMaterialNames
    }

    /// The same materials by family, as the pop-up lays them out, a submenu a family with members: each family in
    /// name order with its members in name order, or with no style read, the families laid under every style.
    public static func materialFamilies(in style: Style?) -> [(family: String, members: [String])] {
        style?.materialFamilies ?? Style.underlayMaterialFamilies
    }

    /// The pop-up's one edit: the material named, written on the thing, or nil taking the key out.
    public static func setMaterial(_ name: String?, of thing: SceneFile.Address) -> Edit {
        FieldValue.set(material.key, named: material.label, to: name, of: thing)
    }
}

/// What a field reads and writes for the thing at an address.
public enum FieldValue {
    /// The value a key has for the thing: the file's, or for a shape that is `like` a template and does not say it,
    /// the template's. Nil where neither says it, and the engine's default holds.
    public static func written(_ key: String, of thing: SceneFile.Address, in file: SceneFile) -> Any? {
        Placing.current(address(key, of: thing), file)
    }

    /// Where a field's key is in the thing: a key, or a dotted key's tables down to it, as `glow.color` is.
    public static func address(_ key: String, of thing: SceneFile.Address) -> SceneFile.Address {
        SceneFile.Address(thing.steps + key.split(separator: ".").map { .key(String($0)) })
    }

    /// The kind of the shape at an address, its own or its template's.
    public static func kind(of shape: SceneFile.Address, in file: SceneFile) -> String? {
        written("kind", of: shape, in: file) as? String
    }

    /// The template a shape is `like`, if it is.
    public static func template(of shape: SceneFile.Address, in file: SceneFile) -> String? {
        file.value(at: shape + "like") as? String
    }

    /// One field set, as one edit named by the field's label. A value is written on the thing itself, whether or not
    /// its template says the key; nil removes the key the thing has, and changes nothing where it has none.
    public static func set(_ key: String, named label: String, to value: Any?, of thing: SceneFile.Address) -> Edit {
        Edit(label, needs: [thing]) { file in
            let at = address(key, of: thing)
            // A key of a table the thing has none of starts the table with it, as `glow = { color = "amber" }`; and
            // the glow's color taken away takes the glow, which is nothing without it. So a glow's blur or amount on
            // a shape with no glow writes nothing: a glow table with no color is one the engine refuses.
            if at.steps.count > thing.steps.count + 1 {
                let table = SceneFile.Address(Array(at.steps.dropLast()))
                if value == nil, key == "glow.color" {
                    if file.value(at: table) != nil { try file.remove(at: table) }
                    return
                }
                if key.hasPrefix("glow."), key != "glow.color", file.value(at: table) == nil { return }
                if let value, file.value(at: table) == nil, case .key(let last)? = at.steps.last {
                    try file.set([last: value], at: table)
                    return
                }
            }
            if let value {
                try file.set(value, at: at)
            } else if file.value(at: at) != nil {
                try file.remove(at: at)
            }
        }
    }

    /// What a word field writes: the text as a string, or nothing (the key removed) when it is empty.
    public static func word(_ text: String) -> Any? { text.isEmpty ? nil : text }

    /// The formula a value is written as: a string whose first characters past its spaces are `=` and not `==`, or
    /// the first such element of a list. Nil for a value worked out from no formula.
    public static func expression(_ value: Any?) -> String? {
        if let a = value as? [Any] { return a.lazy.compactMap { expression($0) }.first }
        guard let s = value as? String else { return nil }
        let t = s.drop { $0 == " " || $0 == "\t" }
        return t.first == "=" && t.dropFirst().first != "=" ? s : nil
    }

    /// What a field typed as text writes: a formula, read for its grammar alone (the names it uses are the file's,
    /// which the engine checks when it reads it), or a number. Anything else is refused.
    public static func typedExpression(_ text: String) -> Result<Any, Placing.Refusal> {
        let typed = text.trimmingCharacters(in: .whitespaces)
        if typed.hasPrefix("=") {
            do {
                try Bingo.parse(typed)
                return .success(typed)
            } catch {
                return .failure(Placing.Refusal(message: "`\(typed)` is not a formula: \(error)"))
            }
        }
        if let x = Double(typed), x.isFinite { return .success(x == x.rounded() && abs(x) < 1e15 ? Int(x) as Any : x) }
        return .failure(Placing.Refusal(message: "`\(typed)` is neither a number nor a formula, which starts with `=`"))
    }

    /// A formula or a number set as one edit: on the key itself, or with `element` on that one element of the list
    /// the key holds, the others as they are.
    public static func setExpression(_ key: String, named label: String, to value: Any, of thing: SceneFile.Address, element: Int? = nil) -> Edit {
        Edit(label, needs: [thing]) { file in
            let at = thing + key
            guard let element else { return try file.set(value, at: at) }
            guard var list = Placing.current(at, file) as? [Any], list.indices.contains(element) else {
                throw Placing.Refusal(message: "`\(at)` has no element \(element)")
            }
            list[element] = value
            try file.set(list, at: at)
        }
    }

    /// A value as a word field shows it.
    public static func text(_ value: Any?) -> String {
        switch value {
        case let s as String: return s
        case let n as Int where type(of: value!) == Int.self: return String(n)
        case let x as Double: return number(x, places: 6)
        default: return ""
        }
    }

    /// A value as a number, whichever way the file writes it.
    public static func number(_ value: Any?) -> Double? {
        if let value, type(of: value) == Bool.self { return nil }
        if let i = value as? Int { return Double(i) }
        if let x = value as? Double { return x }
        return (value as? String).flatMap(Double.init)
    }

    /// A number to at most `places`, with no zeros trailing.
    public static func number(_ x: Double, places: Int) -> String {
        var s = String(format: "%.\(places)f", x)
        if s.contains(".") {
            while s.hasSuffix("0") { s.removeLast() }
            if s.hasSuffix(".") { s.removeLast() }
        }
        return s == "-0" ? "0" : s
    }

    /// A number held to a field's range and its places, as it is written.
    public static func held(_ x: Double, in range: ClosedRange<Double>, places: Int) -> Double {
        let scale = pow(10, Double(places))
        return (min(max(x, range.lowerBound), range.upperBound) * scale).rounded() / scale
    }

    /// A crop as its field shows it: its name, or its four numbers.
    public static func cropText(_ value: Any?) -> String {
        if let name = value as? String { return name }
        guard let a = value as? [Any] else { return "" }
        return a.map { text($0) }.joined(separator: ", ")
    }

    /// What a crop field writes: four numbers as a rect, anything else as a name, nothing when empty.
    public static func crop(_ text: String) -> Any? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        let parts = s.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
        if parts.count == 4, let r = parts as? [Double] { return r }
        return s
    }

    /// A span as two numbers, where the file says two.
    public static func span(_ value: Any?) -> [Double]? {
        guard let a = value as? [Any], a.count == 2, let from = number(a[0]), let to = number(a[1]) else { return nil }
        return [from, to]
    }

    /// A box as the field shows it, "w, h"; empty where the file says none.
    public static func boxText(_ value: Any?) -> String {
        span(value).map { $0.map { number($0, places: 2) }.joined(separator: ", ") } ?? ""
    }

    /// A typed box: two numbers, both more than 0, or nothing, which removes the key; nil where it reads as neither.
    public static func box(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        let parts = s.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
        guard parts.count == 2, let box = parts as? [Double], box.allSatisfy({ $0 > 0 }) else { return nil }
        return .some(box)
    }

    /// A typed pair: two numbers of any sign, apart by a comma or spaces, each within `range`; nil where it reads as
    /// anything else.
    public static func pair(_ typed: String, in range: ClosedRange<Double> = -.greatestFiniteMagnitude ... .greatestFiniteMagnitude) -> [Double]? {
        let parts = typed.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
        guard parts.count == 2, let pair = parts as? [Double], pair.allSatisfy({ $0.isFinite && range.contains($0) }) else { return nil }
        return pair
    }

    /// Numbers as a file writes them: a whole one as an integer.
    public static func written(_ numbers: [Double]) -> [Any] {
        numbers.map { $0 == $0.rounded() && abs($0) < 1e15 ? Int($0) as Any : $0 }
    }

    /// A flag as the file has it; nil where it says none or says something else.
    public static func flag(_ value: Any?) -> Bool? { value as? Bool }

    /// Lengths as the field shows them, "12, 8"; empty where the file says none.
    public static func lengthsText(_ value: Any?) -> String {
        guard let a = value as? [Any] else { return "" }
        let numbers = a.compactMap { number($0) }
        return numbers.count == a.count ? numbers.map { number($0, places: 2) }.joined(separator: ", ") : ""
    }

    /// A typed direction: three numbers not all 0, or nothing, which removes the key; nil where it reads as neither.
    public static func direction(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        let parts = s.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
        guard let way = parts as? [Double], way.count == 3, way.allSatisfy(\.isFinite), way.contains(where: { $0 != 0 }) else { return nil }
        return .some(way)
    }

    /// Typed lengths: one or more numbers, none below 0 and not all 0, or nothing, which removes the key; nil where
    /// it reads as neither.
    public static func lengths(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        let parts = s.split(whereSeparator: { $0 == "," || $0 == " " }).map { Double($0) }
        guard let lengths = parts as? [Double], !lengths.isEmpty, lengths.allSatisfy({ $0 >= 0 }), lengths.contains(where: { $0 > 0 }) else { return nil }
        return .some(lengths)
    }

    /// Points as the field shows them, "10 0, 70 0, 80 50"; empty where the file says none.
    public static func pointsText(_ value: Any?, dimension: Int = 2) -> String {
        guard let a = value as? [Any] else { return "" }
        let pairs = a.compactMap { ($0 as? [Any]).flatMap { p -> [Double]? in
            let n = p.compactMap { number($0) }
            return n.count == dimension && p.count == dimension ? n : nil
        } }
        return pairs.count == a.count ? pairs.map { $0.map { number($0, places: 2) }.joined(separator: " ") }.joined(separator: ", ") : ""
    }

    /// Typed points: points apart by commas, each `dimension` numbers apart by a space, 2 to 256 of them, or
    /// nothing, which removes the key; nil where it reads as neither.
    public static func points(_ text: String, dimension: Int = 2) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        var out: [[Any]] = []
        for part in s.split(separator: ",") {
            let n = part.split(separator: " ").map { Double($0) }
            guard n.count == dimension, let pair = n as? [Double], pair.allSatisfy(\.isFinite) else { return nil }
            out.append(written(pair))
        }
        guard (2...256).contains(out.count) else { return nil }
        return .some(out)
    }

    /// A mesh's pattern as the field shows it: its kind, count and color, and its turn where it has one; empty where
    /// the file says none.
    public static func patternText(_ value: Any?) -> String {
        let table: [String: Any]
        if let d = value as? [String: Any] { table = d } else if let pairs = value as? [(String, Any)] { table = Dictionary(pairs, uniquingKeysWith: { a, _ in a }) } else { return "" }
        guard let kind = table["kind"] as? String, let count = number(table["count"]), let color = table["color"] as? String else { return "" }
        var text = "\(kind) \(number(count, places: 0)) \(color)"
        if let turn = number(table["turn"]), turn != 0 { text += " \(number(turn, places: 2))" }
        return text
    }

    /// A typed pattern, as `patternText` shows it: `stripes`, `bands` or `checks`, a whole count, a color and an
    /// optional turn; nothing removes the key; nil where it reads as none.
    public static func pattern(_ text: String) -> Any?? {
        let words = text.split(separator: " ").map(String.init)
        if words.isEmpty { return .some(nil) }
        guard (3...4).contains(words.count), ["stripes", "bands", "checks"].contains(words[0]),
              let count = Double(words[1]), count == count.rounded(), count >= 1 else { return nil }
        var table: [(String, Any)] = [("kind", words[0]), ("count", written([count])[0]), ("color", words[2])]
        if words.count == 4 {
            guard let turn = Double(words[3]), turn.isFinite else { return nil }
            table.append(("turn", written([turn])[0]))
        }
        return .some(table)
    }

    /// A mesh's edge line as the field shows it: its width, then its color, `always` and `outline` where it says
    /// them; empty where the file says none or says what the field cannot.
    public static func edgeLineText(_ value: Any?) -> String {
        let table: [String: Any]
        if let d = value as? [String: Any] { table = d } else if let pairs = value as? [(String, Any)] { table = Dictionary(pairs, uniquingKeysWith: { a, _ in a }) } else { return "" }
        guard let width = number(table["width"]) else { return "" }
        var words = [number(width, places: 2)]
        if let color = table["color"] as? String { words.append(color) }
        if table["where"] as? String == "always" { words.append("always") }
        if table["outline"] as? Bool == true { words.append("outline") }
        return words.joined(separator: " ")
    }

    /// A typed edge line, as `edgeLineText` shows it: a width more than 0, then any of a color, `always` (or
    /// `same-tone`) and `outline`, each once; nothing removes the key; nil where it reads as none.
    public static func edgeLine(_ text: String) -> Any?? {
        let words = text.split(separator: " ").map(String.init)
        guard let first = words.first else { return .some(nil) }
        guard let width = Double(first), width > 0, width.isFinite else { return nil }
        var table: [(String, Any)] = [("width", written([width])[0])]
        var color: String?, rule: String?, outline = false
        for word in words.dropFirst() {
            switch word {
            case "always", "same-tone":
                guard rule == nil else { return nil }
                rule = word
            case "outline":
                guard !outline else { return nil }
                outline = true
            default:
                guard color == nil else { return nil }
                color = word
            }
        }
        if let color { table.append(("color", color)) }
        if rule == "always" { table.append(("where", "always")) }
        if outline { table.append(("outline", true)) }
        return .some(table)
    }

    /// A shell's swells as the field shows them: each `x y rise reach`, apart by semicolons; empty where the file says
    /// none or says what the field cannot.
    public static func swellsText(_ value: Any?) -> String {
        guard let a = value as? [Any] else { return "" }
        var out: [String] = []
        for item in a {
            let swell: [String: Any]
            if let d = item as? [String: Any] { swell = d } else if let pairs = item as? [(String, Any)] { swell = Dictionary(pairs, uniquingKeysWith: { a, _ in a }) } else { return "" }
            guard let at = swell["at"] as? [Any], at.count == 2, let x = number(at[0]), let y = number(at[1]),
                  let rise = number(swell["rise"]), let reach = number(swell["reach"]) else { return "" }
            out.append([x, y, rise, reach].map { number($0, places: 2) }.joined(separator: " "))
        }
        return out.joined(separator: "; ")
    }

    /// Typed swells, as `swellsText` shows them: up to eight, each four numbers, where it stands, how much higher and
    /// how far it reaches, more than 0; nothing removes the key; nil where it reads as none.
    public static func swells(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        var out: [Any] = []
        for part in s.split(separator: ";") {
            let typed = part.split(separator: " ").map { Double($0) }
            guard typed.count == 4, let n = typed as? [Double], n.allSatisfy(\.isFinite), n[3] > 0 else { return nil }
            let swell: [(String, Any)] = [("at", written([n[0], n[1]])), ("rise", written([n[2]])[0]), ("reach", written([n[3]])[0])]
            out.append(swell)
        }
        guard (1...8).contains(out.count) else { return nil }
        return .some(out)
    }

    /// A mesh's cage as its field shows it, which edits nothing: its points and faces counted, as `8 points, 6 faces`;
    /// empty where the file writes no cage.
    public static func cageText(_ value: Any?) -> String {
        guard let cage = value as? [String: Any] else { return "" }
        func count(_ key: String, _ one: String) -> String? {
            guard let list = cage[key] as? [Any], !list.isEmpty else { return nil }
            return "\(list.count) \(one)\(list.count == 1 ? "" : "s")"
        }
        return [count("points", "point"), count("faces", "face"), count("creases", "crease")].compactMap { $0 }.joined(separator: ", ")
    }

    /// The meshes a mesh wraps as the field shows them: each `mesh depth`, apart by semicolons; empty where the file
    /// says none or says what the field cannot.
    public static func wrapsText(_ value: Any?) -> String {
        let items: [Any]
        if let a = value as? [Any] { items = a } else if let one = value as? [String: Any] { items = [one] } else { return "" }
        var out: [String] = []
        for item in items {
            let source: [String: Any]
            if let d = item as? [String: Any] { source = d } else if let pairs = item as? [(String, Any)] { source = Dictionary(pairs, uniquingKeysWith: { a, _ in a }) } else { return "" }
            guard source.count == 2, let mesh = source["mesh"] as? String, !mesh.isEmpty, !mesh.contains(where: \.isWhitespace),
                  let depth = number(source["depth"]) else { return "" }
            out.append("\(mesh) \(number(depth, places: 2))")
        }
        return out.joined(separator: "; ")
    }

    /// Typed wraps, as `wrapsText` shows them: one or more, each a mesh's name and a depth in px, 0 or more; nothing
    /// removes the key; nil where it reads as none.
    public static func wraps(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        var out: [Any] = []
        for part in s.split(separator: ";") {
            let typed = part.split(separator: " ")
            guard typed.count == 2, Double(typed[0]) == nil, let depth = Double(typed[1]), depth.isFinite, depth >= 0 else { return nil }
            let source: [(String, Any)] = [("mesh", String(typed[0])), ("depth", written([depth])[0])]
            out.append(source)
        }
        return .some(out)
    }

    /// The rings a mesh lands as the field shows them: each `first` or `last`, then `mesh depth` for each mesh it
    /// is set down on, then `reach` and its share where it writes one, apart by semicolons; empty where the file
    /// says none or says what the field cannot.
    public static func landingsText(_ value: Any?) -> String {
        func table(_ item: Any) -> [String: Any]? {
            if let d = item as? [String: Any] { return d }
            return (item as? [(String, Any)]).map { Dictionary($0, uniquingKeysWith: { a, _ in a }) }
        }
        guard let items = value as? [Any] else { return "" }
        var out: [String] = []
        for item in items {
            guard let entry = table(item), let ring = entry["ring"] as? String, ring == "first" || ring == "last", let on = entry["on"] as? [Any], !on.isEmpty,
                  entry.keys.allSatisfy({ ["ring", "on", "reach"].contains($0) }) else { return "" }
            var words = [ring]
            for one in on {
                guard let source = table(one), source.count == 2, let mesh = source["mesh"] as? String, !mesh.isEmpty, !mesh.contains(where: \.isWhitespace),
                      let depth = number(source["depth"]) else { return "" }
                words += [mesh, number(depth, places: 2)]
            }
            if let written = entry["reach"] {
                guard let reach = number(written) else { return "" }
                words += ["reach", number(reach, places: 2)]
            }
            out.append(words.joined(separator: " "))
        }
        return out.joined(separator: "; ")
    }

    /// Typed landings, as `landingsText` shows them: one for the first ring, one for the last or both, each on one
    /// or more meshes by name with a depth in px, 0 or more, and a `reach` more than 0 and at most 1 where it gives
    /// one; nothing removes the key; nil where it reads as none.
    public static func landings(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        var out: [Any] = [], rings: Set<String> = []
        for part in s.split(separator: ";") {
            var typed = part.split(separator: " ").map(String.init)
            guard let ring = typed.first, ring == "first" || ring == "last", rings.insert(ring).inserted else { return nil }
            typed.removeFirst()
            var reach: Double?
            if typed.count >= 4, typed[typed.count - 2] == "reach" {
                guard let r = Double(typed[typed.count - 1]), r > 0, r <= 1 else { return nil }
                reach = r
                typed.removeLast(2)
            }
            guard !typed.isEmpty, typed.count % 2 == 0 else { return nil }
            var on: [Any] = []
            for k in stride(from: 0, to: typed.count, by: 2) {
                guard Double(typed[k]) == nil, let depth = Double(typed[k + 1]), depth.isFinite, depth >= 0 else { return nil }
                let source: [(String, Any)] = [("mesh", typed[k]), ("depth", written([depth])[0])]
                on.append(source)
            }
            var entry: [(String, Any)] = [("ring", ring), ("on", on)]
            if let reach { entry.append(("reach", written([reach])[0])) }
            out.append(entry)
        }
        return .some(out)
    }

    /// A mesh's rings as the field shows them: each `at w d` or `at r0 r1 r2 …`, then `+ x d` where shifted, apart
    /// by semicolons; empty where the file says none or says what the field cannot.
    public static func ringsText(_ value: Any?) -> String {
        guard let a = value as? [Any] else { return "" }
        var out: [String] = []
        for item in a {
            let ring: [String: Any]
            if let d = item as? [String: Any] { ring = d } else if let pairs = item as? [(String, Any)] { ring = Dictionary(pairs, uniquingKeysWith: { a, _ in a }) } else { return "" }
            guard let at = number(ring["at"]) else { return "" }
            func numbers(_ v: Any?) -> [Double]? {
                guard let list = v as? [Any] else { return nil }
                let n = list.compactMap { number($0) }
                return n.count == list.count ? n : nil
            }
            guard let measures = numbers(ring["size"]) ?? numbers(ring["radii"]) else { return "" }
            var text = ([at] + measures).map { number($0, places: 2) }.joined(separator: " ")
            if let shift = numbers(ring["shift"]), shift.count == 2 { text += " + " + shift.map { number($0, places: 2) }.joined(separator: " ") }
            out.append(text)
        }
        return out.joined(separator: "; ")
    }

    /// Typed rings, as `ringsText` shows them: two or more, each `at` and then two numbers, an ellipse's `size`, or
    /// three or more, its `radii`, and an optional `+ x d` shift; nothing removes the key; nil where it reads as
    /// neither.
    public static func rings(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        var out: [Any] = []
        for part in s.split(separator: ";") {
            let halves = part.split(separator: "+", omittingEmptySubsequences: false)
            guard (1...2).contains(halves.count) else { return nil }
            let main = halves[0].split(separator: " ").map { Double($0) }
            guard main.count >= 3, let n = main as? [Double], n.allSatisfy(\.isFinite) else { return nil }
            var ring: [(String, Any)] = [("at", written([n[0]])[0])]
            ring.append((n.count == 3 ? "size" : "radii", written(Array(n.dropFirst()))))
            if halves.count == 2 {
                let shift = halves[1].split(separator: " ").map { Double($0) }
                guard shift.count == 2, let d = shift as? [Double], d.allSatisfy(\.isFinite) else { return nil }
                ring.append(("shift", written(d)))
            }
            out.append(ring)
        }
        guard out.count >= 2 else { return nil }
        return .some(out)
    }

    /// Joins as the field shows them: one word or number, or each apart by commas; empty where the file says none.
    public static func joinsText(_ value: Any?) -> String {
        func one(_ v: Any) -> String? {
            if let s = v as? String { return s }
            return number(v).map { number($0, places: 2) }
        }
        if let a = value as? [Any] {
            let parts = a.compactMap(one)
            return parts.count == a.count ? parts.joined(separator: ", ") : ""
        }
        return value.flatMap(one) ?? ""
    }

    /// Typed joins: `corner`, `smooth` or a radius from 0 up, one for every point or apart by commas one for each,
    /// or nothing, which removes the key; nil where it reads as neither.
    public static func joins(_ text: String) -> Any?? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return .some(nil) }
        var out: [Any] = []
        for part in s.split(separator: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            if part == "corner" || part == "smooth" {
                out.append(part)
            } else if let r = Double(part), r.isFinite, r >= 0 {
                out.append(written([r])[0])
            } else {
                return nil
            }
        }
        return .some(out.count == 1 ? out[0] : out)
    }

    /// A list of names as a field shows it: joined by commas; empty for anything else.
    public static func namesText(_ value: Any?) -> String {
        guard let a = value as? [Any] else { return "" }
        let names = a.compactMap { $0 as? String }
        return names.count == a.count ? names.joined(separator: ", ") : ""
    }

    /// Typed names, apart by commas or spaces, or nothing, which removes the key.
    public static func names(_ text: String) -> Any?? {
        let names = text.split(whereSeparator: { $0 == "," || $0 == " " }).map(String.init)
        return names.isEmpty ? .some(nil) : .some(names)
    }

    /// The `id`s of the shapes a key may name for their outline, in file order: every `path`, `rect`, `disc` and `text`
    /// with an `id` but the thing itself, as a `clip`, a `trace` or a boolean's `of` names them; with `kinds`, only
    /// those, as a move's `along` names a `path` or a `text`. The shapes are those of the thing's own list, the
    /// scene's or its shot's, since a name is its list's own.
    public static func outlines(in file: SceneFile, except thing: SceneFile.Address? = nil, kinds: [String] = Acting.outlined) -> [String] {
        let list = thing.flatMap(ShapeList.list(of:)) ?? .root
        return list.entries(in: file).compactMap { shape in
            guard shape != thing, let id = file.value(at: shape + "id") as? String, kinds.contains(kind(of: shape, in: file) ?? "") else { return nil }
            return id
        }
    }

    /// A chosen file as a scene writes it: relative to the scene's folder where the file is under it, and whole
    /// otherwise.
    public static func path(to file: URL, fromSceneAt scene: URL) -> String {
        let folder = scene.deletingLastPathComponent().standardizedFileURL.path
        let path = file.standardizedFileURL.path
        let under = folder.hasSuffix("/") ? folder : folder + "/"
        return path.hasPrefix(under) ? String(path.dropFirst(under.count)) : path
    }
}

/// A color as a scene writes it: a role of the style's palette, or `#rrggbb`.
public enum ColorText {
    /// The roles a color field offers: the palette's names in order, without the `-dark` tones a page's fold uses.
    public static func roles(in style: Style) -> [String] {
        style.palette.keys.filter { !$0.hasSuffix("-dark") }.sorted()
    }

    /// Whether a color is written as hex and not as a role.
    public static func isHex(_ color: String) -> Bool { color.hasPrefix("#") }

    /// `#rrggbb` for components from 0 to 1. A scene's color has no alpha.
    public static func hex(red: Double, green: Double, blue: Double) -> String {
        let c = [red, green, blue].map { Int((min(max($0, 0), 1) * 255).rounded()) }
        return String(format: "#%02x%02x%02x", c[0], c[1], c[2])
    }

    /// A role as a pop-up names it: "Blue".
    public static func title(_ role: String) -> String {
        role.prefix(1).uppercased() + role.dropFirst()
    }
}
