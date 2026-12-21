import AppKit
import LivenEngine

/// What a shape is asked to draw at one moment. The space is already moved to the shape's center and turned to its
/// tilt, so a shape draws itself about the origin, `w` wide and `h` tall.
public struct ShapeFrame {
    public var w: Double, h: Double
    public var alpha: Double
    /// 0 to 1: how far the shape is through a move that asked for `morph` (a page becoming a row).
    public var morph: Double
    /// Seconds since the shape came to rest; nil while it is still flying in.
    public var sinceLand: Double?
    public var t: Double
    public var land: Double
    /// When the shape leaves the frame for good; infinity for one that stays.
    public var gone: Double
    /// Its width at rest, for a shape whose details scale with it.
    public var restW: Double
    /// For a line of text that is typing on: how many of its characters to draw. Nil draws them all.
    public var typed: Int?
    /// How many times its size the frame is being drawn. The space is already scaled, which a shadow does not
    /// follow: a shape that casts its own multiplies the shadow's offset and blur by this.
    public var scale = 1.0
    /// For a shape with an outline: the share of its stroke's length a `draw` has revealed, from its start. 1 is the
    /// whole stroke, and 0 none of it.
    public var drawn = 1.0
    /// For a `path` a move is morphing: its outline now, in its box. Nil is the outline it was written with.
    public var outline: PathData? = nil
    /// For a `path` built by `op` from other shapes: the outline they make now, about the shape's origin. Nil for
    /// every other shape.
    public var path: CGPath? = nil
    /// Whether the shape has a `draw` at all, at any time: one that has is drawn from its outline throughout, so
    /// it does not change as its draw ends.
    public var draws = false
    /// Whether its `draw` writes it by hand (`pen = "hand"`): a text's letters revealed along their pen paths.
    public var hand = false
    /// The paint a move or an accent has reached, over what the shape was written with; nil draws it as written.
    var tint: Tint? = nil
    /// The hand an outlined shape is redrawn by while its thing moves: set for every outlined shape that may wobble,
    /// in a style whose `wobble` is above 0, its amplitude 0 at rest; nil in every other case, which draws as written.
    var wobble: Wobble? = nil
    /// How many times as wide its lines are drawn as written: 1 but in a cast member whose lines follow its scale.
    public var lines = 1.0
    /// How many times its corners' radii are drawn as written: the use's scale where the lines follow it and the
    /// shape is built at its size in the frame, else 1.
    public var geometry = 1.0
    /// Under a group that stretches what is in it: what takes the frame back into the space the shape's own lines
    /// are measured in (`Paint.lineSpace`). Nil for every other shape.
    var lineSpace: CGAffineTransform? = nil
    /// For a limb with `lit`: the direction away from its light, unit, in the space it draws its outline in. Nil
    /// for every other shape, and where the light has no part across the frame.
    var away: CGVector? = nil
}

/// One kind of thing a scene can put on screen. The vocabulary is the list in `ShapeKinds`; a new mark is a new
/// type here, written once and then free to every scene.
public protocol Shape {
    /// True (the usual case) when the engine casts the style's shadow, applies the alpha and flattens the shape in
    /// one layer. A shape that returns false does all three itself.
    var composited: Bool { get }
    /// Height over width when the content fixes it (a crop, a picture); the scene then gives a width only.
    var aspect: Double? { get }
    /// For a tuck with `fit = "box"`: the shape's box as a share of the cell's larger side.
    var inkShare: Double { get }
    /// The named parts another shape or a group can be placed `on`, as rects about the shape's origin when it is
    /// `w` by `h`. Every shape also has `box`, its whole rect, which the scene adds.
    func parts(w: Double, h: Double) -> [String: CGRect]
    /// How many characters the shape's line of text has, for a shape that can `type`; nil for one that cannot.
    var characters: Int? { get }
    /// True for a shape that draws differently as time passes while it stands, with no act of its own: a live
    /// mark's pulse, a wave's loop, a crop playing its capture. A scene that holds one is not a still.
    var moves: Bool { get }
    /// True for a form, drawn in depth in a part of a member in depth: what `is Form` says, answered by the shape's
    /// own witness so a reader over every shape at once makes no dynamic cast.
    var standsInDepth: Bool { get }
    /// The marks the shape makes at this moment, as paint operations in the shape's own space about its origin.
    func ops(_ f: ShapeFrame, _ env: Env) throws -> [PaintOp]
}

