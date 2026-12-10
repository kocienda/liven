import AppKit
import LivenEngine

/// A graphic as a scene file declares it: shapes from the vocabulary, each with a resting pose and up to four
/// acts in order.
///
///     fly / appear   how it arrives: flown in to rest at `land`, or grown and faded in where it stands
///     move           one or more trips to another pose (a pile sorting itself, three pills closing into one)
///     tuck           the match cut: onto a cell of the real picture, fading onto it
///     exit           for a scene with no picture under it: off, or out
///
/// Times are seconds, or the name of a beat from `[beats]`, or a beat and an offset ("snap+0.3"). Every curve and
/// default duration comes from the style, so two scenes move alike without either saying so.
///
/// A `[group.<name>]` is a body: a pose and the same acts, with nothing drawn for it. A shape that says
/// `in = "<name>"` is placed in the group's space and goes where the group goes. A group is a transform on its
/// children's poses and never a layer, so a rigid group draws what the same shapes placed one by one draw.
///
/// A shape may carry an `id`, and a shape or a group that is in no group may then say `on = "<id>.<part>"`: its
/// origin is the center of that part of the named shape as it stands at rest, and its `at` is an offset from
/// there. `fit` on such a group sets its scale from the part's width. An anchor is resolved once, when the scene
/// is read; what must follow a thing as it moves belongs in a group with it.
///
/// `blink` on a shape or a group is a gate over every other act: dark is not drawn at all. `type` on a `text` shape
/// brings its characters in one at a time, each where it stands in the whole line.
public final class Scene: Drawing {
    // Each traveling act's `ease` is its curve; nil is the curve it has always had (`fly` and `appear` out-cubic,
    // `move` and `tuck` in-out-cubic, `exit` in-cubic), called as it always was.
    // A `stretch` is a two-number `scale`: a true scale of each axis, of a shape's `sx`, `sy` or a group's `w`, `h`.
    /// `arc` lifts it this many px at the middle of its way, on a parabola, as a `move`'s does.
    struct Fly { var land: Double, flight: Double, fromX: Double, fromY: Double, spin: Double, scale: Double, fade: Double, ease: Curve? = nil, named: MoveUse? = nil, stretch: [Double]? = nil, arc: Double = 0 }
    /// `spin` is the degrees it is turned from as it starts to grow, turning to its resting tilt.
    /// `parts` is the seconds between a part of a sprite's rig and the part it is in: with it each part appears on its
    /// own, that long after the part it is in, from the rig's root outward (`Scene.byParts`).
    struct Appear { var at: Double, dur: Double, scale: Double, ease: Curve? = nil, spin: Double = 0, named: MoveUse? = nil, stretch: [Double]? = nil, hinge: [Double]? = nil, parts: Double? = nil }
    enum Enter { case still, fly(Fly), appear(Appear) }
    struct Move {
        var at: Double, stagger: Double, dur: Double
        var to: [Double]?, size: [Double]?, scale: Double?
        var tilt: Double, morph: Bool, fade: Double?, gone: Bool
        /// The opacity it arrives at and holds; nil leaves the one it has.
        var opacity: Double? = nil
        /// The paint it arrives at and holds: a shape's fill, stroke and stroke width; nil members leave its own.
        var tint: Tint? = nil
        /// The skew it arrives at and holds, `[x, y]` degrees; nil leaves the one it has.
        var skew: [Double]? = nil
        /// A two-number `scale`: relative, of a shape's `sx`, `sy` and of a group's `w`, `h`.
        var stretch: [Double]? = nil
        /// A thrown trip: steady across, and lifted this many px at its middle on a parabola (a ball's bounce).
        var arc: Double
        /// The degrees it turns as it goes, over its `tilt` and under its curve, and keeps none of once another move
        /// takes it: a whole turn ends as it stood.
        var spin = 0.0
        var ease: Curve? = nil
        /// For a move on a `path` that gives `d`: the outline it morphs from and the one it morphs to, in the path's
        /// box, as cubics paired point for point.
        var outline: (from: PathData, to: PathData)? = nil
        /// The path it travels along in place of `to`, and whether it turns with the path's direction.
        var along: Along? = nil, orient = false
        /// Where the file writes it (`shape[3].move[1]`); nil for a move a cast member file holds.
        var address: SceneFile.Address? = nil
        /// A `d`'s outline, parsed; `pairOutlines` pairs it with the outline before it once every move is in place.
        var dTarget: PathData? = nil
        /// For a made move, the absolute scale it arrives at: a shape's `sx`, `sy`, a group's `w`, `h`.
        var scaleTo: [Double]? = nil
        /// For a made move, the `go` and state it is from; nil for a move the file writes.
        var state: SceneSchedule.GoUse? = nil
        /// How an error names it: `shape[3].move[1]`, or `state.focus.card` for a made move.
        var path = ""
        /// How deep in the world it arrives and holds; nil leaves the depth it has.
        var depth: Double? = nil
        /// For a part or use of a member in depth, the turn it arrives at and holds, eased the short way round; nil
        /// leaves the turn it has.
        var turn: Turn3? = nil
        /// For a use that rides a route, how far along it the move arrives, px; nil leaves the travel it has.
        var travel: Double? = nil
        /// The `travel` move it is from, where it is from one; its `address` is then the use's.
        var named: MoveUse? = nil

        func here(_ key: String) -> String { path.isEmpty ? "`\(key)`" : "`\(path).\(key)`" }
    }
    struct Tuck { var at: Double, stagger: Double, dur: Double, cell: [Double], fit: String, light: Bool, ease: Curve? = nil }
    /// The path a move travels along, measured along its length.
    enum Along {
        /// Path data, in the space the thing is written in, with its first point moved to the origin: it is laid
        /// from wherever the thing stands as the move starts.
        case data(PathMeasure)
        /// A `path` shape's outline, followed where that shape is drawn: its index among the actors, the outline
        /// measured about its center at its resting size, how the file names the key, and the shape's `id`.
        case shape(Int, PathMeasure, key: String, name: String)
    }
    /// `scale` is its size at the end as a multiple of its size as it starts to leave; `spin` the degrees it turns;
    /// `arc` the px it is lifted at the middle of its way, on a parabola.
    /// `parts` is the seconds between a part of a sprite's rig and the part it is in: with it each part leaves on its
    /// own, the furthest from the rig's root first and the root last (`Scene.byParts`).
    struct Exit { var at: Double, dur: Double, by: [Double], fade: Bool, ease: Curve? = nil, scale: Double = 1, spin: Double = 0, named: MoveUse? = nil, stretch: [Double]? = nil, arc: Double = 0, hinge: [Double]? = nil, parts: Double? = nil }
    /// A flourish over the pose the other acts give it: an offset in place, size, tilt and dimming that is nothing at
    /// its start and its end and peaks between, on a `bump` (out and back, `count` times) or a `swing` (out to one
    /// side and the other, `count` times), dying away with `decay`. It moves nothing the other acts read. Its `ease`
    /// is the curve its time runs through its wave on: with none the wave runs steadily, leaving and coming back
    /// at speed, and a curve that goes back before it goes or passes its mark takes the wave the other way there.
    struct Accent {
        var at: Double, stagger: Double, dur: Double
        var scale: Double, by: [Double], tilt: Double, fade: Double
        var swing: Bool, count: Int, decay: Bool
        var ease: Curve? = nil
        /// A two-number `scale` at its peak.
        var stretch: [Double]? = nil
        /// A color flashed at its peak, for a shape.
        var color: Tint? = nil
        /// Where the file writes it (`shape[3].accent[1]`); nil for an accent a cast member file holds.
        var address: SceneFile.Address? = nil
        /// The named move it is from, where it is from one; its `address` is then the use's.
        var named: MoveUse? = nil
    }
    /// Dark for `off`, lit for `on`, `count` times from `at`; then lit for good, or with `stay` false gone for good.
    struct Blink { var at: Double, on: Double, off: Double, count: Int, stay: Bool }
    /// A line of text arriving a character at a time from `at`, `cps` characters a second.
    struct TypeOn { var at: Double, cps: Double }
    /// A stroke revealed along its length: its drawn end runs from `from` to `to`, shares of the outline's length
    /// from its start, over `dur`; with `to` below `from` it erases. The fill is left alone.
    struct Draw {
        var at: Double, stagger: Double, dur: Double
        var from: Double, to: Double
        var ease: Curve? = nil
        /// For a text, `pen = "hand"`: its letters written as a hand would, each along the pen path worked out from
        /// the glyph (`Handwriting`), in place of round their contours.
        var hand = false
        /// Where the file writes it (`shape[3].draw[1]`, or the `enter` or `leave` it is from); nil for one a cast member
        /// file holds.
        var address: SceneFile.Address? = nil
        var named: MoveUse? = nil
    }
    struct Actor {
        var name: String
        /// Nil for a group, which draws nothing.
        var shape: Shape?
        /// For a group, `w` and `h` are both its scale, so `pose` carries a group's scale as a width.
        var x: Double, y: Double, w: Double, h: Double, tilt: Double
        var index: Double
        var shadow: Bool
        var enter: Enter
        var moves: [Move]
        var accents: [Accent] = []
        /// Its `draw`s, in the file's order, with those its `enter` and `leave` moves make.
        var draws: [Draw] = []
        var tuck: Tuck?
        var exit: Exit?
        /// The group this one is in: an index into `groups`.
        var parent: Int?
        /// The shape whose outline it is drawn inside, as that shape stands in each frame: an index into `actors`.
        var clip: Int? = nil
        /// The shape whose stroke it is drawn under, `width` wide, as far as that shape's own `draw` has reached:
        /// an index into `actors`.
        var trace: (shape: Int, width: Double)? = nil
        /// For a `path` built by `op`: the shapes it combines, in order, as indices into `actors`.
        var operands: [Int] = []
        /// The shape it stands on, whose outline its contact shadow is laid on (`floor`): an index into `actors`, and
        /// the shadow's color, the floor's own at the light's amount.
        var floor: Int? = nil
        var contactInk: String? = nil
        /// The color its contact patch is filled in, a use of a member in depth's: `contactInk` a tone deeper.
        var patchInk: String? = nil
        /// For a shape, whether it is the label a cast member's use is named by, which stands under the member and is
        /// left out of the box its contact shadow is found from.
        var isLabel = false
        var blink: Blink?
        var type: TypeOn?
        /// For a group a cast member's use made: the cast member's name.
        var castMember: String?
        /// The entry of the scene file it was built from: `shape[7]`, `group.cable`, or `shape[12]` for the group a
        /// cast member's use made. Nil for a shape a cast member file holds, which the scene file does not write. For a cast member drawn
        /// alone it is the other way about: each shape has its address in the cast member file, and the use has none.
        var address: SceneFile.Address? = nil
        /// A shape's kind, by name; empty for a group.
        var kind = ""
        /// `hide = true`: nothing of it is drawn, nor of anything in it; it keeps its place and its times.
        var hide = false
        /// `lock = true`: the app does not pick or drag it. It draws as if the key were not there.
        var lock = false
        /// `wobble = false`: its outline, and that of anything in it, is drawn true while it moves, in a style whose
        /// `[drawing] wobble` would bend it.
        var wobble = true
        /// Its `opacity` at rest, 0 to 1: every alpha its acts give is multiplied by the opacity it stands at.
        var opacity = 1.0
        /// Its `skew` at rest, in degrees.
        var skewX = 0.0, skewY = 0.0
        /// A shape's `pivot`: the point of its box `at` places. Nil is the center.
        var pivot: Pivot? = nil
        /// Which copy it is of its own `each`; nil for a thing written once. Every copy has its written entry's address.
        var copy: SceneLayout.Copy? = nil
        /// Its written `z`, its place among the things beside it; nil for none, which counts as 0.
        var z: Double? = nil
        /// A shape's place in the file before any `z` sorted it, which breaks a tie of `z` in every frame; 0 for a group.
        var rank = 0
        /// Its `frame` formulas by key, each key a chain worked out in order in each frame after its acts, every
        /// link given the value the link before it gave as `pose`; empty for a thing with none.
        var frame: [String: [Bingo.Kept]] = [:]
        /// Its `physics`: simulated from a moment on, or moved by its acts and colliding; nil for a thing with none.
        var physics: Physics? = nil
        /// Its `echo`: its earlier selves drawn behind it; nil for a thing with none.
        var echo: Echo? = nil
        /// Its `glow`: its coverage blurred about it in a color, drawn just under it as light; nil for a shape with none.
        var glow: Glow? = nil
        /// The material it names itself (`material`); nil for none.
        var material: String? = nil
        /// The material it is made of: its own, else the nearest group's above it (`Scene.resolveMaterials`); nil for
        /// a thing with none anywhere above it, which every reader takes as it always has.
        var madeOf: String? = nil
        /// The jaunt it sets itself (`jaunt`), 0 to 2; nil for none.
        var jaunt: Double? = nil
        /// How far past true it moves: its own jaunt, else the nearest group's above it, else the movie's or its
        /// style's, else 0 (`Scene.resolveJaunts`). Fixed for the movie.
        var jauntOf: Double = 0
        /// For a simulated thing, its index among the simulation's things; nil for every other.
        var simulation: Int? = nil
        /// The nearest cast member use at or above it with params that move in time, by group index: whose params
        /// its formulas read as `$name`. Nil for a thing in no such use.
        var paramUse: Int? = nil
        /// Which thing it is, as a `frame` formula's reader finds it: set for every shape and group once the scene
        /// has built them, and the key a `MomentMemo` keeps its values under.
        var target: Target? = nil
        /// For a group, its `clock`: the time everything inside it runs on. Nil for a shape and an unclocked group.
        var clock: Clock? = nil
        /// Whether some group above it has a clock, so its own acts run on a time worked out from the scene's.
        var underClock = false
        /// The product of the `speed`s of the keyed clocks above it; a formula clock counts 1.
        var pace = 1.0
        /// For a group a cast member's use made, how the cast member's lines are drawn: whether they follow the use's scale and
        /// the height the cast member is drawn at. Nil for every other thing, and for a cast member that says neither.
        var lines: CastMemberFile.Lines? = nil
        /// For a group a use's rig made, a part of its cast member: whose use it is and which part. Nil for every other thing.
        var rig: CastMembers.Rig? = nil
        /// For a shape, whether the cast member file wrote it: one of a use's shapes or its label, never the scene's own,
        /// even where the scene holds it in one of the use's parts.
        var ofCastMember = false
        /// Whether its pose is the same at every time (`Scene.restsThroughout`); set once the scene has built it.
        var rests = false
        /// The light it stands under, its shot's or the movie's; nil on a panel, where the style's shadow falls.
        var light: SceneLight? = nil
        /// How far it stands, the `distance` of every group above it and its own together: each color it is given
        /// in a frame (a `frame.color`, a page's darker tone, its light edge, its contact shadow) is pulled toward
        /// its light's sky by it. Nil where it stands near. Its shapes' own colors were read in the pulled style.
        var pull: Pull? = nil
        /// For a plane that names a lamp of its light (`lamp`): the lamp, which tints it in steps right after it is
        /// painted, and the thing whose opacity in the frame its light shows at, nil for lit throughout.
        var lamp: SceneLight.Lamp? = nil
        var glass: Target? = nil
        /// For a lit limb that names no `shade`: how deep its shade side is, the light's amount, so a `frame.color`
        /// carries its shade side with it. Nil for every other thing.
        var shadeDepth: Double? = nil
        /// How deep it stands in the world at rest, in the units its `at` is written in, positive away from the
        /// viewer (`depth`); the way its plane faces there, unit, nil for one that faces front (`plane`); and how it
        /// stands (`stand`). Read under a camera alone (`World.swift`).
        var depth = 0.0
        var plane: SIMD3<Double>? = nil
        var stand = Stand.card
        /// For a part or use of a member in depth, its turn at rest (`turn`), which its `tilt` is read after.
        var turn = Turn3.none
        /// For a part of a member in depth: it stands at its use's origin for the flat machinery, its `tilt` read as a
        /// turn about z after its `turn` (`SkeletonRig.swift`).
        var depthPart = false
        /// For a use of a member in depth: its group's turn and tilt turn its root (`SkeletonRig.swift`).
        var inDepthUse = false
        /// For a use of a member in depth that rides a route: the route, and how far along it it stands at rest
        /// (`travel`, px), which its acts, states and `frame.travel` move (`RouteShape.swift`).
        var route: RouteRide? = nil
        var travel = 0.0
    }
    /// How a thing stands in the world: a card on its own plane, a billboard that turns to the camera about the
    /// upright axis, or a thing held square to the camera at its written size.
    enum Stand: String, CaseIterable { case card, billboard, held }
    struct Pose {
        var x: Double, y: Double, w: Double, h: Double, tilt: Double, alpha = 1.0, morph = 0.0, outline: PathData? = nil
        /// The opacity the moves so far have reached, which `pose` multiplies into `alpha` at its end.
        var opacity = 1.0
        /// The paint the moves and accents so far have reached; nil is the shape as written.
        var tint: Tint? = nil
        /// For a boolean path: its operands' combined outline, about the pose's center.
        var path: CGPath? = nil
        /// A shape's true scale, beside its box: 1 unless a two-number `scale` changes it. A group's is in `w`, `h`.
        var sx = 1.0, sy = 1.0
        /// The skew, in degrees: `skewX` leans vertical lines, `skewY` horizontal ones.
        var skewX = 0.0, skewY = 0.0
        /// A shape's pivot, in px of its box from the center: what `x`, `y` place.
        var px = 0.0, py = 0.0
        /// The whole transform from the box, about its center, into the frame, where a group above it is not a
        /// similarity; nil wherever one scale and one turn carry it, which is every scene with no skew or flip.
        var matrix: CGAffineTransform? = nil
        /// Beside `matrix`, a shape's own placement in its group: its true scale, skew and turn, which stretch its
        /// lines as they do with no group above it.
        var own: CGAffineTransform? = nil
        /// What the `frame` formulas gave the keys beyond place, size, tilt and opacity this frame, by key; empty for
        /// a thing with none of them.
        var framed: [String: Bingo.Value] = [:]
        /// A `frame.radius` formula's corner radius, in place of the shape's own; nil where none gives one.
        var radius: Double? = nil
        /// A `frame.draw` formula's share of the outline, in place of what its `draw` acts have revealed; nil where
        /// none gives one.
        var draw: Double? = nil
        /// A `frame.text` formula's line, in place of the text's own; nil where none gives one.
        var text: String? = nil
        /// How deep the thing stands in the world, its own and in its own space's units: what its acts and its
        /// `frame.depth` give. A pose taken into the frame keeps it as it is.
        var depth = 0.0
        /// For a part or use of a member in depth, its turn: what its acts, its states and its `frame.turn` give, and
        /// for a part its `tilt` after them, read as a turn about z.
        var turn = Turn3.none
        /// For a use that rides a route, how far along it it stands, px (`RouteShape.swift`).
        var travel = 0.0
    }

    public let env: Env
    public let until: Double
    let actors: [Actor]
    /// The groups, in name order; each may itself be in another.
    let groups: [Actor]
    let beats: [String: Double]
    /// When the ground starts to clear; nil for a ground that stays.
    let clearAt: Double?
    /// The `[stills]`: moments of the scene kept by name. A still draws nothing and changes no frame.
    let stills: [String: Double]
    /// The `poster`: the moment an exported movie shows as its poster frame and its picture, a beat's name or
    /// seconds; nil where the movie writes none.
    public let poster: Double?
    /// The `shutter` and its `samples`: how each written frame is averaged across its open time; nil for one instant.
    public let shutter: Shutter?
    /// The movie's own top-level `jaunt`, how far past true every thing that sets none moves; nil where it writes
    /// none, and its style's `[motion] jaunt` is read in its place (`Scene.movieJauntTaken`).
    public let jaunt: Double?
    /// The `[[go]]`s, earliest first, each worked into made moves of the things its state changes.
    let goes: [SceneSchedule.Go]
    /// Each use's params that move in time, by the use's group index (`ParamTracks.swift`).
    let paramTracks: [Int: [String: ParamTrack]]
    /// Each made move that starts while another move of the same thing runs: a note, never a refusal.
    let goNotes: [String]
    /// Each go asked of a use drawn in a smaller form, which rests and moves for none: a note, never a refusal.
    let rigNotes: [String]
    /// The `bingo` blocks the movie read, its own and each cast member's, as written: what `BingoLint` reads for the
    /// summary's note, worked out when the summary is asked for and not when the movie is read.
    let bingoBlocks: [(what: String, text: String)]
    /// The names `liven check` notes as saying nothing: a shape the scene file writes that has an act but no `id`,
    /// and an `id` or group name of one or two characters. A note, never a refusal: the scene draws as it is.
    let namingNotes: [String]
    /// What each diagram left out, cut or drew past its budget: a note, never a refusal; the scene draws as it is.
    let diagramNotes: [String]
    /// Each diagram by its group's name, with its form and the count of the parts it laid out, for `liven check`.
    let diagrams: [(id: String, form: String, parts: Int)]
    /// The groups and actors a diagram made, by name, which `liven check` lists as their diagram's one line.
    let diagramThings: Set<String>
    /// What `liven check` notes of the style's face when no `fonts/` folder, the built-in faces nor the Mac has it:
    /// the type set in it is drawn in the built-in Plex Sans Bold. A note, never a refusal; a `text` shape's own
    /// `font` is refused instead.
    let fontNote: String?
    /// True for a scene in which nothing moves: no shape or group it draws, a cast member's included, flies, appears,
    /// moves, tucks, exits, blinks or types, none is a shape that moves while it stands (`Shape.moves`), and the
    /// ground does not clear. `end` does not enter into it: a still with `end = 4` holds for four seconds as a
    /// movie, and one with no `end` is one frame.
    public let isStill: Bool
    /// In a movie with shots, the shot each of `actors` is in, by its outermost group, the shot's own: an index into the
    /// movie's shots, drawn only in that shot's stretch. Empty for any other scene.
    let shotOf: [Int?]
    /// When the last lit cell's shape is in, plus a breath: the cells' lights go out together from here.
    let allIn: Double?
    /// What the GPU painter keeps of this scene between pictures.
    let paintStore = PaintStore()
    /// A shape or a group, as a `frame` formula's reader finds it.
    enum Target: Hashable { case shape(Int), group(Int) }
    /// Every shape `id` (a cast member's as `<use>/<id>`) and every group's name, for a `frame` formula's readers.
    let named: [String: Target]
    /// When every shape and group the scene file writes arrives, acts and leaves: made once, from these actors.
    public private(set) lazy var schedule: SceneSchedule = makeSchedule()
    /// The scope its top level is worked out in, its block, beats and frame: what a formula given from outside the
    /// file is worked out in (`ValueText.eval`).
    let scope: Bingo.Scope
    /// The scene's `[physics]`: the gravity, the rate and the walls every simulated thing shares.
    let physics: PhysicsSettings
    /// The shapes `[physics] planes` names, each with what it is made of: what a thing simulated in depth bounces off.
    var physicsPlanes: [PhysicsPlane] = []
    /// The things it simulates; nil for a scene with none, which never bakes.
    let simulation: Simulation?
    /// True when any `frame` formula, or any simulated thing's `step` formula, reads another moment with `ago` or
    /// `at_time`: only then is a pass worked out with a `MomentMemo`.
    let hasMoments: Bool
    /// Whether this load keeps what a frame has worked out for that frame (`FrameKeeping`), read on the loading
    /// thread when the scene is made: a time-reading `let` is worked out once for a use at each moment in a pass.
    let keepsFrames = FrameKeeping.isOn
    /// Whether this load works its `frame` formulas out as flat programs where it can (`BingoCompiling`), read on the
    /// loading thread when the scene is made, as `keepsFrames` is.
    let compiles = BingoCompiling.isOn
    /// True when any `frame` formula reads `hit` or a moment that may lie later than its own (`Bingo.Kept.readsLater`):
    /// a frame of such a scene hangs on the whole simulation, so a bake asked for through a moment bakes to the end.
    let readsLater: Bool
    /// Per shape, the groups whose `echo` is drawn just before it, outermost first: each group with an echo goes
    /// before the first shape under it, in draw order, that is not hidden.
    private(set) var echoStarts: [Int: [Int]] = [:]
    /// Per shape, the shapes whose light edge is drawn just before it, in draw order: each edged shape's edge goes
    /// before the first shape, not hidden, of the group or cast member use it is directly in, or before itself when it is in
    /// none, so no edge lies over a neighboring part.
    private(set) var edgeStarts: [Int: [Int]] = [:]
    /// The groups with an echo, outermost first, and the edged shapes not hidden, in the file's order: what
    /// `echoStarts` and `edgeStarts` are built from, kept so a frame that orders its shapes by a `frame.z` can build
    /// them again in its own order (`frameStarts`).
    private(set) var echoGroups: [Int] = []
    private(set) var edgedShapes: [Int] = []
    /// The things that stand on a floor and are not hidden, in the file's order, shapes then groups, and per shape
    /// the contact shadows drawn just before it: each before the first shape of its thing drawn, not hidden.
    private(set) var contactOwners: [Target] = []
    private(set) var contactStarts: [Int: [Target]] = [:]
    /// Per contact owner, the shapes its contact shadow is found from (`contactShapes`), listed once at load.
    private(set) var contactShapeList: [Target: [Int]] = [:]
    /// The contact shadows worked out once their thing and floor have stopped (`ContactKeep`).
    let contactKept = ContactKeep()
    /// The contact patches kept as the contact shadows are, by the same settle.
    let patchKept = ContactKeep()
    /// Each thing's rest box height and hang, worked out once a thing (`RestBoxes`).
    let restBoxes = RestBoxes()
    /// The velocities `carry` and `accel` have sampled, by thing and moment, kept for the scene (`SpeedSamples`).
    let speedSamples = SpeedSamples()
    /// How low and high each mesh that may lay a patch stands over its floor (`PatchHeights`).
    let patchHeights = PatchHeights()
    /// Per use of a member in depth standing on a floor, when its forms' shadow stops changing but for its floor,
    /// worked out once at load (`formShadowSettle`): the camera is none of it.
    private(set) var formShadowSettles: [Target: Double] = [:]
    /// The draw order kept from when everything and the camera stop (`orderSettle`).
    let orderKept = OrderKeep()
    /// Whether this scene's forms have been made across the cores once (`warmForms`).
    let formsWarm = Once()
    /// Each lofted mesh sampled for a step of the size it is drawn at (`sized`).
    let sizedKept = SizedKeep()
    /// Each host whose reliefs stand at another rise in a frame, as its surface stood last at each step (`risen`).
    let risenKept = RisenKeep()
    /// Per shape, the thing a hand redraws it with while it moves: the outermost cast member use above it, else the group
    /// it is in, else itself. Empty in a style whose `wobble` is 0.
    private(set) var wobbleThing: [Int: Target] = [:]
    /// Per thing a hand redraws, every shape under it, hidden or not, whose motion sets how far its outlines stray.
    private(set) var wobbleMembers: [Target: [Int]] = [:]
    /// Per shape, the number its hand is seeded by, which stays the same while the file is edited round it: its
    /// `id` where it has one, else the name of the group or cast member use it is in and its place among that group's
    /// shapes, else its place in the file.
    private(set) var wobbleSeed: [Int: Double] = [:]
    /// Per shape of a face, what the expansion says it bends by in the place of its own `id`: the name its member's
    /// feature had, or its rank among its group's shapes with no `id`.
    private var wobbleGiven: [Int: (name: String?, rank: Double?)] = [:]
    /// Whether the shape `n` is one a cast member's face made.
    func isFaceShape(_ n: Int) -> Bool { wobbleGiven[n] != nil }
    /// Each sprite's face, for a sprite whose cast member has one: its set, its place and the setting it rests in.
    private(set) var expandedFaces: [CastMembers.UseFace] = []
    /// Each use of a member in depth by its group's index, with its parts and its skeleton (`SkeletonRig.swift`).
    private(set) var useRigs: [Int: UseRig] = [:]
    /// Whether the movie holds a member in depth and states no camera, so it is seen by a bare `[camera]`: one path
    /// for every member in depth, its surfaces settled by depth and its forms by their sheets.
    private(set) var impliedCamera = false
    /// Each flat use held in a part of a use in depth, by its group's index: that use and the part's group, whose
    /// joint it stands at (`SkeletonRig.swift`).
    private(set) var heldFlat: [Int: (use: Int, part: Int)] = [:]
    /// Each route by its name, its points in the world (`RouteShape.swift`).
    private(set) var routes: [String: Route] = [:]
    /// Each route's shape index, by its name.
    private(set) var routeShapes: [String: Int] = [:]
    /// Each form, a shape in a part of a use in depth, by shape index: the use and the part it stands in (`Forms3.swift`).
    private(set) var formPlaces: [Int: FormPlace] = [:]
    /// The uses in depth among whose forms one gives a `z`, written or in each frame: under a camera every form and
    /// mark of such a use is set down on one sheet, so its draw order, and not the depth buffer, decides among them.
    private(set) var formZUses: Set<Int> = []
    /// Each lock lofted where it grows from its host, by shape index.
    private(set) var rootedMeshes: [Int: Rooted] = [:]
    /// Each host one of whose reliefs a `frame.rise` moves, by shape index, with its reliefs in the order its loft's
    /// spec holds them (`risingReliefs`).
    private(set) var risingHosts: [Int: [Int]] = [:]
    /// The things a `hide` formula left out when the movie was read, each by its name with the place of the formula
    /// that left it out, and every thing in one: none of them is in the movie, and a name that reaches one says why.
    public private(set) var leftOut: [String: String] = [:]
    /// The simulation as far as it is worked out, read through `store` under `storeLock`.
    var published: SimulationStore?
    let storeLock = NSLock()
    /// A checkpointed store's segments re-stepped for lookups, the most recently read last; under `storeLock`.
    var segments: [(c: Int, states: [SimulationState])] = []
    /// Per simulated thing let go by the bake so far, where it lay in the frame then; under `storeLock`. The bake
    /// writes it the step it lets a thing go, so its acts read it before the store is published.
    var laid: [Int: (x: Double, y: Double, depth: Double)] = [:]
    /// Per simulated thing, each spring's point anchor in the frame, from the thing's own space through its parent
    /// at rest, its depth the written point's third number (0 where two are written); nil for a spring to a thing.
    /// Set once the scene is read.
    var anchors: [[(x: Double, y: Double, depth: Double)?]] = []
    /// Held for the whole of a bake, so two callers never step one scene at once.
    let bakeLock = NSLock()
    /// How many frames, from the first, the `frame` formulas have been worked out at when the scene was read.
    var swept = 0
    /// How many frames the load has worked each use in depth's skeleton out strictly through (`sweepSkeletons`).
    var rigSwept = 0
    /// How many frames the load has worked the formulas of a camera that reads the scene out strictly through
    /// (`sweepCameras`).
    var cameraSwept = 0
    /// What each camera that reads the scene reads, by its key (`Scene.movieCamera` or its shot), as
    /// `checkCameraReads` found it.
    var cameraReadTargets: [Int: [Target]] = [:]
    /// The stirs of what each such camera reads, by its key, nil where they stir the whole movie (`workCameraReadStirs`).
    var cameraReadSpans: [Int: [ClosedRange<Double>]?] = [:]
    /// The movie's draw order as it changes in time: its stacks (`DrawOrder`), kept only where some member's
    /// `frame.z` sorts a stack again in each frame; nil for a movie whose order is its array's at every time.
    var depthOrder: DrawOrder?
    /// What the sweep worked out, frame `k` at index `k`: each thing with a `frame` formula's whole pose in its
    /// group's space and its time at rest, as `posed` gave it, nil where it was not in the frame. Read by `pose` at a
    /// swept frame's time, so the picture works no formula out a second time, and by `run(of:key:)`. Under
    /// `storeLock`.
    var sweptFrames: [SweptFrame] = []
    /// Each formula's value that outlives a pass, by its stamp (`ValueStamp`, `StampedKey`): worked out once for the
    /// whole movie or for a quiet span of what it reads, at any time in it, on any thread. A still formula
    /// (`Bingo.Kept.still`) of a thing that rests throughout (`Actor.rests`) is kept by the formula
    /// (`Bingo.Kept.id`) and the `pose` and `place` it was worked out from, for every thing that holds the formula:
    /// a rig whose formulas read only its use's params is worked out once for the whole movie, and once for every
    /// use that gives it the same params. Any other is kept by its thing, key and link, its last value for the stamp
    /// with the `pose` and `place` it read. In sixteen stripes, each under a lock of its own.
    let stamped = CastMembers.Striped<StampedKey, Stamped>()
    /// Each `let` kept for a moment whose value outlives a pass, by its stamp (`FrameLetMemo.StampedKey`).
    let stampedLets = FrameLetMemo.Store()
    /// The stirs of each formula that is neither still nor each moment's own, by thing, key and link, and of each
    /// `let` a use keeps for a moment (`makeValueSpans`); a formula with no entry has no stirs. Nil until every
    /// thing's stirs are known, before which nothing but a still formula outlives a pass.
    private(set) var valueSpans: [ValueKey: ChangeSpans]? = nil
    private(set) var letSpans: [LetSpansKey: LetStamps] = [:]

