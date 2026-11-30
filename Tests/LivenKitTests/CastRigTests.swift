import XCTest
@testable import LivenKit

/// The built-in cast's contract: a member of one name in `tooled`, `default` and `neomod` carries the same label,
/// params, parts, slots, poses and gestures, the names `docs/liven.md` lists under "The built-in cast's rigs", so one
/// scene that moves the cast by name loads in any of them.
final class CastRigTests: XCTestCase {
    struct Row {
        let name: String
        let kind: String
        let parts: [String]
        let slots: [String]
        let poses: [String]
        let gestures: [String]
        let params: [String]
        /// The parts no kind's list names, the member's own words.
        let ownWords: [String]
        /// The gaits that carry the member along the ground, each stating its `stride` in every style.
        var strides: [String] = []
        /// The poses a style's member adds beside the contract's, by style: Neomod's cat and dog rest standing and
        /// carry their sitting drawing as `sit`, which no scene written for the other styles names.
        var ownPoses: [String: [String]] = [:]
    }

    /// The members rigged so far, in the reference's order.
    static let rows: [Row] = [
        Row(name: "folder", kind: "Container", parts: ["flap"], slots: ["inside"], poses: ["open"], gestures: ["take"], params: [], ownWords: []),
        Row(name: "lock", kind: "Container", parts: ["shackle"], slots: [], poses: ["open"], gestures: ["shake"], params: [], ownWords: ["shackle"]),
        Row(name: "document", kind: "Sign", parts: ["mark", "content"], slots: ["face"], poses: [], gestures: ["pulse", "shake"], params: ["stand_in"], ownWords: ["content"]),
        Row(name: "clock", kind: "Sign", parts: ["board", "hour", "minute"], slots: [], poses: [], gestures: ["pulse", "shake"], params: [], ownWords: ["hour", "minute"]),
        // The calendar's `page` hangs from the foot of its band, the `mark`, where the rings bind it; `flip` lifts it.
        Row(name: "calendar", kind: "Sign", parts: ["board", "mark", "page"], slots: [], poses: [], gestures: ["pulse", "shake", "flip"], params: ["day"], ownWords: ["page"]),
        // The hourglass is all `mark` but its `sand`; `empty` runs the sand into the bottom bulb and `turn` sets it end for end.
        Row(name: "hourglass", kind: "Sign", parts: ["mark", "sand"], slots: [], poses: ["empty"], gestures: ["pulse", "shake", "turn"], params: [], ownWords: ["sand"]),
        Row(name: "arrow", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        Row(name: "check", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        Row(name: "cross", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        Row(name: "plus", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        Row(name: "question", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        Row(name: "warning", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: [], ownWords: []),
        Row(name: "heart", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        Row(name: "star", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        // The stopwatch's one long `hand` turns about the dial's center; its `crown` is jointed at its stem, and `tick` presses it and steps the hand on.
        Row(name: "stopwatch", kind: "Sign", parts: ["board", "crown", "hand"], slots: [], poses: [], gestures: ["pulse", "shake", "tick"], params: [], ownWords: ["hand", "crown"]),
        // The coin is all `mark`; `spin` narrows it to its edge and back, its thickness carried.
        Row(name: "coin", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "spin"], params: ["paint"], ownWords: []),
        // The card is its `board` and its chip, number and name, the `mark`; `swipe` carries it across and back on a slight tilt.
        Row(name: "card", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake", "swipe"], params: ["paint"], ownWords: []),
        Row(name: "flag", kind: "Sign", parts: ["mark", "cloth"], slots: [], poses: [], gestures: ["pulse", "shake", "flutter"], params: ["paint"], ownWords: ["cloth"]),
        Row(name: "pin", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "plant"], params: ["paint"], ownWords: []),
        Row(name: "link", kind: "Sign", parts: ["mark", "left", "right"], slots: [], poses: ["broken"], gestures: ["pulse", "shake"], params: [], ownWords: ["left", "right"]),
        Row(name: "shield", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "guard"], params: [], ownWords: []),
        Row(name: "chip", kind: "Sign", parts: ["board", "mark"], slots: [], poses: ["lit"], gestures: ["pulse", "shake"], params: [], ownWords: []),
        Row(name: "laptop", kind: "Device", parts: ["keys", "lid", "content"], slots: ["screen"], poses: ["closed"], gestures: ["type"], params: ["stand_in"], ownWords: ["content"]),
        Row(name: "code", kind: "Device", parts: ["case", "content", "cursor"], slots: ["screen"], poses: [], gestures: ["type", "blink"], params: ["stand_in"], ownWords: ["content", "cursor"]),
        // The chat's stand-in is three dots, each a part inside `content`, which `type` lifts in turn.
        Row(name: "chat", kind: "Sign", parts: ["board", "content", "dot-1", "dot-2", "dot-3"], slots: ["face"], poses: [], gestures: ["pulse", "shake", "type"], params: ["stand_in"], ownWords: ["content", "dot-1", "dot-2", "dot-3"]),
        // The thought's `trail` is the puffs leading down to its cloud.
        Row(name: "thought", kind: "Sign", parts: ["board", "content", "trail"], slots: ["face"], poses: [], gestures: ["pulse", "shake"], params: ["stand_in"], ownWords: ["content", "trail"]),
        // The thread's second bubble is the part `reply`, which the gesture of the same name pops in.
        Row(name: "thread", kind: "Sign", parts: ["board", "reply"], slots: [], poses: [], gestures: ["pulse", "shake", "reply"], params: [], ownWords: ["reply"]),
        // The envelope's flap is hinged along its top edge; at `open` it lifts away and its lining shows behind the inside.
        Row(name: "envelope", kind: "Container", parts: ["back", "flap"], slots: ["inside"], poses: ["open"], gestures: ["shake", "take"], params: [], ownWords: []),
        // The bell hangs from its top; its `clapper` swings inside it, and `ring` swings the two against each other.
        Row(name: "bell", kind: "Sign", parts: ["mark", "clapper"], slots: [], poses: [], gestures: ["pulse", "shake", "ring"], params: [], ownWords: ["clapper"]),
        // The megaphone faces right; its `waves` are the arcs off its mouth, drawn at rest, which `call` sends out and back.
        Row(name: "megaphone", kind: "Sign", parts: ["mark", "waves"], slots: [], poses: [], gestures: ["pulse", "shake", "call"], params: [], ownWords: ["waves"]),
        // The microphone stands on its `stand`; `lit` is on air, its one lamp lit.
        Row(name: "microphone", kind: "Sign", parts: ["mark", "stand"], slots: [], poses: ["lit"], gestures: ["pulse", "shake"], params: [], ownWords: []),
        // The handset is a telephone receiver, the whole of it the `mark`, which `ring` rattles about its middle.
        Row(name: "handset", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "ring"], params: [], ownWords: []),
        // The paper plane is folded paper, nose up and to the right, the whole of it the `mark`; a scene flies it by its own moves.
        Row(name: "paper-plane", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: [], ownWords: []),
        // The phone stands upright; its glass is the slot `screen`, and `ring` rattles the whole `case` about its middle.
        Row(name: "phone", kind: "Device", parts: ["case", "content"], slots: ["screen"], poses: [], gestures: ["ring"], params: ["stand_in"], ownWords: ["content"]),
        // The tablet lies wide; its glass is the slot `screen`, and `pulse` swells the whole `case`.
        Row(name: "tablet", kind: "Device", parts: ["case", "content"], slots: ["screen"], poses: [], gestures: ["pulse"], params: ["stand_in"], ownWords: ["content"]),
        // The display is a wide screen, its `case`, on a neck and foot, its `base`; `pulse` swells the screen.
        Row(name: "display", kind: "Device", parts: ["base", "case", "content"], slots: ["screen"], poses: [], gestures: ["pulse"], params: ["stand_in"], ownWords: ["content"]),
        // The keyboard lies in front, a little below the eye; `type` dips four of its `keys` in turn.
        Row(name: "keyboard", kind: "Device", parts: ["base", "keys"], slots: [], poses: [], gestures: ["type"], params: [], ownWords: []),
        // The desktop is the display on its foot with the keyboard in front; `type` dips four of its `keys` in turn.
        Row(name: "desktop", kind: "Device", parts: ["base", "case", "content", "keys"], slots: ["screen"], poses: [], gestures: ["type"], params: ["stand_in"], ownWords: ["content"]),
        // The mouse is seen from above, its shell and its cord the `case` and its front the `button`, which `click` presses.
        Row(name: "mouse", kind: "Device", parts: ["button", "case"], slots: [], poses: [], gestures: ["click"], params: [], ownWords: ["button"]),
        // The watch is face on, a round case with its `band` running up and down behind it, its stand-in a dial at 10:10;
        // `buzz` is a short quick shiver.
        Row(name: "watch", kind: "Device", parts: ["band", "case", "content"], slots: ["screen"], poses: [], gestures: ["buzz"], params: ["stand_in"], ownWords: ["band", "content"]),
        // The earbuds are the two buds alone, their `case` and its `lid` unseen at rest; `closed` hides the buds and
        // shows the shut case.
        Row(name: "earbuds", kind: "Device", parts: ["bud-left", "bud-right", "case", "lid"], slots: [], poses: ["closed"], gestures: ["pulse"], params: [], ownWords: ["bud-left", "bud-right"]),
        // The headphones, seen from the front: the `band` over two cups, which `beat` swells twice in time.
        Row(name: "headphones", kind: "Device", parts: ["band", "cup-left", "cup-right"], slots: [], poses: [], gestures: ["beat"], params: [], ownWords: ["band", "cup-left", "cup-right"]),
        // The speaker, its `case` face on with a `cone` on its front and `waves` off its side; `beat` thumps the cone
        // and sends the waves out and back.
        Row(name: "speaker", kind: "Device", parts: ["case", "cone", "waves"], slots: [], poses: [], gestures: ["beat"], params: [], ownWords: ["cone", "waves"]),
        // The server, a rack unit of three bays in its `case`, a lamp on each; `blink` dims and lights them in turn.
        Row(name: "server", kind: "Device", parts: ["case", "lamp-1", "lamp-2", "lamp-3"], slots: [], poses: [], gestures: ["blink"], params: [], ownWords: ["lamp-1", "lamp-2", "lamp-3"]),
        // The camera, its body under a viewfinder hump the `case`, a big round `lens` on its front and the `shutter`
        // button on its top; `snap` presses the shutter and the lens's glass flashes once.
        Row(name: "camera", kind: "Device", parts: ["case", "lens", "shutter"], slots: [], poses: [], gestures: ["snap"], params: [], ownWords: ["lens", "shutter"]),
        // The webcam, one round `lens` in a small housing, its `case`, with a `lamp` beside it, on a neck and foot;
        // `lit` is the lamp on, and `pulse` swells the housing.
        Row(name: "webcam", kind: "Device", parts: ["case", "lens", "lamp"], slots: [], poses: ["lit"], gestures: ["pulse"], params: [], ownWords: ["lens", "lamp"]),
        // The printer, its body and its tray behind the `case`, and the sheet half out of its slot the `paper`, drawn
        // behind the body, which `print` feeds out a little farther and back.
        Row(name: "printer", kind: "Device", parts: ["case", "paper"], slots: [], poses: [], gestures: ["print"], params: [], ownWords: ["paper"]),
        // The router, a low wide box with two antennas up from its back, the `case`, and its three lamps along its
        // front numbered from the left, which `blink` dims and lights in turn as the server's do.
        Row(name: "router", kind: "Device", parts: ["case", "lamp-1", "lamp-2", "lamp-3"], slots: [], poses: [], gestures: ["blink"], params: [], ownWords: ["lamp-1", "lamp-2", "lamp-3"]),
        // The plug, a sign: its head and two flat prongs the `mark`, and its `cord` out of the collar inside it, so
        // `pulse` and `shake` carry the cord with the head.
        Row(name: "plug", kind: "Sign", parts: ["mark", "cord"], slots: [], poses: [], gestures: ["pulse", "shake"], params: [], ownWords: ["cord"]),
        // The memory stick, its body and connector the `case`, its `lamp` on the body, and its `cap` lying beside it,
        // which `capped` puts on the connector; `blink` dims and lights the lamp.
        Row(name: "memory-stick", kind: "Device", parts: ["case", "cap", "lamp"], slots: [], poses: ["capped"], gestures: ["blink"], params: [], ownWords: ["cap", "lamp"]),
        // The battery, a sign: the cell lying down with its nub the `board`, and its `fill` jointed at the well's left
        // end, three quarters full at rest, a sliver at `low` and whole at `full`; `charge` runs it up and back.
        Row(name: "battery", kind: "Sign", parts: ["board", "fill"], slots: [], poses: ["low", "full"], gestures: ["pulse", "shake", "charge"], params: [], ownWords: ["fill"]),
        // The controller, its body and grips the `case`, the d-pad on its left the `pad` and the four face buttons in a
        // diamond on its right the `buttons`; `press` presses the d-pad and then each button in turn.
        Row(name: "controller", kind: "Device", parts: ["case", "pad", "buttons"], slots: [], poses: [], gestures: ["press"], params: [], ownWords: ["pad", "buttons"]),
        // The goggles, a headset from the front: one wide visor and its glass the `case`, never two lenses, and the
        // ends of the strap that runs round behind the `strap`; at `lit` the glass glows.
        Row(name: "goggles", kind: "Device", parts: ["case", "strap"], slots: [], poses: ["lit"], gestures: ["pulse"], params: [], ownWords: ["strap"]),
        // The window, flat from the front: its frame and bar are the `case`, its pane the slot `screen`, and `pulse`
        // swells the whole of it.
        Row(name: "window", kind: "Device", parts: ["case", "content"], slots: ["screen"], poses: [], gestures: ["pulse"], params: ["stand_in"], ownWords: ["content"]),
        // The browser is the window with an address field in its bar; its `bar` is the loading line under the field,
        // unseen at rest, which `load` lights across and lets fade.
        Row(name: "browser", kind: "Device", parts: ["case", "content", "bar"], slots: ["screen"], poses: [], gestures: ["load"], params: ["stand_in"], ownWords: ["content", "bar"]),
        // The terminal is the window with a dark pane: a prompt and its command, plain output with no keyword color,
        // and a prompt waiting with its `cursor`; `type` and `blink` are `code`'s.
        Row(name: "terminal", kind: "Device", parts: ["case", "content", "cursor"], slots: ["screen"], poses: [], gestures: ["type", "blink"], params: ["stand_in"], ownWords: ["content", "cursor"]),
        // The notification is a wide banner, its `board`, with a tile at its left, the `mark`, and two lines of text,
        // the `content`, over the slot `face`.
        Row(name: "notification", kind: "Sign", parts: ["board", "mark", "content"], slots: ["face"], poses: [], gestures: ["pulse", "shake"], params: ["stand_in"], ownWords: ["content"]),
        // The text field is a wide field, its `board`, a line of text, the `content`, and a `cursor` after it, over the
        // slot `face`; `type` lengthens the line in steps from its left end and `blink` puts the cursor out and back.
        Row(name: "text-field", kind: "Sign", parts: ["board", "content", "cursor"], slots: ["face"], poses: [], gestures: ["pulse", "shake", "type", "blink"], params: ["stand_in"], ownWords: ["content", "cursor"]),
        // The button is a push button, its `board`, in the manner's strong color, its label the slot `face` with a
        // stand-in bar, the `content`; `press` sinks it and lets it back.
        Row(name: "button", kind: "Sign", parts: ["board", "content"], slots: ["face"], poses: [], gestures: ["pulse", "shake", "press"], params: ["stand_in"], ownWords: ["content"]),
        // The play button's `paused` hides its triangle, the `mark`, and shows its two `bars` in its place; `press`
        // sinks the round cap onto its side, as the button's does.
        Row(name: "play", kind: "Sign", parts: ["board", "mark", "bars"], slots: [], poses: ["paused"], gestures: ["pulse", "shake", "press"], params: ["paint"], ownWords: ["bars"]),
        // The music note is all `mark`, jointed at its foot so `sway` tips it from there.
        Row(name: "music-note", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "sway"], params: ["paint"], ownWords: []),
        // The clapperboard rests open, its `stick` jointed at its hinge at the slate's top left; `closed` lays the stick
        // down on the `board`, and `clap` snaps it shut and lets it spring open again.
        Row(name: "clapperboard", kind: "Sign", parts: ["board", "stick"], slots: [], poses: ["closed"], gestures: ["pulse", "shake", "clap"], params: [], ownWords: ["stick"]),
        // The sun is its disc, the `mark`, and its eight `rays`, jointed at the disc's center; `shine` turns the rays a
        // sixteenth of a turn and back while they reach out a little.
        Row(name: "sun", kind: "Sign", parts: ["mark", "rays"], slots: [], poses: [], gestures: ["pulse", "shake", "shine"], params: [], ownWords: ["rays"]),
        // The moon is a crescent alone, all `mark`, its horns up and to the right; `rock` tips it a few degrees each way
        // about its center and back.
        Row(name: "moon", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "rock"], params: [], ownWords: []),
        // The bolt is one zigzag, all `mark`, `paint` its paint; `strike` drops it a short way with a quick flash of
        // scale and returns it, inside its box.
        Row(name: "bolt", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "strike"], params: ["paint"], ownWords: []),
        // The flame is the rocket's fire stood upright, the outer flame the `mark` and the lighter `inner` flame jointed
        // at its foot; `flicker` leans the tip and stretches the inner flame and settles it, as the rocket's does.
        Row(name: "flame", kind: "Sign", parts: ["mark", "inner"], slots: [], poses: [], gestures: ["pulse", "shake", "flicker"], params: [], ownWords: ["inner"]),
        // The coffee is a cup with its handle on a saucer, the `mark`, and two thin curls of `steam` jointed at their
        // foot over the cup; `waft` lifts the steam a little, wavering it, and brings it back.
        Row(name: "coffee", kind: "Sign", parts: ["mark", "steam"], slots: [], poses: [], gestures: ["pulse", "shake", "waft"], params: [], ownWords: ["steam"]),
        // The globe is a desk globe: its ball, the `mark`, with its few `continents` on it, clipped by the ball, and its
        // `stand`, the half ring that holds the ball's axis tipped 23 degrees, on a stem and a foot; `spin` slides the
        // continents a way round the ball along its tipped turn and back while the stand keeps still.
        Row(name: "globe", kind: "Sign", parts: ["mark", "continents", "stand"], slots: [], poses: [], gestures: ["pulse", "shake", "spin"], params: [], ownWords: ["continents"]),
        // The house is a pitched roof with a chimney over a square front painted by `paint`, a window with its cross,
        // the `mark`, and its `door`, jointed at its hinge; `open` swings the door in on the hinge and shows the dark of
        // the doorway behind it.
        Row(name: "house", kind: "Sign", parts: ["mark", "door"], slots: [], poses: ["open"], gestures: ["pulse", "shake"], params: ["paint"], ownWords: ["door"]),
        // The building is a tall flat-roofed block with its grid of windows, three across and five up, and a door at
        // its foot, the `mark`, and its `lights`, the lit panes of seven of its windows, clear at rest; `lit` shows
        // them, the same seven in every style.
        Row(name: "building", kind: "Sign", parts: ["mark", "lights"], slots: [], poses: ["lit"], gestures: ["pulse", "shake"], params: [], ownWords: ["lights"]),
        // The bed is a double bed from the front, a headboard behind two pillows and a mattress under a blanket
        // painted by `paint`, on two short legs, the whole of it the `mark`.
        Row(name: "bed", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        // The lamp is a floor lamp, a tapered shade on a slim pole on a round foot, the `mark`, and the light it
        // throws, its `glow`, clear at rest; `lit` shows the glow and lights the shade in the style's lit color.
        Row(name: "lamp", kind: "Sign", parts: ["mark", "glow"], slots: [], poses: ["lit"], gestures: ["pulse", "shake"], params: [], ownWords: ["glow"]),
        // The sofa seats two, front on: two back cushions between two arms over a seat on short feet, its
        // upholstery painted by `paint`, the whole of it the `mark`.
        Row(name: "sofa", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: ["paint"], ownWords: []),
        // The fireplace is a mantel shelf over a surround with a dark firebox, on a hearth, the `mark`, and the fire
        // in the firebox its `flame`, jointed at its foot: `off` puts it out and `flicker` makes it leap, as the
        // rocket's does.
        Row(name: "fireplace", kind: "Sign", parts: ["mark", "flame"], slots: [], poses: ["off"], gestures: ["pulse", "shake", "flicker"], params: [], ownWords: ["flame"]),
        // The switch is a toggle, its track the `board` and its `knob` at the left, resting off; `on` carries the knob
        // to the right and lights the track, so the knob's side tells off from on without color alone.
        Row(name: "switch", kind: "Sign", parts: ["board", "knob"], slots: [], poses: ["on"], gestures: ["pulse", "shake"], params: [], ownWords: ["knob"]),
        // The progress bar is a track, its `board`, and its `fill`, jointed at the track's left end and resting two
        // fifths full; `empty` shrinks the fill to nothing along the track and `full` grows it to the whole.
        Row(name: "progress", kind: "Sign", parts: ["board", "fill"], slots: [], poses: ["empty", "full"], gestures: ["pulse", "shake"], params: [], ownWords: ["fill"]),
        Row(name: "bar-chart", kind: "Sign", parts: ["bars", "board"], slots: [], poses: ["empty"], gestures: ["grow", "pulse", "shake"], params: [], ownWords: ["bars"]),
        Row(name: "line-chart", kind: "Sign", parts: ["board", "line"], slots: [], poses: ["empty"], gestures: ["draw", "pulse", "shake"], params: [], ownWords: ["line"]),
        // The menu is a dropped panel, its `board`, of rows of writing with one picked out by the `pick`, which
        // `choose` steps down a row and back with a flash.
        Row(name: "menu", kind: "Sign", parts: ["board", "pick"], slots: [], poses: [], gestures: ["pulse", "shake", "choose"], params: [], ownWords: ["pick"]),
        // The table is a grid, its `board`, of a header row in the strong tone over body rows across three columns,
        // with one body row picked out by the `pick`, which `scan` runs down the rows and back.
        Row(name: "table", kind: "Sign", parts: ["board", "pick"], slots: [], poses: [], gestures: ["pulse", "shake", "scan"], params: [], ownWords: ["pick"]),
        // The database is three discs stacked as one cylinder, numbered from the top, each its own part, which `stack`
        // lifts in turn, carrying the discs over it, and settles.
        Row(name: "database", kind: "Sign", parts: ["disc-1", "disc-2", "disc-3"], slots: [], poses: [], gestures: ["pulse", "shake", "stack"], params: [], ownWords: ["disc-1", "disc-2", "disc-3"]),
        // The cloud is a flat-bottomed cloud of three bumps, the whole of it its `mark`, which `drift` carries a little
        // aside and back; it has no trail, as `thought` has.
        Row(name: "cloud", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "drift"], params: [], ownWords: []),
        // The rocket flies up and to the right, the whole of it its `mark` on that heading, and its `flame` hangs
        // from the nozzle: `off` puts the flame out, a go back to `rest` lights it, and `flicker` makes it leap.
        Row(name: "rocket", kind: "Sign", parts: ["mark", "flame"], slots: [], poses: ["off"], gestures: ["pulse", "shake", "flicker"], params: [], ownWords: ["flame"]),
        // The app tile is a rounded square, its `board`, whose glyph is the slot `face`, with a plain stand-in glyph,
        // `content`, that names no app; `launch` hops it twice as a tile hops in a dock.
        Row(name: "app-tile", kind: "Sign", parts: ["board", "content"], slots: ["face"], poses: [], gestures: ["pulse", "shake", "launch"], params: ["stand_in"], ownWords: ["content"]),
        // The cursor is the arrow pointer, its `mark`, jointed at its tip; `click` dips it there and lets it back.
        Row(name: "cursor", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "click"], params: [], ownWords: []),
        // The pointing hand is a hand from the back with its first finger up, its `mark`, jointed at the fingertip and
        // painted in the skin the people take; `click` dips it there and lets it back.
        Row(name: "pointing-hand", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "click"], params: ["skin"], ownWords: []),
        // The waving hand is an open palm facing us, five slim fingers spread, its `mark` jointed at the wrist and
        // tipped as a wave starts, painted in the skin the people take; `wave` swings it about the wrist and back.
        Row(name: "waving-hand", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "wave"], params: ["skin"], ownWords: []),
        // The thumbs up is a fist side on with its thumb straight up, its `mark` jointed at the hand's middle and
        // painted in the skin the people take; `down` turns it half round, a thumbs down.
        Row(name: "thumbs-up", kind: "Sign", parts: ["mark"], slots: [], poses: ["down"], gestures: ["pulse", "shake"], params: ["skin"], ownWords: []),
        // The file stack is three sheets fanned, the front one the `mark` with its folded corner and `sheet-2` and
        // `sheet-3` behind it, which `fan` spreads a little farther and lets back.
        Row(name: "file-stack", kind: "Sign", parts: ["mark", "sheet-2", "sheet-3"], slots: [], poses: [], gestures: ["pulse", "shake", "fan"], params: [], ownWords: ["sheet-2", "sheet-3"]),
        // The clipboard is a board, the `board`, with a sheet on it, held by its spring clip, the `mark`; the sheet's
        // ticked rows are the `content` over the slot `face`.
        Row(name: "clipboard", kind: "Sign", parts: ["board", "mark", "content"], slots: ["face"], poses: [], gestures: ["pulse", "shake"], params: ["stand_in"], ownWords: ["content"]),
        // The photo is a print, the `board`, a little tilted, and its picture, a sun over two hills, the `content`,
        // a stand-in over the slot `face` a scene puts its own picture in.
        Row(name: "photo", kind: "Sign", parts: ["board", "content"], slots: ["face"], poses: [], gestures: ["pulse", "shake"], params: ["stand_in"], ownWords: ["content"]),
        // The notebook is closed, its cover with the rings down its side the `board` and its label the `mark`.
        Row(name: "notebook", kind: "Sign", parts: ["board", "mark"], slots: [], poses: [], gestures: ["pulse", "shake"], params: [], ownWords: []),
        // The book rests closed, its body and page block the `back` and its front cover the `flap`, hinged at the
        // spine; at `open` it lies open to two pages, the slot `inside`.
        Row(name: "book", kind: "Container", parts: ["back", "flap"], slots: ["inside"], poses: ["open"], gestures: ["shake"], params: [], ownWords: []),
        // The archive is a wide low box, the `back`, with a hand hole and a label, under a deep lid, the `flap`,
        // which lifts at `open` to show the slot `inside`.
        Row(name: "archive", kind: "Container", parts: ["back", "flap"], slots: ["inside"], poses: ["open"], gestures: ["shake", "take"], params: [], ownWords: []),
        // The trash is a tall tapered ribbed can, the `back`, under a lid with a handle, the `flap`, hinged at one end
        // of the rim, which tips up at `open` to show the slot `inside`.
        Row(name: "trash", kind: "Container", parts: ["back", "flap"], slots: ["inside"], poses: ["open"], gestures: ["shake", "take"], params: [], ownWords: []),
        // The braces are an opening and a closing curly brace facing each other across open space, `left` and
        // `right`, both in the `mark`, each jointed at its middle point; `spread` moves them apart and back.
        Row(name: "braces", kind: "Sign", parts: ["mark", "left", "right"], slots: [], poses: [], gestures: ["pulse", "shake", "spread"], params: [], ownWords: ["left", "right"]),
        // The branch is a straight trunk with a node at each end, the `mark`, and one line that leaves it low down and
        // rises to a third node, the `fork`, jointed where it leaves; `grow` draws the fork in to the trunk and out.
        Row(name: "branch", kind: "Sign", parts: ["mark", "fork"], slots: [], poses: [], gestures: ["pulse", "shake", "grow"], params: [], ownWords: ["fork"]),
        // The bug is a beetle seen from above, its round shell split down its back, a head, six thin legs, all in the
        // `mark`, and two `feelers` jointed where they leave the head; `twitch` flicks the feelers side to side.
        Row(name: "bug", kind: "Sign", parts: ["mark", "feelers"], slots: [], poses: [], gestures: ["pulse", "shake", "twitch"], params: [], ownWords: ["feelers"]),
        // The wrench is a combination wrench, an open end of two jaws and a box end's ring on a long handle, on a
        // slant, the `mark`, jointed at the open end's center; `turn` turns it a short way about that end, as on a
        // nut, and back.
        Row(name: "wrench", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "turn"], params: [], ownWords: []),
        // The hammer is a head with a flat face and a split claw across the top of a handle, on a slant, the `mark`,
        // jointed at the handle's end; `strike` swings it about that end, the face coming down, and back.
        Row(name: "hammer", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "strike"], params: [], ownWords: []),
        // The gear is a `wheel` of eight square teeth round a hub with a hole, in the `mark`, the wheel jointed at its
        // center; `turn` turns the wheel on by one tooth and lets it settle, the hub standing still.
        Row(name: "gear", kind: "Sign", parts: ["mark", "wheel"], slots: [], poses: [], gestures: ["pulse", "shake", "turn"], params: [], ownWords: ["wheel"]),
        // The crate is seen from an angle and rigged as the archive is: its box of two slatted faces and corner
        // boards the `back`, its lid the `flap`, lifted at `open` to show the `inside`.
        Row(name: "crate", kind: "Container", parts: ["back", "flap"], slots: ["inside"], poses: ["open"], gestures: ["shake", "take"], params: [], ownWords: []),
        // The cart is its basket, handle and frame, the `back`, on its two `wheels`, the slot `inside` in the basket;
        // `roll` carries it forward and back with the wheels turning.
        Row(name: "cart", kind: "Container", parts: ["back", "wheels"], slots: ["inside"], poses: [], gestures: ["shake", "roll"], params: [], ownWords: ["wheels"]),
        // The key rests on a slant and `turn` twists it about its shaft's line and back, as in a lock.
        Row(name: "key", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "turn"], params: [], ownWords: []),
        // The puzzle piece is one whole body, a square with two knobs out and two sockets in; `fit` slides it a short
        // way, as into its place, and back.
        Row(name: "puzzle", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["fit", "pulse", "shake"], params: [], ownWords: []),
        // The bulb rests on, its glass in the style's lit color, with its filament and screw base the `mark`; at `lit`
        // it is at full, its five short `rays`, clear at rest, out round it.
        Row(name: "bulb", kind: "Sign", parts: ["mark", "rays"], slots: [], poses: ["lit"], gestures: ["pulse", "shake"], params: [], ownWords: ["rays"]),
        // The sparkle is one large four-pointed star, its sides curved in, the `mark`, with two little ones beside it,
        // `small`; `twinkle` draws the large one in as the little ones grow, each about its own center, and back.
        Row(name: "sparkle", kind: "Sign", parts: ["mark", "small"], slots: [], poses: [], gestures: ["pulse", "shake", "twinkle"], params: [], ownWords: ["small"]),
        // The brain is drawn in profile, its folds running in from the notches between its bumps, with its cerebellum
        // and short stem, all the `mark`; at `lit`
        // its folds take the style's lit color, as a mind at work.
        Row(name: "brain", kind: "Sign", parts: ["mark"], slots: [], poses: ["lit"], gestures: ["pulse", "shake"], params: [], ownWords: []),
        // The wand is a thin stick on a slant with a light tip, the `mark`, and its `sparks` at the tip; `flick` tips
        // it about its lower end and back while the sparks burst and settle.
        Row(name: "wand", kind: "Sign", parts: ["mark", "sparks"], slots: [], poses: [], gestures: ["pulse", "shake", "flick"], params: [], ownWords: ["sparks"]),
        // The eye is one almond with its white, the `mark`, a round `iris` jointed at its center, and an `eyelid` shown
        // only inside the almond, which comes down at `closed` and, at `blink`, down and back.
        Row(name: "eye", kind: "Sign", parts: ["mark", "iris", "eyelid"], slots: [], poses: ["closed"], gestures: ["pulse", "shake", "blink"], params: [], ownWords: ["iris", "eyelid"]),
        // The target is a round `board` of four rings with an `arrow` standing in its center; `strike` draws the arrow
        // back along its own line and lands it again, the board giving a little.
        Row(name: "target", kind: "Sign", parts: ["board", "arrow"], slots: [], poses: [], gestures: ["pulse", "shake", "strike"], params: [], ownWords: ["arrow"]),
        // The magnifier is all `mark`: a large lens in a rim with a glint on its glass, on a stout handle set on a
        // slant; `scan` sweeps it a short way to the side and back.
        Row(name: "magnifier", kind: "Sign", parts: ["mark"], slots: [], poses: [], gestures: ["pulse", "shake", "scan"], params: [], ownWords: []),
        CastRigTests.human("boy", "shirt"), CastRigTests.human("girl", "dress"),
        CastRigTests.human("dude", "jacket"), CastRigTests.human("gal", "top"),
        CastRigTests.human("gent", "shirt"), CastRigTests.human("lady", "dress"),
        CastRigTests.human("grandpa", "vest"), CastRigTests.human("grandma", "cardigan"),
        CastRigTests.human("neighbor-man", "sweater"), CastRigTests.human("neighbor-woman", "blouse"),
        CastRigTests.human("kid", "hoodie"), CastRigTests.human("adult", "pullover"), CastRigTests.human("relative", "coat"),
        CastRigTests.human("elder", "sweater"), CastRigTests.human("neighbor", "overalls"),
        // The bust is the adult's head and shoulders in its pullover, cut flat at the chest: its `head` nods on the
        // neck and its `eyes` blink, as the adult's do.
        Row(name: "bust", kind: "Person", parts: ["head", "eyes"], slots: [], poses: [], gestures: ["blink", "nod"], params: ["pullover", "skin"], ownWords: []),
        // The crowd is three people from the shoulders up: the adult in front, whose `head` nods and `eyes` blink, and
        // the neighbor and the relative behind it, each a part of its own, `back-left` and `back-right`, which `bob`.
        Row(name: "crowd", kind: "Person", parts: ["head", "eyes", "back-left", "back-right"], slots: [], poses: [], gestures: ["blink", "nod", "bob"], params: ["skin"], ownWords: ["back-left", "back-right"]),
        // The desk worker is the adult from the chest up behind a desk's top and a laptop's `lid`: its arms bend at
        // the elbow so the forearms come in to the keys behind the lid, which `type` strikes; its `head` nods and its
        // `eyes` blink, as the adult's do.
        Row(name: "desk-worker", kind: "Person", parts: ["head", "eyes", "arm-left", "forearm-left", "hand-left", "arm-right", "forearm-right", "hand-right", "lid"], slots: [], poses: [], gestures: ["blink", "nod", "type"], params: ["pullover", "skin"], ownWords: ["lid"]),
        Row(name: "robot", kind: "Person", parts: CastRigTests.person + ["antenna"], slots: [], poses: ["wave"], gestures: ["blink", "nod", "wave", "walk"], params: [], ownWords: ["antenna"]),
        Row(name: "face", kind: "Person", parts: ["head", "eyes"], slots: [], poses: [], gestures: ["blink", "nod"], params: ["paint"], ownWords: []),
        Row(name: "flamingo", kind: "Animal", parts: CastRigTests.bird.filter { $0 != "tail" }, slots: [], poses: ["alert"] + CastRigTests.flight, gestures: ["blink", "nod", "flap", "walk", "sing"] + CastRigTests.flying, params: [], ownWords: [], strides: ["walk"]),
        Row(name: "rooster", kind: "Animal", parts: CastRigTests.bird, slots: [], poses: ["alert"] + CastRigTests.flight, gestures: ["blink", "nod", "flap", "walk", "sing"] + CastRigTests.flying, params: [], ownWords: [], strides: ["walk"]),
        // The dog's `body` holds every other part, so its walk lifts and lowers the whole dog with the stride.
        Row(name: "dog", kind: "Animal", parts: ["body", "head", "eyes", "ears", "tail", "leg-front-near", "shin-front-near", "leg-front-far", "shin-front-far", "leg-back-near", "shin-back-near", "leg-back-far", "shin-back-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "wag", "walk"], params: [], ownWords: [], strides: ["walk"], ownPoses: ["neomod": ["sit"]]),
        // The cat stands on four legs to walk, where it sat; its `body` holds every other part, as the dog's does.
        Row(name: "cat", kind: "Animal", parts: ["body", "head", "eyes", "tail", "leg-front-near", "shin-front-near", "leg-front-far", "shin-front-far", "leg-back-near", "shin-back-near", "leg-back-far", "shin-back-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "wag", "walk"], params: [], ownWords: [], strides: ["walk"], ownPoses: ["neomod": ["sit"]]),
        // The clownfish rests afloat with no ground; `fin` is its pectoral fin, which rows as it swims.
        Row(name: "clownfish", kind: "Animal", parts: ["body", "eyes", "tail", "fin"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "swim"], params: [], ownWords: [], strides: ["swim"]),
        // The wallaby stands upright on its hind legs, its tail a prop; `hop` moves both hind legs together.
        Row(name: "wallaby", kind: "Animal", parts: ["body", "head", "eyes", "ears", "tail", "leg-near", "shin-near", "leg-far", "shin-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "hop"], params: [], ownWords: [], strides: ["hop"]),
        // The rabbit crouches on all four feet; `hop` pushes with the hind legs and lands on the front feet first.
        Row(name: "rabbit", kind: "Animal", parts: ["body", "head", "eyes", "ears", "tail", "leg-near", "shin-near", "leg-far", "shin-far", "leg-front-near", "leg-front-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "hop"], params: [], ownWords: [], strides: ["hop"]),
        // The horse stands on four legs; `walk` is its four-beat walk and `gallop` holds all four hooves off the ground once a stride.
        Row(name: "horse", kind: "Animal", parts: ["body", "head", "eyes", "ears", "tail", "leg-front-near", "shin-front-near", "leg-front-far", "shin-front-far", "leg-back-near", "shin-back-near", "leg-back-far", "shin-back-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "walk", "gallop"], params: [], ownWords: [], strides: ["walk", "gallop"]),
        // The frog crouches with its hind legs folded; `leap` pushes them out straight and lands back in the crouch.
        Row(name: "frog", kind: "Animal", parts: ["body", "eyes", "leg-near", "shin-near", "leg-far", "shin-far", "leg-front-near", "leg-front-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "leap"], params: [], ownWords: [], strides: ["leap"]),
        // The turtle stands on four short legs under its shell; `walk` is a slow crawl in diagonal pairs.
        Row(name: "turtle", kind: "Animal", parts: ["body", "head", "eyes", "tail", "leg-front-near", "leg-front-far", "leg-back-near", "leg-back-far"], slots: [], poses: ["alert"], gestures: ["blink", "nod", "walk"], params: [], ownWords: [], strides: ["walk"]),
        // The snake has no limbs: twenty rounds head to tail, down which `slither` runs its humps.
        Row(name: "snake", kind: "Animal", parts: ["body", "head", "eyes"] + (1...20).map { "segment-\($0)" }, slots: [], poses: ["alert"], gestures: ["blink", "nod", "slither"], params: [], ownWords: (1...20).map { "segment-\($0)" }, strides: ["slither"]),
        // The butterfly is not a bird: it beats its wings in `fly` and folds them over its back in `closed`, and it
        // has no `take-off` and no `land`.
        Row(name: "butterfly", kind: "Animal", parts: ["body", "head", "eyes", "wing", "wing-far"], slots: [], poses: ["closed"], gestures: ["blink", "nod", "fly"], params: [], ownWords: []),
        Row(name: "crow", kind: "Animal", parts: CastRigTests.bird, slots: [], poses: ["alert"] + CastRigTests.flight, gestures: ["blink", "nod", "flap", "walk", "sing"] + CastRigTests.flying, params: [], ownWords: [], strides: ["walk"]),
        Row(name: "owl", kind: "Animal", parts: CastRigTests.bird, slots: [], poses: ["alert"] + CastRigTests.flight, gestures: ["blink", "nod", "flap", "walk", "sing"] + CastRigTests.flying, params: [], ownWords: [], strides: ["walk"]),
        Row(name: "hummingbird", kind: "Animal", parts: CastRigTests.bird, slots: [], poses: ["alert"] + CastRigTests.flight, gestures: ["blink", "nod", "flap", "walk", "sing"] + CastRigTests.flying, params: [], ownWords: [], strides: ["walk"]),
        Row(name: "duck", kind: "Animal", parts: CastRigTests.bird, slots: [], poses: ["alert"] + CastRigTests.flight, gestures: ["blink", "nod", "flap", "walk", "swim", "sing"] + CastRigTests.flying, params: [], ownWords: [], strides: ["walk", "swim"]),
        // The sunflower stands at the plants' foot line: every part in the `stem`, jointed at its foot, the two leaves
        // where they leave it and the `bloom`, the head, at its neck; `bud` shuts the head in its sepals and `wilt`
        // hangs it face down.
        Row(name: "sunflower", kind: "Plant", parts: ["stem", "leaf-1", "leaf-2", "bloom"], slots: [], poses: ["bud", "wilt"], gestures: ["sway", "grow"], params: [], ownWords: []),
        // The tree: the trunk is its `stem`, forking at the two limbs; the crown, jointed at the fork, is three lobed
        // masses, each a part jointed low on it, so `sway` leans each a beat later and a little further without tearing
        // the crown; `leaf` holds the few leaves `shed` drops, and `perch` is the socket on the right limb a bird stands on.
        Row(name: "tree", kind: "Plant", parts: ["stem", "branch-1", "branch-2", "perch", "crown", "leaf", "crown-1", "crown-2", "crown-3"], slots: [], poses: ["bare", "autumn", "blossom"], gestures: ["sway", "grow", "shed"], params: [], ownWords: []),
        Row(name: "pine", kind: "Plant", parts: ["stem", "crown", "perch"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "palm", kind: "Plant", parts: ["stem", "perch", "crown", "fruit"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "bush", kind: "Plant", parts: ["crown", "fruit"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "cactus", kind: "Plant", parts: ["stem", "branch-1", "branch-2", "bloom"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "seaweed", kind: "Plant", parts: ["root", "stem-1", "stem-2", "stem-3"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        // The three flowers stand as the sunflower does, every part in the `stem` and the `bloom` at the head's neck or
        // the cup's base, and take their petals' color by `paint`: the flower a daisy, its head a ring of eight petals;
        // the tulip a cup whose two blades leave the stem at its foot, `wilt` parting its front petals; the rose a
        // layered head about a spiral, its leaves on stalks, `wilt` dropping its outer petals to the ground.
        Row(name: "flower", kind: "Plant", parts: ["stem", "leaf-1", "leaf-2", "bloom"], slots: [], poses: ["bud", "wilt"], gestures: ["sway", "grow"], params: ["paint"], ownWords: []),
        Row(name: "tulip", kind: "Plant", parts: ["stem", "leaf-1", "leaf-2", "bloom"], slots: [], poses: ["bud", "wilt"], gestures: ["sway", "grow"], params: ["paint"], ownWords: []),
        Row(name: "rose", kind: "Plant", parts: ["stem", "leaf-1", "leaf-2", "bloom"], slots: [], poses: ["bud", "wilt"], gestures: ["sway", "grow"], params: ["paint"], ownWords: []),
        // The grass and the fern stand on one point at the foot line, each blade or frond a leaf jointed there, the
        // grass's plain and the fern's carrying leaflets; the leaf is one blade on its stalk, turned and folded at its tip
        // in `autumn`; the sprout's seed leaves open off a stem that rises from a mound of soil in no part.
        Row(name: "grass", kind: "Plant", parts: ["leaf-1", "leaf-2", "leaf-3", "leaf-4", "leaf-5"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "fern", kind: "Plant", parts: ["leaf-1", "leaf-2", "leaf-3", "leaf-4", "leaf-5"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "leaf", kind: "Plant", parts: ["stem", "leaf"], slots: [], poses: ["autumn"], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "sprout", kind: "Plant", parts: ["stem", "leaf-1", "leaf-2"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        // The potted plant grows from its pot's mouth, the pot standing on the foot line in no part; the mushroom's
        // cap is its `crown`, jointed at the stalk's top.
        Row(name: "potted-plant", kind: "Plant", parts: ["stem", "leaf-1", "leaf-2", "leaf-3"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
        Row(name: "mushroom", kind: "Plant", parts: ["stem", "crown"], slots: [], poses: [], gestures: ["sway", "grow"], params: [], ownWords: []),
    ]

    /// A person of the five pairs, a man and a woman of each age: the boy and the girl, the dude and the gal, the gent
    /// and the lady, the grandpa and the grandma, and the neighbors, or of the five drawn as neither, one at each age:
    /// the kid, the adult, the relative, the elder and the neighbor. Each wears one color, its clothes' param, and
    /// takes its skin by `skin`.
    static func human(_ name: String, _ clothes: String) -> Row {
        Row(name: name, kind: "Person", parts: person, slots: [], poses: ["wave", "hips"], gestures: ["blink", "nod", "wave", "walk"], params: [clothes, "skin"], ownWords: [])
    }

    /// The parts of a person, each of the fifteen people and the robot: each arm bends at the shoulder, the elbow and the
    /// wrist, each leg at the hip, the knee and the ankle.
    static let person = ["head", "eyes", "arm-left", "forearm-left", "hand-left", "arm-right", "forearm-right", "hand-right",
                         "leg-left", "shin-left", "foot-left", "leg-right", "shin-right", "foot-right"]

    /// The parts of a bird that flies and sings: `body` holding every other part, so a gesture lifts the whole bird;
    /// two wings, `wing` the near one and `wing-far` behind the body; the beak's lower half, `mouth`, hinged at the
    /// gape; and two legs, each bending at its joint mid-leg.
    static let bird = ["body", "head", "eyes", "mouth", "tail", "wing", "wing-far", "leg-near", "shin-near", "leg-far", "shin-far"]

    /// A bird's poses beyond `alert`: `perch`, standing with its wings folded, which is its `rest`, and `flight`,
    /// wings spread, legs tucked and the body laid along its line of travel. The hummingbird is the one bird the other
    /// way round: it rests in `flight`, the hover it is drawn in, and `perch` folds its wings and sets it on its feet.
    static let flight = ["perch", "flight"]

    /// A bird's gestures of flight: `fly`, one wingbeat played in `flight`; `take-off`, a crouch and a push at the turn
    /// to `flight`; and `land`, the wings braking and the legs reaching at the turn back.
    static let flying = ["fly", "take-off", "land"]

    /// The standard names by kind: parts (sockets among them) and slots. A plant's part may be numbered where the
    /// member has several, `leaf-1` and `leaf-2` both the kind's `leaf`.
    static let kinds: [String: (parts: [String], slots: [String])] = [
        "Person": (["head", "eyes", "brows", "lids", "mouth", "arm-left", "forearm-left", "arm-right", "forearm-right", "leg-left", "shin-left", "foot-left", "leg-right", "shin-right", "foot-right", "hand-left", "hand-right"], []),
        "Device": (["base", "keys", "lid", "case", "back"], ["screen"]),
        "Container": (["back", "tab", "flap"], ["inside"]),
        "Sign": (["board", "mark", "stand"], ["face"]),
        "Animal": (["body", "head", "eyes", "lids", "mouth", "ears", "tail", "wing", "wing-far", "fin", "leg-near", "leg-far", "shin-near", "shin-far", "leg-front-near", "leg-front-far", "leg-back-near", "leg-back-far", "shin-front-near", "shin-front-far", "shin-back-near", "shin-back-far"], []),
        "Plant": (["stem", "crown", "branch", "leaf", "bloom", "fruit", "root", "perch"], []),
    ]

    /// The styles whose casts carry the contract: every carried folder with a cast, read from the folders.
    static let styles = StyleFolder.carried.filter { $0.props != nil }.map(\.name)

    /// The styles whose casts are the whole built-in cast: the fallback chain's, those carried.
    static let whole = StyleCast.fallback.folders.map(\.name)

    /// The people whose skin is the `skin` param.
    static let skinned = rows.filter { $0.params.contains("skin") }.map(\.name)

    private func folder(_ name: String) throws -> StyleFolder {
        try XCTUnwrap(StyleFolder.carried.first { $0.name == name }, "the carried `\(name)` folder")
    }

    private func file(_ member: String, in style: String) throws -> URL {
        try XCTUnwrap(try folder(style).member(member), "`\(style)` holds `\(member)`")
    }

    /// Tooled's and Default's casts are every member of `rows`, and the built-in cast is the same. Neomod's holds them
    /// all and none of its own besides, so a scene in `neomod` draws none of the built-in names from the fallback
    /// chain.
    func testBothCastsAreTheWholeCast() throws {
        let names = CastRigTests.rows.map(\.name).sorted()
        XCTAssertEqual(names.count, 164)
        for style in CastRigTests.whole {
            XCTAssertEqual(try folder(style).members.sorted(), names, "`\(style)`'s cast is the whole cast")
        }
        XCTAssertEqual(BuiltInProps.names.sorted(), names)
        try requireCarried("neomod")
        let neomod = try folder("neomod").members
        for name in names { XCTAssertTrue(neomod.contains(name), "`neomod` holds `\(name)`") }
    }

    /// Each of Neomod's members that takes a skin, the fifteen people and the hands, paints its skin with `$skin`
    /// alone, never a skin role or a color written in, so a use's `with` or a scene's `skin` role changes all of it.
    func testNeomodsPeopleTakeTheirSkinByParam() throws {
        try requireCarried("neomod")
        XCTAssertEqual(Self.skinned.sorted(), ["adult", "boy", "bust", "crowd", "desk-worker", "dude", "elder", "gal", "gent", "girl", "grandma", "grandpa", "kid", "lady", "neighbor", "neighbor-man", "neighbor-woman", "pointing-hand", "relative", "thumbs-up", "waving-hand"])
        for name in Self.skinned {
            let url = try file(name, in: "neomod")
            let lines = try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            XCTAssertTrue(lines.contains("color = \"$skin\""), "\(name) paints its skin by the param")
            for line in lines where line.hasPrefix("color = ") {
                for literal in ["\"skin\"", "\"skin-gray\"", "\"skin-yellow\"", "#d99a6c"] {
                    XCTAssertFalse(line.contains(literal), "\(name) paints `\(line)` in place of `$skin`")
                }
            }
        }
    }

    func testEachMemberCarriesItsContractInEveryStyle() throws {
        for style in Self.styles {
            for row in Self.rows {
                let prop = try PropFile(contentsOf: try file(row.name, in: style))
                let here = "\(row.name) in \(style)"
                XCTAssertEqual(prop.label, row.name, here)
                XCTAssertEqual(prop.params.sorted(), row.params.sorted(), here)
                XCTAssertEqual(prop.parts.sorted(), row.parts.sorted(), here)
                XCTAssertEqual(prop.slots.map(\.name).sorted(), row.slots.sorted(), here)
                XCTAssertEqual(prop.poses.sorted(), (row.poses + row.ownPoses[style, default: []]).sorted(), here)
                XCTAssertEqual(prop.gestures.sorted(), row.gestures.sorted(), here)
                XCTAssertEqual(prop.strides.keys.sorted(), row.strides.sorted(), "\(here): the gaits that state a stride")
            }
        }
    }

    func testEveryPartIsItsKindsOrItsOwnWord() throws {
        for row in Self.rows {
            let kind = try XCTUnwrap(Self.kinds[row.kind], row.kind)
            for part in row.parts {
                XCTAssertTrue(Self.isKinds(part, row.kind) || row.ownWords.contains(part), "\(row.name)'s part `\(part)` is no \(row.kind)'s and none of its own words")
            }
            for word in row.ownWords { XCTAssertFalse(Self.isKinds(word, row.kind), "\(row.name)'s `\(word)` is its kind's, not its own") }
            for slot in row.slots { XCTAssertTrue(kind.slots.contains(slot), "\(row.name)'s slot `\(slot)` is no \(row.kind)'s") }
        }
    }

    /// Whether `part` is one of `kind`'s standard names, or, for a plant, one numbered: `branch-2` is a `branch`.
    static func isKinds(_ part: String, _ kind: String) -> Bool {
        guard let names = kinds[kind]?.parts else { return false }
        if names.contains(part) { return true }
        guard kind == "Plant", let dash = part.lastIndex(of: "-"), !part[part.index(after: dash)...].isEmpty,
              part[part.index(after: dash)...].allSatisfy(\.isNumber) else { return false }
        return names.contains(String(part[..<dash]))
    }

    /// The Plant kind's numbered parts are its own: a numbered name is a plant's, and no other kind's.
    func testAPlantsPartsMayBeNumbered() {
        XCTAssertTrue(Self.isKinds("leaf-2", "Plant"))
        XCTAssertTrue(Self.isKinds("perch", "Plant"))
        XCTAssertFalse(Self.isKinds("leaf-", "Plant"))
        XCTAssertFalse(Self.isKinds("petal-1", "Plant"))
        XCTAssertFalse(Self.isKinds("mark-1", "Sign"))
    }

    /// The plants that stand on the foot line by a pot.
    static let potted: Set<String> = ["potted-plant"]

    /// Every plant stands at its foot on one line in every style: the part that holds the rest, the first of its row,
    /// is jointed at y = 114 of the 240 px box, so a row of plants at one size is set on the ground by one number. A
    /// plant in a pot stands on the line by its pot, which never moves and is in no part, and the plant above it is
    /// jointed at the pot's mouth, so it sways and grows there with the pot standing.
    func testEveryPlantStandsOnTheFootLine() throws {
        for style in Self.styles {
            for row in Self.rows where row.kind == "Plant" {
                let url = try file(row.name, in: style)
                let height = try XCTUnwrap(try PropFile(contentsOf: url).height)
                let groups = try XCTUnwrap(try SceneFile(contentsOf: url).values["group"] as? [String: Any])
                let root = try XCTUnwrap(groups[row.parts[0]] as? [String: Any], "\(row.name) in \(style)")
                let joint = try XCTUnwrap(root["joint"] as? [Any]).compactMap { ($0 as? NSNumber)?.doubleValue }
                XCTAssertEqual(joint.count, 2, "\(row.name) in \(style)")
                if Self.potted.contains(row.name) {
                    // A plant in a pot is jointed at the pot's mouth, above the line its pot stands on in no part.
                    XCTAssertLessThan(joint[1] * 240 / height, 114, "\(row.name) in \(style): its pot's mouth")
                } else {
                    XCTAssertEqual(joint[1] * 240 / height, 114, accuracy: 1e-9, "\(row.name) in \(style): its foot")
                }
            }
        }
    }

    /// What the Stage selects a member by is the box about its shapes' boxes, and the frame a member is drawn alone
    /// on, its picture in the Cast among them, is fitted to the same. So every member's shapes' boxes hold what it
    /// draws, to within a line's reach and a shadow's: a path written in a box of 1 by 1 draws well and is selected
    /// as a point, which is how the plants first stood.
    func testEveryMembersBoxesHoldWhatItDraws() throws {
        for style in Self.styles {
            for row in Self.rows {
                let here = "\(row.name) in \(style)"
                let url = try file(row.name, in: style)
                let s = try loadDrawing(prop: url, style: style, size: 240)
                let layout = s.layout(at: 0)
                var lo = (x: Double.infinity, y: Double.infinity), hi = (x: -Double.infinity, y: -Double.infinity)
                for item in layout.items where item.drawn {
                    for p in try XCTUnwrap(item.outline, here).corners {
                        lo = (min(lo.x, p.x), min(lo.y, p.y))
                        hi = (max(hi.x, p.x), max(hi.y, p.y))
                    }
                }
                let image = try s.image(at: 0, scale: 1, ground: false)
                let w = image.width, h = image.height
                var bytes = [UInt8](repeating: 0, count: w * h * 4)
                let ctx = try XCTUnwrap(CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
                var ink = (x0: w, y0: h, x1: -1, y1: -1)
                for y in 0..<h { for x in 0..<w where bytes[(y * w + x) * 4 + 3] > 32 {
                    ink = (min(ink.x0, x), min(ink.y0, y), max(ink.x1, x), max(ink.y1, y))
                } }
                XCTAssertGreaterThan(ink.x1, ink.x0, here)
                let reach = 16.0
                XCTAssertGreaterThanOrEqual(Double(ink.x0), lo.x - reach, "\(here): drawn past its boxes' left")
                XCTAssertLessThanOrEqual(Double(ink.x1 + 1), hi.x + reach, "\(here): drawn past its boxes' right")
                XCTAssertGreaterThanOrEqual(Double(ink.y0), lo.y - reach, "\(here): drawn past its boxes' top")
                XCTAssertLessThanOrEqual(Double(ink.y1 + 1), hi.y + reach, "\(here): drawn past its boxes' bottom")
            }
        }
    }

    func testEveryPoseDrawsAlone() throws {
        for style in Self.styles {
            for row in Self.rows {
                let url = try file(row.name, in: style)
                let height = try XCTUnwrap(try PropFile(contentsOf: url).height)
                for pose in ["rest"] + row.poses {
                    let here = "\(row.name) in \(style) at \(pose)"
                    let s = try loadDrawing(prop: url, style: style, size: height, pose: pose)
                    XCTAssertNotNil(try s.image(at: 0, panels: []), here)
                }
            }
        }
    }

    /// One scene: every member of `rows` used at `size`, each slot filled with a word, each going to each of its
    /// poses and back and playing each of its gestures, in `style`.
    private func scene(_ style: String, size: Double, rows: [Row]) -> String {
        var text = "size = [1920, 1080]\nfps = 30\nend = 8\n[style]\nname = \"\(style)\"\n"
        for (i, row) in rows.enumerated() {
            let at = [160 + Double(i % 6) * 300, 220 + Double(i / 6) * 300]
            let plays = row.gestures.enumerated().map { "{ gesture = \"\($1)\", at = \(4.0 + Double($0) * 0.8) }" }
            text += "\n[[shape]]\nprop = \"\(row.name)\"\nid = \"\(row.name)-use\"\nat = [\(at[0]), \(at[1])]\nsize = \(size)\n"
            if !plays.isEmpty { text += "play = [\(plays.joined(separator: ", "))]\n" }
            // Each slot is filled, as a scene fills a bubble's face or an envelope's inside.
            for slot in row.slots {
                text += "\n[[shape]]\nkind = \"text\"\nin = \"\(row.name)-use/\(slot)\"\ntext = \"Hi\"\nat = [0, 0]\nsize = 40\n"
            }
            for (j, pose) in row.poses.enumerated() {
                let t = 0.2 + Double(j) * 1.6
                text += "\n[[go]]\nuse = \"\(row.name)-use\"\nto = \"\(pose)\"\nat = \(t)\ndur = 0.5\n"
                text += "\n[[go]]\nuse = \"\(row.name)-use\"\nto = \"rest\"\nat = \(t + 0.8)\ndur = 0.5\n"
            }
        }
        return text
    }

    private func load(_ text: String) throws -> Scene {
        let at = FileManager.default.temporaryDirectory.appendingPathComponent("cast-rig-\(UUID().uuidString)/scene.liven")
        return try XCTUnwrap(try loadDrawing(text: text, at: at) as? Scene)
    }

    func testEveryGesturePlaysAndEveryPoseIsGoneTo() throws {
        for style in Self.styles {
            let s = try load(scene(style, size: 240, rows: Self.rows))
            XCTAssertEqual(s.rigNotes, [], style)
            XCTAssertNotNil(try s.image(at: 4.2, panels: []), style)
        }
        // The one text, its style name alone changed, loads in the other style.
        let text = scene("tooled", size: 240, rows: Self.rows)
        let other = text.replacingOccurrences(of: "name = \"tooled\"", with: "name = \"default\"")
        XCTAssertNotEqual(text, other)
        XCTAssertEqual(try load(other).rigNotes, [])
        // And in Neomod, whose cast holds every built-in name.
        XCTAssertEqual(try load(text.replacingOccurrences(of: "name = \"tooled\"", with: "name = \"neomod\"")).rigNotes, [])
    }

    /// The shapes of a drawing that show at its start: those whose opacity there is above 0.
    private func showing(_ s: Scene) throws -> Int {
        try s.actors.filter { try XCTUnwrap(s.pose($0, 0)).0.opacity > 0 }.count
    }

    /// A member whose slot is mostly what it is for draws a stand-in there, which `stand_in = 0` hides at its full
    /// form; its smaller forms keep the stand-in whatever the param says.
    func testAStandInHidesByItsParam() throws {
        for (member, style) in ["document", "laptop", "code", "chat", "thought", "phone", "tablet", "display", "desktop", "watch", "window", "browser", "terminal", "notification", "text-field", "button", "app-tile", "clipboard", "photo"].flatMap({ m in Self.styles.map { (m, $0) } }) {
            let url = try file(member, in: style)
            let height = try XCTUnwrap(try PropFile(contentsOf: url).height)
            let full = try showing(loadDrawing(prop: url, style: style, size: height))
            let blank = try showing(loadDrawing(prop: url, style: style, size: height, with: ["stand_in": 0]))
            XCTAssertGreaterThan(blank, 0, "\(member) in \(style)")
            XCTAssertLessThan(blank, full, "\(member) in \(style): `stand_in = 0` hides the stand-in at the full form")
            let small = try showing(loadDrawing(prop: url, style: style, size: 48))
            let smallBlank = try showing(loadDrawing(prop: url, style: style, size: 48, with: ["stand_in": 0]))
            XCTAssertEqual(smallBlank, small, "\(member) in \(style): the small form keeps its stand-in")
        }
        // A scene that fills the face hides the stand-in by the param.
        let text = """
        size = [640, 480]
        fps = 30
        end = 1
        [style]
        name = "tooled"

        [[shape]]
        prop = "document"
        id = "doc"
        at = [320, 240]
        size = 240
        with = { stand_in = 0 }

        [[shape]]
        kind = "text"
        in = "doc/face"
        text = "Dear Sam"
        at = [0, 0]
        size = 24
        """
        for style in Self.styles {
            let s = try load(text.replacingOccurrences(of: "name = \"tooled\"", with: "name = \"\(style)\""))
            XCTAssertEqual(s.rigNotes, [], style)
            XCTAssertNotNil(try s.image(at: 0.5, panels: []), style)
        }
    }

    /// A person holds a thing at its hand's socket: a disc held at the boy's `hand-right` rises with the hand when
    /// the boy goes to `wave`, in each style.
    func testAPersonHoldsAThingAtItsHand() throws {
        for style in Self.styles {
            let text = """
            size = [900, 900]
            fps = 30
            end = 2
            [style]
            name = "\(style)"

            [[shape]]
            prop = "boy"
            id = "kid-a"
            at = [450, 450]
            size = 436

            [[shape]]
            kind = "disc"
            id = "lolly"
            at = [0, 0]
            frame = { at = "= at('kid-a/hand-right')" }
            size = 20

            [[go]]
            use = "kid-a"
            to = "wave"
            at = 0.5
            dur = 0.5
            """
            let s = try load(text)
            XCTAssertEqual(s.rigNotes, [], style)
            let lolly = try XCTUnwrap(s.run(of: .named("lolly"), key: "at"), style)
            guard case .point(_, let before)? = lolly.value(at: 0.2), case .point(_, let raised)? = lolly.value(at: 1.5) else {
                return XCTFail("no place for the lolly in \(style)")
            }
            XCTAssertLessThan(raised, before - 60, "\(style): the hand, and the lolly with it, rose")
        }
    }

    func testTheSmallFormsRest() throws {
        for style in Self.styles {
            let rows = Self.rows
            let asked = rows.reduce(0) { $0 + $1.gestures.count + $1.poses.count * 2 }
            for size in [48.0, 24.0] {
                let s = try load(scene(style, size: size, rows: rows))
                XCTAssertEqual(s.rigNotes.count, asked, "\(style) at \(size): one note for each go and each play")
                for row in rows where !row.poses.isEmpty || !row.gestures.isEmpty {
                    XCTAssertTrue(s.rigNotes.contains { $0.contains("`\(row.name)-use`") }, "\(row.name) in \(style) at \(size)")
                }
            }
        }
    }
}