public extension Shape {
    var composited: Bool { true }
    var aspect: Double? { nil }
    var inkShare: Double { 1 }
    func parts(w: Double, h: Double) -> [String: CGRect] { [:] }
    var characters: Int? { nil }
    var moves: Bool { false }
    var standsInDepth: Bool { false }
}

public struct ShapeKind {
    public let name: String
    public let summary: String
    /// The keys of a `[[shape]]` table that belong to this kind (beside the ones every shape takes).
    public let keys: [String]
    /// True for a kind a preset brings: the engine draws it in every scene, and an app offers it only while a preset
    /// that names it is installed.
    public internal(set) var preset = false
    let make: (Table, Env) throws -> Shape
}

public enum ShapeKinds {
    public static let all: [ShapeKind] = [
        ShapeKind(name: "pill", summary: "a capsule with an optional glyph (session, commit) and a word", keys: ["color", "glyph", "word"], preset: true) { try Pill($0, $1) },
        ShapeKind(name: "page", summary: "a page with a folded corner; with `morph` in a move it becomes a row", keys: ["color"]) { try Page($0, $1) },
        ShapeKind(name: "mark", summary: "a status dot in one state: working, awaiting, done, background, idle, error", keys: ["state"], preset: true) { try Mark($0, $1) },
        ShapeKind(name: "wave", summary: "a thinking wave: three bars rising and falling on a loop, the size its width", keys: ["color"], preset: true) { try Wave($0, $1) },
        ShapeKind(name: "crop", summary: "a live piece of the capture: `crop` (a rect or a name), `span`, `radius`, `grow_up`", keys: ["crop", "span", "radius", "grow_up"]) { try Crop($0, $1) },
        ShapeKind(name: "window", summary: "a window silhouette: a title bar and three dots, and a `numeral` if given (in `ink`)", keys: ["color", "radius", "numeral", "ink"]) { try Window($0, $1) },
        ShapeKind(name: "laptop", summary: "an open laptop seen from in front and a little above: `tip` is the share of its height the keyboard deck takes", keys: ["color", "screen", "tip"]) { try Laptop($0, $1) },
        ShapeKind(name: "rect", summary: "a round rect, filled in `color` and stroked in `stroke` if given", keys: ["radius"] + Paint.keys) { try Block($0, $1, disc: false) },
        ShapeKind(name: "disc", summary: "an ellipse, filled in `color` and stroked in `stroke` if given", keys: Paint.keys) { try Block($0, $1, disc: true) },
        ShapeKind(name: "path", summary: "any outline, as SVG path data in `d`, written in `box` (the size where none) and scaled to the size; filled with `color` by `rule` and stroked in `stroke`, or with neither a line in `ink`; or, with `op` and `of`, the union, subtraction, intersection or exclusion of other shapes' outlines; or, with `cast`, `onto` and `reach`, the shade one shape casts on another, the first's outline moved `reach` px away from the light and laid on the second's, in the second's color's shade unless it gives its own `color`; or through points in `through`, each joined by `joins` (corner, smooth or a round of a radius), closed unless `closed = false`; `radius` rounds each corner between two straight segments, in px", keys: ["d", "box", "rule", "op", "of", "cast", "onto", "reach", "through", "joins", "closed", "radius"] + Paint.keys) { try PathShape($0, $1) },
        ShapeKind(name: "line", summary: "a straight line from `from` to `to`, in the space `at` is written in", keys: ["from", "to"] + Paint.keys.filter { $0 != "color" && $0 != "fill" }) { try LineShape($0, $1) },
        ShapeKind(name: "limb", summary: "the flesh on a bone: a tapered outline from `from` to `to`, a half round about each end, `width[0]` across at `from` and `width[1]` at `to`, each side pushed out by `swell` at `belly` of the way along, the end `flat` names (`from`, `to` or `both`) cut square; with `lit`, the share of its width the light falls on, the rest painted in `shade` (by default its color's shade); in a part of a member in depth its ends are parts' names, their joints, or three numbers in its part's space, and it is drawn by the outline the camera sees", keys: ["from", "to", "width", "swell", "belly", "flat", "lit", "shade", "far"] + Paint.keys) { LimbForm.isForm($0) ? try LimbForm($0, $1) as Shape : try LimbShape($0, $1) },
        ShapeKind(name: "arc", summary: "part of the ellipse in the box, from `angles[0]` to `angles[1]` degrees clockwise from 12 o'clock, open or closed by `close`", keys: ["angles", "close"] + Paint.keys) { try ArcShape($0, $1) },
        ShapeKind(name: "polygon", summary: "a regular polygon of `sides` corners in the box, the first at 12 o'clock, each rounded by `radius` px", keys: ["sides", "radius"] + Paint.keys) { try PolygonShape($0, $1) },
        ShapeKind(name: "star", summary: "a star of `points` points in the box, the first at 12 o'clock, its inner corners at `inner` of the way out, its points and inner corners rounded by `radius` px", keys: ["points", "inner", "radius"] + Paint.keys) { try StarShape($0, $1) },
        ShapeKind(name: "ball", summary: "a sphere in a part of a member in depth: about `at`, a part's name or three numbers in its part's space, of `radius` px, drawn as the circle the camera sees; with `lit`, the share of its width the light falls on, the rest in `shade` (by default its color's shade), and with `far`, px, its color and shade a step deeper where it stands that far behind its use's root joint", keys: ["radius", "lit", "shade", "far"] + Paint.keys) { try BallShape($0, $1) },
        ShapeKind(name: "block", summary: "a box in a part of a member in depth: about `at`, a part's name or three numbers in its part's space, `size = [w, h, d]` along the part's x, y and z, drawn as the outline the camera sees of it with each corner rounded by `radius` px; with `lit`, its faces turned to the light in its color and the rest in `shade` (by default its color's shade), and with `far`, px, its color and shade a step deeper where it stands that far behind its use's root joint", keys: ["radius", "lit", "shade", "far"] + Paint.keys) { try BlockShape($0, $1) },
        ShapeKind(name: "mesh", summary: "a surface in a part of a member in depth, extruded from a path `d` (flat, y down, about its own origin, its holes by `rule`, nonzero or evenodd) by `thick`, px, half each way from its plane, standing in its part with the path's origin at `at = [x, y, z]` ([0, 0, 0]) and its front face toward `side` (front), its marks lying on its `front` or `back` face; or lofted along `axis`, two or more points joined by a smooth curve, each three numbers in its part's space or a part's name, its joint, the named parts running down one chain from its own part or below it with numbers only before the first and after the last, a mesh through parts bending as they turn, each joint's turn spread over `blend`, 0 to 1 (1), of the stretch to either side, through `rings`, each `{ at, size = [w, d] }` or `{ at, radii = [r0, r1, …] }` with an optional `shift = [x, d]`, `at` the share of the axis's length from 0 to 1, sampled `around` points a ring (32) and `steps` between two rings (8), its first ring's front, where degrees round it are counted from, made square to the axis from `front = [x, y, z]` ([0, 0, 1], toward the viewer), which an axis that runs toward the viewer states, and `inside`, a color, what its inner side is painted where a relief's `open` or a `cut` shows it, and `cut = [x, y, z]`, a plane square to that way standing `cut_at`, px (0), along it from the part's origin, the mesh left out past it, an end open on a slant, and with `cut_and = [x, y, z]` and `cut_and_at` a second plane, the mesh left out only past both, a notch with a floor, with `rim`, px (0), how thick it reads there; `hollow`, px (0, none), the depth a relief sunk in it stands under its ringed surface for each tone deeper it is painted, into tones past those the light steps it through, five tones in all for a mesh of five or fewer and twelve for one of more; or, in place of `rings`, lofted from a `wrap` of other meshes of its member, `[{ mesh, depth }, …]`, each named by its `id` and grown by its `depth`, px, square to its surface, its rings the outermost surface met along `around` rays a ring (128) at `stations` rings along its axis (4 to 128, 32), its axis points of three numbers whose ends stand on the poles of what it wraps, hollows narrower than a ball of radius `bridge`, px (0), spanned, taking no `over`, `into`, `meld` or `blend`; or, in place of `rings` and `axis`, a `surface` of rings in space, the name of a `fn name(round, along)` of its member's `bingo` block that gives each point as `[x, y, z]` in its part's space, `round` and `along` shares from 0 to 1, worked out at `around` points a ring (8 to 256, 64) on `stations` rings (2 to 128, 16) and drawn with `steps` between two rings (2), its rings standing where the function gives them on no axis, both its ends open, each with a wall `rim`, px (0), deep, an address on it `[along, around]` the share from its first ring to its last and degrees round, taking no `axis`, `front`, `cut`, `blend`, `over` or `address`, and with `land`, up to two of `{ ring, on = [{ mesh, depth }, …], reach }`, its `first` or `last` ring set down on the meshes of its member `on` names by their `id`, each point at the nearest place that stands `depth`, px, off its mesh and no nearer than its own depth to the others, the move carried along the surface and dying away over `reach`, a share of it from 0 to 1 (1), and with `cast`, `[{ mesh, depth }, …]`, its whole grid set down on those meshes of its member as they rest, each point moved along the way its written sheet faces there to where that way last leaves the meshes grown by their depths, from `behind`, px, behind it, which is how far in it may move, a point whose way meets nothing left as written, hollows narrower than a ball of radius `bridge`, px (0), spanned, only rings `cast_rows = [first, last]` and, round each, `cast_round = [first, count]` points cast (all), eased to the written sheet over `cast_reach = [first, last]` rings and `cast_round_reach = [first, last]` points at the span's ends (0), and `cast_offset`, a `fn name(round, along)` whose distance, px, is added after along the way the cast sheet faces, never to nearer a mesh than its depth, a mesh cast before its rings are landed; or, in place of `rings`, `axis`, `wrap` and `surface`, a `cage = { points, faces, creases }`, control points in its part's space, each `[x, y, z]` or `{ name, at = [x, y, z] }`, each number a number or a formula of its member's params, its `faces` each three or more points counter-clockwise seen from outside and its `creases` edges kept sharp, each `[a, b]`, and its `seams`, edges named as `creases` are, along which its chart, its surface unfolded flat in px of its lengths, is cut, a point's `chart = [x, y]` pinning its place on that chart, every point named by its place in `points` from 0 or by its name, smoothed into a surface of any shape, an edge on one face an open border, taking no `axis`, `around`, `steps`, toned `pattern`, `over`, `hollow`, `soften`, `rim` or `cut`, and no shell, relief or region over it, a cage with a chart laying a lit pattern on its surface by that chart and taking art and a lock `over` it at `address = [x, y]`, px on its chart, or a point's name, and with `into`, one mesh's `id` of its member or a list of them, any mesh but a relief or a region, and `meld`, px, no default, its painted normals blended toward each named mesh's within that distance of it, no point moved; drawn where its part stands in its color where it faces the light past `lit` (0.5) and in `shade` elsewhere (by default its color's shade), and with `far`, px, its color and shade a step deeper where it stands that far behind its use's root joint; with `over`, the `id` of a mesh of its part, and `address = [along, around]` on it, a lock grown from there, its axis written in the root's frame from `[0, 0, 0]`, x around, y along and z out of the surface, its shading blended into the host's over `meld`, px (0), from its foot so its tone crosses the join unbroken; with `into`, the `id` of another mesh of its part lofted from rings that it crosses, and `meld`, px, its shading blended into that mesh's within that distance of it, two meshes that each name the other meeting in one tone; with `over`, `address` and a region, a shell lying on that mesh, the region a path `d` flat about the address as art is, x px around and y px down the axis, its holes by `rule`, or `through` points joined by `joins` and closed unless `closed = false`, as a path's are, each point a number or a formula of its member's params, or the outline of the one piece of art `of` names, or built by `op`, union, subtract, intersect or exclude, from the outlines of two or more `of` names, art laid on that mesh at the shell's address that stands still, raised off the mesh by `rise`, px, its edge coming down as `edge`, wall, round or taper (round), over `lip`, px (its rise), and `swell`, up to 8 of `{ at = [x, y], rise, reach }`, standing it higher or lower about a place, a shell bending with the mesh it lies on and pressed with it, art laid `over` a shell lying on it at the addresses of the mesh under it, and a mesh grown `over` one starting at its surface; `tones`, 2 to 12 (2), steps it in its color and that many less one deeper tones, the first edge where `lit` puts it and the rest spread evenly to the side turned from the light, each deeper tone a step deeper than the one before unless `tone_reach`, a color, names the last, the tones between the shade and it then divided evenly, `tone`, a whole number (0), starts every part of it that many tones deeper than its facing puts it, held to its last, `shaded`, true, 1 or 2 (false), paints it that many tones deeper, held to its last, where another surface stands between it and the light, a hard shape faded out toward the side turned from it, `smooth = true` blends them, `soften`, px (0, none), works its tones from normals smoothed over that distance on its own surface, so a bump smaller than it steps no tone, its shape unchanged, or names a `fn` of the member's `bingo` block, `fn <name>(round, along)`, each a share from 0 to 1, that gives the distance at each place, taken by a mesh lofted on a grid and refused by a slab and a shell, `shine`, 0 to 1 (0), is the width of a cap where it most faces the light in its color's `-shine` role or its color toward `cream`, at the light's `shine`, and `pattern = { kind, count, color, turn }` lays `count` stripes (`stripes`) along its axis, bands (`bands`) round it or `checks` of a second color in that color's own tones, slid round by `turn` degrees (0); `finish = \"lit\"` paints it smooth in linear light from its one color in place of its tones, setting `tones`, `smooth` and `shine` aside, with a highlight from the eye `highlight` bright and `highlight_size` broad, each 0 to 1 and else its material's, and its terminator widened and tinted toward `scatter_color` by `scatter`, 0 to 1 (0), and its light and sky darkened by `occlusion`, 0 to 1 (0, none), where the meshes of its own use close in the hemisphere about a point within `occlusion_reach`, px (16), cast once as they rest, and its light stepped into `bands`, 2 to 64 (0, smooth), for a lo-fi look, each step's edge as soft as `band_soft`, 0, hard, to 1, the smooth light again (0), its color varied by `mottle`, blotches `mottle_size` px across, and `grain`, streaks `grain_size` px long along its axis or `grain_way`, each 0 to 1 and read where it rests so it goes with it, and lit too by a grazing `sheen`, 0 to 1, in `sheen_color` (white), and `wet`, 0 to 1, a tight second highlight, and at the real end its highlight drawn out across its pattern's or its grain's way by `anisotropy`, a clear coat over it `coat` bright and `coat_size` broad, its highlight grown toward grazing by `fresnel`, and `reflection`, how much of the sky above and the ground below it reflects, painted at its `real` times what it writes, each 0 to 1 (0), and `wear`, 0 to 1 (0), how worn it is where it stands proud and how much grime its hollows hold, a worn place eased toward `wear_color` (its own color lifted), each of these its material's where it writes none, and `finish = \"toned\"`, the default, is its stepped tones, setting the lit finish's keys aside, so a member offers both by a param; `press`, px (0), is how far it gives where it rests on its use's `floor`, flat there and spread at its foot, its art and the meshes grown from it pressed with it, and `frame.press` sets it in each frame; `edge_line = { width, color, where, outline }` draws a line where it ends in front of another surface or crosses one, found in the picture as painted under a camera, `width` px of the member, `color` a role or hex (its deepest tone), `where` `same-tone` (only where the picture is one tone either side) or `always`, and `outline = true` drawing it against anything, the ground included, rather than only against another surface of its use", keys: ["d", "thick", "rule", "axis", "rings", "wrap", "cage", "bridge", "stations", "surface", "land", "cast", "behind", "cast_rows", "cast_round", "cast_reach", "cast_round_reach", "cast_offset", "around", "steps", "front", "inside", "cut", "cut_at", "cut_and", "cut_and_at", "rim", "hollow", "blend", "lit", "shade", "tone", "tone_reach", "shaded", "far", "over", "address", "meld", "into", "rise", "lip", "swell", "through", "joins", "closed", "of", "op", "tones", "smooth", "soften", "shine", "pattern", "finish", "highlight", "highlight_size", "scatter", "scatter_color", "occlusion", "occlusion_reach", "bands", "band_soft", "mottle", "mottle_size", "grain", "grain_size", "grain_way", "sheen", "sheen_color", "wet", "anisotropy", "coat", "coat_size", "fresnel", "reflection", "wear", "wear_color", "press", "edge_line"] + Paint.keys) { try MeshShape($0, $1) },
        ShapeKind(name: "relief", summary: "part of a lofted mesh's own surface stood out or sunk in, drawn nowhere and painted as that surface: `over`, the `id` of a mesh of its part lofted from rings, and `address = [along, around]` on it; its region a path `d` flat about the address as art is, x px around and y px down the axis, its holes by `rule`, or `through` points joined by `joins` and closed unless `closed = false`, as a path's are, each point a number or a formula of its member's params, or the outline of the one piece of art `of` names, or built by `op`, union, subtract, intersect or exclude, from the outlines of two or more `of` names, art laid on that mesh at the relief's address that stands still, or with `width`, px, everything within half that width of the open line `d` or `through`, open unless `closed = true`, a ridge or a furrow; standing `rise`, px, out from the surface along its normal, or in where it is less than 0, its edge coming to the surface as `edge`, wall, round or taper (taper), over `lip`, px (the size of its rise, or half its width), and `swell`, up to 8 of `{ at = [x, y], rise, reach }`, standing it further out or in about a place; `frame.rise` stands it at another rise in each frame, its region and lip as written, the mesh stood again where it reaches and the art laid there carried with it; `open = true` leaves the mesh out past the relief's edge, where it has come to its full rise, a hole through the mesh with the relief its rim, through which what stands behind is seen, and `rim`, px (0), how thick the mesh reads at the hole, a wall turned in that deep; the heights of a mesh's reliefs add, and art, shells and meshes grown on the mesh follow them as written", keys: ["over", "address", "d", "through", "joins", "closed", "rule", "width", "of", "op", "rise", "edge", "lip", "swell", "open", "rim"]) { try ReliefShape($0, $1) },
        ShapeKind(name: "region", summary: "part of a lofted mesh's own surface carried by a part of its member, drawn nowhere and painted as that surface: `over`, the `id` of a mesh of its part lofted from rings, and `address = [along, around]` on it; its region written as a relief's is, a path `d` flat about the address, x px around and y px down the axis, its holes by `rule`, or `through` points joined by `joins` and closed unless `closed = false`, or the outline of the one piece of art `of` names, or built by `op` from the outlines of two or more `of` names, art laid on that mesh at the region's address that stands still, or with `width`, px, everything within half that width of the open line `d` or `through`; `carrier`, the name of a part of its member hanging below the mesh's own part, which carries it: a point of the mesh goes wholly with that part past `lip`, px, inside the region's edge and not at all outside it, between by the way its `edge`, wall, round or taper (taper), falls, a `lip` required but on a wall; `seam`, the `id` of an open relief over the same mesh whose hole its edge may run through, so it carries wholly right up to that hole's rim; two regions of one carrier take the larger share where they overlap, a point is carried by at most 4 carriers and a mesh by at most 64; the region itself never moves, takes no `frame`, and art, shells and meshes grown on the mesh follow it", keys: ["over", "address", "d", "through", "joins", "closed", "rule", "width", "of", "op", "edge", "lip", "carrier", "seam"]) { try RegionShape($0, $1) },
        ShapeKind(name: "symbol", summary: "an SF Symbol by `name`, in one color, fitted to the box", keys: ["color", "name", "weight"]) { try Symbol($0, $1) },
        ShapeKind(name: "route", summary: "a path a use of a member in depth rides, drawn nowhere: `through` two or more points of three numbers, in the world (x right, y up, z toward the viewer, px, the frame on z = 0) or in its cast member's space, each inner corner rounded by `radius` px; a use writes `route` with its `id`, and `travel`, px along it from its first point, which its acts, states and `frame.travel` move, its heading read `ahead` px further on", keys: ["through", "radius"]) { try RouteShape($0, $1) },
        ShapeKind(name: "text", summary: "a word or a numeral as tall as the box, in the style's face or in `font` (a name `liven fonts` lists), with `tracking` in thousandths of the size between letters, `align` saying whether its place is the line's center, left or right, and `case` setting its letters `upper`, `lower` or `title` without changing `text`; filled in `color` and stroked in `stroke` if given, its letters' contours an outline a `draw` writes on letter by letter; with `wrap`, a width in px, broken at its spaces into lines `leading` times the size apart (1.4 by default), with `bullet`, a color, starting with a disc `hang` px (28 by default) left of its left edge, and with `below`, `true` or a text's `id`, standing `gap` px under that text's last line", keys: ["text", "font", "tracking", "align", "case", "wrap", "leading", "bullet", "hang", "below", "gap"] + Paint.keys) { try Word($0, $1) },
        ShapeKind(name: "picture", summary: "an image file by `path`, relative to the movie file: any format ImageIO reads, such as PNG, JPEG or HEIC", keys: ["path"]) { try Picture($0, $1) },
    ]