    /// A value by its bits, so it can be looked up: two values with the same bits are the same value.
    struct Bits: Hashable {
        let kind: UInt8
        let a: UInt64, b: UInt64, c: UInt64
        let word: String?

        init(_ value: Bingo.Value) {
            switch value {
            case .number(let d): kind = 0; a = d.bitPattern; b = 0; c = 0; word = nil
            case .point(let x, let y): kind = 1; a = x.bitPattern; b = y.bitPattern; c = 0; word = nil
            case .word(let s): kind = 2; a = 0; b = 0; c = 0; word = s
            case .point3(let x, let y, let z): kind = 3; a = x.bitPattern; b = y.bitPattern; c = z.bitPattern; word = nil
            case .list(let parts): kind = 4; a = UInt64(parts.count); b = 0; c = 0; word = Bits.canonical(parts)
            case .turn(let q):
                let v = q.quaternion.vector
                kind = 5; a = v.x.bitPattern; b = v.y.bitPattern; c = v.z.bitPattern; word = "\(v.w.bitPattern)"
            case .transform(let m):
                kind = 6; a = 0; b = 0; c = 0
                word = (0..<4).flatMap { col in (0..<4).map { "\(m.matrix[col][$0].bitPattern)" } }.joined(separator: ":")
            }
        }

        /// A list's parts by their bits, as one text: two lists with the same text are the same list.
        static func canonical(_ parts: [Bingo.Value]) -> String {
            "[" + parts.map { v in
                let bits = Bits(v)
                return "\(bits.kind):\(bits.a):\(bits.b):\(bits.c):\(bits.word.map { "\($0.count):\($0)" } ?? "-")"
            }.joined(separator: ",") + "]"
        }
    }

    /// The last layout worked out, with the quiet span it holds for (`changeSpans`) and its time by its bits, which
    /// alone says when it holds for a time inside a stir (`layout(at:)`). Under `layoutLock`.
    var layoutKept: (span: Int?, t: UInt64, layout: SceneLayout)?
    /// How many layouts have been worked out rather than kept. Under `layoutLock`.
    var layoutMeasures = 0
    let layoutLock = NSLock()

    /// The stretches of the movie in which its picture may change, and the quiet spans between (`ChangeSpans`). Set
    /// once at the end of `init` and never written after, so it is read from any thread with no lock; not `lazy`,
    /// which is not safe to read from several threads.
    private(set) var changeSpans = ChangeSpans.unknown
    /// For each frame, the first frame of its quiet span, or itself where it shares with no other
    /// (`ChangeSpans.frameKeys`); set beside `changeSpans`.
    public private(set) var frameKeys: [Int] = []
    /// The box the world rests in, which a camera's far limit is worked out from (`SceneCamera.camera`): the
    /// frame's rect on z = 0.
    private(set) var worldBox = Box3(.origin, .origin)
    /// Which things stand off the picture plane, and the plane each lies on (`World.swift`).
    private(set) var standings = Standings()
    /// What `liven check` notes of things that stand in depth (`makePlaneNotes`).
    private(set) var planeNotes: [String] = []
    /// What `liven check` notes of things that land together (`makeStagingNotes`, `Staging.swift`).
    private(set) var stagingNotes: [String] = []
    /// The movie's camera in time, where it states one and has no shots, and each drawn shot's, by shot.
    private(set) var cameraTrack: CameraTrack?
    private(set) var shotCameraTracks: [Int: CameraTrack] = [:]
    /// The `op = "union"` paths read only as a `clip` (`clipOnlyUnions`), by index into `actors`: each stands at its
    /// operands' boxes and is never combined to be clipped to (`clipParts`). Set once in `init`, before the sweep.
    private(set) var clipOnly: Set<Int> = []
    /// The things each thing's `frame` formulas read (`readEdges(bake: false).reads`), as `checkReads` found them;
    /// empty for a movie with no `frame` formula. Set once in `init`, before the sweep, and never written after.
    private(set) var frameReadEdges: [Target: [Target]] = [:]
    /// The things that rest only because everything their formulas read rests (`restingReaders`), beside those whose
    /// `Actor.rests` says so; read through `rests(_:)`. Set once in `init`, before the sweep, and never written after.
    private(set) var readersAtRest: Set<Target> = []
    /// Every shape's and group's stirs (`stirs(of:)`), worked out once in `init` before the sweep and read by every
    /// reader of a thing's stirs after it, nil inside for a thing that stirs the whole movie. Nil until made.
    private(set) var thingStirs: [Target: [ClosedRange<Double>]?]? = nil
    /// Each thing's strikes by its acts (`workActStrikes`), which `impact` and `squash` read beside the bake's.
    private(set) var actStrikes: [Target: [ActStrike]] = [:]
    /// Every shape's and group's pose from the moment it has stopped (`RestPoses`), which the posing readers answer
    /// from. Set once at the end of `init` and never written after but by `dropRestPoses()`, for tests.
    var restPoses: RestPoses?

    /// Works every pose out as though none were kept: what a test compares the kept poses with.
    func dropRestPoses() {
        restPoses = nil
        contactKept.empty()
        patchKept.empty()
        orderKept.empty()
        paintStore.empty()
    }

    static let glow = 0.3
    /// The shapes a load builds below which it builds them on the calling thread alone.
    static let buildFloor = 2_000
    /// The meshes a load builds from which it splits the build whatever the count of its shapes: a mesh's make lofts
    /// its surface, which costs what hundreds of flat shapes do.
    static let meshBuildFloor = 8
    /// The keys every shape takes, beside its kind's own.
    public static let shapeKeys = ["kind", "like", "id", "at", "corner", "size", "tilt", "skew", "pivot", "opacity", "index", "z", "shadow", "in", "on", "clip", "floor", "faces", "lamp", "trace", "trace_width", "fly", "appear", "enter", "move", "travel", "accent", "draw", "tuck", "exit", "leave", "blink", "type", "hide", "lock", "wobble", "each", "frame", "physics", "echo", "behave", "depth", "plane", "stand", "over", "side", "address", "toned", "glow", "material", "jaunt", "carriage"]
    /// The keys a group takes, and with `cast-member`, `id` and `with` a cast member's use.
    public static let groupKeys = ["at", "tilt", "skew", "scale", "opacity", "in", "on", "clip", "floor", "distance", "trace", "trace_width", "fit", "fly", "appear", "enter", "move", "accent", "exit", "leave", "blink", "hide", "lock", "wobble", "each", "frame", "physics", "echo", "behave", "clock", "z", "depth", "plane", "stand", "turn", "route", "travel", "ahead", "material", "jaunt", "carriage"]

    /// A shape's or group's `frame`: its formulas, kept by the load's pass, by key, each key a chain of one formula or
    /// more. Empty where it has none. `kind` is a shape's; a key the group or the kind does not take is refused.
    static func readFrame(_ t: Table, group: Bool, kind: String? = nil) throws -> [String: [Bingo.Kept]] {
        guard let raw = t.values["frame"] else { return [:] }
        // A group's `turn` is read here and refused on a flat group once the scene knows which are in depth.
        let allowed = frameKeys(group: group, kind: kind, depth: group)
        guard let table = raw as? [String: Any] else {
            throw LivenError("\(t.here("frame")) is \(BingoValues.shown(raw)): it is a table of formulas worked out in each frame, as `frame = { at = \"= pose + [0, t * 10]\" }`")
        }
        var out: [String: [Bingo.Kept]] = [:]
        for k in table.keys.sorted() {
            if group, k == "size" {
                throw LivenError("\(t.here("frame.size")): a group is sized by `scale`, so its `frame` takes \(allowed.joined(separator: ", "))")
            }
            guard frameKeys.contains(k) else {
                throw LivenError("\(t.here("frame.\(k)")) is not a key of `frame`: it takes \(allowed.joined(separator: ", "))")
            }
            guard allowed.contains(k) else {
                let what = group ? "a group" : "a `\(kind ?? "shape")`"
                throw LivenError("\(t.here("frame.\(k)")): \(what) has no `\(k)` a formula sets, so its `frame` takes \(allowed.joined(separator: ", "))")
            }
            let chain = (table[k] as? Bingo.Kept).map { [$0] } ?? (table[k] as? [Any])?.compactMap { $0 as? Bingo.Kept }
            guard let chain, !chain.isEmpty, chain.count == ((table[k] as? [Any])?.count ?? 1) else {
                throw LivenError("\(t.here("frame.\(k)")) is \(BingoValues.shown(table[k]!)): a value under `frame` is a formula, written `= …`, worked out in each frame")
            }
            out[k] = chain
        }
        return out
    }

    /// Whether a key's chain reads `pose` all the way through: every link starts from the one before it, so a drag
    /// of the resting key still moves what the chain gives.
    static func chainReadsPose(_ chain: [Bingo.Kept]) -> Bool {
        !chain.isEmpty && chain.allSatisfy(\.readsPose)
    }

    /// Whether a link of a chain is a behavior's rather than the thing's own: its path is `<thing>.behave (<name>)…`
    /// for a lone use or `<thing>.behave[<k>] (<name>)…` for one of a list, never a thing whose name begins `behave`.
    static func isBehaviorLink(_ kept: Bingo.Kept) -> Bool {
        kept.path.contains(".behave (") || kept.path.contains(".behave[")
    }

    /// A time written as text: a beat's name with an optional `+` or `-` offset in seconds, or digits that are
    /// seconds. `here` is where it is written, as a refusal names it. In a cast member drawn alone, a beat nothing handed it
    /// reads as 0 and is noted. An act's time and a behavior's `time` param are both read by this one rule.
    static func seconds(_ s: String, beats: [String: Double], env: Env, at here: String) throws -> Double {
        try seconds(s, beats: beats, at: here) { name in
            // A cast member drawn alone has only the beats it was handed: one it was not reads as 0, and is said.
            guard env.alone != nil else { return nil }
            env.miss(name)
            return 0
        }
    }

    /// The same rule with no scene to ask: a beat `beats` does not have is refused, unless `missing` gives it a time.
    /// A movie's times are read this way, before the scene's `Env` is made.
    static func seconds(_ s: String, beats: [String: Double], at here: String, missing: (String) -> Double? = { _ in nil }) throws -> Double {
        var name = s, offset = 0.0
        if let cut = s.dropFirst().firstIndex(where: { $0 == "+" || $0 == "-" }) {
            name = String(s[..<cut]).trimmingCharacters(in: .whitespaces)
            guard let o = Double(s[cut...].replacingOccurrences(of: " ", with: "")) else { throw LivenError("\(here): `\(s)` is not a beat and an offset") }
            offset = o
        }
        // Where no beat has the name, digits written out are seconds (a cast member's time param leaves `"0+0.15"`).
        // Only digits: `Double` would also read `inf`, `nan` and `0x10`, which are misspelled beats, not times.
        let digits = name.hasPrefix("-") ? name.dropFirst() : Substring(name)
        let seconds = !digits.isEmpty && digits.allSatisfy({ $0 == "." || ($0.isASCII && $0.isNumber) }) ? Double(name) : nil
        guard let at = beats[name] ?? seconds ?? missing(name) else {
            throw LivenError("\(here) names the beat `\(name)`, which `[beats]` does not have (it has: \(beats.keys.sorted().joined(separator: ", ")))")
        }
        return offset == 0 ? at : at + offset
    }

    /// A thing's `echo`: `count` copies of it, each as it stood `gap` seconds before the last, behind it, the
    /// farthest faintest with `fade`.
    struct Echo: Equatable {
        var count = 6, gap = 0.04, fade = true
    }

    /// A shape's or group's `echo`; nil where it gives none.
    static func readEcho(_ t: Table) throws -> Echo? {
        guard let raw = t.values["echo"] else { return nil }
        guard raw is [String: Any], let e = try t.table("echo") else {
            throw LivenError("\(t.here("echo")) is \(BingoValues.shown(raw)): it is a table, as `echo = { count = 6, gap = 0.04 }`")
        }
        try e.only(["count", "gap", "fade"])
        var out = Echo()
        if let v = e.values["count"] {
            guard let c = Table.double(v), c == c.rounded(), (1...32).contains(c) else {
                throw LivenError("\(e.here("count")) is a whole number from 1 to 32")
            }
            out.count = Int(c)
        }
        if let v = e.values["gap"] {
            guard let g = Table.double(v), g > 0, g.isFinite else { throw LivenError("\(e.here("gap")) is a number of seconds above 0") }
            out.gap = g
        }
        out.fade = try e.bool("fade", or: true)
        return out
    }

    /// A shape's `glow`: its own coverage blurred `blur` px about it, at no offset, in `ink` at `amount`, drawn just
    /// under it as light, which the rule that a shadow darkens a place once does not count.
    struct Glow {
        var ink: CGColor
        var blur: Double
        var amount: Double
    }

    /// A shape's `glow`, its color resolved in `style`, a role or hex; nil where it gives none.
    static func readGlow(_ t: Table, _ style: Style) throws -> Glow? {
        guard let raw = t.values["glow"] else { return nil }
        guard raw is [String: Any], let g = try t.table("glow") else {
            throw LivenError("\(t.here("glow")) is \(BingoValues.shown(raw)): it is a table, as `glow = { color = \"amber\", blur = 24, amount = 1 }`")
        }
        try g.only(["color", "blur", "amount"])
        guard let color = try g.string("color") else { throw LivenError("\(g.path) needs `color`: a role of the style or hex, as `color = \"amber\"`") }
        let blur = try g.number("blur", or: 16)
        guard blur > 0, blur <= 400 else { throw LivenError("\(g.here("blur")) is \(BingoValues.shown(blur)): a glow's blur is px above 0, at most 400") }
        let amount = try g.number("amount", or: 1)
        guard (0...1).contains(amount) else { throw LivenError("\(g.here("amount")) is \(BingoValues.shown(amount)): a glow's amount is from 0, none, to 1") }
        return Glow(ink: try style.color(color), blur: blur, amount: amount)
    }

    /// A group's or a use's `glow`, refused: a glow is one shape's, since nothing flattens a group to glow as one.
    static func refuseGroupGlow(_ t: Table) throws {
        guard t.has("glow") else { return }
        throw LivenError("\(t.here("glow")): a glow is one shape's, and a group or a cast member's use does not glow as one; give `glow` to the shapes inside it")
    }

    /// A table's `opacity`, from 0 (not there) to 1 (as painted); nil where it gives none.
    static func opacity(_ t: Table) throws -> Double? {
        guard let o = try t.number("opacity") else { return nil }
        guard (0...1).contains(o) else { throw LivenError("\(t.here("opacity")) is from 0 (not there) to 1 (as painted)") }
        return o
    }