    public static func kind(_ name: String) throws -> ShapeKind {
        guard let k = all.first(where: { $0.name == name }) else {
            throw LivenError("no shape kind `\(name)` (there are: \(all.map(\.name).joined(separator: ", ")))")
        }
        return k
    }

    /// The kinds that stand only in a part of a member in depth, drawn by the outline the camera sees (`Form`): no
    /// movie places one on its own, so none is inserted.
    public static let inDepth: [String] = ["ball", "block", "mesh", "relief", "region"]

    /// The kinds Insert places none of: the forms of a member in depth (`inDepth`), and a route, drawn nowhere and
    /// written through points in depth.
    public static let uninserted: [String] = inDepth + ["route"]

    /// Whether `name` is a kind a preset brings (`ShapeKind.preset`); false for a name that is no kind.
    public static func isPresets(_ name: String) -> Bool { all.first { $0.name == name }?.preset ?? false }

    /// What `liven shapes` prints: each kind with its summary and its keys, then the keys every shape and group
    /// takes.
    public static var listing: String {
        var lines: [String] = []
        for k in all {
            lines.append("\(k.name.padding(toLength: 8, withPad: " ", startingAt: 0)) \(k.summary)")
            lines.append("         keys: \(k.keys.joined(separator: ", "))")
        }
        lines.append("every shape also takes: \(Scene.shapeKeys.joined(separator: ", "))")
        lines.append("a shape's glow = { color, blur, amount }: its own coverage blurred blur px (16) about it in color, a role or hex, at amount (0 to 1, 1), drawn under it as light; frame.glow sets the amount; a form, a mark, a route, a group and a use take none")
        lines.append("a group takes: \(Scene.groupKeys.joined(separator: ", ")); a cast member's use takes them too, with cast-member, id, with and size")
        return lines.joined(separator: "\n")
    }

    /// Whether a shape of `kind` written with these keys moves while it stands (`Shape.moves`), for a caller that
    /// is about to write one and has no shape yet.
    public static func moves(_ kind: String, _ values: [String: Any]) -> Bool {
        switch kind {
        case "wave", "crop": return true
        case "mark": return (values["state"] as? String).flatMap(Mark.State.init(rawValue:)).map(Mark.live) ?? false
        default: return false
        }
    }
}

/// Where a line of text stands between its `left` and `right`: centered between them, or from the one or to the other.
enum WordAlign: String, CaseIterable {
    case center, left, right
}

/// The case a text's letters are set in: every letter a capital, every letter lower case, or each word's first
/// letter a capital and the rest as typed.
enum WordCase: String, CaseIterable {
    case upper, lower, title

    func apply(_ text: String) -> String {
        switch self {
        case .upper: return text.uppercased()
        case .lower: return text.lowercased()
        case .title:
            var out = "", start = true
            for c in text {
                out += start ? c.uppercased() : String(c)
                start = !(c.isLetter || c.isNumber || c == "'" || c == "’")
            }
            return out
        }
    }
}

/// A line of text as Core Text sets it, and its width: with `kern` between its letters, the space after the last
/// letter is not part of the width, so a tracked line is centered on its ink.
private func wordLine(_ string: String, font: NSFont, color: NSColor, kern: Double) -> (line: CTLine, width: Double) {
    var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: color]
    if kern != 0 { attributes[.kern] = kern }
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: string, attributes: attributes))
    let tw = Double(CTLineGetTypographicBounds(line, nil, nil, nil))
    return (line, kern != 0 && !string.isEmpty ? tw - kern : tw)
}