    /// With a `picture`, the scene is read and checked as written, and then drawn as it stands in that state with no
    /// timing: every act cleared, and one go to the state that has finished by 0, the one frame it is. `rest` is
    /// the scene as written with no acts. `extent` is how far a simulation is worked out here; a picture never bakes.
    // A stopgap, to be removed when this initializer is split into phases: at about 2,000 lines it alone cost the
    // optimizer two minutes of every optimized build, once in the job that emits the module and again in its own
    // compile, where the whole rest of the module costs seconds. Only this body goes unoptimized; all it calls
    // is optimized as before.
    @_optimize(none)
    public init(_ file: Table, _ env: Env, picture: String? = nil, bake extent: BakeExtent = .whole) throws {
        self.env = env
        try file.only(["size", "fps", "style", "beats", "stills", "poster", "shutter", "samples", "template", "group", "shape", "cells", "clear", "end", "choreography", "state", "go", "bingo", "physics", "data", "narration", "shots", "shot", "scene", "diagram", "expression", "light", "camera", "material", "jaunt"])
        _ = try NarrationSettings.read(file.values)
        // A file that uses Bingo has its values worked out first; one that uses none is read as it is written.
        env.standing = try Scene.standingCarriage(file.values, env)
        let read = BingoValues.uses(file.values, catalog: env.catalog, standing: env.standing) ? try BingoValues.scene(file, env) : nil
        let t = read?.table ?? file
        // A scene that uses no Bingo still has the shared names, for `liven bingo --eval` against it; a shared file
        // that does not read fails only the scenes that use Bingo.
        scope = read?.scope ?? {
            let written = Set(((file.values["beats"] as? [String: Any]) ?? [:]).keys)
            let shared = (try? env.sharedProgram()).flatMap { try? Bingo.Program().over($0, leaving: written) } ?? Bingo.Program()
            var scope = Bingo.Scope(program: shared, frame: (env.width, env.height), lists: env.data.lists, style: env.style)
            scope.shots = env.shots?.lengths
            scope.light = env.light
            return scope
        }()
        var beats: [String: Double] = [:]
        if let b = try t.table("beats") {
            for k in b.values.keys { beats[k] = try b.require(k, try b.number(k)) }
        }
        self.beats = beats
        // The shot the thing whose acts are being read stands in, by its outermost group: a cast member's shapes and
        // parts are written at the cast member file's places, not under `shot.`, and read their markers in the shot's time.
        var timeShot: Int?
        func time(_ table: Table, _ key: String) throws -> Double? {
            guard let v = table.values[key] else { return nil }
            if let d = Table.double(v) { return d }
            guard let s = v as? String else { throw LivenError("\(table.here(key)) is a time: seconds, or a beat's name" + table.note(key)) }
            // Inside a movie's shot, a marker reads in the shot's own time.
            var here = beats
            if let shots = env.shots, let k = shots.shotIndex(ofPath: table.path) ?? timeShot {
                here = shots.beats(ofShot: k, scene: beats)
            }
            return try Scene.seconds(s, beats: here, env: env, at: table.here(key))
        }
        // A movie's ground is drawn shot by shot, so nothing clears it.
        clearAt = env.shots != nil ? nil : try time(t, "clear") ?? beats["snap"]
        let settings = try PhysicsSettings.read(try t.table("physics"))
        physics = settings
        var stills: [String: Double] = [:]
        if let s = try t.table("stills") {
            for k in s.values.keys {
                guard !k.isEmpty, k.allSatisfy({ $0 == "_" || ($0.isASCII && ($0.isLetter || $0.isNumber)) }) else {
                    throw LivenError("\(s.here(k)): a still's name is letters, digits and `_`")
                }
                stills[k] = try s.require(k, try time(s, k))
            }
        }
        self.stills = stills
        poster = try time(t, "poster")
        shutter = try Shutter.read(t)
        let writtenJaunt = try Jaunt.read(t)
        jaunt = writtenJaunt
        // The jaunt a thing's named move works its arithmetic with, and its material, which `trip_time` and
        // `material` read there, set as each thing's acts are read.
        var actJaunt = writtenJaunt ?? env.style.motion.jaunt
        var actMaterial = Material.neutral
        if let poster, !poster.isFinite || poster < 0 {
            throw LivenError("`poster` is \(poster): it is the moment an exported movie shows as its poster, a beat's name or seconds from 0")
        }
        // A camera's moves read their times here, where the markers are known, a shot's in its shot's own time.
        // A view a camera names is a set's, so they are kept here and the views resolved once the uses are expanded.
        var movieTrack: CameraTrack?
        var shotTracks: [Int: CameraTrack] = [:]
        if let shots = env.shots {
            for k in env.shotCameras.keys.sorted() {
                shotTracks[k] = try CameraTrack.read(env.shotCameras[k]!, start: shots.shots[k].start, beats: shots.beats(ofShot: k, scene: beats), env: env, scope: scope, namespace: shots.shots[k].name)
            }
        } else if let camera = env.camera {
            movieTrack = try CameraTrack.read(camera, start: 0, beats: beats, env: env, scope: scope)
        }

        let templates = try t.table("template")
        let motion = env.style.motion

        // The acts a shape and a group share, read by one piece of code each.
        func ease(_ t: Table) throws -> Curve? {
            do {
                return try Curve.read(t.values["ease"], at: t.path.isEmpty ? "ease" : "\(t.path).ease")
            } catch let e as LivenError where !t.note("ease").isEmpty {
                // A formula that gave no curve says what it gave.
                throw LivenError(e.description + t.note("ease"))
            }
        }
        /// A named move's use, worked out into a table holding the act it becomes; a folder's move file is then
        /// among the files the drawing was made from.
        func expand(_ use: Any, key: String, index: Int?, in s: Table, base: SceneFile.Address?, trip: (to: [Double], start: [Double])? = nil) throws -> (table: Table, named: MoveUse) {
            let path = (s.path.isEmpty ? key : "\(s.path).\(key)") + (index.map { "[\($0)]" } ?? "")
            let address = base.map { SceneFile.Address($0.steps + [.key(key)] + (index.map { [.index($0)] } ?? [])) }
            // What the use was written as where a formula gave one of its values, so a refusal can quote it.
            let written = index.map { k in (s.written[key] as? [Any]).flatMap { k < $0.count ? $0[k] : nil } } ?? s.written[key]
            let e = try env.catalog.expand(use, key: key, index: index, at: path, address: address, frame: (env.width, env.height), snap: beats["snap"], time: time, jaunt: actJaunt, material: actMaterial,
                                           written: written as? [String: Any] ?? [:], trip: trip)
            if let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String), let file = try env.catalog.move(named: name)?.source, !env.sources.contains(file) {
                env.sources.append(file)
            }
            return (e.table, e.named)
        }
        func readEnter(_ s: Table, x: Double, y: Double, group: Bool, base: SceneFile.Address?) throws -> Enter {
            var s = s
            var named: MoveUse?
            if let use = s.values["enter"] {
                for k in ["fly", "appear"] where s.has(k) { throw LivenError("\(s.here("enter")) and \(s.here(k)) are both here: a thing arrives one way") }
                (s, named) = try expand(use, key: "enter", index: nil, in: s, base: base)
            }
            if let f = try s.table("fly") {
                try f.only(["land", "from", "from_at", "flight", "spin", "scale", "fade", "ease", "arc"])
                var fx = x, fy = y
                if let abs = try f.numbers("from_at", count: [2]) { fx = abs[0]; fy = abs[1] }
                else if let off = try f.numbers("from", count: [2]) { fx = x + off[0]; fy = y + off[1] }
                else { throw LivenError("\(f.path) needs `from` (an offset from rest) or `from_at` (a place in the frame)") }
                let scale = try Scene.scale(f, group: group)
                return .fly(Fly(
                    land: try f.require("land", try time(f, "land")), flight: try f.number("flight", or: motion.flight), fromX: fx, fromY: fy,
                    spin: try f.number("spin", or: motion.spin), scale: scale.one ?? 1, fade: try f.number("fade", or: 0), ease: try ease(f), named: named, stretch: scale.two, arc: try f.number("arc", or: 0)))
            } else if let a = try s.table("appear") {
                try a.only(["at", "dur", "scale", "ease", "spin", "hinge", "parts"])
                let scale = try Scene.scale(a, group: group)
                return .appear(Appear(at: try a.require("at", try time(a, "at")), dur: try a.number("dur", or: motion.move), scale: scale.two == nil ? scale.one ?? 0.72 : 1, ease: try ease(a), spin: try a.number("spin", or: 0), named: named, stretch: scale.two, hinge: try Scene.hinge(a), parts: try Scene.beat(a)))
            }
            return .still
        }
        /// A move's or an accent's `color`, and a move's `stroke` and `stroke_width`, for a shape of `kind`; nil
        /// where it gives none. A group has no paint, and an accent only flashes a flat color.
        func readPaint(_ m: Table, shape: Shape?, kind: String, accent: Bool) throws -> Tint? {
            guard let first = (accent ? ["color"] : ["color", "stroke", "stroke_width"]).first(where: { m.has($0) }) else { return nil }
            guard let shape else { throw LivenError("\(m.here(first)): a group draws nothing; give `\(first)` to the shapes in it") }
            let outlined = shape is Outlined
            var tint = Tint()
            if m.has("color") {
                guard try ShapeKinds.kind(kind).keys.contains("color") else { throw LivenError("\(m.here("color")): a `\(kind)` has no `color` to change") }
                let fill = try Fill.read(m, "color", env.style)!
                if case .gradient = fill, accent || !outlined {
                    throw LivenError("\(m.here("color")): \(accent ? "an accent flashes" : "a `\(kind)` takes") a color, not a gradient")
                }
                tint.color = try Ink(fill, env.style)
                if kind == "page", let role = try m.string("color") { tint.dark = rgb(try env.style.dark(role)) }
            }
            for key in ["stroke", "stroke_width"] where m.has(key) && !outlined {
                throw LivenError("\(m.here(key)): a `\(kind)` has no stroke; a shape with an outline has one (`liven shapes`)")
            }
            if let s = try Fill.read(m, "stroke", env.style) { tint.stroke = try Ink(s, env.style) }
            if let w = try m.number("stroke_width") {
                guard w > 0 else { throw LivenError("\(m.here("stroke_width")) is more than 0: the stroke's width in pixels") }
                tint.strokeWidth = w
            }
            return tint
        }
        /// A thing's `travel` uses as its moves were read, each worked out into its acts: what `readAccents`, which
        /// runs after `readMoves` for the same thing, takes a travel move's added accents from.
        var traveled: [(table: Table, named: MoveUse)] = []
        /// `aspect` is the shape's, for a `size` of one number; a group has no size, shape or place in a stagger.
        /// `base` is the address of what the moves are on; nil for a shape a cast member file holds. `path` is the shape where
        /// it is a `path`, whose moves may give `d`: each morphs from the outline the one before it left. `track`
        /// gives the named `path` shape an `along` names, and nil for a value that is no shape's `id`. `shape` and `kind`
        /// are the shape's, whose paint a move may change.
        /// `x` and `y` are where the thing rests, which a `travel` move's trip is measured from where no earlier
        /// move has taken it elsewhere.
        func readMoves(_ s: Table, x: Double, y: Double, aspect: Double?, group: Bool, base: SceneFile.Address?, path: PathShape? = nil, shape: Shape? = nil, kind: String = "", track: (String, String) throws -> Along?) throws -> [Move] {
            var moves: [Move] = []
            traveled = []
            func read(_ m: Table, address: SceneFile.Address?, named: MoveUse?) throws {
                try m.only((group ? ["at", "dur", "to", "scale", "tilt", "skew", "opacity", "fade", "gone", "arc", "spin", "ease", "along", "orient"] : ["at", "stagger", "dur", "to", "size", "scale", "tilt", "skew", "opacity", "morph", "fade", "gone", "arc", "spin", "ease", "d", "along", "orient"]) + ["color", "stroke", "stroke_width", "depth"] + (group ? ["turn", "travel"] : []))
                let tint = try readPaint(m, shape: group ? nil : shape, kind: kind, accent: false)
                let opacity = try Scene.opacity(m)
                if opacity != nil, m.has("fade") {
                    throw LivenError("\(m.here("fade")) beside `opacity`: a move fades out to nothing or arrives at an opacity, not both")
                }
                var along: Along?
                let orient = try m.bool("orient")
                if let v = try m.string("along") {
                    for k in ["to", "arc"] where m.has(k) {
                        throw LivenError("\(m.here("along")) beside `\(k)`: a move along a path ends where the path does")
                    }
                    if let named = try track(v, m.here("along")) {
                        along = named
                    } else {
                        let data: PathData
                        do { data = try PathData(parsing: v) } catch let e as PathData.ParseError {
                            if !v.isEmpty, v.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }) {
                                throw LivenError("\(m.here("along")) names `\(v)`, which no shape's `id` is: `along` is path data or the `id` of a `path`")
                            }
                            throw LivenError("\(m.here("along")): \(e)")
                        }
                        // Laid from where the thing stands as the move starts: its first point at the origin.
                        let start = data.subpaths.first?.start ?? .zero
                        var shift = CGAffineTransform(translationX: -start.x, y: -start.y)
                        let measure = PathMeasure(data.cgPath().copy(using: &shift) ?? data.cgPath())
                        guard measure.length > 0 else { throw LivenError("\(m.here("along")) has no length to travel") }
                        along = .data(measure)
                    }
                } else if orient {
                    throw LivenError("\(m.here("orient")) turns the thing with the path it travels along: give `along`")
                }
                var dTarget: PathData?
                if let d = try m.string("d") {
                    guard path != nil else { throw LivenError("\(m.here("d")): only a `path` has an outline to morph; this is a `\(try s.string("kind") ?? "")`") }
                    do { dTarget = try PathData(parsing: d) } catch let e as PathData.ParseError { throw LivenError("\(m.here("d")): \(e)") }
                }
                var size = try m.numbers("size", count: [1, 2])
                if let one = size, one.count == 1 { size = [one[0], one[0] * (aspect ?? 1)] }
                let scale = try Scene.scale(m, group: group)
                moves.append(Move(
                    at: try m.require("at", try time(m, "at")), stagger: try m.number("stagger", or: 0), dur: try m.number("dur", or: motion.move),
                    to: try m.numbers("to", count: [2]), size: size, scale: scale.one,
                    tilt: try m.number("tilt", or: 0), morph: try m.bool("morph"), fade: try m.number("fade"), gone: try m.bool("gone"), opacity: opacity, tint: tint, skew: try Scene.skew(m), stretch: scale.two, arc: try m.number("arc", or: 0), spin: try m.number("spin", or: 0), ease: try ease(m), along: along, orient: orient,
                    address: address, dTarget: dTarget, path: m.path))
                moves[moves.count - 1].depth = try m.number("depth")
                if group { moves[moves.count - 1].turn = try Scene.readTurn(m) }
                if group { moves[moves.count - 1].travel = try m.number("travel") }
                moves[moves.count - 1].named = named
            }
            for (k, m) in try s.tables("move").enumerated() {
                try read(m, address: base.map { SceneFile.Address($0.steps + [.key("move")] + (m.path.hasSuffix("]") ? [.index(k)] : [])) }, named: nil)
            }
            // A `travel` is a named move's use, one or a list, but on a use that rides a route a number: how far
            // along the route it stands, as it always was.
            let uses: [(Any, Int?)]
            switch s.values["travel"] {
            case nil: uses = []
            case let n? where group && Table.double(n) != nil: uses = []
            case let list as [Any]: uses = list.enumerated().map { ($1, $0) }
            case let one?: uses = [(one, nil)]
            }
            // In the order of their times, so that each trip starts where the one before it ended.
            let timed = try uses.map { use, index -> (use: Any, index: Int?, at: Double) in
                let here = (s.path.isEmpty ? "travel" : "\(s.path).travel") + (index.map { "[\($0)]" } ?? "")
                return (use, index, try time(Table(use as? [String: Any] ?? [:], path: here), "at") ?? 0)
            }
            for (use, index, at) in timed.enumerated().sorted(by: { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }).map(\.element) {
                let here = (s.path.isEmpty ? "travel" : "\(s.path).travel") + (index.map { "[\($0)]" } ?? "")
                let u = Table(use as? [String: Any] ?? [:], path: here)
                guard let to = try u.numbers("to", count: [2]) else {
                    let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String) ?? "…"
                    throw LivenError("`\(here)` needs `to`, the place the trip ends: `travel = { move = \"\(name)\", to = [x, y] }`")
                }
                // Where it stands as the trip starts: its rest, or where the last move before it left it.
                var start = [x, y]
                for m in moves where m.at < at {
                    if let to = m.to {
                        start = to
                    } else if case .data(let measure)? = m.along {
                        let end = measure.locate(measure.length).point
                        start = [start[0] + Double(end.x), start[1] + Double(end.y)]
                    }
                }
                let (t, named) = try expand(use, key: "travel", index: index, in: s, base: base, trip: (to, start))
                traveled.append((t, named))
                let made = moves.count
                try read(try t.require("move", try t.table("move")), address: named.address, named: named)
                // Among the moves in the order of their times, which is the order each starts from the one before.
                let m = moves.remove(at: made)
                moves.insert(m, at: moves.firstIndex { $0.at > m.at } ?? moves.count)
            }
            return moves
        }
        /// One accent or a list of them, each written out or a named move's use; a group's take no `stagger`.
        func readAccents(_ s: Table, group: Bool, base: SceneFile.Address?, shape: Shape? = nil, kind: String = "") throws -> [Accent] {
            var accents: [Accent] = []
            // Each entry with its place in the file's list (nil for one written alone), and the move it is from.
            var entries: [(Table, SceneFile.Address?, MoveUse?)] = []
            let written: [(Any, Int?)]
            switch s.values["accent"] {
            case nil: written = []
            case let list as [Any]: written = list.enumerated().map { ($1, $0) }
            case let one?: written = [(one, nil)]
            }
            for (value, index) in written {
                let address = base.map { SceneFile.Address($0.steps + [.key("accent")] + (index.map { [.index($0)] } ?? [])) }
                if value is String || (value as? [String: Any])?["move"] != nil {
                    let (t, named) = try expand(value, key: "accent", index: index, in: s, base: base)
                    for c in try t.tables("accent") { entries.append((c, address, named)) }
                } else if let d = value as? [String: Any] {
                    entries.append((Table(d, path: (s.path.isEmpty ? "accent" : "\(s.path).accent") + (index.map { "[\($0)]" } ?? "")), address, nil))
                } else {
                    throw LivenError("\(s.here("accent")) must be a table, a move's name, or a list of them")
                }
            }
            // The accents a move to enter, leave or travel writes beside its act.
            for key in ["enter", "leave"] {
                guard let use = s.values[key], let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String),
                      try env.catalog.move(named: name)?.addsAccents == true else { continue }
                let (t, named) = try expand(use, key: key, index: nil, in: s, base: base)
                for c in try t.tables("accent") { entries.append((c, named.address, named)) }
            }
            for (t, named) in traveled {
                for c in try t.tables("accent") { entries.append((c, named.address, named)) }
            }
            for (c, address, named) in entries {
                try c.only((group ? ["at"] : ["at", "stagger"]) + ["dur", "scale", "by", "tilt", "fade", "color", "wave", "count", "decay", "ease"])
                let wave = try c.string("wave") ?? "bump"
                guard ["bump", "swing"].contains(wave) else { throw LivenError("\(c.here("wave")) is bump or swing, not `\(wave)`") }
                let count = try c.number("count", or: 1)
                guard count == count.rounded(), (1...100).contains(count) else { throw LivenError("\(c.here("count")) is a whole number from 1 to 100") }
                let scale = try Scene.scale(c, group: group)
                let accent = Accent(
                    at: try c.require("at", try time(c, "at")), stagger: try c.number("stagger", or: 0), dur: try c.number("dur", or: motion.move),
                    scale: scale.one ?? 1, by: try c.numbers("by", count: [2]) ?? [0, 0], tilt: try c.number("tilt", or: 0), fade: try c.number("fade", or: 0),
                    swing: wave == "swing", count: Int(count), decay: try c.bool("decay"), ease: try ease(c), stretch: scale.two == [1, 1] && named != nil ? nil : scale.two,
                    color: try readPaint(c, shape: group ? nil : shape, kind: kind, accent: true), address: address, named: named)
                guard accent.scale != 1 || accent.stretch != nil || accent.by != [0, 0] || accent.tilt != 0 || accent.fade != 0 || accent.color != nil else {
                    // A move's arithmetic may leave one of its accents nothing to do, as a settle by a material
                    // with no give does: the thing does not make it.
                    if named != nil { continue }
                    throw LivenError("\(c.path): an accent changes at least one of scale, by, tilt, fade, color")
                }
                accents.append(accent)
            }
            return accents
        }
        /// Whether `key` (`enter` or `leave`) is a use of a move that becomes a `draw`, which `readDraws` reads.
        func drawUse(_ s: Table, _ key: String) throws -> Bool {
            guard let use = s.values[key], let name = (use as? String) ?? ((use as? [String: Any])?["move"] as? String) else { return false }
            return try env.catalog.move(named: name)?.act == "draw"
        }
        /// A shape's `draw`s, one table or a list, and the draw an `enter` or `leave` move makes. Each trims the
        /// stroke, so a shape with no outline or no stroke is refused.
        func readDraws(_ s: Table, shape: Shape, kind: String, base: SceneFile.Address?, traced: Bool = false) throws -> [Draw] {
            // Each entry with the key it is under, its address, and the move it is from.
            var entries: [(Table, String, SceneFile.Address?, MoveUse?)] = []
            let written: [(Any, Int?)]
            switch s.values["draw"] {
            case nil: written = []
            case let list as [Any]: written = list.enumerated().map { ($1, $0) }
            case let one?: written = [(one, nil)]
            }
            let worked = s.written["draw"]
            for (value, index) in written {
                guard let d = value as? [String: Any] else { throw LivenError("\(s.here("draw")) must be a table or a list of them") }
                let address = base.map { SceneFile.Address($0.steps + [.key("draw")] + (index.map { [.index($0)] } ?? [])) }
                // What was written where a formula gave a value, so a refusal can quote it.
                let w: [String: Any]?
                if let index { w = (worked as? [Any]).flatMap { index < $0.count ? $0[index] as? [String: Any] : nil } } else { w = worked as? [String: Any] }
                entries.append((Table(d, path: (s.path.isEmpty ? "draw" : "\(s.path).draw") + (index.map { "[\($0)]" } ?? ""), written: w ?? [:]), "draw", address, nil))
            }
            for key in ["enter", "leave"] where try drawUse(s, key) {
                let (t, named) = try expand(s.values[key]!, key: key, index: nil, in: s, base: base)
                entries.append((try t.require("draw", try t.table("draw")), key, base.map { SceneFile.Address($0.steps + [.key(key)]) }, named))
            }
            guard let key = entries.first?.1 else { return [] }
            guard let outlined = shape as? Outlined else {
                throw LivenError("\(s.here(key)): a `\(kind)` has no outline to draw; a shape with an outline has one (`liven shapes`)")
            }
            // Text needs no stroke to be drawn: a `draw` writes its letters on and fills each as it is finished.
            // Nor does a shape a `trace` names: its draw times what is shown under its line, stroke or none.
            guard outlined.paint.stroke != nil || shape is Word || traced else {
                throw LivenError("\(s.here(key)) draws the stroke, and this `\(kind)` has none: give it `stroke`, or `fill = false` for its outline in `ink`")
            }
            let draws = try entries.map { c, _, address, named in
                try c.only(["at", "stagger", "dur", "from", "to", "ease", "pen"])
                var hand = false
                if let pen = try c.string("pen") {
                    guard shape is Word else {
                        throw LivenError("\(c.here("pen")): a `\(kind)` has no letters to write by hand; `pen = \"hand\"` is for a `text`")
                    }
                    guard pen == "hand" else { throw LivenError("\(c.here("pen")) is `hand`: the letters written as a hand would") }
                    hand = true
                }
                let dur = try c.number("dur", or: motion.move)
                guard dur > 0 else { throw LivenError("\(c.here("dur")) is more than 0: its seconds") }
                let from = try c.number("from", or: 0), to = try c.number("to", or: 1)
                for (k, v) in [("from", from), ("to", to)] where !(0...1).contains(v) {
                    throw LivenError("\(c.here(k)) is a share of the outline's length, from 0 at its start to 1 at its end")
                }
                guard from != to else { throw LivenError("`\(c.path)`: `from` and `to` are the same, so the draw changes nothing") }
                return Draw(at: try c.require("at", try time(c, "at")), stagger: try c.number("stagger", or: 0), dur: dur, from: from, to: to,
                            ease: try ease(c), hand: hand, address: address, named: named)
            }
            if draws.contains(where: \.hand), !draws.allSatisfy(\.hand) {
                throw LivenError("\(s.here(key)): a text is written by hand in every `draw` or in none; give each `pen = \"hand\"`, or none")
            }
            return draws
        }
        func readExit(_ s: Table, group: Bool, base: SceneFile.Address?) throws -> Exit? {
            var s = s
            var named: MoveUse?
            if let use = s.values["leave"] {
                if s.has("exit") { throw LivenError("\(s.here("leave")) and \(s.here("exit")) are both here: a thing leaves one way") }
                (s, named) = try expand(use, key: "leave", index: nil, in: s, base: base)
            }
            guard let e = try s.table("exit") else { return nil }
            try e.only(["at", "dur", "by", "fade", "ease", "scale", "spin", "arc", "hinge", "parts"])
            let scale = try Scene.scale(e, group: group)
            return Exit(at: try e.require("at", try time(e, "at")), dur: try e.number("dur", or: motion.flight), by: try e.numbers("by", count: [2]) ?? [0, 0], fade: try e.bool("fade", or: true), ease: try ease(e), scale: scale.one ?? 1, spin: try e.number("spin", or: 0), named: named, stretch: scale.two, arc: try e.number("arc", or: 0), hinge: try Scene.hinge(e), parts: try Scene.beat(e))
        }
        func readBlink(_ s: Table) throws -> Blink? {
            guard let b = try s.table("blink") else { return nil }
            try b.only(["at", "on", "off", "count", "stay"])
            let on = try b.number("on", or: 0.5), off = try b.number("off", or: 0.4), count = try b.number("count", or: 3)
            guard on > 0 else { throw LivenError("\(b.here("on")) is more than 0: the seconds it is lit in each blink") }
            guard off > 0 else { throw LivenError("\(b.here("off")) is more than 0: the seconds it is dark in each blink") }
            guard count >= 1, count == count.rounded(), count <= 10_000 else { throw LivenError("\(b.here("count")) is a whole number, at least 1: how many times it goes dark") }
            return Blink(at: try b.require("at", try time(b, "at")), on: on, off: off, count: Int(count), stay: try b.bool("stay", or: true))
        }
        func readType(_ s: Table, characters: Int?) throws -> TypeOn? {
            guard let y = try s.table("type") else { return nil }
            guard let n = characters else { throw LivenError("\(s.here("type")): only a `text` shape can `type`") }
            try y.only(["at", "cps", "dur"])
            if y.has("cps"), y.has("dur") { throw LivenError("\(y.path) takes one of `cps`, `dur`, not both") }
            let at = try y.require("at", try time(y, "at"))
            if let dur = try y.number("dur") {
                guard dur > 0 else { throw LivenError("\(y.here("dur")) is more than 0: the seconds the whole line takes") }
                return TypeOn(at: at, cps: Double(n) / dur)
            }
            let cps = try y.number("cps", or: 20)
            guard cps > 0 else { throw LivenError("\(y.here("cps")) is more than 0: characters a second") }
            return TypeOn(at: at, cps: cps)
        }

        // Reading takes two passes, because an anchor may name a shape further down the file: first where each
        // group and shape stands at rest, then the anchors, and only then the acts, which start from settled places.
        struct On { var id: String, part: String, key: String }
        /// The uses whose members are sets, by the use's name: a `"<sprite>.<mark>"` names one of them.
        var setSprites = Set<String>()
        struct Rest {
            var table: Table
            /// How an error names it: `group.phone`, `shape[3]`.
            var label: String
            /// The shape's kind; empty for a group.
            var kind: String
            var shape: Shape?
            var x: Double, y: Double, w: Double, h: Double, tilt: Double
            var parent: Int?
            var on: On?
            var fit: Double?
            var address: SceneFile.Address?
            var skewX = 0.0, skewY = 0.0
            var pivot: Pivot? = nil
            /// Which copy it is of its own `each`.
            var copy: SceneLayout.Copy? = nil
            /// The light it stands under, its shot's or the movie's; nil on a panel.
            var light: SceneLight? = nil
            /// How far it stands, toward that light's sky.
            var pull: Pull? = nil
        }
        /// `on = "<id>"` or `"<id>.<part>"`: an id has no dot, so the last dot starts the part, and no dot is the box.
        func readOn(_ s: Table) throws -> On? {
            guard let v = try s.string("on") else { return nil }
            // A set's mark is placed before anything else, the set at rest: in a shot, where everything is in the
            // shot's group, it is the one `on` a thing may say.
            if let dot = v.lastIndex(of: "."), setSprites.contains(String(v[..<dot])) {
                if s.has("corner") { throw LivenError("\(s.here("on")) beside `corner`: with `on`, `at` is an offset from the mark") }
                if let up = try s.string("in"), env.shots?.shotIndex(ofGroup: up) == nil {
                    throw LivenError("\(s.here("on")) beside `in`: `on` places what is in no group; inside a group, `at` is in the group's space")
                }
                return On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: s.here("on"))
            }
            if let up = try s.string("in"), env.shots?.shotIndex(ofGroup: up) != nil {
                throw LivenError("\(s.here("on")) stands a thing on an anchor, but a shot's things are in the shot: place it with `at` in the shot's own space")
            }
            if s.has("in") { throw LivenError("\(s.here("on")) beside `in`: `on` places what is in no group; inside a group, `at` is in the group's space") }
            if s.has("corner") { throw LivenError("\(s.here("on")) beside `corner`: with `on`, `at` is an offset from the part's center") }
            guard let dot = v.lastIndex(of: ".") else { return On(id: v, part: "box", key: s.here("on")) }
            return On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: s.here("on"))
        }

        // The movie's own expressions, each a face table its sprites name as they name their set's.
        var movieExpressions: [String: Table] = [:]
        if let named = try t.table("expression") {
            for name in named.values.keys.sorted() {
                if name == FaceSet.rest { throw LivenError("\(named.here(name)): a movie may not define `rest`, each person's own resting face") }
                try FaceSet.checkName(name, at: named.here(name), what: "expression")
                movieExpressions[name] = try named.require(name, try named.table(name))
            }
        }
        env.expressions = movieExpressions

        // A cast member's use becomes a group and the cast member's shapes, where the use stood.
        // A file read through Bingo's pass has its `each` copied out there: what it gives is what is read.
        let written = try read.map { $0.shapes } ?? Templates.castings(t.tables("shape").enumerated().map { env.shots?.trued(shape: $1, at: $0) ?? $1 }, templates: templates)
        let ownGroups = try read.map { $0.groups.mapValues(\.values) } ?? (t.table("group")?.values.compactMapValues { $0 as? [String: Any] } ?? [:])
        // The params each use's gos ease, read raw before the uses are expanded, so a param a go eases moves.
        var goParams: [String: [CastMembers.GoParams]] = [:]
        for g in try t.tables("go") {
            guard let use = g.values["use"] as? String else { continue }
            // A table under a key names a held use of the use, and holds the params the go eases of it.
            let table = g.values["params"] as? [String: Any] ?? [:]
            let eased = table.keys.filter { !(table[$0] is [String: Any]) }.sorted()
            let held = table.compactMapValues { ($0 as? [String: Any])?.keys.sorted() }
            goParams[use, default: []].append(CastMembers.GoParams(path: g.path, params: eased, to: g.values["to"] as? String, held: held))
        }
        // A cast member drawn alone in a pose is gone to it by its one use, `<member>#1`, so the params the pose sets move.
        if let picture, env.alone != nil, picture != "rest",
           let member = written.lazy.compactMap({ $0.values["cast-member"] as? String }).first {
            goParams["\(member)#1", default: []].append(CastMembers.GoParams(path: "go", params: [], to: picture))
        }
        var expanded = try CastMembers.expand(written, copies: read?.copies ?? [], groups: ownGroups, env: env, beats: beats, diagrams: try t.tables("diagram").enumerated().map { env.shots?.trued(diagram: $1, at: $0) ?? $1 },
                                              goParams: goParams, jaunt: writtenJaunt)
        // What a `hide` formula left out goes with everything in it: a movie's thing in a part or a slot of a use
        // that is left out, and every group and shape whose `in` reaches one.
        var out = (read?.leftOut ?? [:]).merging(expanded.leftOut) { first, _ in first }
        if !out.isEmpty {
            // A movie read without the Bingo pass has its groups as written: they may stand in a left-out part too.
            let movieGroups: [String: [String: Any]] = read.map { $0.groups.mapValues(\.values) } ?? ownGroups
            var within: [String: String] = [:]
            for (name, g) in expanded.groups { if let up = g.values["in"] as? String { within[name] = up } }
            for (name, g) in movieGroups { if let up = g["in"] as? String { within[name] = up } }
            var reached: [String: String?] = [:]
            func why(_ name: String) -> String? {
                if let known = reached[name] { return known }
                reached[name] = .some(nil)
                let found = out[name] ?? within[name].flatMap(why)
                reached[name] = .some(found)
                return found
            }
            for name in Array(expanded.groups.keys) + Array(movieGroups.keys) where out[name] == nil {
                if let w = within[name].flatMap(why) { out[name] = w }
            }
            for name in out.keys { expanded.groups[name] = nil; expanded.liveParams[name] = nil }
            // A use swept with what it stood in has no face, head or poses.
            expanded.faces.removeAll { out[$0.use] != nil }
            expanded.heads.removeAll { out[$0.use] != nil }
            expanded.poses.removeAll { out[$0.use] != nil }
            var keep: [Int] = []
            for (n, s) in expanded.shapes.enumerated() {
                if let up = s.values["in"] as? String, let w = why(up) {
                    if let id = s.values["id"] as? String { out[id] = w }
                    continue
                }
                keep.append(n)
            }
            if keep.count < expanded.shapes.count {
                let to = Dictionary(uniqueKeysWithValues: keep.enumerated().map { ($1, $0) })
                expanded.shapes = keep.map { expanded.shapes[$0] }
                expanded.indices = keep.map { expanded.indices[$0] }
                expanded.copies = keep.map { expanded.copies[$0] }
                expanded.forms = keep.map { expanded.forms[$0] }
                expanded.takenShapes = Set(expanded.takenShapes.compactMap { to[$0] })
                expanded.diagramShapes = Set(expanded.diagramShapes.compactMap { to[$0] })
                expanded.heldShapes = Set(expanded.heldShapes.compactMap { to[$0] })
            }
        }
        // A `z` puts a shape, a use, a part or a group in its place among the things beside it (`DrawOrder`).
        try CastMembers.sortByZ(&expanded, groups: ownGroups, templates: templates)
        LoadPhases.current?.mark("expand")
        leftOut = out
        setSprites = Set(expanded.sets.keys).subtracting(out.keys)
        expandedFaces = expanded.faces
        let leftOutGroups = Set(out.keys)
        /// What a refusal of an unknown name adds where a `hide` formula left the thing out.
        func leftOutNote(_ name: String) -> String {
            out[name].map { " (`\(name)` is left out by its `hide` formula, `\($0)`)" } ?? ""
        }

        // The groups, in name order (those written under `[group]` and those the cast members' uses made), and then
        // which is in which.
        var groupRest: [Rest] = []
        var groupNames: [String] = []
        var groupCastMembers: [String?] = []
        var groupRigs: [CastMembers.Rig?] = []
        var groupLines: [CastMemberFile.Lines?] = []
        do {
            var tables = expanded.groups
            if let read {
                for name in read.groups.keys {
                    if leftOutGroups.contains(name) { continue }
                    let g = read.groups[name]!
                    let writtenName = read.groupWritten[name] ?? name
                    if writtenName.contains(".") { throw LivenError("`group.\"\(writtenName)\"`: a group's name cannot have a dot, which `on` reads as the start of a part") }
                    if g.has("pivot") { throw LivenError("\(g.here("pivot")): a group turns about its origin; `pivot` is for a shape") }
                    try Scene.refuseGroupGlow(g); try g.only(Scene.groupKeys)
                    if let use = tables[name] { throw LivenError("\(use.here("id")): `\(name)` is already a group's name or another shape's `id`") }
                    tables[name] = g
                }
            } else if let table = try t.table("group") {
                for name in table.values.keys {
                    if leftOutGroups.contains(name) { continue }
                    let written = try table.require(name, try table.table(name))
                    // A group a movie's shot lifted is read, and refused, at its place in the file.
                    let g = env.shots?.path(ofGroup: name).map { Table(written.values, path: $0, written: written.written) } ?? written
                    if name.contains(".") { throw LivenError("`group.\"\(name)\"`: a group's name cannot have a dot, which `on` reads as the start of a part") }
                    if g.has("pivot") { throw LivenError("\(g.here("pivot")): a group turns about its origin; `pivot` is for a shape") }
                    try Scene.refuseGroupGlow(g); try g.only(Scene.groupKeys)
                    if let use = tables[name] { throw LivenError("\(use.here("id")): `\(name)` is already a group's name or another shape's `id`") }
                    tables[name] = g
                }
            }
            for name in tables.keys.sorted() {
                let g = tables[name]!
                if g.has("pivot") { throw LivenError("\(g.here("pivot")): a group turns about its origin; `pivot` is for a shape") }
                let on = try readOn(g)
                let fit = try g.number("fit")
                if let fit {
                    if on == nil { throw LivenError("\(g.here("fit")) needs `on`: it is the width the group's children were written for, of the part the group is placed on") }
                    if g.has("scale") { throw LivenError("\(g.here("fit")) beside `scale`: `fit` sets the group's scale") }
                    if fit <= 0 { throw LivenError("\(g.here("fit")) must be more than 0") }
                }
                // A use on a route stands where its travel puts it, and writes no `at`.
                let at = on == nil && !g.has("route") ? try g.require("at", try g.numbers("at", count: [2])) : try g.numbers("at", count: [2]) ?? [0, 0]
                // One number is the group's scale; two scale each axis alone, a negative one flipping it.
                let scale = try Scene.scale(g, group: true)
                let skew = try Scene.skew(g) ?? [0, 0]
                // A copy of a group has the address of the group the file writes.
                let writtenName = read?.groupWritten[name] ?? name
                // A cast member drawn alone is the file on show: the use that places it is written nowhere.
                // A part of a cast member is the cast member file's: written nowhere in the scene, and drawn alone, its own table.
                let rig = expanded.rigs[name]
                let address: SceneFile.Address?
                if expanded.diagramGroups[name] != nil {
                    // A diagram is its entry, and edited there; what its form lays out is written nowhere.
                    address = env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                } else if expanded.diagramParts.contains(name) {
                    address = nil
                } else if expanded.takes[name] != nil {
                    // A take is its entry, and edited there; what it takes is the referred file's.
                    address = env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                } else if expanded.taken.contains(name) {
                    address = nil
                } else if expanded.heldGroups.contains(name) {
                    // A held use is its entry in its holder's file, which only the holder drawn alone edits.
                    address = env.alone == nil ? nil : expanded.heldEntries[name]
                } else if let rig {
                    address = env.alone == nil || expanded.heldGroups.contains(rig.use) ? nil : SceneFile.Address([.key("group"), .key(rig.name)])
                } else {
                    let lifted = try env.shots?.path(ofGroup: writtenName).map { try SceneFile.Address(parsing: $0) }
                    address = expanded.castMembers[name] == nil ? lifted ?? SceneFile.Address([.key("group"), .key(writtenName)]) : env.alone != nil ? nil : try SceneFile.Address(parsing: g.path)
                }
                let fromTake = expanded.takes[name] != nil || expanded.taken.contains(name) || expanded.diagramGroups[name] != nil || expanded.diagramParts.contains(name)
                let label = expanded.castMembers[name] == nil && rig == nil && !fromTake ? env.shots?.path(ofGroup: writtenName) ?? "group.\(writtenName)" : g.path
                groupRest.append(Rest(table: g, label: label, kind: "", shape: nil, x: at[0], y: at[1], w: scale.two?[0] ?? scale.one ?? 1, h: scale.two?[1] ?? scale.one ?? 1, tilt: try g.number("tilt", or: 0), parent: nil, on: on, fit: fit, address: address, skewX: skew[0], skewY: skew[1], copy: read?.groupCopies[name] ?? expanded.groupCopies[name]))
                groupNames.append(name)
                groupCastMembers.append(expanded.castMembers[name])
                groupRigs.append(rig)
                groupLines.append(expanded.lines[name])
            }
        }
        /// Whether the shape `n` is the cast member file's: one of a use's shapes, or its label. A scene's own shape is the
        /// scene's wherever it is held, in a part or in a slot of a use.
        func ofCastMember(_ n: Int, parent: Int?) -> Bool {
            expanded.indices[n] != nil || CastMembers.isFaceShape(expanded.shapes[n]) || parent.flatMap({ groupCastMembers[$0] }) != nil
                || parent.map { expanded.takes[groupNames[$0]] != nil || expanded.taken.contains(groupNames[$0]) } == true
        }
        // Each group's place in the list by its name, the first of a name: a shape names its group once, and a movie
        // of many shapes in many groups would otherwise search the list for each.
        let groupIndex = Dictionary(groupNames.enumerated().map { ($0.element, $0.offset) }, uniquingKeysWith: { first, _ in first })
        func group(_ table: Table) throws -> Int? {
            guard let name = try table.string("in") else { return nil }
            guard let i = groupIndex[name] else {
                throw LivenError("\(table.here("in")) names the group `\(name)`, which `[group]` does not have (it has: \(groupNames.joined(separator: ", ")))")
            }
            return i
        }
        for i in groupRest.indices { groupRest[i].parent = try group(groupRest[i].table) }
        for i in groupRest.indices {
            var chain = [i]
            while let up = groupRest[chain.last!].parent {
                chain.append(up)
                if up == i { throw LivenError("`group.\(groupNames[i])` is inside itself (\(chain.map { groupNames[$0] }.joined(separator: " → ")))") }
                if chain.count > groupRest.count { break }      // a circle further up, reported under its own name
            }
        }

        // A set's marks and views: each a point of its member's space, y up and z toward the viewer, carried into
        // the world through its sprite as it rests, by the groups' tables alone, so it is settled before any shape
        // is made. A thing on a mark takes its `at` and `depth` from it in the space of the group it is in; a
        // camera's view gives it where it stands and what it looks at.
        func placement(_ i: Int) -> CGAffineTransform {
            let g = groupRest[i]
            return Scene.placement(Pose(x: g.x, y: g.y, w: g.w, h: g.h, tilt: g.tilt, skewX: g.skewX, skewY: g.skewY), group: true)
        }
        func scale(_ m: CGAffineTransform) -> Double { abs(Double(m.a * m.d - m.b * m.c)).squareRoot() }
        var markDone = Set<Int>(), markBusy = Set<Int>()
        /// Group `i`'s space into the frame, each group at and above it at rest, its mark settled.
        func chain(_ i: Int?) throws -> CGAffineTransform {
            var m = CGAffineTransform.identity, up = i, steps = 0
            while let g = up, steps <= groupRest.count {
                try settleMark(g)
                m = m.concatenating(placement(g))
                up = groupRest[g].parent
                steps += 1
            }
            return m
        }
        /// How deep group `i`'s space lies in the world, away from the viewer, its own `depth` and those above it,
        /// each times the scale of the groups above it.
        func depthOf(_ i: Int?) throws -> Double {
            guard let g = i else { return 0 }
            let above = groupRest[g].parent
            return try depthOf(above) + (try groupRest[g].table.number("depth") ?? 0) * scale(try chain(above))
        }
        /// Refuses a set read from a group placed `on` a shape's part, whose place is known only once the shapes are.
        func atRest(_ i: Int?, _ key: String, _ what: String) throws {
            var up = i, steps = 0
            while let g = up, steps <= groupRest.count {
                if let on = groupRest[g].on, !setSprites.contains(on.id) {
                    throw LivenError("\(key) \(what), but `\(groupRest[g].label)` stands `on` a shape's part, whose place is known only after: place it by `at`")
                }
                up = groupRest[g].parent
                steps += 1
            }
        }
        /// A point of the set `sprite`'s member in the frame, and how deep it lies.
        func world(_ p: SIMD3<Double>, of g: Int) throws -> (x: Double, y: Double, depth: Double) {
            let m = try chain(g)
            let q = CGPoint(x: p.x, y: -p.y).applying(m)
            return (Double(q.x), Double(q.y), try depthOf(g) - p.z * scale(m))
        }
        /// The set use `name`'s group and set, or the refusal of a name that is none.
        func setUse(_ name: String, _ key: String) throws -> (group: Int, set: SetFile) {
            guard setSprites.contains(name), let g = groupIndex[name], let set = expanded.sets[name] else {
                throw LivenError("\(key) names `\(name)`, which is no sprite whose member is a set" + leftOutNote(name))
            }
            return (g, set)
        }
        /// Where the mark `on` names stands, in the frame, and how deep.
        func mark(_ on: On) throws -> (x: Double, y: Double, depth: Double) {
            let (g, set) = try setUse(on.id, on.key)
            guard let p = set.marks[on.part] else {
                throw LivenError("\(on.key) names the mark `\(on.part)`, which `\(on.id)` does not have" + (set.marks.isEmpty ? ": its member has no `[mark]`" : " (it has: \(set.marks.keys.sorted().joined(separator: ", ")))"))
            }
            try atRest(g, on.key, "names a mark of `\(on.id)`")
            return try world(p, of: g)
        }
        /// A place in the frame at a depth, in the space of group `parent`.
        func into(_ parent: Int?, _ w: (x: Double, y: Double, depth: Double), _ key: String) throws -> (x: Double, y: Double, depth: Double) {
            try atRest(parent, key, "places a thing on a mark")
            let m = try chain(parent)
            let s = scale(m)
            guard s > 0 else { throw LivenError("\(key) places a thing on a mark inside a group of no size") }
            let q = CGPoint(x: w.x, y: w.y).applying(m.inverted())
            return (Double(q.x), Double(q.y), (w.depth - (try depthOf(parent))) / s)
        }
        /// `t` with each move that stands `on` a mark arriving there: its `to` and `depth`, an offset where written.
        func marksInMoves(_ t: Table, parent: Int?) throws -> Table {
            func one(_ m: [String: Any], _ path: String) throws -> [String: Any] {
                guard let v = m["on"] as? String, let dot = v.lastIndex(of: "."), setSprites.contains(String(v[..<dot])) else { return m }
                let mt = Table(m, path: path)
                let on = On(id: String(v[..<dot]), part: String(v[v.index(after: dot)...]), key: mt.here("on"))
                let placed = try into(parent, try mark(on), on.key)
                let off = try mt.numbers("to", count: [2]) ?? [0, 0]
                var out = m
                out["on"] = nil
                out["to"] = [placed.x + off[0], placed.y + off[1]]
                out["depth"] = placed.depth + (try mt.number("depth") ?? 0)
                return out
            }
            var values = t.values
            if let m = values["move"] as? [String: Any] {
                values["move"] = try one(m, t.path.isEmpty ? "move" : "\(t.path).move")
            } else if let list = values["move"] as? [Any] {
                values["move"] = try list.enumerated().map { k, e -> Any in
                    guard let m = e as? [String: Any] else { return e }
                    return try one(m, "\(t.path.isEmpty ? "move" : "\(t.path).move")[\(k)]")
                }
            } else {
                return t
            }
            return Table(values, path: t.path, written: t.written)
        }
        func settleMark(_ i: Int) throws {
            if markDone.contains(i) { return }
            guard let on = groupRest[i].on, setSprites.contains(on.id) else { markDone.insert(i); return }
            if markBusy.contains(i) { throw LivenError("\(on.key): `\(groupRest[i].label)` stands on a mark of `\(on.id)`, which stands on it in turn") }
            markBusy.insert(i)
            if groupRest[i].fit != nil { throw LivenError("\(groupRest[i].table.here("fit")) beside a mark: a mark is a place, with no width to fit") }
            let placed = try into(groupRest[i].parent, try mark(on), on.key)
            groupRest[i].x += placed.x
            groupRest[i].y += placed.y
            let t = groupRest[i].table
            var values = t.values
            values["on"] = nil
            values["depth"] = placed.depth + (try t.number("depth") ?? 0)
            groupRest[i].table = Table(values, path: t.path, written: t.written)
            groupRest[i].on = nil
            markBusy.remove(i)
            markDone.insert(i)
        }
        if !setSprites.isEmpty {
            for i in groupRest.indices {
                try settleMark(i)
                groupRest[i].table = try marksInMoves(groupRest[i].table, parent: groupRest[i].parent)
            }
            for n in expanded.shapes.indices {
                let s = expanded.shapes[n]
                var values = s.values
                if let v = values["on"] as? String, let dot = v.lastIndex(of: "."), setSprites.contains(String(v[..<dot])) {
                    let on = try readOn(s)!
                    let parent = try group(s)
                    let placed = try into(parent, try mark(on), on.key)
                    let off = try s.numbers("at", count: [2]) ?? [0, 0]
                    values["on"] = nil
                    values["at"] = [placed.x + off[0], placed.y + off[1]]
                    values["depth"] = placed.depth + (try s.number("depth") ?? 0)
                }
                let placed = Table(values, path: s.path, written: s.written)
                expanded.shapes[n] = try marksInMoves(placed, parent: try group(placed))
            }
        }

        /// The view a camera names, `<sprite>.<view>`, in the world: a shot's own sprite first, by its name there.
        func view(_ written: String, _ key: String, shot k: Int?) throws -> (at: SIMD3<Double>, look: SIMD3<Double>, lens: Double?, roll: Double?, kind: SceneCamera.Kind?) {
            guard let dot = written.lastIndex(of: ".") else {
                throw LivenError("\(key) is \"\(written)\": a view is named by its sprite and its name, `<sprite>.<view>`")
            }
            let sprite = String(written[..<dot]), name = String(written[written.index(after: dot)...])
            let local = k.flatMap { env.shots?.shots[$0].name }.map { CastMembers.scoped(sprite, in: $0) }
            let (g, set) = try setUse(local.flatMap { setSprites.contains($0) ? $0 : nil } ?? sprite, key)
            guard let v = set.views[name], let at = v.camera.at, let look = v.camera.look else {
                throw LivenError("\(key) names the view `\(name)`, which `\(sprite)` does not have" + (set.views.isEmpty ? ": its member has no `[view]`" : " (it has: \(set.viewOrder.joined(separator: ", ")))"))
            }
            try atRest(g, key, "names a view of `\(sprite)`")
            func lifted(_ p: SIMD3<Double>) throws -> SIMD3<Double> {
                let q = try world(p, of: g)
                return SIMD3(q.x, env.height - q.y, -q.depth)
            }
            return (try lifted(at), try lifted(look), v.camera.lens, v.camera.roll, v.camera.kind)
        }
        func resolveViews(_ track: inout CameraTrack, shot k: Int?) throws {
            if let name = track.written.view {
                let v = try view(name, "`\(track.written.path).view`", shot: k)
                track.written.at = track.written.at ?? v.at
                track.written.look = track.written.look ?? v.look
                track.written.lens = track.written.lens ?? v.lens
                track.written.roll = track.written.roll ?? v.roll
                track.written.kind = track.written.kind ?? v.kind
            }
            for i in track.moves.indices {
                guard let name = track.moves[i].view else { continue }
                let path = track.written.listed ? "\(track.written.path).move[\(i)]" : "\(track.written.path).move"
                let v = try view(name, "`\(path).view`", shot: k)
                track.moves[i].to = track.moves[i].to ?? v.at
                track.moves[i].look = track.moves[i].look ?? v.look
                track.moves[i].lens = track.moves[i].lens ?? v.lens
                track.moves[i].roll = track.moves[i].roll ?? v.roll
            }
        }
        if let track = movieTrack {
            var resolved = track
            try resolveViews(&resolved, shot: nil)
            movieTrack = resolved
        }
        for k in shotTracks.keys.sorted() {
            var resolved = shotTracks[k]!
            try resolveViews(&resolved, shot: k)
            shotTracks[k] = resolved
        }
        // A go to a view is a move of the camera the frame at its time is seen by.
        var viewGoes = false
        for g in try t.tables("go") where g.has("view") {
            let name = try g.require("view", try g.string("view"))
            guard let at = try time(g, "at") else { throw LivenError("`\(g.path)` gives no `at`: a go says when it starts, seconds or a marker's name") }
            let dur = try g.number("dur", or: motion.move)
            guard dur >= 0, dur.isFinite else { throw LivenError("\(g.here("dur")) is 0 or more: its seconds") }
            let k = env.shots.map { $0.shot(at: at) }
            guard var track = k.map({ shotTracks[$0] }) ?? movieTrack else {
                throw LivenError("\(g.here("view")): a go to a view moves the camera, and " + (k.map { "the shot `\(env.shots!.shots[$0].name)`" } ?? "the movie") + " states no `[camera]` at \(at) s")
            }
            let v = try view(name, g.here("view"), shot: k)
            var move = CameraMove(at: at - track.start, dur: dur, ease: try ease(g))
            move.to = v.at
            move.look = v.look
            move.lens = v.lens
            move.roll = v.roll
            track.moves.append(move)
            if let k { shotTracks[k] = track } else { movieTrack = track }
            viewGoes = true
        }
        // A camera with a view, or gone to one, is a camera again where its moves end.
        func settled(_ track: inout CameraTrack) throws {
            track.moves = track.moves.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
            for local in [0.0] + track.moves.flatMap({ [$0.at, $0.at + $0.dur] }) {
                _ = try track.values(at: local, width: env.width, height: env.height, strict: true)
            }
        }
        if !setSprites.isEmpty || viewGoes {
            if var track = movieTrack { try settled(&track); movieTrack = track }
            for k in shotTracks.keys.sorted() { try settled(&shotTracks[k]!) }
        }
        cameraTrack = movieTrack
        shotCameraTracks = shotTracks

        // The shapes at rest. A group's name and a shape's `id` are one set of names.
        /// The movie's shot whose group is the outermost above `parent`, or is `parent` itself. Every group's
        /// parent is known by now, so a shape's shot, and its light, are known before it is made.
        func shot(under parent: Int?) -> Int? {
            guard let shots = env.shots, var outer = parent else { return nil }
            var seen = 0
            while let up = groupRest[outer].parent, seen <= groupRest.count { outer = up; seen += 1 }
            return shots.shotIndex(ofGroup: groupNames[outer])
        }
        // Each group's own `distance`, 0 to 1, where it gives one: a far thing is pulled toward its light's sky, so
        // it stands under a light.
        var distances: [Double?] = []
        for (i, r) in groupRest.enumerated() {
            guard let d = try r.table.number("distance") else { distances.append(nil); continue }
            guard (0...1).contains(d) else { throw LivenError("\(r.table.here("distance")) is \(d): a distance is 0, near, to 1, the sky itself") }
            guard env.light(ofShot: shot(under: i)) != nil else {
                throw LivenError("\(r.table.here("distance")): a far thing is pulled toward a scene's sky, and this one stands under none; give the movie, or its shot, a `[light]`")
            }
            distances.append(d)
        }
        // Haze: a set's `[haze]` gives each thing in its sprite's shot, or in a movie with no shots each thing, a
        // distance by how far it rests from the camera's resting eye, worked out once here from the tables. A
        // top-level thing and a thing that stands in depth take their own; a thing under a written `distance` keeps
        // it. A thing's share is what it lacks of the haze above it, so each is pulled by its own distance.
        var shapeHaze: [Int: Double] = [:]
        let hazers = expanded.sets.keys.filter { setSprites.contains($0) && expanded.sets[$0]!.haze != nil && groupIndex[$0] != nil }.sorted()
        if !hazers.isEmpty {
            var asking: [Int?: (name: String, set: SetFile, eye: SIMD3<Double>, scale: Double)] = [:]
            for name in hazers {
                let g = groupIndex[name]!
                let k = shot(under: g)
                let set = expanded.sets[name]!
                let place = k.map { "the shot `\(env.shots!.shots[$0].name)`" } ?? "the movie"
                if let other = asking[k] {
                    throw LivenError("`\(set.haze!.path)` of `\(name)` and that of `\(other.name)` both ask for haze in \(place): one set says how far things are, so leave one `[haze]` out")
                }
                guard env.light(ofShot: k) != nil else {
                    throw LivenError("`\(set.haze!.path)` of `\(name)` gives far things the sky's tone, and \(place) stands under no light: give the movie, or its shot, a `[light]`")
                }
                guard let track = k.map({ shotTracks[$0] }) ?? movieTrack else {
                    throw LivenError("`\(set.haze!.path)` of `\(name)` is measured from where the camera rests, and \(place) states no `[camera]`")
                }
                try atRest(g, "`\(set.haze!.path)`", "is measured through `\(name)`")
                asking[k] = (name, set, track.written.rest(width: env.width, height: env.height).at, scale(try chain(g)))
            }
            let written = distances.indices.map { i -> Bool in
                var up: Int? = i, steps = 0
                while let g = up, steps <= groupRest.count { if distances[g] != nil { return true }; up = groupRest[g].parent; steps += 1 }
                return false
            }
            /// Whether group `i` is a shot's own group.
            func isShot(_ i: Int) -> Bool { groupRest[i].parent == nil && env.shots?.shotIndex(ofGroup: groupNames[i]) != nil }
            /// Whether a thing in `parent` is top-level: in no group, or in its shot's group alone.
            func topLevel(_ parent: Int?) -> Bool { parent.map(isShot) ?? true }
            /// The haze of whatever is in `group`, all its distances together.
            func above(_ group: Int?) -> Double {
                var near = 1.0, g = group, seen = 0
                while let i = g, seen <= groupRest.count { near *= 1 - (distances[i] ?? 0); g = groupRest[i].parent; seen += 1 }
                return 1 - near
            }
            /// The share a thing at `w` takes under the haze asked in its shot, less what is above it.
            func share(_ w: (x: Double, y: Double, depth: Double), _ k: Int?, above h: Double) -> Double? {
                guard let ask = asking[k] else { return nil }
                let gap = SIMD3(w.x, env.height - w.y, -w.depth) - ask.eye, d = (gap * gap).sum().squareRoot()
                let mine = ask.set.hazeShare(at: d, scale: ask.scale)
                guard mine > h, h < 1 else { return nil }
                return 1 - (1 - mine) / (1 - h)
            }
            // The groups, each after the groups above it.
            let order = groupRest.indices.sorted { a, b in
                func depth(_ i: Int) -> Int { var n = 0, up = groupRest[i].parent; while let g = up, n <= groupRest.count { n += 1; up = groupRest[g].parent }; return n }
                return (depth(a), a) < (depth(b), b)
            }
            for i in order where !written[i] && !isShot(i) {
                let r = groupRest[i]
                let deep = try r.table.number("depth") ?? 0
                guard topLevel(r.parent) || deep != 0 || r.table.has("plane") else { continue }
                if (try? atRest(r.parent, "", "")) == nil { continue }
                let m = try chain(r.parent)
                let depth = try depthOf(r.parent) + deep * scale(m)
                var w: (x: Double, y: Double, depth: Double)
                if r.on != nil {
                    // Placed on a shape's part, whose place is known only after: measured on the camera's line of
                    // sight at its depth.
                    guard let ask = asking[shot(under: i)] else { continue }
                    w = (ask.eye.x, env.height - ask.eye.y, depth)
                } else {
                    let q = CGPoint(x: r.x, y: r.y).applying(m)
                    w = (Double(q.x), Double(q.y), depth)
                }
                if let own = share(w, shot(under: i), above: above(r.parent)) { distances[i] = own }
            }
            for n in expanded.shapes.indices {
                let s = expanded.shapes[n]
                guard case .success(let parent) = Result(catching: { try group(s) }), !(parent.map { written[$0] } ?? false) else { continue }
                let own = (try? s.number("depth")).flatMap { $0 } ?? 0
                guard topLevel(parent) || own != 0 || s.has("plane") else { continue }
                if (try? atRest(parent, "", "")) == nil { continue }
                guard let m = try? chain(parent), let base = try? depthOf(parent) else { continue }
                let depth = base + own * scale(m)
                var w: (x: Double, y: Double, depth: Double)
                if s.has("on") {
                    // Placed on a shape's part, whose place is known only after: measured on the camera's line of
                    // sight at its depth.
                    guard let ask = asking[shot(under: parent)] else { continue }
                    w = (ask.eye.x, env.height - ask.eye.y, depth)
                } else {
                    let at = (try? s.numbers("at", count: [2])).flatMap { $0 } ?? [0, 0]
                    let q = CGPoint(x: at[0], y: at[1]).applying(m)
                    w = (Double(q.x), Double(q.y), depth)
                }
                if let h = share(w, shot(under: parent), above: above(parent)) { shapeHaze[n] = h }
            }
        }
        /// The pull of whatever is in `group`: its distance and every distance above it together, as
        /// `1 − Π(1 − d)`, toward `light`'s sky, `own` a shape's haze among them; nil where it stands near.
        func pull(in group: Int?, light: SceneLight?, own: Double = 0) -> Pull? {
            guard let light else { return nil }
            var near = 1 - own, g = group, seen = 0
            while let i = g, seen <= groupRest.count { near *= 1 - (distances[i] ?? 0); g = groupRest[i].parent; seen += 1 }
            return near < 1 ? Pull(sky: light.sky, share: 1 - near) : nil
        }
        /// `body` read in the style `pull` gives, or the style as written where there is none.
        func reading<T>(_ pull: Pull?, _ body: () throws -> T) throws -> T {
            guard let pull else { return try body() }
            return try env.reading(in: env.style.pulled(toward: pull.sky, by: pull.share), body)
        }
        let hazeOf = shapeHaze
        var shapeRest: [Rest] = []
        var ids: [String: Int] = [:]
        var names = Set(groupNames)
        // The keys a shape of each kind takes, made once a kind before the shapes are built across the cores.
        let kindKeys = Dictionary(ShapeKinds.all.map { ($0.name, Set(Scene.shapeKeys + $0.keys + CastMembers.internalShapeKeys)) }, uniquingKeysWith: { a, _ in a })
        var shadeDepths: [Int: Double] = [:]
        /// A shape read from its entry and made, which writes nothing and so runs on any thread: what the serial
        /// pass below places, in entry order.
        struct Built {
            let s: Table
            let kind: ShapeKind
            let wobble: (name: String?, rank: Double?)?
            let parent: Int?
            let light: SceneLight?
            let shadeDepth: Double?
            let pulled: Pull?
            /// Nil for a shape made in the serial pass: see `build`.
            let shape: Shape?
        }
        func build(_ n: Int) throws -> Built {
            let raw = expanded.shapes[n]
            var s = raw
            if let like = try raw.string("like") {
                let base = try Templates.resolve(like, in: templates) { LivenError("\(raw.here("like")) names the template `\(like)`, which `[template]` does not have") }
                s = Table(deepMerge(base, raw.values), path: raw.path)
            }
            let kind = try ShapeKinds.kind(try s.require("kind", try s.string("kind")))
            if s.has("fit") { throw LivenError("\(s.here("fit")): only a group can `fit`; a shape has its `size`") }
            if s.has("clock") { throw LivenError("\(s.here("clock")): a shape takes no `clock`; put it in a group of one, which runs everything inside on the clock") }
            if s.has("scale") {
                throw LivenError("\(s.here("scale")): a shape is sized by its `size` and scaled by `frame.scale` or its group; a written `scale` is a mark's, flat art laid on a form by `over`")
            }
            try s.only(kindKeys[kind.name] ?? Set(Scene.shapeKeys + kind.keys + CastMembers.internalShapeKeys))
            let wobble = s.has("wobble-seed") || s.has("wobble-rank") ? (name: try s.string("wobble-seed"), rank: try s.number("wobble-rank")) : nil
            // Its group, and so its shot and its light, before it is made: what is made under a light reads it.
            let parent = try group(s)
            let light = env.light(ofShot: shot(under: parent))
            var shadeDepth: Double?
            // A mesh's tones past its shade, its pattern's tones and its shine, worked out in the style as written
            // under its light, as its shade is below, before the shade is filled in.
            if kind.name == "mesh" {
                let lit = light ?? SceneLight.panel(style: env.style)
                s = try MeshShape.ramps(s, amount: lit.amount, strength: lit.shine, style: env.style)
            }
            // A lit limb's shade side is its color's shade at the light's amount where it names none, worked out
            // here because a shape is made from its table alone. A mesh is always lit in two tones.
            if ["limb", "ball", "block"].contains(kind.name) && s.has("lit") || kind.name == "mesh", !s.has("shade"), s.values["fill"] as? Bool != false {
                let color = s.values["color"] == nil ? "blue" : s.values["color"] as? String
                if let color, env.style.gradients[color] == nil {
                    let amount = (light ?? SceneLight.panel(style: env.style)).amount
                    var values = s.values
                    values["shade"] = try Shade.of(color, depth: amount, style: env.style)
                    s = Table(values, path: s.path, written: s.written)
                    shadeDepth = amount
                }
            }
            // A cast shade is its receiver's color's shade at the light's amount where it gives no color of its own.
            if kind.name == "path", s.has("cast"), !s.has("color"), let onto = try s.string("onto") {
                guard let receiver = expanded.shapes.first(where: { $0.values["id"] as? String == onto }) else {
                    throw LivenError("\(s.here("onto")) names `\(onto)`, which no shape's `id` is")
                }
                var written = receiver.values
                if let like = try receiver.string("like"), let base = try? Templates.resolve(like, in: templates, missing: { LivenError("") }) {
                    written = deepMerge(base, receiver.values)
                }
                guard let color = written["color"] as? String, env.style.gradients[color] == nil else {
                    throw LivenError("\(s.here("onto")) names `\(onto)`, which is painted " + (written["color"] == nil ? "in no written `color`" : "in a gradient") + ": its cast shade takes its color from the receiver's flat `color`, or gives its own")
                }
                let amount = (light ?? SceneLight.panel(style: env.style)).amount
                var values = s.values
                values["color"] = try Shade.of(color, depth: amount, style: env.style)
                s = Table(values, path: s.path, written: s.written)
            }
            // A plane turned from its light takes its color's dimmer tone, half a tone at the light's amount, worked
            // out in the style as written before a pull.
            if let facing = try Scene.faces(s) {
                guard let color = s.values["color"] as? String, env.style.gradients[color] == nil else {
                    throw LivenError("\(s.here("faces")): a plane takes the lit or the dimmer tone of its own flat `color`, and this one is painted " + (s.values["color"] == nil ? "in no written `color`" : "in a gradient"))
                }
                let lit = light ?? SceneLight.panel(style: env.style)
                if (facing * lit.from).sum() < 0 {
                    var values = s.values
                    values["color"] = try Shade.of(color, depth: 0.5 * lit.amount, style: env.style)
                    s = Table(values, path: s.path, written: s.written)
                }
            }
            // A far shape is made in its pulled style, so every color it resolves, its defaults too, is pulled.
            let pulled = pull(in: parent, light: light, own: hazeOf[n] ?? 0)
            // That swaps the `Env`'s look, and a crop notes in the `Env` the cells the bindings lack, so those two
            // are made in the serial pass; every other kind reads the `Env` and writes nothing.
            let shape = pulled == nil && kind.name != "crop" ? try kind.make(s, env) : nil
            return Built(s: s, kind: kind, wobble: wobble, parent: parent, light: light, shadeDepth: shadeDepth, pulled: pulled, shape: shape)
        }
        // Every lazy of the `Env` a shape's make reads, made on this thread before the split.
        _ = env.fontCatalog
        let workers = Cores.workers
        let lofted = expanded.shapes.count < Scene.buildFloor
            && expanded.shapes.lazy.filter { ($0.values["kind"] as? String) == "mesh" }.prefix(Scene.meshBuildFloor).count >= Scene.meshBuildFloor
        let split = workers > 1 && (expanded.shapes.count >= Scene.buildFloor || lofted || Cores.ignoresFloors) ? workers : 1
        let built = Cores.each(expanded.shapes.count, workers: split) { n in Result { try build(n) } }
        // The serial pass, in entry order: a shape's build refusal is thrown at its own place, before its own checks
        // and after every earlier shape's, so the first refusal and the sources' order are one thread's.
        for (n, raw) in expanded.shapes.enumerated() {
            let b = try built[n].get()
            let s = b.s, kind = b.kind, parent = b.parent, light = b.light, pulled = b.pulled
            if let wobble = b.wobble { wobbleGiven[n] = wobble }
            if let depth = b.shadeDepth { shadeDepths[n] = depth }
            let shape = try b.shape ?? reading(pulled) { try kind.make(s, env) }
            if let picture = shape as? LivenKit.Picture { env.sources.append(picture.url) }
            let on = try readOn(s)
            if parent != nil, s.has("tuck") { throw LivenError("\(s.here("tuck")): a shape in a group cannot `tuck`: a tuck goes to a rect of the frame") }

            // The resting pose. A boolean path has none of its own: its place is its operands', worked out in each
            // frame, so it takes no key that places it and no act that moves it. It may be in a group, whose
            // fade, hide and clip reach it (`framePose`).
            var w: Double, h: Double
            let line = shape as? any TwoEnded
            if (shape as? PathShape)?.op != nil {
                for key in ["at", "corner", "size", "skew", "pivot", "on", "fly", "move", "tuck", "accent", "physics"] where s.has(key) {
                    throw LivenError("\(s.here(key)): a path built by `op` stands where its operands do, so it takes no `\(key)`; place and move them")
                }
                // Its `frame` may fade it and set its depth, which place nothing.
                if let framed = s.values["frame"] as? [String: Any], let key = framed.keys.sorted().first(where: { !["opacity", "z"].contains($0) }) {
                    throw LivenError("`\(s.path).frame.\(key)`: a path built by `op` stands where its operands do, so its `frame` takes `opacity` and `z` alone; place and move them")
                }
                w = 1; h = 1
            } else if shape is Form {
                // A form stands where its use's joints put it, worked out on the picture in each frame
                // (`Forms3.swift`): it takes nothing that places it in the frame.
                if shape is MeshShape { try Scene.checkMesh(s) } else if shape is ReliefShape { try Scene.checkRelief(s) } else { try Scene.checkForm(s, kind: kind.name) }
                w = 1; h = 1
            } else if shape is RouteShape {
                // A route is drawn nowhere, its points in the world or its member's space: nothing places it.
                for key in ["at", "corner", "size", "tilt", "skew", "pivot", "on", "fly", "move", "frame", "physics", "depth"] where s.has(key) {
                    throw LivenError("\(s.here(key)): a route is drawn nowhere and stands where its `through` points are, so it takes no `\(key)`")
                }
                w = 1; h = 1
            } else if let line {
                // A line and a limb are written by their ends: each stands at their middle, as long as they are
                // apart, as tall as its stroke or its width and turned their way.
                for key in ["at", "corner", "size", "tilt"] where s.has(key) {
                    throw LivenError("\(s.here(key)): a \(kind.name) is placed by `from` and `to`, so it takes no `\(key)`")
                }
                w = line.length; h = line.thickness
            } else if let one = Table.double(s.values["size"]) {
                w = one
                h = one * (shape.aspect ?? 1)
            } else {
                let wh = try s.require("size", try s.numbers("size", count: [2]))
                w = wh[0]; h = wh[1]
            }
            let tilt = try line?.angle ?? s.number("tilt", or: 0)
            let skew = try Scene.skew(s) ?? [0, 0]
            let pivot = try Scene.pivot(s)
            var x: Double, y: Double
            if (shape as? PathShape)?.op != nil || shape is Form || shape is RouteShape {
                x = 0; y = 0
            } else if let line {
                (x, y) = line.middle
            } else if let c = try s.numbers("corner", count: [2]) {
                x = c[0] + w / 2; y = c[1] + h / 2
                // `corner` is the box's top-left at rest; `at` is where its pivot then stands.
                if let pivot {
                    let (px, py) = pivot.resolve(w: w, h: h)
                    let q = CGPoint(x: px, y: py).applying(Scene.placement(Pose(x: 0, y: 0, w: w, h: h, tilt: tilt, skewX: skew[0], skewY: skew[1]), group: false))
                    x += Double(q.x); y += Double(q.y)
                }
            } else if on != nil {
                let c = try s.numbers("at", count: [2]) ?? [0, 0]
                x = c[0]; y = c[1]
            } else {
                let c = try s.require("at", try s.numbers("at", count: [2]))
                x = c[0]; y = c[1]
            }
            if let id = try s.string("id") {
                if id.contains(".") { throw LivenError("\(s.here("id")) cannot have a dot, which `on` reads as the start of a part") }
                if names.contains(id) { throw LivenError("\(s.here("id")): `\(id)` is already a group's name or another shape's `id`") }
                names.insert(id)
                ids[id] = n
            }
            // A cast member's shapes are the children of its use's group: the scene file writes the use, not them. Drawn
            // alone, the cast member file is the file, and each has its own entry's address there: in its form's table,
            // for a shape of one of the cast member's smaller forms.
            let address: SceneFile.Address?
            if expanded.diagramShapes.contains(n) {
                // A part a diagram's form laid out is written nowhere: its diagram's entry is.
                address = nil
            } else if !ofCastMember(n, parent: parent) {
                address = try SceneFile.Address(parsing: raw.path)
            } else {
                let form = expanded.forms[n].map { [SceneFile.Address.Step.key("form"), .key($0)] } ?? []
                address = env.alone == nil || expanded.takenShapes.contains(n) || expanded.heldShapes.contains(n) ? nil : expanded.indices[n].map { SceneFile.Address(form + [.key("shape"), .index($0)]) }
            }
            let label = expanded.diagramShapes.contains(n) ? raw.path : "shape[\(n)]"
            shapeRest.append(Rest(table: s, label: label, kind: kind.name, shape: shape, x: x, y: y, w: w, h: h, tilt: tilt, parent: parent, on: on, fit: nil, address: address, skewX: skew[0], skewY: skew[1], pivot: pivot, copy: expanded.copies[n], light: light, pull: pulled))
        }

        // The anchors: each resolved once, at rest, on first need, so a target may come later in the file and may
        // itself be placed on another. `busy` is what is being placed now, which is how a circle is seen.
        var settled: Set<String> = [], busy: Set<String> = []
        func turned(_ x: Double, _ y: Double, by tilt: Double) -> (Double, Double) {
            let r = tilt * .pi / 180
            return (x * cos(r) - y * sin(r), x * sin(r) + y * cos(r))
        }
        /// The center of a part of a shape as the shape stands at rest, in the frame, and the part's width there.
        func anchor(_ on: On) throws -> (x: Double, y: Double, width: Double) {
            guard let n = ids[on.id] else {
                throw LivenError("\(on.key) names `\(on.id)`, which no shape's `id` is (there are: \(ids.keys.sorted().joined(separator: ", ")))" + leftOutNote(on.id))
            }
            try settleShape(n)
            let target = shapeRest[n]
            var parts = target.shape?.parts(w: target.w, h: target.h) ?? [:]
            parts["box"] = CGRect(x: -target.w / 2, y: -target.h / 2, width: target.w, height: target.h)
            guard let part = parts[on.part] else {
                throw LivenError("\(on.key): a `\(target.kind)` has no part `\(on.part)` (it has: \(parts.keys.sorted().joined(separator: ", ")))")
            }
            var x = Double(part.midX), y = Double(part.midY), width = Double(part.width)
            // Off one scale and one turn at any step, through the whole placement of each, the target's pivot and
            // skew and each group's uneven scale or skew included; the part's width is what the matrix makes of it.
            var chain: [Int] = [], above = target.parent
            while let i = above, chain.count <= groupRest.count { chain.append(i); above = groupRest[i].parent }
            for i in chain { try settleGroup(i) }
            let similar = chain.allSatisfy { groupRest[$0].w == groupRest[$0].h && groupRest[$0].w >= 0 && groupRest[$0].skewX == 0 && groupRest[$0].skewY == 0 }
            if target.pivot != nil || target.skewX != 0 || target.skewY != 0 || !similar {
                let (px, py) = target.pivot?.resolve(w: target.w, h: target.h) ?? (0, 0)
                var m = Scene.placement(Pose(x: target.x, y: target.y, w: target.w, h: target.h, tilt: target.tilt, skewX: target.skewX, skewY: target.skewY, px: px, py: py), group: false)
                for i in chain {
                    let g = groupRest[i]
                    m = m.concatenating(Scene.placement(Pose(x: g.x, y: g.y, w: g.w, h: g.h, tilt: g.tilt, skewX: g.skewX, skewY: g.skewY), group: true))
                }
                let q = CGPoint(x: x, y: y).applying(m)
                return (Double(q.x), Double(q.y), width * hypot(Double(m.a), Double(m.b)))
            }
            if target.tilt != 0 { (x, y) = turned(x, y, by: target.tilt) }
            x = target.x + x
            y = target.y + y
            // Up through the groups the target is in, as each stands at rest: the mapping a child's pose takes.
            var up = target.parent
            while let i = up {
                try settleGroup(i)
                let g = groupRest[i]
                if g.tilt == 0 && g.w == 1 {
                    x = g.x + x
                    y = g.y + y
                } else if g.tilt == 0 {
                    x = g.x + g.w * x
                    y = g.y + g.w * y
                } else {
                    (x, y) = turned(x, y, by: g.tilt)
                    x = g.x + g.w * x
                    y = g.y + g.w * y
                }
                width *= g.w
                up = g.parent
            }
            return (x, y, width)
        }
        func settleGroup(_ i: Int) throws {
            let key = "group \(i)"
            if settled.contains(key) { return }
            if let on = groupRest[i].on {
                if busy.contains(key) { throw LivenError("`\(groupRest[i].label)` is placed on `\(on.id)`, which is inside it") }
                busy.insert(key)
                let a = try anchor(on)
                groupRest[i].x = a.x + groupRest[i].x
                groupRest[i].y = a.y + groupRest[i].y
                if let fit = groupRest[i].fit {
                    groupRest[i].w = a.width / fit
                    groupRest[i].h = a.width / fit
                }
                busy.remove(key)
            }
            settled.insert(key)
        }
        func settleShape(_ n: Int) throws {
            let key = "shape \(n)"
            if settled.contains(key) { return }
            if let on = shapeRest[n].on {
                if busy.contains(key) { throw LivenError("\(on.key): `\(on.id)` is itself placed on this shape") }
                busy.insert(key)
                let a = try anchor(on)
                shapeRest[n].x = a.x + shapeRest[n].x
                shapeRest[n].y = a.y + shapeRest[n].y
                busy.remove(key)
            }
            settled.insert(key)
        }
        for i in groupRest.indices { try settleGroup(i) }
        for n in shapeRest.indices { try settleShape(n) }

        /// The `path` or `text` shape an `along` names by its `id`, its outline measured about its center at its
        /// resting size; nil for a value that is no shape's `id`, which is then read as path data.
        func track(_ value: String, _ key: String) throws -> Along? {
            guard let n = ids[value] else {
                if out[value] != nil { throw LivenError("\(key) names `\(value)`, which no shape's `id` is" + leftOutNote(value)) }
                return nil
            }
            let r = shapeRest[n]
            if let word = r.shape as? Word {
                let measure = PathMeasure(word.outline(w: r.w, h: r.h))
                guard measure.length > 0 else { throw LivenError("\(key) names `\(value)`, whose outline has no length to travel") }
                return .shape(n, measure, key: key, name: value)
            }
            guard let path = r.shape as? PathShape else {
                throw LivenError("\(key) names `\(value)`, a `\(r.kind)`: a move travels along a `path` or a `text`")
            }
            if path.op != nil { throw LivenError("\(key) names `\(value)`, a path built by `op`: a move travels along a path written with `d`") }
            let measure = PathMeasure(path.outline(w: r.w, h: r.h))
            guard measure.length > 0 else { throw LivenError("\(key) names `\(value)`, whose outline has no length to travel") }
            return .shape(n, measure, key: key, name: value)
        }

        /// The shape a `clip` names by its `id`, which must have an outline and must not be the thing clipped.
        func clipShape(_ t: Table, own: Int?) throws -> Int? {
            guard let name = try t.string("clip") else { return nil }
            guard let n = ids[name] else {
                throw LivenError("\(t.here("clip")) names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
            }
            if n == own { throw LivenError("\(t.here("clip")) names this shape itself: a clip is another shape's outline") }
            guard shapeRest[n].shape is Outlined else {
                throw LivenError("\(t.here("clip")) names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline to clip to; a shape with an outline has one (`liven shapes`)")
            }
            return n
        }

        /// The shape a `floor` names by its `id`, with an outline and a flat written `color`, the color its
        /// contact shadow is filled in, that color's shade at the light's amount, and the color of a contact patch,
        /// a tone deeper. Refused where no light stands.
        func floorShape(_ t: Table, own: Int?, light: SceneLight?) throws -> (shape: Int, ink: String, patch: String)? {
            guard let name = try t.string("floor") else { return nil }
            guard let light else {
                throw LivenError("\(t.here("floor")): a contact shadow falls under a scene's light, and this thing stands under none; give the movie, or its shot, a `[light]`")
            }
            guard let n = ids[name] else {
                throw LivenError("\(t.here("floor")) names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
            }
            if n == own { throw LivenError("\(t.here("floor")) names this shape itself: a floor is the shape a thing stands on") }
            guard shapeRest[n].shape is Outlined else {
                throw LivenError("\(t.here("floor")) names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline to lay a shadow on")
            }
            guard let color = shapeRest[n].table.values["color"] as? String, env.style.gradients[color] == nil else {
                throw LivenError("\(t.here("floor")) names `\(name)`, which is painted " + (shapeRest[n].table.values["color"] == nil ? "in no written `color`" : "in a gradient") + ": a contact shadow is the floor's own flat color in shade")
            }
            let ink = try Shade.of(color, depth: light.amount, style: env.style)
            return (n, ink, try Shade.of(ink, depth: ContactShadow.patchDepth, style: env.style))
        }

        /// The shape a `trace` names by its `id`, checked as a `clip`'s is, and the width of the line it is traced
        /// with: `trace_width`, or the named shape's own stroke width.
        func traceShape(_ t: Table, own: Int?) throws -> (shape: Int, width: Double)? {
            guard let name = try t.string("trace") else {
                if t.values["trace_width"] != nil { throw LivenError("\(t.here("trace_width")) needs `trace`: the `id` of the shape whose line it is the width of") }
                return nil
            }
            guard let n = ids[name] else {
                throw LivenError("\(t.here("trace")) names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
            }
            if n == own { throw LivenError("\(t.here("trace")) names this shape itself: a trace is another shape's line") }
            guard let outlined = shapeRest[n].shape as? Outlined else {
                throw LivenError("\(t.here("trace")) names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline to trace; a shape with an outline has one (`liven shapes`)")
            }
            let width = try t.number("trace_width", or: outlined.paint.width)
            guard width > 0 else { throw LivenError("\(t.here("trace_width")) is more than 0: the line's width in pixels") }
            return (n, width)
        }

        /// The shapes some `trace` names, whose `draw` needs no stroke.
        var traced: Set<Int> = []
        for r in shapeRest + groupRest {
            if let name = try r.table.string("trace"), let n = ids[name] { traced.insert(n) }
        }

        /// The shapes a boolean path's `of` names, in order: each a shape with an outline, and not the path itself.
        /// A shell or a relief whose region is built from art names its art the same way.
        func operands(_ s: Table, _ shape: Shape, own: Int) throws -> [Int] {
            let path = shape as? PathShape
            let of = path?.op != nil ? path!.of : (shape as? MeshShape)?.shell?.of ?? (shape as? ReliefShape)?.of ?? []
            return try of.enumerated().map { i, name in
                // A cast shade's two operands are written as `cast` and `onto`, and named so.
                let key = path?.reach == nil ? "of[\(i)]" : (i == 0 ? "cast" : "onto")
                guard let n = ids[name] else {
                    throw LivenError("`\(s.path).\(key)` names `\(name)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(name))
                }
                if n == own { throw LivenError("`\(s.path).\(key)` names this \(path == nil ? "shell itself: its region is built from art laid on the mesh it lies on" : "path itself: a path is built from other shapes")") }
                guard shapeRest[n].shape is Outlined else {
                    throw LivenError("`\(s.path).\(key)` names `\(name)`, a `\(shapeRest[n].kind)`, which has no outline; a shape with an outline has one (`liven shapes`)")
                }
                return n
            }
        }

        // Each route in the world, by its name: a movie's points as written, carried by the movie's groups above it as
        // a frame point is (a shot's group at the frame's corner leaves them where they are), and a cast member's
        // carried through its use at rest as a set's marks are, written in its own space with y up about its middle;
        // its radius by the same scale.
        var routeWorlds: [String: Route] = [:]
        var routeShapeIndex: [String: Int] = [:]
        for (id, n) in ids {
            guard let rs = shapeRest[n].shape as? RouteShape else { continue }
            var points = rs.through, radius = rs.radius
            if let g = shapeRest[n].parent {
                let m = try chain(g), deep = try depthOf(g)
                let members = expanded.indices[n] != nil || groupCastMembers[g] != nil
                points = try points.map { p in
                    if members {
                        let q = try world(SIMD3(p.x, p.y, p.z), of: g)
                        return Point3(q.x, env.height - q.y, -q.depth)
                    }
                    let q = CGPoint(x: p.x, y: env.height - p.y).applying(m)
                    return Point3(Double(q.x), env.height - Double(q.y), p.z * scale(m) - deep)
                }
                radius *= scale(m)
            }
            if let route = Route(through: points, radius: radius) { routeWorlds[id] = route; routeShapeIndex[id] = n }
        }

        // Each group's own `jaunt`, and the jaunt a thing under `parent` takes where it sets none: the nearest
        // group's above it, else the movie's or its style's.
        let groupJaunts = try groupRest.map { try Jaunt.read($0.table) }
        func inheritedJaunt(_ parent: Int?) -> Double {
            var up = parent
            var seen: Set<Int> = []
            while let u = up, seen.insert(u).inserted {
                if let own = groupJaunts[u] { return own }
                up = groupRest[u].parent
            }
            return writtenJaunt ?? env.style.motion.jaunt
        }
        // Each group's own `material`, and the weight a thing under `parent` takes where it names none: the nearest
        // group's material's above it, else no material's. A `mass` the thing's own `physics` writes comes first, as
        // `material('weight')` reads it in a frame (`Scene.writtenNumber`), so `trip_time` gives one answer in both.
        let groupMaterials = try groupRest.map { try Scene.readMaterial($0.table, env.style) }
        func made(_ own: String?, under parent: Int?, in t: Table) -> Material {
            var name = own
            var up = parent
            var seen: Set<Int> = []
            while name == nil, let u = up, seen.insert(u).inserted {
                name = groupMaterials[u]
                up = groupRest[u].parent
            }
            var material = name.flatMap { env.style.material($0) } ?? Material.neutral
            if let mass = Table.double((t.values["physics"] as? [String: Any])?["mass"]), mass > 0 { material.weight = mass }
            return material
        }
        // The acts, from where each now stands.
        var groups: [Actor] = []
        var namingNotes: [String] = []
        /// A name of one or two characters, which nobody reading the timeline can follow.
        func short(_ name: String) -> Bool { name.count <= 2 }
        // A thing the file writes once is noted once, however many copies its `each`, or a group's, makes of it.
        var noted: Set<SceneFile.Address> = []
        func first(_ r: Rest) -> Bool { r.address.map { noted.insert($0).inserted } ?? true }
        for (i, r) in groupRest.enumerated() {
            timeShot = shot(under: i)
            for key in ["enter", "leave"] where try drawUse(r.table, key) {
                throw LivenError("\(r.table.here(key)): a group draws nothing, so it has no stroke to draw; give the move to a shape in it")
            }
            actJaunt = try Jaunt.read(r.table) ?? inheritedJaunt(r.parent)
            actMaterial = made(groupMaterials[i], under: r.parent, in: r.table)
            groups.append(Actor(
                name: groupNames[i], shape: nil, x: r.x, y: r.y, w: r.w, h: r.h, tilt: r.tilt, index: 0, shadow: false,
                enter: try readEnter(r.table, x: r.x, y: r.y, group: true, base: r.address), moves: try readMoves(r.table, x: r.x, y: r.y, aspect: nil, group: true, base: r.address, track: track), accents: try readAccents(r.table, group: true, base: r.address), tuck: nil, exit: try readExit(r.table, group: true, base: r.address), parent: r.parent, clip: try clipShape(r.table, own: nil), trace: try traceShape(r.table, own: nil), blink: try readBlink(r.table), castMember: groupCastMembers[i], address: r.address,
                hide: try r.table.bool("hide"), lock: try r.table.bool("lock"), wobble: try r.table.bool("wobble", or: true), opacity: try Scene.opacity(r.table) ?? 1, skewX: r.skewX, skewY: r.skewY, copy: r.copy, frame: try Scene.readFrame(r.table, group: true), physics: try Scene.readPhysics(r.table, copy: r.copy, time: time), echo: try Scene.readEcho(r.table), clock: try Clock.read(r.table, path: r.label, time: time)))
            groups[groups.count - 1].lines = groupLines[i]
            groups[groups.count - 1].material = try Scene.readMaterial(r.table, env.style)
            groups[groups.count - 1].jaunt = try Jaunt.read(r.table)
            groups[groups.count - 1].light = env.light(ofShot: timeShot)
            groups[groups.count - 1].pull = pull(in: i, light: groups[groups.count - 1].light)
            if let f = try floorShape(r.table, own: nil, light: groups[groups.count - 1].light) { groups[groups.count - 1].floor = f.shape; groups[groups.count - 1].contactInk = f.ink; groups[groups.count - 1].patchInk = f.patch }
            groups[groups.count - 1].rig = groupRigs[i]
            groups[groups.count - 1].z = try r.table.number("z")
            (groups[groups.count - 1].depth, groups[groups.count - 1].plane, groups[groups.count - 1].stand) = try Scene.readStanding(r.table)
            // A part or a use of a member in depth turns in depth; every other group is flat, and turns by `tilt`.
            let depthPart = groupRigs[i].map { !$0.isSlot && expanded.skeletons[$0.use] != nil } ?? false
            let depthUse = expanded.skeletons[groupNames[i]] != nil
            groups[groups.count - 1].depthPart = depthPart
            groups[groups.count - 1].inDepthUse = depthUse
            // A use of a member in depth may ride a route: it stands on the route at its `travel` and heads along it.
            let framedTravel = (r.table.values["frame"] as? [String: Any])?["travel"] != nil
            let movedTravel = try r.table.tables("move").contains { $0.has("travel") }
            if let name = try r.table.string("route") {
                guard depthUse else {
                    throw LivenError("\(r.table.here("route")): a use of a member in depth rides a route, one whose parts' joints are three numbers; this group is not one")
                }
                guard let route = routeWorlds[name] else {
                    let routeNames = routeWorlds.keys.sorted()
                    throw LivenError("\(r.table.here("route")) names `\(name)`, which is no route's `id`" + (routeNames.isEmpty ? ": a route is a shape of `kind = \"route\"`" : " (there are: \(routeNames.joined(separator: ", ")))"))
                }
                for k in ["at", "depth"] where r.table.has(k) {
                    throw LivenError("\(r.table.here(k)) beside `route`: a use on a route stands where its `travel` puts it")
                }
                let ahead = try r.table.number("ahead") ?? 0, travel = try r.table.number("travel") ?? 0
                guard ahead.isFinite, travel.isFinite else {
                    throw LivenError("\(r.table.here(ahead.isFinite ? "travel" : "ahead")) is a distance along the route, px")
                }
                groups[groups.count - 1].route = RouteRide(name: name, route: route, ahead: ahead)
                groups[groups.count - 1].travel = travel
            } else if let k = ["travel", "ahead"].first(where: { k in r.table.values[k].map { k != "travel" || Table.double($0) != nil } ?? false }) ?? (framedTravel ? "frame.travel" : movedTravel ? "move.travel" : nil) {
                throw LivenError("\(r.table.here(k)) is how a use rides a route: give it `route`, a route's `id`")
            }
            if let turn = try Scene.readTurn(r.table) { groups[groups.count - 1].turn = turn }
            if !depthPart, !depthUse {
                let framed = (r.table.values["frame"] as? [String: Any])?["turn"] != nil
                let moved = try r.table.tables("move").contains { $0.has("turn") }
                if r.table.has("turn") || framed || moved {
                    let key = r.table.has("turn") ? "turn" : framed ? "frame.turn" : "move.turn"
                    throw LivenError("\(r.table.here(key)) turns a part or a use of a member in depth, whose parts' joints are three numbers; this group is flat, and turns by `tilt`")
                }
            }
            // A part is the cast member file's to name.
            if groupRigs[i] != nil { continue }
            // A cast member's use with no `id` is named for its cast member and its count, `phone#1`; drawn alone it is written nowhere.
            guard r.address != nil else { continue }
            guard first(r) else { continue }
            let name = read?.groupWritten[groupNames[i]] ?? groupNames[i]
            if let castMember = groupCastMembers[i], name.hasPrefix(castMember + "#"), name.dropFirst(castMember.count + 1).allSatisfy(\.isNumber) {
                if Scene.acts(groups[i]) { namingNotes.append("\(r.label), a use of the cast member `\(castMember)` with acts, has no `id`") }
            } else if short(name) {
                namingNotes.append("`\(name)` (\(r.label)) is too short to say what it is")
            }
        }
        // An `appear` or an `exit` with `parts` on a sprite is its rig's: each part gets the act for itself, a beat
        // from the part it is in. A part made of something that gives lands past its size and comes back, by its own
        // material and `jaunt`, as a go with `settle` ends it.
        Scene.byParts(&groups, rigs: groupRigs) { j, base in
            let m = made(groupMaterials[j], under: groupRest[j].parent, in: groupRest[j].table)
            return Settle.curve(base: base, give: m.give, ring: m.ring, jaunt: groupJaunts[j] ?? inheritedJaunt(groupRest[j].parent))
        }
        var actors: [Actor] = []
        for (n, r) in shapeRest.enumerated() {
            let s = r.table
            guard let shape = r.shape else { continue }
            timeShot = shot(under: r.parent)
            actJaunt = try Jaunt.read(s) ?? inheritedJaunt(r.parent)
            actMaterial = made(try Scene.readMaterial(s, env.style), under: r.parent, in: s)
            let enter = try readEnter(s, x: r.x, y: r.y, group: false, base: r.address)
            if (shape as? PathShape)?.op != nil, case .fly = enter {
                throw LivenError("\(s.here("enter")): a path built by `op` stands where its operands do, so it does not fly in; `appear` fades it in")
            }
            let moves = try reading(r.pull) { try readMoves(s, x: r.x, y: r.y, aspect: shape.aspect, group: false, base: r.address, path: shape as? PathShape, shape: shape, kind: r.kind, track: track) }
            let accents = try reading(r.pull) { try readAccents(s, group: false, base: r.address, shape: shape, kind: r.kind) }
            var tuck: Tuck?
            if let k = try s.table("tuck") {
                try k.only(["cell", "at", "stagger", "dur", "fit", "light", "ease"])
                let fit = try k.string("fit") ?? (shape.aspect == nil ? "rect" : "width")
                guard ["rect", "width", "box"].contains(fit) else { throw LivenError("\(k.here("fit")) is one of rect, width, box") }
                guard let at = try time(k, "at") ?? beats["snap"] else { throw LivenError("\(k.path) needs `at`, or a beat named `snap`") }
                tuck = Tuck(
                    at: at, stagger: try k.number("stagger", or: 0), dur: try k.number("dur", or: motion.tuck),
                    cell: try env.rect(k.values["cell"], in: \.cells, what: "\(k.path): `cell`"), fit: fit, light: try k.bool("light"), ease: try ease(k))
            }

            let exit = try readExit(s, group: false, base: r.address)

            actors.append(Actor(
                name: "\(r.kind) \(n + 1)", shape: shape, x: r.x, y: r.y, w: r.w, h: r.h, tilt: r.tilt,
                index: try s.number("index", or: Double(n)), shadow: try s.bool("shadow", or: true),
                enter: enter, moves: moves, accents: accents, draws: try readDraws(s, shape: shape, kind: r.kind, base: r.address, traced: traced.contains(n)), tuck: tuck, exit: exit, parent: r.parent, clip: try clipShape(s, own: n), trace: try traceShape(s, own: n), operands: try operands(s, shape, own: n), blink: try readBlink(s), type: try readType(s, characters: shape.characters), address: r.address, kind: r.kind,
                hide: try s.bool("hide"), lock: try s.bool("lock"), wobble: try s.bool("wobble", or: true), opacity: try Scene.opacity(s) ?? 1, skewX: r.skewX, skewY: r.skewY, pivot: r.pivot, copy: r.copy, frame: try Scene.readFrame(s, group: false, kind: r.kind), physics: try Scene.readPhysics(s, copy: r.copy, time: time), echo: try Scene.readEcho(s)))
            try Scene.checkFramedText(actors[actors.count - 1], s)
            try Scene.checkFramedEnds(actors[actors.count - 1], s)
            try Scene.checkFramedThrough(actors[actors.count - 1], s)
            actors[actors.count - 1].ofCastMember = ofCastMember(n, parent: r.parent)
            actors[actors.count - 1].material = try Scene.readMaterial(s, env.style)
            actors[actors.count - 1].jaunt = try Jaunt.read(s)
            // Under a scene's light the style's shadow is off, a label's too: the light draws its own shadows.
            actors[actors.count - 1].light = r.light
            actors[actors.count - 1].pull = r.pull
            // A glow's color is read as the thing's own colors are, pulled toward the sky where it stands far.
            actors[actors.count - 1].glow = try reading(r.pull) { try Scene.readGlow(s, env.style) }
            try Scene.checkFramedGlow(actors[actors.count - 1], s)
            if r.light != nil { actors[actors.count - 1].shadow = false }
            actors[actors.count - 1].shadeDepth = shadeDepths[n]
            if let f = try floorShape(s, own: n, light: r.light) { actors[actors.count - 1].floor = f.shape; actors[actors.count - 1].contactInk = f.ink; actors[actors.count - 1].patchInk = f.patch }
            if let name = try s.string("lamp") {
                guard let light = r.light else {
                    throw LivenError("\(s.here("lamp")): a lamp is a scene's light's, and this plane stands under none; give the movie, or its shot, a `[light]` with a `[[light.lamp]]`")
                }
                guard let lamp = light.lamps.first(where: { $0.id == name }) else {
                    throw LivenError("\(s.here("lamp")) names `\(name)`, which no lamp of its light is" + (light.lamps.isEmpty ? " (it has none)" : " (it has: \(light.lamps.map(\.id).joined(separator: ", ")))"))
                }
                guard shape is Outlined else { throw LivenError("\(s.here("lamp")): a `\(r.kind)` has no outline for a lamp to tint") }
                actors[actors.count - 1].lamp = lamp
                if let glass = lamp.glass {
                    // A plane in a shot names its glass as the shot's things are named, `<shot>/<name>`, which a
                    // shot's own light writes as the bare name; the movie's names are tried after.
                    let shotName = timeShot.flatMap { env.shots?.shots[$0].name }
                    let names = (shotName.map { [CastMembers.scoped(glass, in: $0)] } ?? []) + [glass]
                    if let k = names.lazy.compactMap({ ids[$0] }).first { actors[actors.count - 1].glass = .shape(k) }
                    else if let k = names.lazy.compactMap({ groupNames.firstIndex(of: $0) }).first { actors[actors.count - 1].glass = .group(k) }
                    else { throw LivenError("the lamp `\(lamp.id)`'s `glass` names `\(glass)`, which no shape's `id` or group's name is" + leftOutNote(glass)) }
                }
            }
            actors[actors.count - 1].isLabel = s.has("label-of")
            actors[actors.count - 1].z = try s.number("z")
            (actors[actors.count - 1].depth, actors[actors.count - 1].plane, actors[actors.count - 1].stand) = try Scene.readStanding(s)
            actors[actors.count - 1].rank = expanded.ranks.isEmpty ? n : expanded.ranks[n]
            // A cast member's shapes are the cast member file's to name, and take no `id` in the scene.
            if r.address != nil, !actors[actors.count - 1].ofCastMember, first(r) {
                if let id = try s.string("id") {
                    if short(id) { namingNotes.append("`\(id)` (\(r.label)) is too short to say what it is") }
                } else if Scene.acts(actors[actors.count - 1]) {
                    namingNotes.append("\(r.label), a \(r.kind) with acts, has no `id`")
                }
            }
        }
        // One actor a shape, in order: the ranks copied across stand beside the shapes they were made for.
        assert(actors.count == expanded.shapes.count)
        // A scene with no shapes yet is its ground alone, which is where a new one in the app starts.
        // The states' gos become moves of the things they change, among each thing's own by start; only then is
        // each morph paired with the outline before it and each change of paint with the paint before it.
        func origin(_ r: Rest) throws -> (x: Double, y: Double) {
            guard r.on != nil else { return (0, 0) }
            let at = try r.table.numbers("at", count: [2]) ?? [0, 0]
            return (r.x - at[0], r.y - at[1])
        }
        // A state and a go are the scene's, on the scene's time.
        timeShot = nil
        // A go that settles reads what each part is made of and its jaunt, so both are resolved before the gos are read.
        Scene.resolveMaterials(groups: &groups, actors: &actors)
        Scene.resolveJaunts(groups: &groups, actors: &actors, movie: writtenJaunt ?? env.style.motion.jaunt)
        let style = env.style
        let reading = StateReading(time: time, ease: ease, paint: { try readPaint($0, shape: $1, kind: $2, accent: false) }, dur: motion.move,
                                   material: { style.material($0) })
        let states = try Scene.readStates(t, groups: &groups, actors: &actors, groupNames: groupNames, ids: ids,
                                          groupOrigins: try groupRest.map(origin), shapeOrigins: try shapeRest.map(origin), poses: expanded.poses, faces: expanded.faces, heads: expanded.heads, sprites: expanded.castMembers, expressions: env.expressions,
                                          liveParams: expanded.liveParams, reading)
        try Scene.checkThroughMoves(actors)
        try Scene.pairOutlines(&actors)
        try Scene.checkPaint(actors, tables: shapeRest.map(\.table.path))
        self.goNotes = states.notes
        self.rigNotes = states.rigNotes + expanded.notes
        self.bingoBlocks = ((t.values["bingo"] as? String).map { [("the movie", $0)] } ?? []) + expanded.bingoBlocks
        self.namingNotes = namingNotes
        self.diagramNotes = expanded.diagramNotes
        self.diagramThings = Set(expanded.diagramGroups.keys).union(expanded.diagramParts)
            .union(expanded.diagramShapes.map { "\(shapeRest[$0].kind) \($0 + 1)" })
        self.diagrams = expanded.diagramGroups.keys.sorted().map { id in
            (id: id, form: expanded.diagramGroups[id]!, parts: expanded.diagramShapes.filter { n in
                let group = shapeRest[n].parent.map { groupNames[$0] }
                // Its own group's, or one of the groups its form made beneath it, a layer or a state.
                return group == id || (group.map { expanded.diagramParts.contains($0) && $0.hasPrefix(id + "/") } ?? false)
            }.count)
        }
        let face = env.style.font
        fontNote = env.fontCatalog.styleFont(env.style, 12) != nil ? nil
            : "note: no font `\(face)`, the style's, in `fonts/` beside the movie, in the library's `fonts/`, built in or on this Mac; its type is drawn in IBM Plex Sans Bold (the movie draws as it is)"

        // A track is followed where it is drawn, so it may not itself be finding its place from a track: neither the
        // shape nor any group it is in travels along a named shape. That also keeps a thing off a track inside it.
        func follows(_ a: Actor) -> Bool { a.moves.contains { if case .shape = $0.along { return true } else { return false } } }
        for a in groups + actors {
            for m in a.moves {
                guard case .shape(let n, _, let key, let name)? = m.along else { continue }
                var up: Actor? = actors[n]
                while let b = up {
                    if follows(b) {
                        throw LivenError("\(key) names `\(name)`, which travels along a shape itself, or is in a group that does: a track follows no track")
                    }
                    up = b.parent.map { groups[$0] }
                }
            }
        }

        // A boolean path is built from its operands, so none of them may be built, however far down, from it.
        for (n, a) in actors.enumerated() where !a.operands.isEmpty {
            var seen: Set<Int> = [], next = a.operands
            while let m = next.popLast() {
                if m == n {
                    throw LivenError("`\(a.address.map { "\($0)" } ?? a.name).of` is built, through another path built by `op`, from itself")
                }
                if seen.insert(m).inserted { next += actors[m].operands }
            }
        }

        // A move's carriage works from its act's start until its settle is over, now that the acts are read.
        Scene.holdCarriage(groups: &groups, actors: &actors)
        // What physics reads of other things: a simulated thing in no simulated group, and each spring's `to`.
        try Scene.checkPhysics(groups: &groups, actors: &actors, groupLabels: groupRest.map(\.label), shapeLabels: shapeRest.map(\.table.path), ids: ids, groupNames: groupNames)
        // Each clock's default span, and which things run on a clock and how fast.
        try Clock.resolve(groups: &groups, actors: &actors, groupLabels: groupRest.map(\.label), shapeLabels: shapeRest.map(\.table.path))

        // The params a picture's one go eases, which stand in for the movie's gos'.
        var pictureParams: [String: [String: [ParamTrack.Go]]] = [:]
        // A picture: the scene as it stands in one state, drawn by a go to it that has finished by 0, every act
        // the file writes cleared, so the made moves reach their targets exactly.
        if let picture {
            // A cast member drawn alone is drawn in one of its poses, gone to by its one use; a scene, in one of its states.
            let alone = env.alone == nil ? nil : expanded.poses.first
            if env.alone != nil {
                guard picture == "rest" || alone?.poses[picture] != nil else {
                    throw LivenError("no pose `\(picture)` to draw (there are: \(alone?.known ?? "rest"))")
                }
            } else {
                let names = (try t.table("state"))?.values.keys.sorted() ?? []
                guard picture == "rest" || names.contains(picture) else {
                    throw LivenError("no state `\(picture)` to draw (there are: \((names + ["rest"]).joined(separator: ", ")))")
                }
            }
            func clear(_ a: inout Actor) {
                a.enter = .still
                a.moves = []; a.accents = []; a.draws = []
                a.tuck = nil; a.exit = nil; a.blink = nil; a.type = nil
            }
            for i in groups.indices { clear(&groups[i]) }
            for n in actors.indices { clear(&actors[n]) }
            // A picture is one frame at rest in a state: a clock would shift the made move away from it.
            for i in groups.indices { groups[i].clock = nil; groups[i].underClock = false; groups[i].pace = 1 }
            for n in actors.indices { actors[n].underClock = false; actors[n].pace = 1 }
            var values = t.values
            var go: [String: Any] = ["to": picture, "at": -1.0, "dur": 1.0]
            if let alone { go["use"] = alone.use }
            values["go"] = [go]
            pictureParams = try Scene.readStates(Table(values, path: ""), groups: &groups, actors: &actors, groupNames: groupNames, ids: ids,
                                                 groupOrigins: try groupRest.map(origin), shapeOrigins: try shapeRest.map(origin), poses: expanded.poses, faces: expanded.faces, heads: expanded.heads, sprites: expanded.castMembers, expressions: env.expressions,
                                                 liveParams: expanded.liveParams, reading).paramGos
            try Scene.pairOutlines(&actors)
            self.goes = []
        } else {
            self.goes = states.goes
        }
        // The simulated things, each told its index. A picture is one frame in a state, and simulates nothing.
        Scene.resolveMaterials(groups: &groups, actors: &actors)
        Scene.resolveJaunts(groups: &groups, actors: &actors, movie: writtenJaunt ?? env.style.motion.jaunt)
        Scene.foldMaterials(groups: &groups, actors: &actors, style: env.style)
        self.simulation = picture == nil ? Simulation.make(actors: &actors, groups: &groups, settings: settings) : nil
        for n in actors.indices { actors[n].target = .shape(n); actors[n].rests = Scene.restsThroughout(actors[n]) }
        for i in groups.indices { groups[i].target = .group(i); groups[i].rests = Scene.restsThroughout(groups[i]) }
        // Each use's params that move in time, by its group's index, and for every thing in a use the nearest
        // such use above it, whose params its formulas read.
        var tracks: [Int: [String: ParamTrack]] = [:]
        if !expanded.liveParams.isEmpty {
            var index: [String: Int] = [:]
            for (i, name) in groupNames.enumerated() where index[name] == nil { index[name] = i }
            for (name, live) in expanded.liveParams {
                guard let i = index[name] else { continue }
                // A picture is one frame at rest in a state, eased there by its one go and by none of the movie's.
                let gos = (picture == nil ? states.paramGos : pictureParams)[name] ?? [:]
                tracks[i] = live.reduce(into: [:]) { out, p in out[p.key] = ParamTrack(p.value, gos: gos[p.key] ?? []) }
            }
            func nearest(_ start: Int?) -> Int? {
                var up = start, seen = 0
                while let i = up, seen <= groups.count {
                    if tracks[i] != nil { return i }
                    up = groups[i].parent
                    seen += 1
                }
                return nil
            }
            for i in groups.indices { groups[i].paramUse = nearest(i) }
            for n in actors.indices { actors[n].paramUse = nearest(actors[n].parent) }
        }
        // Each formula of a thing that does not rest is given its routine in its program's flat form, once, here: a
        // resting thing works each formula out once, which the tree does as well.
        if compiles {
            let resting = BingoCompiling.isForced
            func link(_ a: inout Actor) {
                guard !a.frame.isEmpty, resting || !a.rests else { return }
                for (key, chain) in a.frame {
                    var linked = chain
                    for k in linked.indices { linked[k].flat = Bingo.Compiled.link(for: linked[k]) }
                    a.frame[key] = linked
                }
            }
            for n in actors.indices { link(&actors[n]) }
            for i in groups.indices { link(&groups[i]) }
        }
        self.paramTracks = tracks
        self.actors = actors
        self.groups = groups
        self.useRigs = Scene.useRigs(expanded.skeletons, groupIndex: groupIndex, groups: groups)
        self.impliedCamera = !useRigs.isEmpty && env.camera == nil && env.shotCameras.isEmpty
        self.heldFlat = Scene.heldFlat(useRigs: useRigs, held: Set(expanded.heldGroups.compactMap { groupIndex[$0] }), groups: groups)
        self.routes = routeWorlds
        self.routeShapes = routeShapeIndex
        self.formPlaces = try Scene.formPlaces(actors: actors, groups: groups, useRigs: useRigs, table: { shapeRest[$0].table }, here: { "`\(shapeRest[$0].table.path)`" })
        self.formZUses = Set(formPlaces.filter { actors[$0.key].z != nil || actors[$0.key].frame["z"] != nil }.map(\.value.use))
        try Scene.checkMeshMasks(actors: actors, groups: groups, here: { "`\(shapeRest[$0].table.path)`" })
        let bentMeshes = try Scene.bentMeshes(actors: actors, places: formPlaces, useRigs: useRigs, table: { shapeRest[$0].table })
        self.rootedMeshes = try Scene.rootedMeshes(actors: actors, places: formPlaces, bent: bentMeshes, table: { shapeRest[$0].table })
        self.risingHosts = Scene.risingReliefs(actors: actors, places: formPlaces)
        func momentary(_ a: Actor) -> Bool {
            a.frame.values.contains { $0.contains(where: \.readsMoment) } || (a.simulation != nil && a.physics?.step.values.contains { $0.readsMoment } == true)
        }
        func later(_ a: Actor) -> Bool { a.frame.values.contains { $0.contains(where: \.readsLater) } }
        hasMoments = groups.contains(where: momentary) || actors.contains(where: momentary)
        readsLater = groups.contains(where: later) || actors.contains(where: later)
        var named: [String: Target] = [:]
        for (id, n) in ids { named[id] = .shape(n) }
        for (i, name) in groupNames.enumerated() { named[name] = .group(i) }
        self.named = named

        let lit = actors.compactMap { a in a.tuck.flatMap { $0.light ? $0.at + a.index * $0.stagger + $0.dur : nil } }
        allIn = lit.max().map { $0 + 0.02 }

        // A movie with shots runs to its last shot's end, which its shots say, whether or not anything in them moves.
        let still = picture != nil || (env.shots == nil && clearAt == nil && !actors.contains(where: Scene.moves) && !groups.contains(where: Scene.moves))
        isStill = still
        if picture != nil {
            until = 0
        } else if let shots = env.shots {
            until = shots.end
        } else if let end = try time(t, "end") {
            until = end
        } else if still {
            // Nothing moves, so nothing has to leave: the scene is the one frame it always is.
            until = 0
        } else {
            var last = 0.0
            for a in actors {
                let gone = Scene.gone(a, groups: groups)
                guard gone.isFinite else {
                    let clocked = a.underClock ? " (a thing under a clock that loops, holds past its leaving or runs backward never leaves for good)" : ""
                    throw LivenError("\(a.name) never leaves (no tuck, no exit, no move with `gone`, no blink with `stay = false`), so the movie has no end: give `end` at the top of the file\(clocked)")
                }
                last = max(last, gone)
            }
            if let allIn { last = max(last, allIn + Scene.glow) }
            if let clearAt { last = max(last, clearAt + motion.clear) }
            until = last
        }
        if let shots = env.shots {
            shotOf = actors.map { a in
                var up = a.parent, outer: Int?
                var seen = 0
                while let i = up, seen <= groups.count { outer = i; up = groups[i].parent; seen += 1 }
                return outer.flatMap { shots.shotIndex(ofGroup: groups[$0].name) }
            }
        } else {
            shotOf = []
        }
        try checkClockFormulas()
        // How each thing stands in the world, before anything is posed: a cast shade carried across planes reads it.
        standings = try makeStandings()
        try checkDeepPhysics()
        physicsPlanes = try physics.planes.enumerated().map { i, entry in
            guard let n = ids[entry.shape] else {
                throw LivenError("`physics.planes[\(i)]` names `\(entry.shape)`, which no shape's `id` is" + (ids.isEmpty ? "" : " (there are: \(ids.keys.sorted().joined(separator: ", ")))") + leftOutNote(entry.shape))
            }
            return try PhysicsPlane(shape: n, entry: entry, madeOf: actors[n].madeOf, style: env.style)
        }
        try checkCastPlanes()
        LoadPhases.current?.mark("build")

        // What each thing's acts strike it with, before the reads that go by it are checked.
        actStrikes = workActStrikes()

        // Every `frame` formula worked out at every frame time, here, once: drawing never throws, so a formula that
        // fails at some moment is refused when the scene is read, with that moment named. With a simulation, that
        // waits for the bake, which a formula may read; a loop of reads is refused here all the same.
        if groups.contains(where: { !$0.frame.isEmpty }) || actors.contains(where: { !$0.frame.isEmpty }) {
            frameReadEdges = try checkReads()
            // A thing whose formulas read only things that rest rests too; with no loop of reads, the walk ends.
            readersAtRest = restingReaders(reads: frameReadEdges)
        }
        // A use's reaches and looks: what their formulas read joins its group's reads, for what stirs it, and a
        // formula that reads what its own reach or look moves, or gives the wrong kind, is refused.
        if useRigs.values.contains(where: { !$0.formulas.isEmpty }) {
            for (x, ys) in try rigReadEdges() { frameReadEdges[x, default: []] += ys }
            try checkRigFormulas()
        }
        // A camera that follows a thing reads it as a thing's formula does; a loop through the camera is refused.
        try checkCameraReads()
        try checkStability()
        try checkStepReads()
        try checkPhysicsReads()
        clipOnly = try clipOnlyUnions()
        // Each thing's stirs, worked out once now every read is known, for the change spans and the rest poses.
        cameraReadSpans = workCameraReadStirs()
        thingStirs = workThingStirs()
        // A shell whose region is built by `op` is made now its art can be posed, and what grows from it with it.
        let regions = try shellRegions(table: { shapeRest[$0].table })
        if !regions.isEmpty {
            rootedMeshes = try Scene.rootedMeshes(actors: actors, places: formPlaces, bent: bentMeshes, table: { shapeRest[$0].table }, regions: regions)
            risingHosts = Scene.risingReliefs(actors: actors, places: formPlaces, regions: regions)
        }
        // What each formula's value and each kept `let`'s is stamped by, from those stirs.
        if keepsFrames {
            let made = makeValueSpans()
            valueSpans = made.values
            letSpans = made.lets.compactMapValues { [stampedLets] spans in spans.isEmpty ? nil : LetStamps(spans: spans, store: stampedLets) }
            for (key, stamps) in letSpans { stamps.place(key) }
        }
        if let simulation { anchors = simulation.things.map(springAnchors) }
        // The draw order in time, built before the sweep, which keeps each frame's order on its row.
        let order = DrawOrder(
            // A form with no `z` of its own is ordered by how near it stands in each frame.
            shapes: actors.indices.map { n in
                let a = actors[n]
                return DrawOrder.ShapeInput(group: a.parent, writtenZ: a.z, framed: a.frame["z"] != nil || (formPlaces[n] != nil && a.z == nil), rank: a.rank)
            },
            groups: groups.map { g in
                let role: DrawOrder.Role = g.castMember != nil ? .use : g.rig.map { $0.isSlot ? .slot : .part } ?? .movie
                return DrawOrder.GroupInput(parent: g.parent, role: role, writtenZ: g.z, framed: g.frame["z"] != nil)
            })
        depthOrder = order.isLive ? order : nil
        if simulation == nil {
            try sweepFrames(through: until)
            try sweepCameras(through: until)
        } else {
            switch extent {
            case .whole: try bake()
            case .through(let t): try bake(through: t)
            case .later: break
            }
        }
        LoadPhases.current?.mark("sweep")
        func depth(_ i: Int) -> Int {
            var d = 0, up = groups[i].parent
            while let g = up, d <= groups.count { d += 1; up = groups[g].parent }
            return d
        }
        echoGroups = groups.indices.filter({ groups[$0].echo != nil }).sorted(by: { (depth($0), $0) < (depth($1), $1) })
        edgedShapes = actors.indices.filter { (actors[$0].shape as? Outlined)?.paint.edge == true && !hidden(actors[$0]) }
        for i in echoGroups {
            guard let n = actors.indices.first(where: { isUnder($0, group: i) && !hidden(actors[$0]) }) else { continue }
            echoStarts[n, default: []].append(i)
        }
        for e in edgedShapes {
            let start = actors[e].parent.flatMap { g in actors.indices.first { isUnder($0, group: g) && !hidden(actors[$0]) } } ?? e
            edgeStarts[start, default: []].append(e)
        }
        contactOwners = actors.indices.filter { actors[$0].floor != nil && !hidden(actors[$0]) }.map(Target.shape)
            + groups.indices.filter { groups[$0].floor != nil && !hidden(groups[$0]) }.map(Target.group)
        for o in contactOwners {
            let shapes = contactShapes(o)
            contactShapeList[o] = shapes
            if let start = shapes.first { contactStarts[start, default: []].append(o) }
        }
        if env.style.drawing.wobble > 0 {
            // A shape's thing is the innermost part of a rig it is in, else the outermost cast member use, else its own
            // group. A slot stops the walk up: what a scene draws in a slot moves by its own motion, not the
            // member's.
            for n in actors.indices {
                var thing = actors[n].parent.map(Target.group) ?? .shape(n)
                var part: Int?
                var up = actors[n].parent
                while let g = up {
                    if groups[g].rig?.isSlot == true { break }
                    if part == nil, groups[g].rig != nil { part = g }
                    if groups[g].castMember != nil { thing = .group(g) }
                    up = groups[g].parent
                }
                wobbleThing[n] = part.map(Target.group) ?? thing
            }
            // A seed from a name, by FNV-1a, the same on every machine and run; 32 bits, so a rank beside it is exact.
            func named(_ name: String) -> Double {
                var h: UInt32 = 2_166_136_261
                for byte in name.utf8 { h = (h ^ UInt32(byte)) &* 16_777_619 }
                return Double(h)
            }
            let idOf = Dictionary(ids.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a })
            var ranks: [Int: Int] = [:]
            for n in actors.indices {
                if let name = wobbleGiven[n]?.name {
                    wobbleSeed[n] = named(name)
                } else if let rank = wobbleGiven[n]?.rank, let g = actors[n].parent {
                    wobbleSeed[n] = named(groups[g].name) * 4096 + rank
                } else if let id = idOf[n] {
                    wobbleSeed[n] = named(id)
                } else if let g = actors[n].parent {
                    ranks[g, default: 0] += 1
                    wobbleSeed[n] = named(groups[g].name) * 4096 + Double(ranks[g]!)
                } else {
                    wobbleSeed[n] = Double(n)
                }
            }
            // A thing's members are the shapes under it, less those under a part or a slot beneath it: a part
            // moves its own shapes, and the rest of the member stands still while it turns.
            func ownUnder(_ n: Int, group g: Int) -> Bool {
                var up = actors[n].parent
                while let h = up {
                    if h == g { return true }
                    if groups[h].rig != nil { return false }
                    up = groups[h].parent
                }
                return false
            }
            for thing in Set(wobbleThing.values) {
                switch thing {
                case .shape(let n): wobbleMembers[thing] = [n]
                case .group(let g): wobbleMembers[thing] = actors.indices.filter { ownUnder($0, group: g) }
                }
            }
        }
        worldBox = makeWorldBox()
        planeNotes = makePlaneNotes()
        stagingNotes = makeStagingNotes(ids: Dictionary(ids.map { ($0.value, $0.key) }, uniquingKeysWith: { a, _ in a }))
        changeSpans = makeChangeSpans()
        frameKeys = changeSpans.frameKeys(fps: env.fps, count: frames)
        // Last, once everything a pose reads is in place: what has stopped is posed once, across the cores.
        restPoses = RestPoses.make(for: self, workers: Cores.workers)
        if let rest = restPoses {
            for o in contactOwners { if let s = formShadowSettle(o, rest: rest) { formShadowSettles[o] = s } }
        }
        LoadPhases.current?.mark("rest")
    }

    /// True for an actor with any act of its own, an arrival, a move, a tuck, an exit, a blink or a typing, and for
    /// one whose shape moves while it stands, whose `frame` works out a measure in each frame, or that is simulated.
    private static func moves(_ a: Actor) -> Bool {
        acts(a) || a.shape?.moves == true || !a.frame.isEmpty || a.physics?.simulated == true
    }

    /// True for an actor with any act of its own: an arrival, a move, a tuck, an exit, a blink or a typing.
    private static func acts(_ a: Actor) -> Bool {
        if case .still = a.enter {} else { return true }
        return !a.moves.isEmpty || !a.accents.isEmpty || !a.draws.isEmpty || a.tuck != nil || a.exit != nil || a.blink != nil || a.type != nil
    }

    /// When an actor leaves the frame for good: the earliest leaving of its own and of every group it is in, each
    /// leaving taken up through every clock above it to when it has left for good, which a clock that loops, holds
    /// past it or runs backward never reaches. It is static, and handed the groups, because `init` asks it for the
    /// scene's end before the scene is whole.
    static func gone(_ a: Actor, groups: [Actor]) -> Double {
        var g = leaves(a)
        var up = a.parent
        while let i = up {
            if let c = groups[i].clock { g = c.forGood(g) }
            g = min(g, leaves(groups[i]))
            up = groups[i].parent
        }
        return g
    }

    /// When an actor's own acts take it out of the frame.
    static func leaves(_ a: Actor) -> Double {
        var g = Double.infinity
        for m in a.moves where m.gone { g = min(g, m.at + a.index * m.stagger + m.dur) }
        if let k = a.tuck { g = min(g, k.at + a.index * k.stagger + k.dur) }
        if let e = a.exit { g = min(g, e.at + e.dur) }
        if let b = a.blink, !b.stay { g = min(g, b.at + Double(b.count - 1) * (b.on + b.off)) }
        // A stroke erased to nothing on a shape with no fill leaves nothing of it in the frame.
        if (a.shape as? Outlined)?.paint.fill == nil {
            for d in a.draws where d.to == 0 { g = min(g, d.at + a.index * d.stagger + d.dur) }
        }
        return g
    }

    /// True while a blink of the actor's own, or of a group it is in, has it dark: not drawn at all.
    func dark(_ a: Actor, _ t: Double) -> Bool {
        if let b = a.blink, Scene.dark(b, ownTime(a, t)) { return true }
        var up = a.parent
        while let i = up {
            if let b = groups[i].blink, Scene.dark(b, ownTime(groups[i], t)) { return true }
            up = groups[i].parent
        }
        return false
    }

    /// Cycle `i` is dark from `at + i·(on + off)` for `off` seconds; with `stay` false the last one never ends.
    static func dark(_ b: Blink, _ t: Double) -> Bool {
        for i in 0..<b.count {
            let start = b.at + Double(i) * (b.on + b.off)
            if t < start { return false }
            if t < start + b.off || (!b.stay && i == b.count - 1) { return true }
        }
        return false
    }

    /// How many of a typing line's characters are there at `t`: none before `at`, one at `at`, then `cps` a second
    /// up to them all. Nil for an actor that does not type.
    func typed(_ a: Actor, _ t: Double) -> Int? {
        guard let y = a.type, let n = a.shape?.characters else { return nil }
        let t = ownTime(a, t)
        if t < y.at { return 0 }
        return Int(min(Double(n), floor((t - y.at) * y.cps) + 1))
    }

    /// How much of an actor's stroke is drawn at `t`, as a share of its outline's length from its start: 1 with no
    /// `draw`. Before its first draw it stands at that draw's `from`, so a stroke drawn on from 0 is not there; in a
    /// draw its end runs from `from` to `to` on the draw's curve; after one it holds at its `to`. A `frame.draw`
    /// formula's share, in the pose `p` it stands at, stands in for all of it.
    func drawn(_ a: Actor, _ t: Double, pose p: Pose? = nil) -> Double {
        if let d = p?.draw { return d }
        let draws = a.draws.map { (start: $0.at + a.index * $0.stagger, draw: $0) }.sorted { $0.start < $1.start }
        guard let first = draws.first else { return 1 }
        let t = ownTime(a, t)
        var share = first.draw.from
        for (start, d) in draws {
            guard t > start else { break }
            let raw = (t - start) / d.dur
            share = lerp(d.from, d.to, d.ease?.value(raw) ?? inOutCubic(raw))
        }
        return share
    }

    /// Where an actor is at `t`, and how long it has been at rest; nil while it is not in the frame.
    func pose(_ a: Actor, _ t: Double) -> (Pose, Double?)? {
        if let kept = restPoses?.local(a, t) { return kept.map { ($0.pose, $0.landing.map { ownTime(a, t) - $0 }) } }
        // At a frame the load swept, a thing with a `frame` formula is where the sweep found it.
        if keepsFrames, let x = a.target, let row = sweptRow(t), let kept = sweptPose(row, x, at: t, actor: a) { return kept }
        return try? posed(a, t, strict: false)
    }

    /// The frame `t` is the exact time of, `Double(k) / fps`, nil for any other time.
    static func sweptIndex(of t: Double, fps: Double) -> Int? {
        guard t.isFinite, t >= 0 else { return nil }
        let f = (t * fps).rounded()
        guard f < Double(Int32.max) else { return nil }
        let k = Int(f)
        return (Double(k) / fps).bitPattern == t.bitPattern ? k : nil
    }

    /// The sweep's row for the time `t`, where `t` is a frame's exact time and the sweep has reached it: fetched
    /// once in a pass and kept in its `PoseMemo`, and under `storeLock` outside one.
    func sweptRow(_ t: Double) -> SweptFrame? {
        guard let k = Scene.sweptIndex(of: t, fps: env.fps) else { return nil }
        func fetch() -> SweptFrame? {
            storeLock.lock()
            defer { storeLock.unlock() }
            return k < sweptFrames.count ? sweptFrames[k] : nil
        }
        guard let memo = PoseMemo.current else { return fetch() }
        return memo.row(of: ObjectIdentifier(self), frame: k, fetch: fetch)
    }

    /// The actors' indices in the order they are drawn at `t`, nil where that is the array's order: always nil for a
    /// movie with no `frame.z`. At a frame the load swept it is the order kept on the sweep's row, worked out once;
    /// at any other time it is worked out from each live member's pose, which reads what is kept.
    func drawOrder(at t: Double) -> [Int]? {
        guard let depthOrder else { return nil }
        // The sweep keeps no form's nearness, which its use's skeleton and the camera give in each frame.
        if keepsFrames, formPlaces.isEmpty, let row = sweptRow(t) { return row.order }
        // Once everything and the camera have stopped, the order is the one it was the first time it was asked.
        if restPoses != nil, let settle = orderKept.settle({ orderSettle }), t > settle { return orderKept.answer { workedOrder(depthOrder, at: t) } }
        return workedOrder(depthOrder, at: t)
    }

    /// The time past which nothing changes the draw order: the latest frame settle of every shape and group and the
    /// end of the camera's last stir. Nil where something never stops, where there are no rest poses, or in a movie
    /// with shots, whose cameras and things are each shot's own.
    var orderSettle: Double? {
        guard let rest = restPoses, env.shots == nil, let stirs = cameraStirs else { return nil }
        let settle = max(rest.shapeFrame.max() ?? -.infinity, rest.groupFrame.max() ?? -.infinity, stirs.map(\.upperBound).max() ?? -.infinity)
        return settle < .infinity ? settle : nil
    }

    /// The least forms a scene makes across the cores before its first order is worked out.
    static let warmFloor = 24

    /// Makes every form's surface and resting art as it is drawn at `t`, across the cores, the first time a picture
    /// of this scene asks for its order: the walk that follows finds each made, where it would have lofted and
    /// lifted them one after another on its own thread. What a worker makes is kept where the walk looks for it
    /// (`SurfaceCache`, the scene's keeps), and its poses are its own pass's, so the picture is the one the walk
    /// alone would have drawn. A second call does nothing.
    func warmForms(at t: Double) {
        guard formPlaces.count >= Scene.warmFloor, Cores.workers > 1, formsWarm.claim() else { return }
        let forms = formPlaces.keys.sorted()
        // Runs of neighbors, so a use's forms share one pass's poses and skeleton.
        let run = max(1, forms.count / (Cores.workers * 6))
        let starts = Array(stride(from: 0, to: forms.count, by: run))
        _ = Cores.each(starts.count, workers: Cores.workers) { k in
            PoseMemo.fresh { FrameLetMemo.during(keepsFrames) { MomentMemo.during(hasMoments) {
                for n in forms[starts[k]..<min(forms.count, starts[k] + run)] { _ = formNear(n, at: t) }
            } } }
        }
    }

    /// The draw order at `t`, worked out from each live member's pose and each form's nearness.
    func workedOrder(_ depthOrder: DrawOrder, at t: Double) -> [Int]? {
        warmForms(at: t)
        return depthOrder.frameOrder { thing in
            // A form with no `z` of its own: nearer in front.
            if case .shape(let n) = thing, let place = formPlaces[n], actors[n].frame["z"] == nil, actors[n].z == nil {
                // A mark with none, over a form that gives one, is just in front of its form: on the one sheet such a
                // use's forms share, the order alone keeps it over its form.
                if let f = place.over, f >= 0, actors[f].frame["z"] != nil || actors[f].z != nil,
                   let z = (actors[f].frame["z"] != nil ? Scene.orderOf(pose(actors[f], t)?.0) : nil) ?? actors[f].z {
                    return z.nextUp
                }
                return formNear(n, at: t).map { -$0 }
            }
            return Scene.orderOf(pose(actor(Scene.target(thing)), t)?.0)
        }
    }

    /// A `DrawOrder` member as the scene's thing.
    static func target(_ thing: DrawOrder.Thing) -> Target {
        switch thing {
        case .shape(let n): return .shape(n)
        case .group(let i): return .group(i)
        }
    }

    /// A pose's `frame.z`: its place in the frame's draw order, nil where it has none (or the thing is not in the
    /// frame), which counts as its written `z`.
    static func orderOf(_ p: Pose?) -> Double? {
        guard case .number(let d)? = p?.framed["z"], d.isFinite else { return nil }
        return d
    }

    /// Where an actor is at `t`, its acts worked out and then its `frame` formulas. Strict is the load's sweep, which
    /// throws a formula's failure; not strict is every draw, where a key whose formula fails keeps the acts' value
    /// and nothing throws.
    /// `simulate` false leaves a simulated thing where its acts put it, which is how the bake hands it over.
    /// `frames` false leaves its `frame` formulas out, for a simulated thing's place by its acts, which no formula
    /// writes and which a formula reading its `vel` may itself be asking for.
    /// `now` is the scene's time; the acts are read on the thing's own, `t`, which its clocks give.
    func posed(_ a: Actor, _ now: Double, strict: Bool, simulate: Bool = true, frames: Bool = true) throws -> (Pose, Double?)? {
        let t = ownTime(a, now)
        // Once a simulated thing is let go, it is handed back to its acts where it lay: that place, taken into the
        // space it is written in as it stood then, stands in for its written place, and a move that began before
        // its `until` gives the place nothing, since the simulation owned the place then.
        let back = handedBack(a, at: now)
        var p = Pose(x: back?.x ?? a.x, y: back?.y ?? a.y, w: a.w, h: a.h, tilt: a.tilt, opacity: a.opacity, skewX: a.skewX, skewY: a.skewY)
        p.depth = back?.depth ?? a.depth
        p.turn = a.turn
        p.travel = a.travel
        let group = a.shape == nil
        /// A two-number `scale` of `k`, `u` of the way from 1: a shape's true scale, a group's `w` and `h`.
        func stretch(_ k: [Double], _ u: Double, from base: Pose) {
            if group {
                p.w = base.w * lerp(1, k[0], u)
                p.h = base.h * lerp(1, k[1], u)
            } else {
                p.sx = base.sx * lerp(1, k[0], u)
                p.sy = base.sy * lerp(1, k[1], u)
            }
        }
        var since: Double? = t
        /// Moves the pose as a turn of `degrees` about `hinge`, a point of the thing's box at rest, moves the point
        /// it is placed by: the hinge stays where it stood and the thing swings round it.
        func swing(_ hinge: [Double]?, by degrees: Double) {
            guard let hinge, let x = a.target, degrees != 0 else { return }
            let d = self.hinge(of: x, at: hinge)
            let s = Bingo.sine(degrees), c = Bingo.cosine(degrees)
            p.x += d.x - (c * d.x - s * d.y)
            p.y += d.y - (s * d.x + c * d.y)
        }
        switch a.enter {
        case .still:
            break
        case .fly(let e):
            let start = e.land - e.flight
            if t < start { return nil }
            if t < e.land {
                let u = e.ease?.value((t - start) / e.flight) ?? outCubic((t - start) / e.flight)
                p.x = lerp(e.fromX, a.x, u)
                p.y = lerp(e.fromY, a.y, u) - e.arc * 4 * u * (1 - u)
                p.tilt = lerp(a.tilt * e.spin, a.tilt, u)
                if e.scale != 1 {
                    p.w = lerp(a.w * e.scale, a.w, u)
                    p.h = lerp(a.h * e.scale, a.h, u)
                }
                if let k = e.stretch { stretch(k, 1 - u, from: p) }
                if e.fade > 0 { p.alpha = clamp((t - start) / e.fade) }
                since = nil
            } else {
                since = t - e.land
            }
        case .appear(let e):
            // Up from a smaller self and out of nothing, over the back two thirds of the move it answers.
            if t < e.at + e.dur * 0.3 { return nil }
            p.alpha = clamp(((t - e.at) / e.dur - 0.3) / 0.6)
            let grow = e.ease?.value((t - e.at - e.dur * 0.3) / (e.dur * 0.9)) ?? outCubic((t - e.at - e.dur * 0.3) / (e.dur * 0.9))
            p.w = lerp(a.w * e.scale, a.w, grow)
            p.h = lerp(a.h * e.scale, a.h, grow)
            if e.spin != 0 {
                p.tilt = a.tilt + e.spin * (1 - grow)
                swing(e.hinge, by: e.spin * (1 - grow))
            }
            if let k = e.stretch { stretch(k, 1 - grow, from: p) }
            since = t - e.at
        }

        // `rest` is where the actor stands once every move so far has run its course: the next act starts from it.
        let written = (a.shape as? Tintable)?.written
        var rest = Pose(x: back?.x ?? a.x, y: back?.y ?? a.y, w: a.w, h: a.h, tilt: a.tilt, opacity: a.opacity, skewX: a.skewX, skewY: a.skewY)
        rest.depth = back?.depth ?? a.depth
        rest.turn = a.turn
        rest.travel = a.travel
        for m in a.moves {
            let leave = m.at + a.index * m.stagger
            let owned = back.map { leave < $0.local - 1e-9 } ?? false
            var after = rest
            if let to = m.to { after.x = to[0]; after.y = to[1] }
            if let size = m.size { after.w = size[0]; after.h = size[1] } else if let k = m.scale { after.w = rest.w * k; after.h = rest.h * k }
            after.tilt = m.tilt
            after.opacity = m.opacity ?? rest.opacity
            if let depth = m.depth { after.depth = depth }
            if let turn = m.turn { after.turn = turn }
            if let travel = m.travel { after.travel = travel }
            if let k = m.skew { after.skewX = k[0]; after.skewY = k[1] }
            if let k = m.stretch {
                if group { after.w = rest.w * k[0]; after.h = rest.h * k[1] } else { after.sx = rest.sx * k[0]; after.sy = rest.sy * k[1] }
            }
            if let k = m.scaleTo {
                if group { after.w = k[0]; after.h = k[1] } else { after.sx = k[0]; after.sy = k[1] }
            }
            if let tint = m.tint { after.tint = tint.over(rest.tint) }
            if let along = m.along {
                // It ends where the path does, as the path stands when the move ends, turned to its last direction.
                let end = travel(along, 1, from: (rest.x, rest.y), parent: a.parent, at: a.underClock ? sceneMoment(a, local: leave + m.dur, t: now, lt: t) : leave + m.dur)
                after.x = end.x; after.y = end.y
                if m.orient { after.tilt = m.tilt + end.angle }
            }
            if owned {
                after.x = rest.x; after.y = rest.y
                // A thing simulated in depth owned its depth while it ran, as its place.
                if back?.depth != nil { after.depth = rest.depth }
            }
            if m.morph { after.morph = 1 }
            if t > leave {
                if m.gone && t >= leave + m.dur { return nil }
                let raw = (t - leave) / m.dur
                // With an `ease`, it is the move's one curve: the throw's travel follows it too.
                let u = m.ease?.value(raw) ?? inOutCubic(raw)
                var turn = 0.0
                if owned {
                    // Its place was the simulation's while it ran; what else it moves, it still moves.
                    if let along = m.along, m.orient { turn = travel(along, u, from: (rest.x, rest.y), parent: a.parent, at: now).angle }
                } else if let along = m.along {
                    // By distance along the path, under the move's curve, so the speed is even where it bends.
                    let v = travel(along, u, from: (rest.x, rest.y), parent: a.parent, at: now)
                    p.x = v.x
                    p.y = v.y
                    if m.orient { turn = v.angle }
                } else if m.arc != 0 {
                    let v = m.ease?.value(raw) ?? clamp(raw)
                    p.x = lerp(rest.x, after.x, v)
                    p.y = lerp(rest.y, after.y, v) - m.arc * 4 * v * (1 - v)
                } else {
                    p.x = lerp(rest.x, after.x, u)
                    p.y = lerp(rest.y, after.y, u)
                }
                if m.size != nil {
                    p.w = lerp(rest.w, after.w, u)
                    p.h = lerp(rest.h, after.h, u)
                } else if let k = m.scale {
                    let s = lerp(1, k, u)
                    p.w = rest.w * s
                    p.h = rest.h * s
                }
                p.tilt = lerp(rest.tilt, m.tilt, u) + turn + m.spin * u
                if m.morph { p.morph = u }
                if let o = m.outline { p.outline = PathData.blend(o.from, o.to, u) }
                if let f = m.fade { p.alpha = 1 - clamp((raw - f) / (1 - f)) }
                if m.opacity != nil { p.opacity = lerp(rest.opacity, after.opacity, u) }
                if m.depth != nil { p.depth = lerp(rest.depth, after.depth, u) }
                if m.turn != nil { p.turn = rest.turn.mixed(with: after.turn, by: u) }
                if m.travel != nil { p.travel = lerp(rest.travel, after.travel, u) }
                if m.skew != nil {
                    p.skewX = lerp(rest.skewX, after.skewX, u)
                    p.skewY = lerp(rest.skewY, after.skewY, u)
                }
                if let k = m.stretch { stretch(k, u, from: rest) }
                if m.scaleTo != nil {
                    if group {
                        p.w = lerp(rest.w, after.w, u)
                        p.h = lerp(rest.h, after.h, u)
                    } else {
                        p.sx = lerp(rest.sx, after.sx, u)
                        p.sy = lerp(rest.sy, after.sy, u)
                    }
                }
                if let tint = m.tint { p.tint = Tint.blend(from: rest.tint, written: written, to: tint, u: u) }
            }
            rest = after
        }

        // How far a tuck has taken it onto its cell, which takes its pivot to its center as it lands.
        var tucked = 0.0
        if let k = a.tuck {
            let leave = k.at + a.index * k.stagger
            if t >= leave + k.dur { return nil }
            if t > leave {
                let raw = (t - leave) / k.dur
                let u = k.ease?.value(raw) ?? inOutCubic(raw)
                let cell = k.cell
                p.x = lerp(rest.x, cell[0] + cell[2] / 2, u)
                p.y = lerp(rest.y, cell[1] + cell[3] / 2, u)
                switch k.fit {
                case "box":
                    p.w = lerp(rest.w, max(cell[2], cell[3]) * (a.shape?.inkShare ?? 1), u)
                    p.h = p.w
                case "width":
                    p.w = lerp(rest.w, cell[2], u)
                    p.h = p.w * (rest.h / rest.w)
                default:
                    p.w = lerp(rest.w, cell[2], u)
                    p.h = lerp(rest.h, cell[3], u)
                }
                p.tilt = lerp(rest.tilt, 0, u)
                // Onto the cell's rect exactly: unskewed, unscaled, and about its center.
                if rest.skewX != 0 || rest.skewY != 0 {
                    p.skewX = lerp(rest.skewX, 0, u)
                    p.skewY = lerp(rest.skewY, 0, u)
                }
                if rest.sx != 1 || rest.sy != 1 {
                    p.sx = lerp(rest.sx, 1, u)
                    p.sy = lerp(rest.sy, 1, u)
                }
                tucked = u
                p.morph = rest.morph
                // On the real thing for the last third of the trip, and fading onto it.
                p.alpha = 1 - clamp((raw - 0.7) / 0.3)
            }
        }

        if let e = a.exit {
            if t >= e.at + e.dur { return nil }
            if t > e.at {
                let raw = (t - e.at) / e.dur
                let u = e.ease?.value(raw) ?? inCubic(raw)
                p.x += e.by[0] * u
                p.y += e.by[1] * u - e.arc * 4 * u * (1 - u)
                if e.scale != 1 {
                    let k = lerp(1, e.scale, u)
                    p.w *= k
                    p.h *= k
                }
                if e.spin != 0 {
                    p.tilt += e.spin * u
                    swing(e.hinge, by: e.spin * u)
                }
                if let k = e.stretch { stretch(k, u, from: p) }
                if e.fade { p.alpha *= 1 - clamp(raw) }
            }
        }

        // An accent is an offset from the pose every other act has given, and nothing outside its own time.
        for c in a.accents {
            let raw = (t - c.at - a.index * c.stagger) / c.dur
            guard raw > 0, raw < 1 else { continue }
            let u = c.ease?.value(raw) ?? raw
            let n = Double(c.count)
            // A bump is out and back, `count` times; where its curve takes it before its start or past its end it
            // goes the other way, so a wind dips before a swell and a pass springs back through true.
            var w = c.swing ? sin(2 * .pi * n * u) : (u < 0 || u > 1 ? -abs(sin(.pi * n * u)) : abs(sin(.pi * n * u)))
            if c.decay { w *= 1 - clamp(u) }
            p.x += c.by[0] * w
            p.y += c.by[1] * w
            if c.scale != 1 {
                p.w *= 1 + (c.scale - 1) * w
                p.h *= 1 + (c.scale - 1) * w
            }
            p.tilt += c.tilt * w
            if let k = c.stretch {
                if group {
                    p.w *= 1 + (k[0] - 1) * w
                    p.h *= 1 + (k[1] - 1) * w
                } else {
                    p.sx *= 1 + (k[0] - 1) * w
                    p.sy *= 1 + (k[1] - 1) * w
                }
            }
            if c.fade != 0 { p.alpha *= clamp(1 - c.fade * w) }
            if let color = c.color { p.tint = Tint.blend(from: p.tint, written: written, to: color, u: min(1, abs(w))) }
        }
        // From its handover to its `until`, a simulated thing is where the simulation has it: a place in the frame,
        // taken into the space it is written in. Its acts keep everything else.
        if simulate, let i = a.simulation, let q = simulatedPlace(i, at: now) {
            let local = intoSpace(ofParent: a.parent, x: q.x, y: q.y, tilt: 0, w: 0, h: 0, at: now)
            p.x = local.x
            p.y = local.y
            // A thing simulated in depth takes its depth from the simulation too, in the frame's px; the groups
            // above it have no standing of their own, so their scale alone stands between the two.
            if simulation?.things[i].physics.depth == true, let d = simulatedDepth(i, at: now) {
                p.depth = d / (a.parent.map { frameScale(ofGroup: $0, at: now) } ?? 1)
            }
        }
        // The opacity it stands at, which every fade and dimming above multiplies with.
        p.alpha *= p.opacity
        // Its `frame` formulas, each given what the acts gave as `pose`.
        if frames, !a.frame.isEmpty { try applyFrame(a, to: &p, at: now, strict: strict) }
        // A part of a member in depth stands at its use's origin and moves nothing there: its tilt, whatever gave it,
        // is a turn about z after its turn, which the use's skeleton reads (`SkeletonRig.swift`).
        if a.depthPart {
            p.turn = Turn3.z(-p.tilt * .pi / 180) * p.turn
            p.tilt = 0
        }
        // The pivot, a named one at the box's size now; a tuck takes it to the center as it lands.
        if let pivot = a.pivot {
            let (px, py) = pivot.resolve(w: p.w, h: p.h)
            p.px = px * (1 - tucked)
            p.py = py * (1 - tucked)
        }

        // A boolean path stands where its operands' combined outline is, and is as big as it: its acts give it only
        // its fade. With nothing left of the outline, it is not in the frame.
        if let path = a.shape as? PathShape, let op = path.op {
            // A union read only as a clip stands at its operands' boxes together, which is its union's box, and is
            // not combined: a clip asks for its operands (`clipParts`).
            if case .shape(let n)? = a.target, clipOnly.contains(n) {
                var box = CGRect.null
                for o in a.operands {
                    guard let b = frameOutline(o, now)?.path.boundingBoxOfPath, !b.isNull, !b.isEmpty else { continue }
                    box = box.union(b)
                }
                guard !box.isNull else { return nil }
                p.x = box.midX; p.y = box.midY; p.w = box.width; p.h = box.height; p.tilt = 0
                p.path = nil
                return (p, since)
            }
            var outlines = a.operands.map { frameOutline($0, now) ?? (CGMutablePath(), .winding) }
            // A cast shade's caster is moved away from the light, by its reach at the scale its group stands at.
            // One on another plane than its receiver is carried along the light onto the receiver's plane.
            if let reach = path.reach, outlines.count > 1 {
                let caster = Target.shape(a.operands[0]), receiver = Target.shape(a.operands[1])
                if onePlane(caster, receiver, at: now) {
                    if let away = frameAway(a, at: now) {
                        let k = reach * (a.parent.map { frameScale(ofGroup: $0, at: now) } ?? 1)
                        var shift = CGAffineTransform(translationX: away.dx * k, y: away.dy * k)
                        outlines[0].path = outlines[0].path.copy(using: &shift) ?? outlines[0].path
                    }
                } else {
                    let box = outlines[0].path.boundingBoxOfPath
                    if !box.isNull, var m = carried(from: caster, onto: receiver, light: a.light?.from ?? SceneLight.defaultFrom, center: CGPoint(x: box.midX, y: box.midY), at: now) {
                        outlines[0].path = outlines[0].path.copy(using: &m) ?? outlines[0].path
                    } else {
                        outlines[0].path = CGMutablePath()
                    }
                }
            }
            var combined = PathShape.combine(op, outlines)
            // Its corners are the combined outline's, rounded in the frame's pixels at the scale its group stands at.
            if path.radius > 0 { combined = Corners.rounded(combined, radius: path.radius * (a.parent.map { frameScale(ofGroup: $0, at: now) } ?? 1)) }
            let box = combined.boundingBoxOfPath
            guard !combined.isEmpty, !box.isNull else { return nil }
            p.x = box.midX; p.y = box.midY; p.w = box.width; p.h = box.height; p.tilt = 0
            var center = CGAffineTransform(translationX: -box.midX, y: -box.midY)
            p.path = combined.copy(using: &center)
        }
        return (p, since)
    }

    /// The `frame` formulas of `a` worked out at `t` over `p`, the pose its acts give: each key in `Scene.frameKeys`'
    /// order, each key's chain in order, its first link given that pose's value for the key as `pose` (`given`) and
    /// each later link the value the link before it gave. A key beyond place, size, tilt and opacity is kept in the
    /// pose's `framed`. A formula reads `place`: in an `at` chain its own
    /// `pose`, and in the others where the `at` chain has put the thing. A failure, or a value of the wrong kind,
    /// throws when strict and, when not, leaves the value the link was given and goes on to the next.
    /// A formula's `ago` and `at_time` read the scene as it stood at their moment: `pose` the chain's value before
    /// that link then, and every reader at that time, in the space of `a`'s group as it stood then.
    func applyFrame(_ a: Actor, to p: inout Pose, at t: Double, strict: Bool) throws {
        let acts = p
        let group = a.shape == nil
        var place = Bingo.Value.point(acts.x, acts.y)
        var ends: (from: (Double, Double)?, to: (Double, Double)?) = (nil, nil)
        for key in Scene.frameKeys {
            guard let chain = a.frame[key], !chain.isEmpty else { continue }
            let value = try runChain(a, key: key, through: chain.count - 1, at: t, from: given(a, key: key, in: acts, at: t), place: place, strict: strict, now: true)
            switch (key, value) {
            case ("at", .point(let x, let y)): p.x = x; p.y = y; place = value
            case ("size", .point(let w, let h)): p.w = w; p.h = h
            case ("tilt", .number(let d)): p.tilt = d
            case ("opacity", .number(let d)): p.alpha = clamp(d)
            case ("at", _), ("size", _), ("tilt", _), ("opacity", _): break
            // Where a move's value for each goes: a shape's true scale, a group's box; the skew; the tint.
            case ("scale", .number(let k)):
                if group { p.w = k; p.h = k } else { p.sx = k; p.sy = k }
                p.framed[key] = value
            case ("scale", .point(let x, let y)):
                if group { p.w = x; p.h = y } else { p.sx = x; p.sy = y }
                p.framed[key] = value
            case ("skew", .point(let x, let y)):
                p.skewX = x; p.skewY = y
                p.framed[key] = value
            case ("color", .word(let word)), ("stroke", .word(let word)):
                guard let framed = try frameColor(word, kept: chain.last!, key: key, strict: strict) else { continue }
                let c = a.pull.map { $0.apply(framed) } ?? framed
                var tint = p.tint ?? Tint()
                if key == "color" {
                    tint.color = .color(c)
                    // A page's darker tone follows its color, as a move's does.
                    if a.kind == "page" { tint.dark = rgb(try env.style.dark(word)).pulled(by: a.pull) }
                    // A lit limb's shade side follows its color where it names none: worked out in the style as
                    // written, then pulled.
                    if let depth = a.shadeDepth { tint.dark = rgb(try Shade.of(word, depth: depth, style: env.style)).pulled(by: a.pull) }
                    // A mesh's tones past its shade and its shine follow it too, by the rules they were made by.
                    if let mesh = a.shape as? MeshShape {
                        let lit = a.light ?? SceneLight.panel(style: env.style)
                        if let depth = a.shadeDepth, mesh.toneCount > 2 {
                            tint.deeper = try MeshShape.deeper(word, shade: nil, tones: mesh.toneCount, amount: depth, style: env.style).map { rgb($0).pulled(by: a.pull) }
                        }
                        if mesh.shine > 0 { tint.shine = rgb(try MeshShape.shineColor(word, strength: lit.shine, style: env.style)).pulled(by: a.pull) }
                    }
                } else {
                    tint.stroke = .color(c)
                }
                p.tint = tint
                p.framed[key] = value
            case ("stroke_width", .number(let d)):
                var tint = p.tint ?? Tint()
                tint.strokeWidth = max(0, d)
                p.tint = tint
                p.framed[key] = .number(max(0, d))
            case ("radius", .number(let d)):
                p.radius = max(0, d)
                p.framed[key] = .number(max(0, d))
            case ("draw", .number(let d)):
                p.draw = clamp(d)
                p.framed[key] = .number(clamp(d))
            // A word as it is, a number as Bingo writes it.
            case ("text", .word(let s)):
                p.text = s
                p.framed[key] = value
            case ("text", .number):
                p.text = value.text
                p.framed[key] = .word(value.text)
            // A place in the draw order: one that is not finite keeps the written `z`, so the order is always a sort.
            case ("z", .number(let d)):
                if d.isFinite { p.framed[key] = value }
            // How deep it stands: one that is not finite keeps what the acts gave.
            case ("depth", .number(let d)):
                if d.isFinite { p.depth = d; p.framed[key] = value }
            // A part's or a use's turn in depth, three numbers of degrees about x, then y, then z.
            case ("turn", .point3(let x, let y, let z)):
                if x.isFinite, y.isFinite, z.isFinite { p.turn = Scene.turn(degrees: [x, y, z]); p.framed[key] = value }
            case ("turn", .turn(let q)):
                p.turn = q
                p.framed[key] = value
            // How far along its route a use stands: one that is not finite keeps what the acts gave.
            case ("travel", .number(let d)):
                if d.isFinite { p.travel = d; p.framed[key] = value }
            // How much of its glow shows, from 0 to 1.
            case ("glow", .number(let d)):
                p.framed[key] = .number(clamp(d))
            // How far a mesh gives on its floor, never below 0: one that is not finite keeps the written `press`.
            case ("press", .number(let d)):
                if d.isFinite { p.framed[key] = .number(max(0, d)) }
            // How far a relief stands out, or in: one that is not finite keeps the written `rise`.
            case ("rise", .number(let d)):
                if d.isFinite { p.framed[key] = value }
            // A two-ended shape's ends, which place it once both are known, after every key.
            case ("from", .point(let x, let y)):
                ends.from = (x, y)
                p.framed[key] = value
            case ("to", .point(let x, let y)):
                ends.to = (x, y)
                p.framed[key] = value
            // A limb's widths, neither below 0, and its swell, one number for both sides or one each.
            case ("width", .point(let w0, let w1)):
                p.framed[key] = .point(max(0, w0), max(0, w1))
            case ("swell", .number(let d)):
                p.framed[key] = .point(d, d)
            // A path's points, exactly as many as it is written through, which build its outline.
            case ("through", .list(let parts)):
                guard let through = (a.shape as? PathShape)?.through else { continue }
                guard parts.count == through.points.count else {
                    guard strict else { continue }
                    throw LivenError("`\(chain.last!.path)` is `\(chain.last!.text)`: `frame.through` gives \(parts.count) point\(parts.count == 1 ? "" : "s"); the path is written through \(through.points.count)")
                }
                let points = parts.compactMap { v -> CGPoint? in if case .point(let x, let y) = v { return CGPoint(x: x, y: y) } else { return nil } }
                p.outline = through.data(points)
                p.framed[key] = value
            default: p.framed[key] = value
            }
        }
        // An end no formula sets is where the acts have it; the shape then stands at their middle, as long as they
        // are apart and turned their way, as its written ends place it. Its thickness is its own.
        if ends.from != nil || ends.to != nil {
            let given = TwoEnds.ends(x: acts.x, y: acts.y, w: acts.w, tilt: acts.tilt)
            let placed = TwoEnds.placed(from: ends.from ?? given.from, to: ends.to ?? given.to)
            p.x = placed.x; p.y = placed.y; p.w = placed.w; p.tilt = placed.tilt
        }
        // A limb drawn wider or thinner stands in a box as tall as it now is, so its outline's scale, its box's height
        // over its thickness, stays the scale it was drawn at.
        if let limb = a.shape as? LimbShape, limb.thickness > 0, let framed = Scene.framedLimb(limb, p.framed) {
            p.h *= framed.thickness / limb.thickness
        }
    }

    /// The color a `frame.color` or `frame.stroke` formula's word names: a role of the style's palette, or `#rrggbb`
    /// or `#rrggbbaa`, which `mix` gives. Any other word throws when strict and, when not, is nil: the paint stays
    /// what the acts gave.
    func frameColor(_ word: String, kept: Bingo.Kept, key: String, strict: Bool) throws -> CGColor? {
        let digits = word.dropFirst()
        let hex = word.hasPrefix("#") && (digits.count == 6 || digits.count == 8) && digits.allSatisfy(\.isHexDigit)
        guard hex || (!word.hasPrefix("#") && env.style.has(word)) else {
            guard strict else { return nil }
            throw LivenError("`\(kept.path)` is `\(kept.text)`: a color for `frame.\(key)` is a role of the palette, `#rrggbb` or `#rrggbbaa`, or a `mix` of two, not '\(word)'")
        }
        return try env.style.color(word)
    }

    /// `a`'s `key` chain worked out at `t` from `start` through its link `last`: each link's value, of the right
    /// kind, is the next link's `pose`. `place` is what a link of a key other than `at` reads as `place`. `now` is
    /// the frame being drawn, whose values are kept in the pass's `MomentMemo` by link and whose readers read as the
    /// thing does now; not `now` is a moment's, whose readers read as a moment does.
    /// Under a clock the formula's `t` is the thing's own time, and a moment it names is a moment on that clock,
    /// mapped to the scene's by the clock's line, so `ago` wraps through a loop; readers and the memo stay on the
    /// scene's time.
    func runChain(_ a: Actor, key: String, through last: Int, at t: Double, from start: Bingo.Value, place: Bingo.Value?, strict: Bool, now: Bool) throws -> Bingo.Value {
        guard let chain = a.frame[key], last >= 0 else { return start }
        let keyIndex = Scene.frameKeys.firstIndex(of: key)!
        let spec = Scene.frameKeyTable[keyIndex]
        let lt = ownTime(a, t)
        let clocked = a.underClock
        let memo = now ? a.target.flatMap { thing in MomentMemo.current.map { ($0, thing) } } : nil
        var value = start
        for (k, kept) in chain.prefix(last + 1).enumerated() {
            let given = value
            let got: Bingo.Value
            let slot = memo.map { MomentMemo.Key(thing: $0.1, key: keyIndex, link: k, t: t.bitPattern) }
            let there = key == "at" ? given : place
            // A value that outlives the pass is kept in the scene under its stamp; any other in the pass's memo.
            var stampedKey: StampedKey?
            if kept.still && a.rests && !kept.readsMaterial {
                stampedKey = StampedKey(kept: kept.id, owner: .shared(pose: Bits(given), place: there.map(Bits.init)), stamp: .whole, strict: strict, moment: false)
            } else if let x = a.target {
                let stamp = stamp(of: kept, thing: x, key: keyIndex, link: k, at: t)
                if stamp.outlivesPass {
                    stampedKey = StampedKey(kept: kept.id, owner: .thing(x, key: keyIndex, link: k), stamp: stamp, strict: strict, moment: !now && kept.readsThings)
                }
            }
            var held: Bingo.Value?
            if let stampedKey, let known = stamped.get(stampedKey) {
                if case .shared = stampedKey.owner {
                    held = known.value
                } else if (!kept.readsPose || known.pose == given) && (!kept.readsPlace || known.place == there) {
                    held = known.value
                }
            }
            if let held {
                got = held
            } else if let memo, let slot, let known = memo.0.values[slot] {
                got = known
            } else { do {
                FormulaCount.count()
                // A behavior's `during` window holds the link's own time; under no clock its readers read at the held
                // time too, and under a clock at the movie's time unheld.
                let heldLocal = kept.window.map { min(max(lt, $0.lowerBound), $0.upperBound) } ?? lt
                let heldTime = kept.window != nil && !clocked ? heldLocal : t
                let lt = heldLocal, t = heldTime
                let read: (Bingo.Read) throws -> Bingo.Value = now
                    ? { try self.read($0, for: kept, reader: a, at: t) }
                    : { Scene.isFixed($0.what) ? try self.readFixed($0, for: kept, own: a.target) : try self.read($0, for: kept, parent: a.parent, at: t, moment: true) }
                // A formula that reads a param its use moves is given the param's value in this frame, and in a moment.
                let moves = !kept.params.isEmpty
                let use = moves ? a.paramUse ?? -1 : -1
                // A `let` it reads that hangs only on those params is stamped at the scene's time, which the params'
                // stretches are in, through the pass's memo for the length of this formula alone; under a clock, by
                // the moment alone.
                let stamps = use >= 0 && !a.underClock && !letSpans.isEmpty
                    ? kept.scope.frameLets.flatMap { letSpans[LetSpansKey(lets: ObjectIdentifier($0), use: use)] } : nil
                let letMemo = stamps == nil ? nil : FrameLetMemo.current
                let outer = letMemo.map { ($0.stamps, $0.stampTime, $0.stampLocal) }
                if let letMemo {
                    letMemo.stamps = stamps
                    letMemo.stampTime = t
                    letMemo.stampLocal = lt.bitPattern
                }
                defer { if let letMemo, let outer { (letMemo.stamps, letMemo.stampTime, letMemo.stampLocal) = outer } }
                let param = moves ? paramResolver(for: a, at: t, strict: strict) : nil
                // A formula with a routine is worked out flat where the flat program can, and on the tree where it yields.
                if let flat = kept.flat, let v = flat.run(kept, t: lt, pose: given, place: there, strict: strict, use: use, param: param) {
                    got = v
                } else {
                    got = try kept.evaluate(t: lt, pose: given, place: there, read: read, strict: strict,
                                            param: param, use: use, moment: { w in
                        let u = clocked ? self.sceneMoment(a, local: w, t: t, lt: lt) : w
                        let readsPlace = kept.readsPlace
                        let pose = kept.readsPose || (key == "at" && readsPlace) ? self.chainValue(a, key: key, through: k - 1, at: u) : given
                        let there: Bingo.Value? = key == "at" ? pose : (readsPlace ? self.chainValue(a, key: "at", through: Int.max, at: u) : place)
                        return (pose: pose, read: { Scene.isFixed($0.what) ? try self.readFixed($0, for: kept, own: a.target) : try self.read($0, for: kept, parent: a.parent, at: u, moment: true, own: a.target) }, names: [:], place: there)
                    }, momentParam: moves ? { w in self.paramResolver(for: a, at: clocked ? self.sceneMoment(a, local: w, t: t, lt: lt) : w, strict: strict) } : nil,
                    momentTime: clocked ? { w in self.ownTime(a, self.sceneMoment(a, local: w, t: t, lt: lt)) } : nil)
                }
                if let memo, let slot { memo.0.values[slot] = got }
                if let stampedKey {
                    if case .shared = stampedKey.owner {
                        stamped.set(stampedKey, (nil, nil, got))
                    } else {
                        stamped.set(stampedKey, (kept.readsPose ? given : nil, kept.readsPlace ? there : nil, got))
                    }
                }
            } catch let failure as Bingo.Failure {
                guard strict else { continue }
                throw LivenError("`\(kept.path)` is `\(kept.text)`: \(failure)")
            } }
            if spec.value.accepts(got) {
                value = got
            } else {
                guard strict else { continue }
                throw LivenError("`\(kept.path)` is `\(kept.text)`: \(spec.value.wanted) for `frame.\(key)`, not \(got.kind) (\(got))")
            }
        }
        return value
    }

    /// A shape's outline in the frame at `t`, as it stands then, and the rule it is filled by; nil while it is not in
    /// the frame. A morphing path's is its outline now, and a boolean path's what its operands make.
    func frameOutline(_ n: Int, _ t: Double, wobbled: Bool = false, memo: WobbleMemo? = nil) -> (path: CGPath, rule: CGPathFillRule)? {
        // What has stopped keeps its outline, unless a hand bends it now.
        if let kept = restPoses?.outline(n, t), !wobbled || (wobble(n, at: t, memo: memo)?.amplitude ?? 0) == 0 { return kept }
        guard actors[n].shape is Outlined, let (p, _) = framePose(actors[n], t), let outlined = framedShape(actors[n], p) as? Outlined else { return nil }
        var rule = CGPathFillRule.winding
        var path = p.path ?? (clipOnly.contains(n) ? clipOnlyOutline(n, p, t) : outlined.outline(w: p.w, h: p.h, geometry: lineScale(actors[n], p, t).geometry))
        // A line of text that is typing on gives the outline of the letters it shows.
        if let word = outlined as? Word, let shown = typed(actors[n], t), shown < word.text.count { path = word.outline(h: p.h, shown: shown) }
        if let shape = outlined as? PathShape {
            rule = shape.op == nil ? shape.rule : .winding
            if let o = p.outline { path = shape.outline(o, w: p.w, h: p.h, geometry: lineScale(actors[n], p, t).geometry) }
        }
        // Bent by the hand its body is drawn by, before it is placed, so its edge, a clip and a trace bend as it does.
        if wobbled, let hand = wobble(n, at: t, memo: memo) { path = hand.displace(path) }
        guard let placed = Scene.placed(path, by: p) else { return nil }
        return (placed, rule)
    }

    /// An outline about its box's center, placed in the frame as a shape at `p` is drawn.
    static func placed(_ path: CGPath, by p: Pose) -> CGPath? {
        var place = p.isPlain ? CGAffineTransform(translationX: p.x, y: p.y).rotated(by: p.tilt * .pi / 180) : p.frameMatrix(group: false)
        return path.copy(using: &place)
    }

    /// Where an actor is in the frame at `t`: its pose in its group's space, mapped through the group's pose in the
    /// frame, and so on up. Nil while it, or any group it is in, is not in the frame; and it has no time at rest
    /// while a group it is in is still in flight.
    ///
    /// An untilted group adds without rotating and an unscaled one without multiplying, which keeps the arithmetic
    /// of the same shapes placed one by one.
    ///
    /// In a pass of a scene that keeps frames, the answer is kept in the pass's `PoseMemo` by `a.target`: so `a` is
    /// always one of the scene's own actors or groups (`actors[…]`, `groups[…]`, `actor(x)`), never a copy changed.
    func framePose(_ a: Actor, _ t: Double) -> (Pose, Double?)? {
        guard keepsFrames, let x = a.target, let memo = PoseMemo.current else { return workedFramePose(a, t) }
        let key = PoseMemo.FrameKey(scene: ObjectIdentifier(self), thing: x, t: t.bitPattern)
        if let known = memo.frame[key] { return known }
        let pose = workedFramePose(a, t)
        memo.frame[key] = .some(pose)
        return pose
    }

    /// `framePose` worked out.
    private func workedFramePose(_ a: Actor, _ t: Double) -> (Pose, Double?)? {
        if let kept = restPoses?.inFrame(a, t) { return kept.map { ($0.pose, $0.landing.map { ownTime(a, t) - $0 }) } }
        if case .group(let g)? = a.target, let h = heldFlat[g] { return heldFlatPose(a, h, t) }
        guard let (l, since) = pose(a, t) else { return nil }
        guard let i = a.parent else { return (l, since) }
        guard let (g, groupSince) = groupPose(i, t) else { return nil }
        // A path built by `op` stands where its operands do, already in the frame: its group adds its fade alone.
        if (a.shape as? PathShape)?.op != nil {
            var p = l
            p.alpha *= g.alpha
            return (p, groupSince == nil ? nil : since)
        }
        return (Scene.mapped(l, through: g, group: a.shape == nil), groupSince == nil ? nil : since)
    }

    /// Group `i`'s pose in the frame at `t`, worked out once in a paint (`PoseMemo`) however many shapes under it ask:
    /// through `framePose`'s memo in a scene that keeps frames.
    func groupPose(_ i: Int, _ t: Double) -> (Pose, Double?)? {
        if keepsFrames { return framePose(groups[i], t) }
        guard let memo = PoseMemo.current else { return framePose(groups[i], t) }
        let key = PoseMemo.Key(scene: ObjectIdentifier(self), group: i, t: t.bitPattern)
        if let known = memo.poses[key] { return known }
        let pose = framePose(groups[i], t)
        memo.poses[key] = .some(pose)
        return pose
    }

    /// A pose in a group's space, taken into the space the group stands in by the group's pose there. `group` says
    /// whether the pose is a group's, whose `w` and `h` are its scale.
    ///
    /// A group of one scale and one turn keeps today's arithmetic; any other, or a pose already carrying a matrix,
    /// composes the two placements into the child's `matrix`, with `x`, `y` and `tilt` where it puts the box's
    /// center and its first axis, and `w`, `h` the child's own.
    static func mapped(_ l: Pose, through g: Pose, group: Bool) -> Pose {
        var p = l
        guard l.matrix == nil, similarity(g) else {
            let m = l.frameMatrix(group: group).concatenating(g.frameMatrix(group: true))
            p.matrix = m
            if !group, l.matrix == nil { p.own = Scene.placement(l, group: false) }
            p.x = Double(m.tx)
            p.y = Double(m.ty)
            p.tilt = atan2(Double(m.b), Double(m.a)) * 180 / .pi
            p.alpha = l.alpha * g.alpha
            return p
        }
        let s = g.w
        if g.tilt == 0 && s == 1 {
            p.x = g.x + l.x
            p.y = g.y + l.y
        } else if g.tilt == 0 {
            p.x = g.x + s * l.x
            p.y = g.y + s * l.y
        } else {
            let r = g.tilt * .pi / 180
            p.x = g.x + s * (l.x * cos(r) - l.y * sin(r))
            p.y = g.y + s * (l.x * sin(r) + l.y * cos(r))
        }
        if s != 1 {
            p.w = l.w * s
            p.h = l.h * s
            if l.px != 0 || l.py != 0 {
                p.px = l.px * s
                p.py = l.py * s
            }
        }
        p.tilt = l.tilt + g.tilt
        p.alpha = l.alpha * g.alpha
        return p
    }

    /// Where an actor stands in the frame at rest, before any act: its own place taken up through its groups' places.
    func restFrame(_ a: Actor) -> Pose {
        let pivot = a.pivot?.resolve(w: a.w, h: a.h) ?? (x: 0, y: 0)
        var p = Pose(x: a.x, y: a.y, w: a.w, h: a.h, tilt: a.tilt, alpha: a.opacity, opacity: a.opacity, skewX: a.skewX, skewY: a.skewY, px: pivot.x, py: pivot.y)
        var up = a.parent
        while let i = up {
            let g = groups[i]
            p = Scene.mapped(p, through: Pose(x: g.x, y: g.y, w: g.w, h: g.h, tilt: g.tilt, alpha: g.opacity, opacity: g.opacity, skewX: g.skewX, skewY: g.skewY), group: a.shape == nil)
            up = g.parent
        }
        return p
    }

    /// Where a move along a path has a thing once it has run `share` of the path's length, in the space the thing is
    /// written in (its group's, `parent`), and the path's direction there in degrees. Path data is laid from `start`,
    /// where the thing stood as the move began. A named track is followed as it is drawn at `t`, its own moves,
    /// size and morph included, or where it stands at rest while it is not in the frame.
    func travel(_ along: Along, _ share: Double, from start: (x: Double, y: Double), parent: Int?, at t: Double) -> (x: Double, y: Double, angle: Double) {
        switch along {
        case .data(let measure):
            let (q, angle) = measure.locate(share * measure.length)
            return (start.x + q.x, start.y + q.y, angle * 180 / .pi)
        case .shape(let n, let rest, _, _):
            let track = actors[n]
            let p = framePose(track, t)?.0 ?? restFrame(track)
            var measure = rest
            if let path = track.shape as? PathShape, p.outline != nil || p.w != track.w || p.h != track.h {
                // Its corners rounded at the scale its outline is drawn at, so the track is the outline drawn.
                measure = PathMeasure(path.outline(p.outline ?? path.data, w: p.w, h: p.h, geometry: lineScale(track, p, t).geometry))
            }
            if let word = track.shape as? Word, p.h != track.h { measure = PathMeasure(word.outline(w: p.w, h: p.h)) }
            let (q, angle) = measure.locate(share * measure.length)
            var x: Double, y: Double, degrees: Double
            if p.isPlain {
                let r = p.tilt * .pi / 180
                x = p.x + q.x * cos(r) - q.y * sin(r); y = p.y + q.x * sin(r) + q.y * cos(r)
                degrees = angle * 180 / .pi + p.tilt
            } else {
                // Through the track's whole transform, as it is drawn.
                let m = p.frameMatrix(group: false)
                let f = CGPoint(x: q.x, y: q.y).applying(m)
                x = Double(f.x); y = Double(f.y)
                degrees = Scene.turned(angle * 180 / .pi, through: m)
            }
            // From the frame into the thing's group's space.
            if let i = parent {
                let g = framePose(groups[i], t)?.0 ?? restFrame(groups[i])
                if Scene.similarity(g) {
                    let back = -g.tilt * .pi / 180
                    let dx = (x - g.x) / g.w, dy = (y - g.y) / g.w
                    x = dx * cos(back) - dy * sin(back)
                    y = dx * sin(back) + dy * cos(back)
                    degrees -= g.tilt
                } else {
                    let back = g.frameMatrix(group: true).inverted()
                    let l = CGPoint(x: x, y: y).applying(back)
                    x = Double(l.x); y = Double(l.y)
                    degrees = Scene.turned(degrees, through: back)
                }
            }
            return (x, y, degrees)
        }
    }

    /// The scale an actor's groups give it at rest.
    func restScale(_ a: Actor) -> Double {
        var s = 1.0
        var up = a.parent
        while let i = up {
            s *= abs(groups[i].w)
            up = groups[i].parent
        }
        return s
    }

    /// Whether an actor says `hide = true`, or a group it is in does at any depth.
    func hidden(_ a: Actor) -> Bool { a.hide || above(a).contains { groups[$0].hide } }

    /// Whether an actor says `lock = true`, or a group it is in does at any depth.
    func locked(_ a: Actor) -> Bool { a.lock || above(a).contains { groups[$0].lock } }

    /// Whether an actor came from an `each`, its own or a group's it is in at any depth.
    func copied(_ a: Actor) -> Bool { a.copy != nil || above(a).contains { groups[$0].copy != nil } }

    /// Whether a group an actor is in, at any depth, is a copy after the first: a thing the file writes once,
    /// drawn again there.
    func inLaterCopy(_ a: Actor) -> Bool { above(a).contains { (groups[$0].copy?.index ?? 0) > 0 } }

    /// The groups an actor is in, nearest first. A cast member drawn alone is the file on show, so the use that places it,
    /// hidden or locked in the scene or not, is not among them.
    private func above(_ a: Actor) -> [Int] {
        var out: [Int] = [], up = a.parent
        while let i = up, out.count <= groups.count {
            if env.alone == nil || groups[i].castMember == nil { out.append(i) }
            up = groups[i].parent
        }
        return out
    }

    func groundAlpha(_ t: Double) -> Double {
        guard let clearAt else { return 1 }
        return 1 - clamp((t - clearAt) / env.style.motion.clear)
    }

    /// Each shape's place in a frame's order: the inverse of the permutation `drawOrder` gives.
    static func places(_ order: [Int]) -> [Int] {
        var place = [Int](repeating: 0, count: order.count)
        for (k, n) in order.enumerated() { place[n] = k }
        return place
    }

    /// `echoStarts` and `edgeStarts` for a frame drawn in `order`: each echo group before the shape under it, not
    /// hidden, drawn first, outermost first, and each edged shape's edge before the first such shape of its group, or
    /// before itself in none, the edges at one start in the frame's order.
    func frameStarts(_ order: [Int]) -> (echo: [Int: [Int]], edge: [Int: [Int]], contact: [Int: [Target]]) {
        frameStarts(places: Scene.places(order))
    }

    func frameStarts(places place: [Int]) -> (echo: [Int: [Int]], edge: [Int: [Int]], contact: [Int: [Target]]) {
        // Worked out once a group: a cast drawn with `edge` edges most of its shapes, and they share a few groups.
        var firsts: [Int: Int?] = [:]
        func first(under g: Int) -> Int? {
            if let known = firsts[g] { return known }
            let n = actors.indices.filter { isUnder($0, group: g) && !hidden(actors[$0]) }.min { place[$0] < place[$1] }
            firsts[g] = .some(n)
            return n
        }
        var echo: [Int: [Int]] = [:], edge: [Int: [Int]] = [:]
        for i in echoGroups {
            if let n = first(under: i) { echo[n, default: []].append(i) }
        }
        for e in edgedShapes.sorted(by: { place[$0] < place[$1] }) {
            edge[actors[e].parent.flatMap(first(under:)) ?? e, default: []].append(e)
        }
        var contact: [Int: [Target]] = [:]
        for o in contactOwners {
            if let start = contactShapes(o).min(by: { place[$0] < place[$1] }) { contact[start, default: []].append(o) }
        }
        return (echo, edge, contact)
    }

    /// The light of an actor's cell at `t`, for a `tuck` with `light`: its rect in the frame and how lit it is, up as
    /// its shape arrives, held, then down with every other cell's on one clock. Nil while it is dark. The frame it
    /// is drawn in is fixed, so the camera under it must be still until it is out.
    func light(_ a: Actor, _ t: Double) -> (rect: CGRect, lit: Double)? {
        guard let k = a.tuck, k.light, let allIn else { return nil }
        let arrive = k.at + a.index * k.stagger + k.dur
        let lit = clamp((t - (arrive - 0.12)) / 0.12) * (1 - clamp((t - allIn) / Scene.glow))
        guard lit > 0 else { return nil }
        return (CGRect(x: k.cell[0] - 6, y: k.cell[1] - 6, width: k.cell[2] + 12, height: k.cell[3] + 12), lit)
    }

    /// The blur of a cell's light, in the picture's pixels at scale 1.
    static let lightBlur = 18.0

    /// The shapes whose box a contact shadow is found from: a shape's own, or each shape under a group or a use
    /// that is not hidden and not its label, in the file's order. A contact owner's are listed once at load.
    func contactShapes(_ o: Target) -> [Int] {
        if let listed = contactShapeList[o] { return listed }
        switch o {
        case .shape(let n): return [n]
        case .group(let g): return actors.indices.filter { isUnder($0, group: g) && !hidden(actors[$0]) && !actors[$0].isLabel }
        }
    }

    /// A thing's contact shadow at `t`, its outline in the frame and its color, or nil where it draws none: an
    /// ellipse as wide as its footprint, the box its drawn shapes' outlines make in its lowest `ContactShadow.foot` of
    /// its height (a clipped one's cut to its clip's), and `ContactShadow.spread` of its height wider, as deep and
    /// moved across by the light's lean as `ContactShadow` says, laid on the floor's outline, in the floor's shade at
    /// the thing's alpha. A thing under `ContactShadow.least` tall draws none. `on` is the floor where the shadow
    /// lies on the floor's plane rather than the thing's, nil where the two are one. Once the thing and its floor
    /// have stopped it is worked out once and kept (`ContactKeep`).
    func contact(_ o: Target, at t: Double) -> (path: CGPath, color: CGColor, on: Int?)? {
        if let settle = contactSettle(o), t > settle {
            return contactKept.answer(o) { workedContact(o, at: t) }
        }
        return workedContact(o, at: t)
    }

    /// When the contact shadow of `o` stops changing: the latest frame settle of its shapes and its floor, nil where
    /// none is kept, for a thing with a clip, one that never stops or a scene whose poses are worked out afresh; −∞ for a
    /// thing and floor that never move.
    func contactSettle(_ o: Target) -> Double? {
        guard let rest = restPoses, let floor = actor(o).floor else { return nil }
        var settle = rest.shapeFrame[floor]
        // A member in depth's shadow does not read the camera, so a camera that moves leaves it kept.
        if let forms = formShadowSettles[o] {
            settle = max(settle, forms)
            return settle < .infinity ? settle : nil
        }
        for n in contactShapes(o) {
            guard actors[n].clip == nil else { return nil }
            settle = max(settle, rest.shapeFrame[n])
        }
        return settle < .infinity ? settle : nil
    }

    /// A thing's contact shadow at `t`, worked out.
    func workedContact(_ o: Target, at t: Double) -> (path: CGPath, color: CGColor, on: Int?)? {
        ContactCount.count()
        let owner: Actor
        switch o {
        case .shape(let n): owner = actors[n]
        case .group(let g): owner = groups[g]
        }
        guard let floor = owner.floor, let ink = owner.contactInk else { return nil }
        // A member in depth casts the true shadow of its forms rather than an ellipse.
        if case .group(let g) = o, useRigs[g] != nil { return formShadows(o, owner: owner, floor: floor, ink: ink, at: t) }
        var box = CGRect.null, alpha = 0.0, boxes: [CGRect] = []
        for n in contactShapes(o) {
            guard let (p, _) = framePose(actors[n], t), p.alpha > 0, !dark(actors[n], t), let (path, _) = frameOutline(n, t) else { continue }
            // What it draws: a clipped shape only as far as its clip reaches.
            var drawn = path.boundingBoxOfPath
            if let c = actors[n].clip, let parts = clipParts(c, t) {
                drawn = drawn.intersection(parts.reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) })
            }
            if drawn.isNull { continue }
            box = box.union(drawn)
            boxes.append(drawn)
            alpha = max(alpha, p.alpha)
        }
        guard !box.isNull, box.height >= ContactShadow.least, alpha > 0, let (ground, rule) = frameOutline(floor, t) else { return nil }
        // Its footprint: what it draws in its lowest share, so a plant's shadow is its pot's and not its leaves'.
        let rise = ContactShadow.foot * box.height
        let band = CGRect(x: box.minX, y: box.maxY - rise, width: box.width, height: rise)
        let foot = boxes.reduce(CGRect.null) { $0.union($1.intersection(band)) }
        let w = (foot.isNull ? box.width : foot.width) + ContactShadow.spread * box.height
        let mid = foot.isNull ? box.midX : foot.midX
        let size = min(w, box.height), deep = ContactShadow.depth * size
        // Where the thing and its floor stand on one plane, the ellipse is laid under its foot there. Where they do
        // not, it is laid on the floor's plane at the place there nearest its foot, leaning along the light laid on
        // that plane, and drawn on the floor. Both are read as they stand with no camera turning them, so a
        // billboard's shadow lies where it stands however the camera moves round it.
        var center = CGPoint(x: mid, y: box.maxY), across = 0.0, on: Int? = nil
        if let x = owner.target, !onePlane(x, .shape(floor), at: t) {
            let foot = restingWorld(x, at: t).applied(to: Point3(mid, box.maxY, 0))
            let laid = restingWorld(.shape(floor), at: t)
            guard let foot, let back = laid.inverse, let o = laid.applied(to: Point3(0, 0, 0)),
                  let normal = laid.applied(to: Direction3(0, 0, 1)).unit, let plane = Plane(through: o, normal: normal),
                  let there = back.applied(to: plane.nearest(to: foot)) else { return nil }
            center = CGPoint(x: there.x, y: there.y)
            let from = back.applied(to: Direction3(owner.light?.from ?? SceneLight.defaultFrom)).vector
            across = (Scene.frameAway(from)?.dx ?? 0) * ContactShadow.lean * size
            on = floor
        } else {
            across = (frameAway(owner, at: t)?.dx ?? 0) * ContactShadow.lean * size
        }
        let ellipse = CGPath(ellipseIn: CGRect(x: center.x + across - w / 2, y: center.y - deep / 2, width: w, height: deep), transform: nil)
        let path = ellipse.intersection(ground, using: rule)
        guard !path.isEmpty, let color = (try? env.style.color(ink, alpha))?.pulled(by: owner.pull) else { return nil }
        return (path, color, on)
    }

    /// A plane's lamp at `t`: its steps, outermost first, each a disc about the lamp of its radius laid on the
    /// plane's outline in the frame and filled in its share of the way from the plane's tone to the lamp's color
    /// (pulled with the plane), at the plane's alpha times its glass's. Empty where it shows none.
    func lampSteps(_ n: Int, at t: Double) -> [(path: CGPath, color: CGColor)] {
        let a = actors[n]
        guard let lamp = a.lamp, let outlined = a.shape as? Outlined, let (p, _) = framePose(a, t), p.alpha > 0, !dark(a, t) else { return [] }
        var lit = 1.0
        switch a.glass {
        case .shape(let k)?: lit = hidden(actors[k]) || dark(actors[k], t) ? 0 : (framePose(actors[k], t)?.0.alpha ?? 0)
        case .group(let k)?: lit = groups[k].hide ? 0 : (groupPose(k, t)?.0.alpha ?? 0)
        case nil: break
        }
        let paint = p.tint.map(outlined.paint.tinted) ?? outlined.paint
        guard lit > 0, case .color(let tone)? = paint.fill, let (outline, rule) = frameOutline(n, t) else { return [] }
        let warm = rgb(lamp.color).pulled(by: a.pull)
        return (1...lamp.steps).compactMap { k in
            let (radius, share) = lamp.step(k)
            let disc = CGPath(ellipseIn: CGRect(x: lamp.x - radius, y: lamp.y - radius, width: 2 * radius, height: 2 * radius), transform: nil)
            let path = disc.intersection(outline, using: rule)
            guard !path.isEmpty else { return nil }
            return (path, Ink.mix(tone, warm, share).copy(alpha: p.alpha * lit) ?? tone)
        }
    }

    /// What a shape's kind is handed to draw itself at scene time `t`, standing at `p`: its times on its own clock, so
    /// a `wave` or a `mark` inside a looping group starts its loop again each pass, and `Crop` reads its own leaving.
    func shapeFrame(_ a: Actor, _ p: Pose, since: Double?, at t: Double, shown: Int?, scale: Double, memo: WobbleMemo? = nil) -> ShapeFrame {
        var land = 0.0
        if case .fly(let e) = a.enter { land = e.land } else if case .appear(let e) = a.enter { land = e.at }
        let characters = a.shape?.characters ?? 0
        var frame = ShapeFrame(w: p.w, h: p.h, alpha: p.alpha, morph: p.morph, sinceLand: since, t: ownTime(a, t), land: land, gone: a.underClock ? localGone(a) : Scene.gone(a, groups: groups), restW: a.parent == nil ? a.w : a.w * restScale(a), typed: shown.flatMap { $0 < characters ? $0 : nil }, scale: scale, drawn: drawn(a, t, pose: p), outline: p.outline, path: p.path, draws: !a.draws.isEmpty || a.frame["draw"] != nil, hand: a.draws.contains { $0.hand }, tint: p.tint)
        // Under a group that stretches what is in it, the outline goes through the whole transform and the line
        // through the shape's own alone, so a line keeps its width however its group is scaled, flipped or skewed.
        if let m = p.matrix, let own = p.own, abs(Double(m.a * m.d - m.b * m.c)) > 1e-12 {
            frame.lineSpace = own.concatenating(m.inverted())
        }
        if a.parent.flatMap({ groups[$0].lines })?.follows == true {
            let l = lineScale(a, p, t)
            // `handed` takes out the scale a matrix gave the lines, which it no longer gives them.
            frame.lines = frame.lineSpace == nil ? l.handed : l.frame
            frame.geometry = l.geometry
        }
        if case .shape(let n)? = a.target { frame.wobble = wobble(n, at: t, memo: memo) }
        if (a.shape as? LimbShape)?.lit != nil { frame.away = away(a, p, at: t) }
        return frame
    }

    /// The direction away from `a`'s light (or, on a panel, the manner's) across the frame, unit, in the frame's
    /// space, where y runs down and the light's runs up: `unit([-from.x, from.y])`. Nil where the light has no part
    /// across the frame.
    func frameAway(_ a: Actor, at t: Double) -> CGVector? {
        var from = a.light?.from ?? SceneLight.defaultFrom
        // On a card a camera sees, the light is read across the card's own plane.
        if let x = a.target { from = lightFrom(from, on: x, at: t) }
        return Scene.frameAway(from)
    }

    /// The frame's way away from a light coming from `from`, read in the plane it lies on.
    static func frameAway(_ from: SIMD3<Double>) -> CGVector? {
        let l = (from.x * from.x + from.y * from.y).squareRoot()
        return l > 1e-12 ? CGVector(dx: -from.x / l, dy: from.y / l) : nil
    }

    /// `frameAway` in the space `a` draws its outline in under `p`, taken back through the linear part of the
    /// transform `a` is placed with.
    func away(_ a: Actor, _ p: Pose, at t: Double) -> CGVector? {
        guard let f = frameAway(a, at: t) else { return nil }
        let v = CGPoint(x: f.dx, y: f.dy)
        let m: CGAffineTransform
        if p.isPlain {
            m = CGAffineTransform(rotationAngle: -p.tilt * .pi / 180)
        } else {
            let k = p.frameMatrix(group: false)
            let linear = CGAffineTransform(a: k.a, b: k.b, c: k.c, d: k.d, tx: 0, ty: 0)
            guard abs(Double(linear.a * linear.d - linear.b * linear.c)) > 1e-12 else { return nil }
            m = linear.inverted()
        }
        let u = v.applying(m)
        let n = (Double(u.x * u.x + u.y * u.y)).squareRoot()
        return n > 1e-12 ? CGVector(dx: Double(u.x) / n, dy: Double(u.y) / n) : nil
    }

    /// The amounts a frame's things are redrawn by, kept for one `paint` call on one thread, so a thing's many
    /// outlines read its motion once. Never kept on the scene, which frames on several threads share.
    final class WobbleMemo {
        struct Key: Hashable { var thing: Target, t: Double }
        var amounts: [Key: Double] = [:]
    }

    /// The hand shape `n` is redrawn by at `t`: how far its outline strays, which shape it is and which redraw the
    /// frame is in. Nil in a style whose `wobble` is 0, for a shape that is not outlined, and for one that says
    /// `wobble = false` or is in a group or cast member use that does. The amplitude is the
    /// style's value times how much its thing is moving, from 0 at rest to 1 at a brisk motion, times the factor its
    /// lines are drawn at in its own space, where the bend is made.
    func wobble(_ n: Int, at t: Double, memo: WobbleMemo?) -> Wobble? {
        let value = env.style.drawing.wobble
        guard value > 0, actors[n].shape is Outlined, let thing = wobbleThing[n], actors[n].wobble, !above(actors[n]).contains(where: { !groups[$0].wobble }) else { return nil }
        let step = Wobble.step(at: t, fps: env.fps)
        guard let (p, _) = framePose(actors[n], t) else { return Wobble(amplitude: 0, seed: wobbleSeed[n] ?? Double(n), step: Double(step)) }
        let key = WobbleMemo.Key(thing: thing, t: t)
        let amount: Double
        if let kept = memo?.amounts[key] { amount = kept } else {
            amount = wobbleAmount(thing, at: t)
            memo?.amounts[key] = amount
        }
        return Wobble(amplitude: amount == 0 ? 0 : value * amount * lineScale(actors[n], p, t).handed, seed: wobbleSeed[n] ?? Double(n), step: Double(step))
    }

    /// How much a thing is moving at `t`, from 0 to 1: the briskest of its shapes' speed, turn and change of size
    /// over the redraw before the one `t` is in, held for the whole redraw, and 0 in a frame where none of its shapes
    /// has moved in the last quarter frame. Every pose it reads is at or before `t`, so a still and a bake that has
    /// reached `t` are never asked for a later moment.
    func wobbleAmount(_ thing: Target, at t: Double) -> Double {
        guard t > 0, let members = wobbleMembers[thing] else { return 0 }
        let fps = env.fps
        struct Stand { var x: Double, y: Double, tilt: Double, size: Double }
        func stand(_ m: Int, _ time: Double) -> Stand? {
            guard let (p, _) = framePose(actors[m], time) else { return nil }
            let k = p.frameMatrix(group: false)
            let size = sqrt(abs(p.w * p.h)) * sqrt(abs(Double(k.a * k.d - k.b * k.c)))
            return Stand(x: Double(k.tx), y: Double(k.ty), tilt: p.tilt, size: size)
        }
        func turn(_ a: Double, _ b: Double) -> Double {
            var d = (b - a).truncatingRemainder(dividingBy: 360)
            if d > 180 { d -= 360 } else if d < -180 { d += 360 }
            return abs(d)
        }
        func logSize(_ a: Stand, _ b: Stand) -> Double { a.size > 0 && b.size > 0 ? abs(log(b.size / a.size)) : 0 }
        // The rest gate: true again the moment it stops.
        let epsilon = 0.25 / fps
        let moving = members.contains { m in
            guard let a = stand(m, max(0, t - epsilon)), let b = stand(m, t) else { return false }
            return hypot(b.x - a.x, b.y - a.y) > 0.001 || turn(a.tilt, b.tilt) > 0.001 || logSize(a, b) > 1e-5
        }
        guard moving else { return 0 }
        let k = Wobble.step(at: t, fps: fps)
        let start = Wobble.start(of: k, fps: fps), span = Double(Wobble.hold(fps: fps)) / fps
        let times = [max(0, start - span), max(0, start - span / 2), start]
        var amount = 0.0
        for m in members {
            let stands = times.map { stand(m, $0) }
            for i in 0..<2 {
                let dt = times[i + 1] - times[i]
                guard dt > 0, let a = stands[i], let b = stands[i + 1] else { continue }
                let v = hypot(b.x - a.x, b.y - a.y) / dt, w = turn(a.tilt, b.tilt) / dt, s = logSize(a, b) / dt
                amount = max(amount, v / Wobble.brisk.speed, w / Wobble.brisk.turn, s / Wobble.brisk.scale)
            }
        }
        return min(1, amount)
    }

    /// The widths a shape's lines and light edge are drawn at, at `t`, standing at `p`.
    struct LineScale {
        /// The factor its lines are multiplied by in the frame's pixels.
        var frame: Double
        /// The factor handed to the shape: `frame`, or over the use's scale where the shape is drawn through a
        /// matrix that already scales its lines by about that.
        var handed: Double
        /// The factor its corners' radii are multiplied by: the use's scale where the shape is built at its size in
        /// the frame, else 1.
        var geometry: Double
        /// The light edge's width and offset, in the frame's pixels.
        var edge: Double
        var offset: [Double]
        /// The light edge's opacity, the style's at the height the thing is drawn.
        var tone: Double
    }

    /// How many times its own size group `g` stands in the frame at `t`: its width's scale where it is a similarity,
    /// else the square root of its matrix's area; 1 while it is not in the frame.
    func frameScale(ofGroup g: Int, at t: Double) -> Double {
        guard let (u, _) = groupPose(g, t) else { return 1 }
        if Scene.similarity(u) { return u.w }
        let m = u.frameMatrix(group: true)
        return sqrt(abs(Double(m.a * m.d - m.b * m.c)))
    }

    /// How wide a shape's lines and edge are drawn at `t`. Outside a cast member, or in one whose lines are in the frame's
    /// pixels, its lines are as written and its edge the style's at the cast member's height, or at the style's own. In a
    /// cast member whose lines follow its scale `s`, they are `s` times as wide; a cast member that states the height `Hd` it is
    /// drawn at holds each to the style's at the height it is drawn at, `Hd·s`, as a floor: the edge's width and
    /// offset each by its own, and the line by one factor that keeps the detail in proportion, `max(s, L(Hd·s) /
    /// L(Hd))`. A cast member taller than the style's `[drawing]` height `R` reads the line's floor as a thing of height `R`
    /// drawn at its scale would, in the proportion its own lines keep to its height: `max(s, L(R·s) / L(R) · R / Hd)`.
    /// A tall thing's parts are small for its height, and its lines are already fine for it: a person 416 px tall
    /// drawn at 96 has a head 30 px across, which the lines of a thing 96 px tall would block up.
    func lineScale(_ a: Actor, _ p: Pose, _ t: Double) -> LineScale {
        if let kept = restPoses?.lines(a, t) { return kept }
        let d = env.style.drawing
        guard let g = a.parent, let lines = groups[g].lines else {
            return LineScale(frame: 1, handed: 1, geometry: 1, edge: d.edge, offset: d.edgeOffset, tone: d.edgeTone)
        }
        guard lines.follows else {
            return LineScale(frame: 1, handed: 1, geometry: 1, edge: lines.height.map(d.edge(at:)) ?? d.edge, offset: lines.height.map(d.edgeOffset(at:)) ?? d.edgeOffset, tone: lines.height.map(d.edgeTone(at:)) ?? d.edgeTone)
        }
        let s = frameScale(ofGroup: g, at: t)
        var k = s, edge = d.edge * s, offset = d.edgeOffset.map { $0 * s }, tone = d.edgeTone
        if let hd = lines.height {
            let h = hd * s, r = min(hd, d.height)
            k = max(s, d.line(at: r * s) / d.line(at: r) * r / hd)
            edge = max(d.edge(at: hd) * s, d.edge(at: h))
            offset = zip(d.edgeOffset(at: hd), d.edgeOffset(at: h)).map { max($0 * s, $1) }
            tone = d.edgeTone(at: h)
        }
        guard s > 0 else { return LineScale(frame: k, handed: k, geometry: 1, edge: edge, offset: offset, tone: tone) }
        return p.matrix == nil ? LineScale(frame: k, handed: k, geometry: s, edge: edge, offset: offset, tone: tone)
            : LineScale(frame: k, handed: k / s, geometry: 1, edge: edge, offset: offset, tone: tone)
    }

    /// A shot's card in `rect`: the style's second ground where it has one, else its ground, a rule inset 24 px in
    /// the label's color at 0.4, and three lines centered about the rect's middle in the style's face and the label's
    /// color: `<number> · <NAME>`, the first words in quotation marks where there are any, and the length.
    /// With `note`, the card of a drawn shot that holds nothing yet, its note stands in the first words' place. A
    /// footage shot's card says Footage under its name, with its note, before the first words. What it is made of:
    /// its ground and its ink as hex, its lines of type, each with its size, the room a line is fitted to and the gap
    /// between two.
    struct Card {
        var fill: String, ink: String
        var lines: [(String, CGFloat)]
        var room: Double, gap: Double
    }

    func card(_ shot: Shots.Shot, in rect: CGRect, note: Bool = false) -> Card {
        let style = env.style
        let onSecond = style.ground.second != nil
        let fill = (try? style.hex(style.ground.second ?? style.ground.color)) ?? style.ground.color
        let ink = (try? style.hex(onSecond ? (style.label.second ?? style.label.color) : style.label.color)) ?? "#ffffff"
        let m = min(rect.width, rect.height)
        var lines = [("\(shot.number) · \(shot.name.uppercased())", m / 14)]
        if shot.kind == .footage {
            let said = shot.note.flatMap { $0.isEmpty ? nil : $0 }
            lines.append((said.map { "Footage: \($0)" } ?? "Footage", m / 20))
            if !shot.firstWords.isEmpty { lines.append(("\u{201C}\(shot.firstWords)\u{201D}", m / 24)) }
        } else if note {
            if let text = shot.note, !text.isEmpty { lines.append((text, m / 24)) }
        } else if !shot.firstWords.isEmpty {
            lines.append(("\u{201C}\(shot.firstWords)\u{201D}", m / 24))
        }
        lines.append((NarrationWords.time(shot.length), m / 24))
        return Card(fill: fill, ink: ink, lines: lines, room: Double(rect.width) - 2 * (24 + m / 28), gap: m / 28)
    }

    /// A line of a card or a slate as it is set: where its origin stands, the left end of its baseline, and how many
    /// times its size it is drawn to fit.
    struct SetLine {
        var line: CTLine
        var font: CTFont
        var x: Double, baseline: Double
        var fit: Double
    }

    /// Where each line of type is set, each `(text, size)` in the style's face and `ink`, each centered on `rect`'s
    /// middle line and the block centered about its middle, on a canvas that counts down from the top. A line wider
    /// than `room`, a long quote on a split's half, is set smaller to fit; each line's box is its ascent and descent,
    /// with `gap` between lines.
    func laidLines(_ lines: [(String, CGFloat)], ink: String, centeredIn rect: CGRect, room: Double, gap: Double) -> [SetLine] {
        let set = lines.map { text, size -> (CTLine, CTFont, Double, Double, Double, Double) in
            let font = env.type(size) as CTFont
            let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [
                NSAttributedString.Key(kCTFontAttributeName as String): font,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): rgb(ink),
            ]))
            var ascent: CGFloat = 0, descent: CGFloat = 0
            let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
            let fit = width > room ? room / width : 1
            return (line, font, width * fit, Double(ascent) * fit, Double(descent) * fit, fit)
        }
        let total = set.reduce(0) { $0 + $1.3 + $1.4 } + gap * Double(set.count - 1)
        var top = rect.midY - total / 2
        var out: [SetLine] = []
        for (line, font, width, ascent, descent, fit) in set {
            let baseline = top + ascent
            out.append(SetLine(line: line, font: font, x: rect.midX - width / 2, baseline: baseline, fit: fit))
            top = baseline + descent + gap
        }
        return out
    }

    /// A split shot's half of the frame, on its side (`Shots.half(of:width:height:)`); nil for another kind.
    func splitHalf(_ shot: Shots.Shot) -> CGRect? {
        Shots.half(of: shot, width: env.width, height: env.height)
    }

    /// The frame at `t`, its things laid on `panels` where there are any.
    public func image(at t: Double, panels: [Panel]) throws -> CGImage {
        if panels.isEmpty { return try image(at: t, scale: 1, ground: true) }
        return try MetalPainter.picture(store: paintStore) { try plan(at: t, panels: panels) }
    }

    /// The frame at `t`, `scale` times its size. The ground a moment has is the ground as it stands then, partly
    /// clear if it is clearing; with `ground` false none is drawn, and the shapes keep the shadows they have.
    public func image(at t: Double, scale: Double, ground: Bool) throws -> CGImage {
        try MetalPainter.picture(store: paintStore) { try plan(at: t, scale: scale, ground: ground, store: paintStore) }
    }

    /// Each move along a named track whose traveler does not stand at the track's start as the move begins, so it
    /// jumps there: a note `liven check` gives, never a refusal.
    var trackNotes: [String] {
        var out: [String] = []
        for a in groups + actors {
            for m in a.moves {
                guard let along = m.along, case .shape(_, _, let key, let name) = along else { continue }
                let leave = m.at + a.index * m.stagger
                // A thing under a clock starts the move at its first pass's scene time.
                guard let at = a.underClock ? firstPassScene(leave, for: a) : leave, let (p, _) = pose(a, at) else { continue }
                let start = travel(along, 0, from: (p.x, p.y), parent: a.parent, at: at)
                let gap = hypot(start.x - p.x, start.y - p.y)
                if gap > 0.5 {
                    out.append("\(key) names `\(name)`, whose start is \(Int(gap.rounded())) px from where it stands as the move starts")
                }
            }
        }
        return out
    }

    /// The shot list, where the scene is written as a movie with shots.
    public var shots: Shots? { env.shots }

    /// Whether `lo` and `hi` lie in one quiet span, so every time between them shows one picture.
    public func holdsPicture(from lo: Double, to hi: Double) -> Bool {
        guard let span = changeSpans.span(at: lo) else { return false }
        return changeSpans.span(at: hi) == span
    }

    /// Each sprite's face, for a sprite whose cast member has one, in the order the sprites are written.
    public var faces: [FaceListing] { expandedFaces.map(FaceListing.init) }

    public var summary: [String] {
        func s(_ x: Double) -> String { String(format: "%.2f", x) }
        var out = ["style \(env.style.name), \(Int(env.width)) × \(Int(env.height)) at \(Int(env.fps)) fps, \(frames) frames, to \(s(until)) s"]
        if let shots = env.shots { out.append(shots.summaryLine) }
        if let line = env.referral?.summary { out.append(line) }
        if let line = SceneCamera.summary(movie: env.camera, shots: env.shotCameras) { out.append(line) }
        if let shutter { out.append(shutter.line) }
        if let line = jauntLine { out.append(line) }
        // How many distinct pictures the movie shows: after the shots and the referral, whose places are read.
        if !isStill { out.append("pictures: \(Set(frameKeys).count) in \(frames) frames") }
        if !beats.isEmpty {
            let cued = Set(env.cuedBeats)
            out.append("markers: " + beats.sorted { $0.value < $1.value }.map { "\($0.key) \(s($0.value))\(cued.contains($0.key) ? " (cued)" : "")" }.joined(separator: ", "))
        }
        for e in env.data.entries { out.append("data \(e.name): \(e.list.described), \(e.source.described)") }
        func acts(_ a: Actor) -> String {
            var acts: [String] = []
            // A go is said by what it does to the thing: to a thing of a face, the expression it sets.
            var facial = a.rig?.name == "eyes"
            if case .shape(let n) = a.target, isFaceShape(n) { facial = true }
            func went(_ go: SceneSchedule.GoUse) -> String {
                guard facial, let face = go.face else { return "goes to \(go.state) " }
                return face == "face" ? "changes face " : "goes to \(face) "
            }
            switch a.enter {
            case .still: acts.append("there from 0")
            case .fly(let e): acts.append("lands \(s(e.land))")
            case .appear(let e): acts.append("appears \(s(e.at))")
            }
            for m in a.moves { acts.append((m.state.map(went) ?? "moves ") + s(m.at + a.index * m.stagger) + (m.gone ? " and goes" : "")) }
            for c in a.accents { acts.append("accents \(s(c.at + a.index * c.stagger))") }
            for d in a.draws { acts.append("\(d.to < d.from ? "erases" : "draws") \(s(d.at + a.index * d.stagger))") }
            if let k = a.tuck { acts.append("tucks \(s(k.at + a.index * k.stagger))") }
            if let e = a.exit { acts.append("exits \(s(e.at))") }
            if let b = a.blink { acts.append("blinks \(s(b.at))") }
            if let y = a.type { acts.append("types \(s(y.at))") }
            let framed = Scene.frameKeys.filter { a.frame[$0]?.isEmpty == false }
            if !framed.isEmpty { acts.append("in each frame: " + framed.joined(separator: ", ")) }
            return acts.joined(separator: ", ")
        }
        for d in diagrams {
            let acts = groups.first { $0.name == d.id }.map(acts) ?? ""
            out.append("  diagram \(d.id) (\(d.form), \(d.parts) parts): \(acts)")
        }
        for g in groups where !diagramThings.contains(g.name) {
            let notes = [g.castMember.map { "sprite of \($0)" }, g.rig.map { "\($0.isSlot ? "slot" : "part") \($0.name) of \($0.castMember)" }, g.parent.map { "in \(groups[$0].name)" }, g.clock?.summary, g.copy.map { "copy \($0.index + 1) of \($0.count)" }, g.hide ? "hide" : nil, g.lock ? "lock" : nil].compactMap { $0 }
            out.append("  group \(g.name)\(notes.isEmpty ? "" : " (\(notes.joined(separator: ", ")))"): \(acts(g))")
        }
        for a in actors where !diagramThings.contains(a.name) {
            let notes = [a.parent.map { "in \(groups[$0].name)" }, a.copy.map { "copy \($0.index + 1) of \($0.count)" }, a.hide ? "hide" : nil, a.lock ? "lock" : nil].compactMap { $0 }
            out.append("  \(a.name)\(notes.isEmpty ? "" : " (\(notes.joined(separator: ", ")))"): \(acts(a))")
        }
        let tracks = trackNotes
        if !tracks.isEmpty {
            out.append("note: things that jump to the track they travel along as the move starts (the movie draws as it is):")
            out += tracks.map { "  " + $0 }
        }
        if !goNotes.isEmpty {
            out.append("note: things a `go` moves while another of their moves runs (the movie draws as it is):")
            out += goNotes.map { "  " + $0 }
        }
        if !rigNotes.isEmpty {
            out.append("note: poses and gestures asked of sprites drawn in a smaller form, which rests (the movie draws as it is):")
            out += rigNotes.map { "  " + $0 }
        }
        if !namingNotes.isEmpty {
            out.append("note: names that say nothing; give each thing an `id` that says what it is, such as `ivory-die` (the movie draws as it is):")
            out += namingNotes.map { "  " + $0 }
        }
        let restated = BingoLint.notes(bingoBlocks)
        if !restated.isEmpty {
            out.append("note: functions that declare again what Bingo has built in; a file calls the built-in (the movie draws as it is):")
            out += restated.map { "  " + $0 }
        }
        if !stagingNotes.isEmpty {
            out.append("note: crowded staging, which fails nothing (one thing should arrive at a time):")
            out += stagingNotes.map { "  " + $0 }
        }
        if !planeNotes.isEmpty {
            out.append("note: things that stand in depth (the movie draws as it is):")
            out += planeNotes.map { "  " + $0 }
        }
        if !diagramNotes.isEmpty {
            out.append("note: diagrams drawn with something left out, cut or over their budget (the movie draws as it is):")
            out += diagramNotes.map { "  " + $0 }
        }
        if let notes = storyboard?.notes, !notes.isEmpty {
            out.append("note: boards whose `board` names no marker inside their shot, each drawn at the frame Liven chooses (the movie draws as it is):")
            out += notes.map { "  " + $0 }
        }
        if let note = env.style.missingNote { out.append(note) }
        if let fontNote { out.append(fontNote) }
        if let narration = env.narration, narration.estimated {
            out.append("note: the narration's times are estimated from a speaking rate, not heard in a take; the cued markers move when a take is transcribed (the movie draws as it is)")
        }
        // A plain `length` shot after a pause in a heard take counts that pause twice: the speaker holds it on camera
        // and the shot adds its time after it. A silent shot covers the pause instead, and is not noted.
        if let narration = env.narration, !narration.estimated, let shots = env.shots {
            let adding = shots.shots.filter { !$0.silent && $0.given != nil && ($0.pause ?? 0) >= Shots.notedPause }
            if !adding.isEmpty {
                out.append("note: shots that add their own `length` after a pause the take already holds, so the pause is counted twice; make each a silent shot, with a `cue` on the word before the pause and `edge = \"end\"` beside its `length`, and it covers the pause and adds only what the pause lacks (the movie draws as it is):")
                out += adding.map { shot in
                    let after = shot.pauseAfter.flatMap { k in narration.words.indices.contains(k) ? narration.words[k] : nil }
                    let word = after.map { ", following \"\($0.text)\" at \(s($0.end)) s" } ?? ""
                    return "  shot.\(shot.name) adds \(s(shot.given!)) s after a \(s(shot.pause!)) s pause in the take\(word)"
                }
            }
        }
        // A silent shot whose next shot is cued later than the word after its pause holds the words between.
        if let narration = env.narration, let shots = env.shots {
            let speaking = shots.shots.filter { $0.silent && $0.broken == nil && $0.words != nil }
            if !speaking.isEmpty {
                out.append("note: silent shots that hold spoken words, since the shot after each is cued later than the word after its pause; cue that shot on the word after the pause to keep the silent shot silent (the movie draws as it is):")
                out += speaking.map { shot in
                    let w = shot.words!, said = narration.words[w.lowerBound..<min(w.upperBound, w.lowerBound + 4)].map(\.text).joined(separator: " ")
                    return "  shot.\(shot.name) holds \(w.count == 1 ? "1 word" : "\(w.count) words") from \(s(shots.videoTime(take: narration.words[w.lowerBound].start))) s (\"\(said)\(w.count > 4 ? "…" : "")\")"
                }
            }
        }
        // Words the script was rewritten into after the take, timed between heard words until the take is recorded again.
        if let narration = env.narration, !narration.estimated {
            let runs = narration.wanting
            if !runs.isEmpty {
                out.append("note: words rewritten after the take, their times estimated between the heard words either side until it is recorded again (the movie draws as it is):")
                out += runs.map { run in
                    let said = narration.words[run.prefix(4)].map(\.text).joined(separator: " ") + (run.count > 4 ? "…" : "")
                    return "  words at \(NarrationWords.time(narration.words[run.lowerBound].start)) (\"\(said)\") were rewritten after the take: record it again there"
                }
            }
        }
        return out
    }
}