/// The width of a line of text, the width it is centered and aligned by: what a layout fits text with, so a
/// fitted line is exactly as wide as drawn.
func wordWidth(_ string: String, font: NSFont, kern: Double = 0) -> Double {
    wordLine(string, font: font, color: .white, kern: kern).width
}

/// The x a line `tw` wide starts at.
private func wordStart(_ tw: Double, left: Double, right: Double, align: WordAlign) -> Double {
    switch align {
    case .center: return (left + right - tw) / 2
    case .left: return left
    case .right: return right - tw
    }
}

/// The fonts a line of text is set in, each once: the one given, and any other Core Text sets a character
/// in that the face lacks.
func wordFonts(_ string: String, font: NSFont, kern: Double = 0) -> [CTFont] {
    var out: [CTFont] = []
    for run in CTLineGetGlyphRuns(wordLine(string, font: font, color: .white, kern: kern).line) as? [CTRun] ?? [] {
        let attributes = CTRunGetAttributes(run) as NSDictionary
        let runFont = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? (font as CTFont)
        let name = CTFontCopyPostScriptName(runFont) as String
        if !out.contains(where: { CTFontCopyPostScriptName($0) as String == name }) { out.append(runFont) }
    }
    return out
}

/// The outlines of a line of text centered between `left` and `right` of a top-down space (or, by `align`, starting at
/// `left` or ending at `right`), the middle of its x-height on y = 0, one path a glyph in reading order; `shown` keeps
/// the first so many characters, each where it stands in the whole line, so a line that is typing on does not slide
/// as it grows. A glyph with no contours, a space or a color glyph, gives none.
func wordOutlines(_ string: String, shown: Int? = nil, font: NSFont, left: Double, right: Double, size: Double, kern: Double = 0, align: WordAlign = .center, wrap: Double? = nil, leading: Double = WordWrap.leading) -> [CGPath] {
    wordGlyphs(string, shown: shown, font: font, left: left, right: right, size: size, kern: kern, align: align, wrap: wrap, leading: leading).compactMap { g in
        var place = g.place
        guard let path = CTFontCreatePathForGlyph(g.font, g.glyph, &place), !path.isEmpty else { return nil }
        return path
    }
}

/// Every glyph of the line in reading order, with its place; `wordOutlines` keeps those with an outline.
/// With `wrap`, a width, the text is broken at its spaces into lines no wider than that (a word wider alone keeps a
/// line of its own) and at each line break it holds, each line set `leading` times the size below the one before,
/// the first where a single line stands; `left`, `right` and `align` place each line in the wrap's width.
func wordGlyphs(_ string: String, shown: Int? = nil, font: NSFont, left: Double, right: Double, size: Double, kern: Double = 0, align: WordAlign = .center, wrap: Double? = nil, leading: Double = WordWrap.leading) -> [PlacedGlyph] {
    let y0 = Double(font.xHeight) / 2 + size * 0.02
    guard let wrap else {
        let tw = wordLine(string, font: font, color: .white, kern: kern).width
        let line = wordLine(shown.map { String(string.prefix($0)) } ?? string, font: font, color: .white, kern: kern).line
        let x0 = wordStart(tw, left: left, right: right, align: align)
        return lineGlyphs(line, font: font as CTFont, x0: x0, y0: y0)
    }
    var out: [PlacedGlyph] = []
    for (k, piece) in wrappedLines(string, font: font, kern: kern, wrap: wrap).enumerated() {
        // A line typing on shows what of the whole has reached it, each line where it stands.
        let here = shown.map { max(0, min(piece.text.count, $0 - piece.start)) }
        if here == 0 { break }
        let tw = wordLine(piece.text, font: font, color: .white, kern: kern).width
        let line = wordLine(here.map { String(piece.text.prefix($0)) } ?? piece.text, font: font, color: .white, kern: kern).line
        let x0 = wordStart(tw, left: left, right: right, align: align)
        out += lineGlyphs(line, font: font as CTFont, x0: x0, y0: y0 + Double(k) * leading * size)
    }
    return out
}

/// How a text with `wrap` is set: the leading it takes where it gives none, and the bullet a point starts with.
public enum WordWrap {
    /// The space from one line's baseline to the next, as a share of the size, where a text gives no `leading`.
    public static let leading = 1.4
    /// A `bullet`'s disc across, as a share of the size.
    public static let bullet = 0.45
}

/// The lines a text breaks into when no line may be wider than `wrap`: each with its text and the character of the
/// whole it starts at. A line break in the text always breaks; a word wider than `wrap` alone keeps a line.
func wrappedLines(_ string: String, font: NSFont, kern: Double, wrap: Double) -> [(text: String, start: Int)] {
    var out: [(text: String, start: Int)] = []
    var start = 0
    for paragraph in string.split(separator: "\n", omittingEmptySubsequences: false) {
        var line = "", lineStart = start, offset = start
        for word in paragraph.split(separator: " ", omittingEmptySubsequences: false) {
            let trial = line.isEmpty ? String(word) : line + " " + word
            if !line.isEmpty, wordLine(trial, font: font, color: .white, kern: kern).width > wrap {
                out.append((line, lineStart))
                line = String(word)
                lineStart = offset
            } else {
                line = trial
            }
            offset += word.count + 1
        }
        out.append((line, lineStart))
        start += paragraph.count + 1
    }
    return out
}

/// Every glyph of a line Core Text has set, in reading order, with its place when the line's origin stands at
/// (`x0`, `y0`) of a top-down space and the line is drawn `scale` times its size. `font` is the line's own, for a
/// run that names none.
func lineGlyphs(_ line: CTLine, font: CTFont, x0: Double, y0: Double, scale: Double = 1) -> [PlacedGlyph] {
    var out: [PlacedGlyph] = []
    for run in CTLineGetGlyphRuns(line) as? [CTRun] ?? [] {
        let count = CTRunGetGlyphCount(run)
        guard count > 0 else { continue }
        let attributes = CTRunGetAttributes(run) as NSDictionary
        // The run's own font: Core Text sets a character the face lacks in another.
        let runFont = attributes[kCTFontAttributeName as String].map { $0 as! CTFont } ?? font
        var glyphs = [CGGlyph](repeating: 0, count: count)
        var places = [CGPoint](repeating: .zero, count: count)
        CTRunGetGlyphs(run, CFRange(location: 0, length: count), &glyphs)
        CTRunGetPositions(run, CFRange(location: 0, length: count), &places)
        for i in 0..<count {
            // A glyph's contours are y-up about its origin on the baseline; the space here is top-down.
            let place = CGAffineTransform(a: scale, b: 0, c: 0, d: -scale, tx: x0 + scale * Double(places[i].x), ty: y0 - scale * Double(places[i].y))
            out.append(PlacedGlyph(font: runFont, glyph: glyphs[i], place: place))
        }
    }
    return out
}
