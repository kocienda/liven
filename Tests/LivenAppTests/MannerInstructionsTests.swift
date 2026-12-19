import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// The instructions both connections send are composed from the scene's manner: its style folder's, or the fallback's.
/// A Tooled scene's are the instructions sent before the manner was the style's, but for the sentences that named
/// Tooled's looks and for Tooled's manner text, which `Fixtures/instructions/` holds as they were, the manner as
/// `tooled-manner.md`, from before Tooled had one look; a style with a manner of its own speaks for
/// itself; and with no manner, nothing names one.
final class MannerInstructionsTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/instructions")
    let reference = "## The three layers\n\nA scene, a style and props.\n\n### Names\n\nEvery thing has a name.\n\n### Clocks: a group's own time\n\nClocks.\n\n### The shapes\n\nThe shapes.\n\n#### Writing by hand\n\nBy hand.\n\n## The app\n\nThe app."
    let scene = URL(fileURLWithPath: "/fixed/project/card.liven"), castMember = URL(fileURLWithPath: "/fixed/project/props/lamp.toml")
    let ref = URL(fileURLWithPath: "/fixed/liven.md"), checker = URL(fileURLWithPath: "/fixed/liven"), pictures = URL(fileURLWithPath: "/fixed/pictures", isDirectory: true)
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-manner-\(UUID().uuidString)", isDirectory: true).resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// The sentences that were rewritten on purpose, each as it reads now and as the goldens hold it.
    let rewritten = [
        // The speed and strike readers took a form with no name, which reads the thing the formula is on, and Bingo
        // gained the readers of motion over time carriage reads, `accel`, `carry` and `rolled`, after `vel`, and the
        // fixed read `hang`, which `liven bingo`'s list names after `jaunt`.
        ("  vel('name', k)    how fast it moves, a point in px/s; `vel()`, as `stretch()`, `squash()` and `impact()`, reads the thing it is on\n"
            + "  accel('name', k)  how fast its speed changes, a point in px/s²\n"
            + "  carry('name', k)  where its soft body carries on past its motion, a share of its size by its material's give and ring\n"
            + "  rolled('name', k) how far it has turned rolling since it was first drawn, in degrees, clockwise as it goes right\n",
         "  vel('name', k)    how fast it moves, a point in px/s\n"),
        ("  hang('name')" + String(repeating: " ", count: 13) + "which way the thing `name` hangs from its pivot at rest, a point in px from its pivot to the middle of its box in its group's space: down for an arm, up for a head; `hang()` reads the thing it is on\n", ""),
        // Bingo gained the law of timing, `trip_time`, which `liven bingo`'s list names after `jaunt`.
        ("  trip_time(dur, distance)  the seconds a trip of `distance` px takes the thing it is on: `dur` for 600 px, longer for a farther trip and a heavier material, held between half and twice `dur` and laid toward `dur` as its `jaunt` falls below 1\n", ""),
        // The anticipating curves joined `liven curves` after the springs, and its custom line gained their table
        // form and the wind before any other curve; an accent took an `ease`, which the line on where it goes says.
        ("ease goes on fly, appear, move, draw, tuck, exit and accent; with none each moves as it always has: fly and appear out-cubic, move, draw and tuck in-out-cubic, exit in-cubic, and an accent's wave runs steadily",
         "ease goes on fly, appear, move, draw, tuck and exit; with none each moves as it always has: fly and appear out-cubic, move, draw and tuck in-out-cubic, exit in-cubic"),
        ("anticipate     Winds back a little before it goes, then out and easing to rest: a thing gathering itself.\nanticipate-back Winds back, goes, and passes its mark a little before it comes back: anticipation with a cheerful arrival.\n", ""),
        ("custom: ease = [x1, y1, x2, y2] (a cubic bezier), ease = { spring = { bounce = 0.3 } } or ease = { anticipate = 0.12 } (the share of the trip it winds back by, anticipate-back alike; in a move, = 0.08 * jaunt() follows the dial), or ease = { anticipate = 0.1, then = \"in-cubic\" } (the same wind before any other curve)", "custom: ease = [x1, y1, x2, y2] (a cubic bezier) or ease = { spring = { bounce = 0.3 } }"),
        // A trip from one place to another got a name, `travel`, a named move's use, which joined the keys every
        // shape takes after `move`; a group already took the key, as how far along its route a use stands.
        ("fly, appear, enter, move, travel, accent", "fly, appear, enter, move, accent"),
        // How far past true a thing moves, `jaunt`, joined the keys every shape and every group takes after `material`,
        // and Bingo gained the reader `jaunt`, which `liven bingo`'s list names after `material`.
        ("glow, material, jaunt", "glow, material"),
        ("ahead, material, jaunt;", "ahead, material;"),
        ("  jaunt('name')            how far past true the thing `name` moves, 0 to 2, its own `jaunt` else its group's, the movie's or its style's; `jaunt()` reads the thing it is on\n", ""),
        // What a thing is made of, `material`, joined the keys every shape and every group takes after the goldens were
        // taken, and Bingo gained the reader `material`, which `liven bingo`'s list names after `shot_length`.
        ("glow, material", "glow"),
        ("ahead, material;", "ahead;"),
        // Both connections gained the paragraph that tells what a material is, after the cast's, and Claude Code's
        // commands gained `liven materials` after `curves`.
        ("\n\n" + ClaudeCode.materials, ""),
        ("\n" + ClaudeCode.materials, ""),
        ("name, `/fixed/liven materials /fixed/project/card.liven` the materials a thing can name with their numbers, and", "name, and"),
        ("  material('name', 'key')  the number `key` of the thing `name`'s material: bounce, friction, give, ring or weight, its own written bounce, friction or mass first; `material('key')` reads the thing it is on\n", ""),
        // The forms of a member in depth joined `liven shapes` after the goldens were taken: a limb between joints,
        // the two kinds that stand only in a part in depth, and a route such a member rides.
        ("; in a part of a member in depth its ends are parts' names, their joints, or three numbers in its part's space, and it is drawn by the outline the camera sees", ""),
    ] + ShapeKinds.all.filter { ShapeKinds.uninserted.contains($0.name) }.map { kind in
        ("\n\(kind.name.padding(toLength: 8, withPad: " ", startingAt: 0)) \(kind.summary)\n         keys: \(kind.keys.joined(separator: ", "))", "")
    } + [
        // A shape's `z`, its place among its group's shapes, joined the keys every shape takes after the goldens were
        // taken.
        ("opacity, index, z, shadow,", "opacity, index, shadow,"),
        // A group's `z`, its place among the things beside it, joined the keys a group takes after the goldens were
        // taken, and a part's or a use's `turn` in depth after it, and a use's `route`, `travel` and `ahead` after that.
        ("echo, behave, clock, z, depth, plane, stand, turn, route, travel, ahead;", "echo, behave, clock;"),
        // How a thing stands in the world, `depth`, `plane` and `stand`, joined the keys every shape and every
        // group takes after the goldens were taken.
        // A mark's `over` and `side`, and a form's `far`, joined after them.
        (", stand, over, side", ", stand"),
        ("lit, shade, far, color", "lit, shade, color"),
        (", echo, behave, depth, plane, stand", ", echo, behave"),
        // The app took Director's words: a prop is a cast member and its use a sprite, the canvas the Stage, a beat a
        // marker, Shared the External Cast, and the assistant is told the older words it may still be given.
        (" " + ClaudeCode.olderWords, ""),
        // The tools and the key were named for a prop when the instructions were recorded.
        ("draw_cast_member", "draw_prop"),
        ("replace_in_cast_member", "replace_in_prop"),
        ("write_cast_member", "write_prop"),
        ("naming it in `cast-member`,", "naming it in `prop`,"),
        ("by name in `cast-member`", "by name in `prop`"),
        // The file's key for a sprite's cast member took the app's word; the Bingo guide names the key.
        ("`clip`, `trace`, `cast-member`,", "`clip`, `trace`, `prop`,"),
        ("a cast member's use takes them too, with cast-member, id, with and size", "a prop's use takes them too, with prop, id, with and size"),
        ("an act's `ease`, a cast member's `with`.", "an act's `ease`, a prop's `with`."),
        (": a cast member with `height` ", ": a prop with `height` "),
        ("\n\n" + ClaudeCode.olderMemberWords, ""),
        ("that a cast member is drawn ", "that a prop is drawn "),
        ("Write a cast member as they ", "Write a prop as they "),
        ("at a cast member in the ", "at a prop in the "),
        ("gives the member's file's path", "gives the prop file's path"),
        ("Change the cast member to do ", "Change the prop to do "),
        ("it. The cast member may be ", "it. The prop may be "),
        ("it a cast member the engine ", "it a prop the engine "),
        ("else. A cast member is drawn at rest;", "else. A prop is a member of the cast at rest;"),
        ("in the cast member that moves ", "in the prop that moves "),
        ("in the cast member an `id` ", "in the prop an `id` "),
        ("uses the cast member knows each ", "uses the prop knows each "),
        ("Draw the cast member in Tooled, ", "Draw the prop in Tooled, "),
        ("Write the cast member as the ", "Write the prop as the "),
        ("or a cast member with a ", "or a prop with a "),
        ("reads the cast member with the ", "reads the prop with the "),
        ("draw the cast member standing alone ", "draw the prop standing alone "),
        ("Where the cast member has a ", "Where the prop has a "),
        ("cast: the cast members, pictures and ", "cast: the props, pictures and "),
        ("anew. A cast member is put on the Stage as a sprite, a `[[shape]]` entry ", "anew. A prop is used with a `[[shape]]` entry "),
        ("member of the External Cast stands in ", "member of Shared stands in "),
        ("font of the External Cast's draws from ", "font of Shared's draws from "),
        ("member of the Built-In Cast is a cast member Liven carries: ", "member of Built In is a prop Liven carries: "),
        ("give its sprite `label =", "give its use `label ="),
        ("up. A cast member beside the ", "up. A prop beside the "),
        ("member that the Internal, External and Built-In Cast do not", "member that This Scene, Shared and Built In do not"),
        ("apart: the member's file holds", "apart: the prop file holds"),
        ("on the Stage: a move,", "on the canvas: a move,"),
        ("says the Stage shows a", "says the canvas shows a"),
        // The states moved from the Editor Header's State control into the Property Inspector's States section.
        ("in the Property Inspector's States section and", "in the app's State control and"),
        ("at a marker, check it", "at a beat, check it"),
        ("as the Stage's selection does.", "as the canvas's selection does."),
        ("scene a marker in `[beats]`", "scene a beat in `[beats]`"),
        ("to that marker by name,", "to that beat by name,"),
        ("and a marker that quotes", "and a beat that quotes"),
        ("is a marker cued to", "is a beat cued to"),
        ("idea a marker cued to", "idea a beat cued to"),
        ("to those markers; then run", "to those beats; then run"),
        ("where each marker's word is", "where each beat's word is"),
        ("saying which marker stands on", "saying which beat stands on"),
        ("a shape, sprite or group", "a shape, prop use or group"),
        ("member of the External Cast, call take_member ", "member of Shared, call take_member "),
        ("and the cast member's whole file, which ", "and the whole prop file, which "),
        ("or a marker's name, and", "or a beat's name, and"),
        ("to those markers; then read", "to those beats; then read"),
        ("with, its markers among it,", "with, its beats among it,"),
        ("at the cast member `/fixed/project/props/lamp.toml` in ", "at the prop `/fixed/project/props/lamp.toml` in "),
        ("asks. The cast member may be ", "asks. The prop may be "),
        ("Change the cast member, and any ", "Change the prop, and any "),
        ("everything a cast member can say: ", "everything a prop can say: "),
        ("reference a cast member is drawn ", "reference a prop is drawn "),
        ("what a cast member can say, ", "what a prop can say, "),
        ("`--size` the cast member's own `height`, ", "`--size` the prop's own `height`, "),
        ("pixels the cast member is drawn ", "pixels the prop is drawn "),
        ("beside the cast member.\n\nWhenever ", "beside the prop.\n\nWhenever "),
        ("for a cast member\n\n### ", "for a prop\n\n### "),
        // The cast became five men and five women: the kid became the boy, the person shown whole, the uncle the
        // grandpa and the neighbor the neighbor man, and the girl, the gal, the gent, the grandma and the neighbor
        // woman joined, then the five drawn as neither a man nor a woman: a kid, an adult, a relative, an elder and a
        // neighbor.
        ("a person, `boy`; and an animal", "a person, `kid`; and an animal"),
        ("\n\n## `boy`\n\n", "\n\n## `kid`\n\n"),
        // The members named after the three shown whole are the fallback cast's, whatever it holds.
        ("The rest are drawn the same way: " + StyleCast.fallback.names.filter { !ClaudeCode.examples.contains($0) }.map { "`\($0)`" }.joined(separator: ", ") + ".",
         "The rest are drawn the same way: `arrow`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`, `flamingo`, `heart`, `lady`, `laptop`, `lock`, `neighbor`, `robot`, `rooster`, `uncle`."),
        ("Draw in the scene's manner, the look its style gives everything on screen. This scene is in Tooled, whose rules are given after the reference: follow them, ",
         "Draw in the scene's manner, the look its style gives everything on screen. A scene in `tooled` or `tooled-night` is in Tooled, Liven's drawing manner, whose rules are given after the reference: follow them, "),
        ("each style sets its type in the face its `[type]` names, which `liven style <name>` prints",
         "the `liven` look sets its type in `IBMPlexSans-Bold` and the `tooled` and `tooled-night` looks in `IBMPlexSerif-Bold`"),
        ("Tooled, the drawing manner of the scene's style:", "Tooled, Liven's drawing manner, which the `tooled` and `tooled-night` styles draw in:"),
        ("Tooled, the drawing manner this member is drawn in:", "Tooled, Liven's drawing manner, which every member of the cast is drawn in:"),
        ("prints a style by name, such as `neomod`.", "prints a style by name, such as `liven`."),
        ("Tooled is in the product as the style folder `tooled/` the engine carries (`docs/liven.md`, \"Style folders\"): its looks `tooled` and `tooled-night`, each the other's `twin`, this text as its `manner.md`, and in its `props/` the manner's first cast, the built-in props (`docs/liven.md`, \"Props\"):",
         "Tooled is in the product. The styles `tooled` and `tooled-night` are built into the engine (`docs/liven.md`, \"A style\"), each the other's `twin`, and the manner's first cast ships as the built-in props (`docs/liven.md`, \"Props\"):"),
        ("A new drawing is written as they are, and the assistant is sent this text for a scene in Tooled and for any scene whose style has no manner of its own.",
         "A new drawing is written as they are, and the product carries this text beside the reference for the assistant."),
        // Tooled has one look, so a member is drawn alone on its one ground; the goldens hold the two it had.
        ("/fixed/pictures/<name>.png`, on its manner's one ground, `--size` the prop's own `height`, and read the PNG.",
         "/fixed/pictures/<name>-day.png` for the day ground and the same with `--style tooled-night` and `<name>-night.png` for the night, `--size` the prop's own `height`, and read both PNGs."),
        ("then draw it standing alone on its manner's ground, look at it, and fix what fails until it passes.",
         "then draw it standing alone on the day and the night ground, look at both, and fix what fails until both pass."),
        ("After every change, draw the prop standing alone on its ground, call draw_prop with `ground` `day`, and look at it before you report; fix what fails, and draw it again.",
         "After every change, draw the prop standing alone on the day ground, call draw_prop with `ground` `day`, and on the night ground, call it again with `ground` `night`, and look at both before you report; fix what fails, and draw both again."),
        ("After every change, draw the prop standing alone on its ground, `/fixed/liven still /fixed/project/props/lamp.toml --style tooled --size <px> --out /fixed/pictures/<name>.png`, and look at it before you report; fix what fails, and draw it again.",
         "After every change, draw the prop standing alone on the day ground, `/fixed/liven still /fixed/project/props/lamp.toml --style tooled --size <px> --out /fixed/pictures/<name>-day.png`, and on the night ground, `/fixed/liven still /fixed/project/props/lamp.toml --style tooled-night --size <px> --out /fixed/pictures/<name>-night.png`, and look at both before you report; fix what fails, and draw both again."),
        ("`/fixed/liven style tooled` prints Tooled's look, its palette's colors among them.",
         "`/fixed/liven style tooled` prints Tooled's day look, its palette's colors among them, and `/fixed/liven style tooled-night` its night look."),
        ("to draw it standing alone, call draw_prop with its name, which draws it on its manner's one ground, and look at it.",
         "to draw it standing alone, call draw_prop with its name and `ground` `day`, then `night`, and look at both."),
        // The baker was renamed the lady, so the members named after the three shown whole name her in her place.
        ("The rest are drawn the same way: `arrow`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`, `flamingo`, `heart`, `lady`, `laptop`,",
         "The rest are drawn the same way: `arrow`, `baker`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`, `flamingo`, `heart`, `laptop`,"),
        // The cast gained the `dude`, so the members named after the three shown whole name it too.
        ("The rest are drawn the same way: `arrow`, `baker`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`,",
         "The rest are drawn the same way: `arrow`, `baker`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `face`,"),
        // The assistant was given `liven sheet`, to see members of the cast together, beside `liven still`.
        ("\n\n" + ClaudeCode.sheeting(checker: URL(fileURLWithPath: "/fixed/liven"), pictures: URL(fileURLWithPath: "/fixed/pictures"), styles: ""), ""),
        // Both connections were told what a treatment is, read from a reference, and how each writes its two files.
        ("\n\n" + ClaudeCode.treating(treatment: "write that file and nothing else", script: "write the movie's script"), ""),
        ("\n\n" + ClaudeCode.treating(treatment: "call write_treatment with the whole treatment", script: "call write_script with the movie's script"), ""),
        // Both connections were told to end a rung of the line by proposing what comes next, each with its own tool.
        ("\n\n" + ClaudeCode.proposing(tool: Proposal.questionTool), ""),
        ("\n\n" + ClaudeCode.proposing(tool: Proposal.tool), ""),
        // Both connections were told how a script is broken down into shots and how a thing is drawn in one, each
        // in its own words for listing the shots and seeing the cards, and Claude Code was given `liven shots`.
        ("\n\n" + ClaudeCode.breakingDown, ""),
        ("\n\n" + ClaudeCode.shotWorking(listing: "`/fixed/liven shots /fixed/project/card.liven` prints the shots",
                                         cards: "add `--cards` to `/fixed/liven still` to draw the camera's cards as the Stage does"), ""),
        ("\n\n" + ClaudeCode.shotWorking(listing: ClaudeCode.shotsListed, cards: ClaudeCode.cardsDrawn), ""),
        (" `/fixed/liven shots /fixed/project/card.liven` prints a movie's shots, one line each with its kind, its span and its note.", ""),
        // Both connections were told of a scene's `refer`: the files a series shares, its castings and `take`.
        ("\n\n" + ClaudeCode.referring, ""),
        // A movie's shots gave Bingo `shot_length`, which `liven bingo`'s list names.
        ("  shot_length('name')      the length in seconds of the movie's shot `name`; inside a shot, `cut` is its own\n", ""),
        // Bingo gained a point in three dimensions and a list, which `liven bingo`'s grammar, functions and block name.
        ("  points in depth  [x, y, z], which add, subtract and scale by a number; x right, y up, z toward the viewer\n", ""),
        ("  lists        [a, b, c], any values, taken apart by place: v[0]; a point is a list of two numbers, so p[0] is its x\n", ""),
        ("a point's x, in two dimensions or three", "a point's x"),
        ("a point's y, in two dimensions or three", "a point's y"),
        (" (`+ az·bz` in three dimensions)", ""),
        ("  z(p)                     a point in three dimensions' z, larger nearer the viewer\n", ""),
        ("  tan(x)                   the tangent of an angle in degrees\n", ""),
        ("  rotx(p, a)               a point in three dimensions turned `a` degrees about x, counter-clockwise seen from x's tip: its top tipped toward the viewer\n", ""),
        ("  roty(p, a)               a point in three dimensions turned `a` degrees about y, counter-clockwise seen from above: a point in front going to the frame's right\n", ""),
        ("  rotz(p, a)               a point in three dimensions turned `a` degrees about z, counter-clockwise in the frame, against `tilt`\n", ""),
        ("  project(p, lift)         a point in three dimensions laid on the frame, where y runs down, as `[x, −y]`; a `lift` draws a nearer point farther from y = 0, `[x, −y·(1 + lift·z)]`\n", ""),
        ("  A `fn` may give a list its caller takes apart by place: `fn leg(a) = [hip(a), knee(a), ankle(a)]`, then `leg(t)[1]`.\n", ""),
        // A path may be written through points, which `liven shapes`' line for it names.
        ("; or through points in `through`, each joined by `joins` (corner, smooth or a round of a radius), closed unless `closed = false`", ""),
        ("keys: d, box, rule, op, of, through, joins, closed, radius,", "keys: d, box, rule, op, of, radius,"),
        // A scene's light, whose four names `liven bingo` lists after the frame's size.
        ("  light_from   the direction toward the light, [x, y, z] unit, x right, y up, z toward the viewer\n  light_amount how deep the light's shade is, 0 to 1\n  light_sky    the scene's sky, a hex word\n  light_shine  how strong a shine is, 0 to 1: a use's own `shine`, else its light's\n               (on a panel, the manner's fixed light: the upper left, amount 1, the ground as sky, shine 0.5)\n", ""),
        // Bingo's `shade`, listed after `mix`.
        ("  shade(c, depth)          the color `c`, a role or hex, `depth` tones deep (1 when left out, 0 to 11) times the light's amount, as a word in hex: a role's named shade at 1\n", ""),
        // Bingo's `facing`, listed after `dot`.
        ("  facing(n)                how squarely a face whose normal is `n` is turned to the light: `dot(unit(n), light_from)`, from -1 to 1; `n` is a point in depth, or a point of the frame, whose y runs down, read as `[x, −y, 0]`\n", ""),
        // A member that holds a member the cast has rather than drawing it again.
        (" " + ClaudeCode.holding, ""),
        // And `address`, which places art on a mesh, and `toned`, which paints it in its mesh's two tones, after a
        // shape's `behave`.
        // And a shape's `glow`, after them.
        ("address, toned, glow", "address, toned"),
        ("echo, behave, address, toned", "echo, behave"),
    ]

    /// The two lines of `liven shapes` for a kind added after the goldens were taken, the `limb`.
    var kinded: [(String, String)] {
        let lines = ShapeKinds.listing.components(separatedBy: "\n")
        guard let at = lines.firstIndex(where: { $0.hasPrefix("limb ") }) else { return [] }
        // And the cast shade a `path` was given after them, its clause and its three keys.
        let cast = ["; or, with `cast`, `onto` and `reach`, the shade one shape casts on another, the first's outline moved `reach` px away from the light and laid on the second's, in the second's color's shade unless it gives its own `color`": "",
                    "of, cast, onto, reach, through": "of, through",
                    // And `floor`, which every shape and group takes since.
                    "in, on, clip, floor, trace": "in, on, clip, trace",
                    // And a plane's `faces` and `lamp`, after a shape's `floor`.
                    "in, on, clip, floor, faces, lamp, trace": "in, on, clip, trace",
                    // And a group's `distance`, after its `floor`.
                    "in, on, clip, floor, distance, trace": "in, on, clip, trace",
                    // And a text's wrapping and stacking, which a notebook's column is set with.
                    "; with `wrap`, a width in px, broken at its spaces into lines `leading` times the size apart (1.4 by default), with `bullet`, a color, starting with a disc `hang` px (28 by default) left of its left edge, and with `below`, `true` or a text's `id`, standing `gap` px under that text's last line": "",
                    "case, wrap, leading, bullet, hang, below, gap, color": "case, color"]
        // And the line on a shape's `glow`, after the keys every shape takes.
        let glow = lines.first { $0.hasPrefix("a shape's glow") }.map { [($0 + "\n", "")] } ?? []
        return [(lines[at] + "\n" + lines[at + 1] + "\n", "")] + glow + cast.map { ($0.key, $0.value) }
    }

    /// The lines of `liven bingo` for the turns and transforms, the readers of a joint and `world`, which Bingo gained
    /// after the goldens were taken: each function's line, `world`'s two and the readers' five, read from the listing
    /// as it stands.
    var turned: [(String, String)] {
        let starts = ["  turning(", "  turned(", "  transform(", "  moved(", "  inverse(", "  joint(", "  joint_seen(", "  joint_turn(",
                      "  A turn, made by turning(", "  transform, made by transform(", "  world("]
        let listing = Bingo.listing
        // `world`'s line goes on under its name.
        let world = listing.firstIndex { $0.hasPrefix("  world(") }.map { $0 + 1 < listing.count ? [listing[$0 + 1]] : [] } ?? []
        return listing.filter { line in starts.contains { line.hasPrefix($0) } || world.contains(line) }.map { ($0 + "\n", "") }
    }

    /// The paragraphs on a person's face, which both connections were given after the goldens were taken: the movie's
    /// keys with the face set's states and expressions, how a member's file places its face, and the sentence on the
    /// face of a person a movie's assistant makes.
    var faced: [(String, String)] {
        let tooled = Manner.of(style: "tooled", styles: TooledPreset.styles)
        return [
            ("\n\n" + ClaudeCode.facing(tooled, listing: "`/fixed/liven check <member>`, given a member's file or a built-in member's name, lists the face it wears in its `face:` line, and `/fixed/liven still <member> --expression <name>` draws it in one."), ""),
            ("\n\n" + ClaudeCode.facing(tooled, listing: "To see a member beside the movie in an expression, call draw_cast_member with its name and `expression`."), ""),
            ("\n\n" + ClaudeCode.memberFaces(check: "draw it in one with `/fixed/liven still /fixed/project/props/lamp.toml --expression worried`, beside the options you draw it alone with"), ""),
            ("\n\n" + ClaudeCode.memberFaces(check: "draw it in one by calling draw_cast_member with `expression` `worried`"), ""),
            (" " + ClaudeCode.makingFaces, ""),
        ]
    }

    /// Today's instructions as the goldens hold them: Tooled's manner text as it was, each member the instructions
    /// carry whole as it was before the cast was rigged (`tooled-<name>.toml` beside the goldens, where the member
    /// has been rigged since), then each rewritten sentence.
    func asBefore(_ text: String) throws -> String {
        let manner = try XCTUnwrap(Manner.of(style: "tooled", styles: TooledPreset.styles)).text
        let was = Reference.manner(try golden("tooled-manner.md"))
        var then = text.replacingOccurrences(of: Reference.manner(manner), with: was)
        let tooled = try TooledPreset.folder
        for name in ClaudeCode.examples where FileManager.default.fileExists(atPath: fixtures.appendingPathComponent("tooled-\(name).toml").path) {
            let now = try String(contentsOf: try XCTUnwrap(tooled.member(name)), encoding: .utf8)
            let before = try golden("tooled-\(name).toml")
            then = then.replacingOccurrences(of: now.trimmingCharacters(in: .whitespacesAndNewlines), with: before.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        // The document was a scene when the goldens were taken and is a movie now, and the goldens say movie nowhere:
        // today's text and each rewritten sentence are read in the old word before the sentences are put back.
        let scened = { (text: String) in
            text.replacingOccurrences(of: "This Scene, Shared and Built In for the Internal, External and Built-In Cast, and a scene for a movie, the file the user works in.",
                                      with: "and This Scene, Shared and Built In for the Internal, External and Built-In Cast.")
                .replacingOccurrences(of: #"\bmovie"#, with: "scene", options: .regularExpression)
                .replacingOccurrences(of: #"\bMovie"#, with: "Scene", options: .regularExpression)
        }
        return ([try listing(), try movesListing()] + kinded + faced + turned + carried + moved + rewritten + Self.bingoMath).reduce(scened(then)) { $0.replacingOccurrences(of: scened($1.0), with: $1.1) }
    }

    /// Bingo's listing as it grew after the goldens were taken: the `list` form beside `sum`, which was the one
    /// repetition; `cross`, `gauss`, `superellipse` and the rest of the math among the functions; and the rule that a file never declares
    /// a built-in again. Each is read from the listing itself. Last, the count `sum` and `list` take lost its cap of 1,000.
    static let bingoMath: [(String, String)] = {
        let lines = Bingo.listing
        var out: [(String, String)] = []
        if let k = lines.firstIndex(where: { $0.hasPrefix("  list         list(k, count, formula)") }) {
            out.append((lines[(k - 1)...(k + 1)].joined(separator: "\n"), lines[k - 1] + "; the one repetition"))
        }
        let later = ["asin(x)", "acos(x)", "atan(x)", "atan2(y, x)", "hypot(a, b, …)", "sinh(x)", "cosh(x)", "tanh(x)", "asinh(x)", "acosh(x)",
                     "atanh(x)", "log(x)", "log2(x)", "log10(x)", "exp2(x)", "cbrt(x)", "trunc(x)", "deg(x)", "rad(x)", "step(edge, x)", "wrap(x, lo, hi)"]
        for signature in ["cross(a, b)", "gauss(d, s)", "superellipse(a, w, d, e)"] + later {
            if let line = lines.first(where: { $0.hasPrefix("  " + signature + " ") }) { out.append(("\n" + line, "")) }
        }
        if let k = lines.firstIndex(where: { $0.hasPrefix("  Never declare again what is built in") }) {
            out.append(("\n" + lines[k] + "\n" + lines[k + 1], ""))
        }
        out.append(("count a whole number of 0 or more", "count a whole number from 0 to 1,000"))
        return out
    }()

    /// How a thing moves, restraint first, said through both connections just before the pacing.
    let moved: [(String, String)] = [(ClaudeCode.moving + "\n\n", "")]

    /// What a moved thing carries, `carriage`, joined the keys every shape and every group takes after `jaunt`, and
    /// the `real` dial after it, between the two, and a group's `mm`, px a millimeter, after `carriage`.
    let carried: [(String, String)] = [
        ("glow, material, jaunt, real, carriage", "glow, material, jaunt"),
        ("ahead, material, jaunt, real, carriage, mm;", "ahead, material, jaunt;"),
    ]

    /// `liven behaviors`' listing, which both connections carry, as the built-ins give it now and as the goldens hold
    /// it: Liven's behaviors grew from the twelve the goldens list to the families of carriage, life, and relation and
    /// force, so the whole listing is one rewritten passage, read from the system prompt's golden.
    func listing() throws -> (String, String) {
        let now = BehaviorCatalog.text(behaviors: BehaviorCatalog(folders: []).entries).joined(separator: "\n")
        let golden = try golden("system-prompt.txt")
        let start = try XCTUnwrap(golden.range(of: "\norbit         Circles")).lowerBound
        let use = try XCTUnwrap(golden.range(of: "\nuse: behave = ", range: start..<golden.endIndex))
        let end = golden[use.upperBound...].firstIndex(of: "\n") ?? golden.endIndex
        return (now, String(golden[golden.index(after: start)..<end]))
    }

    /// `liven moves`' listing, which both connections that write a movie carry, as the built-ins give it now and as
    /// the goldens hold it: six moves took new names and `spin-in` is offered nowhere, so the whole listing is one
    /// rewritten passage, read from the system prompt's golden.
    func movesListing() throws -> (String, String) {
        let now = MotionCatalog.text(moves: MotionCatalog(folders: []).moves).joined(separator: "\n")
        let golden = try golden("system-prompt.txt")
        let start = try XCTUnwrap(golden.range(of: "\nenter\n  fade-in ")).lowerBound
        let use = try XCTUnwrap(golden.range(of: "\nuse: enter = ", range: start..<golden.endIndex))
        let end = golden[use.upperBound...].firstIndex(of: "\n") ?? golden.endIndex
        return (now, String(golden[golden.index(after: start)..<end]))
    }

    func golden(_ name: String) throws -> String { try String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8) }

    func blocks(_ b: [[String: Any]]) -> String { b.compactMap { $0["text"] as? String }.joined(separator: "\n\n<<<block>>>\n\n") }

    func testATooledScenesInstructionsAreTodays() throws {
        let tooled = try XCTUnwrap(Manner.of(style: "tooled", styles: TooledPreset.styles))
        XCTAssertEqual(tooled.name, "Tooled")
        let now = [
            "system-prompt.txt": ClaudeCode.systemPrompt(scene: scene, reference: ref, checker: checker, pictures: pictures, text: reference, manner: tooled, own: true),
            "cast-member-prompt.txt": ClaudeCode.castMemberPrompt(castMember: castMember, reference: ref, checker: checker, pictures: pictures, text: reference, manner: tooled),
            "api-system.txt": blocks(AnthropicAPI.system(reference: reference, manner: tooled, own: true)),
            "api-cast-member-system.txt": blocks(AnthropicAPI.castMemberSystem(reference: reference, manner: tooled)),
        ]
        for (name, text) in now {
            XCTAssertNotEqual(text, try golden(name), "\(name): a rewritten sentence is in it")
            XCTAssertEqual(try asBefore(text), try golden(name), name)
        }
        for name in ["system-prompt.txt", "cast-member-prompt.txt"] {
            XCTAssertTrue(now[name]!.contains(ClaudeCode.sheeting(checker: checker, pictures: pictures, styles: "")), "\(name) tells of `liven sheet`")
        }
    }

    /// A movie's instructions carry the face's vocabulary whole, through both connections: the nine keys, every state
    /// of every part and every expression of the set its people wear, its manner's or, with no manner, the fallback's.
    func testAMoviesInstructionsListEveryStateAndExpressionOfItsFaceSet() throws {
        for style in ["neomod", "tooled"] {
            let manner = try XCTUnwrap(Manner.of(style: style, styles: style == "tooled" ? TooledPreset.styles : nil))
            let set = try FaceSet(contentsOf: try XCTUnwrap(manner.folder.faceSet))
            XCTAssertEqual(set.name, style)
            let told = ClaudeCode.facing(manner)
            XCTAssertTrue(told.contains("The face set `\(style)` gives"), style)
            for key in FaceSet.faceKeys { XCTAssertTrue(told.contains("`\(key)`"), "\(style): the key \(key)") }
            for family in FaceSet.Family.allCases {
                XCTAssertFalse(set.states(of: family).isEmpty, "\(style): \(family)")
                for state in set.states(of: family) { XCTAssertTrue(told.contains("`\(state)`"), "\(style): the state \(state) of \(family)") }
            }
            XCTAssertTrue(set.expressions.count > 40, style)
            for name in set.expressions { XCTAssertTrue(told.contains("`\(name)`"), "\(style): the expression \(name)") }
            XCTAssertTrue(told.contains("a go may carry `to`, a pose, and an expression together"))
            XCTAssertTrue(told.contains("A pose never changes a face"))
            XCTAssertTrue(told.contains("`[expression.<name>]`"))
            let scene = ClaudeCode.systemPrompt(scene: self.scene, reference: ref, checker: checker, pictures: pictures, text: reference, manner: manner, own: true)
            XCTAssertTrue(scene.contains(told), "\(style): Claude Code's instructions")
            XCTAssertTrue(scene.contains("`/fixed/liven check <member>`, given a member's file or a built-in member's name, lists the face it wears in its `face:` line"))
            XCTAssertTrue(blocks(AnthropicAPI.system(reference: reference, manner: manner, own: true)).contains(told), "\(style): the API's instructions")
        }
        // With no manner the people wear the fallback's set.
        XCTAssertEqual(ClaudeCode.facing(nil), ClaudeCode.facing(try XCTUnwrap(Manner.of(style: "neomod", styles: nil))))
    }

    /// A cast member's instructions say how a person's file places its face and how it is drawn in an expression,
    /// through both connections, and an audition's the same of its members.
    func testACastMembersInstructionsSayHowAPersonPlacesItsFace() throws {
        let manner = try XCTUnwrap(Manner.of(style: "neomod", styles: nil))
        let member = ClaudeCode.castMemberPrompt(castMember: castMember, reference: ref, checker: checker, pictures: pictures, text: reference, manner: manner)
        XCTAssertTrue(member.contains("A person's full form draws no eyes, lids, brows or mouth of its own. It says where its face sits with a `[face]` table"))
        XCTAssertTrue(member.contains("`/fixed/liven still /fixed/project/props/lamp.toml --expression worried`"))
        XCTAssertTrue(member.contains("gives them in `[face.own]`"))
        XCTAssertTrue(member.contains("A person's small form draws its resting face itself"))
        let api = blocks(AnthropicAPI.castMemberSystem(reference: reference, manner: manner))
        XCTAssertTrue(api.contains(ClaudeCode.memberFaces(check: "draw it in one by calling draw_cast_member with `expression` `worried`")))
        // The manner's text, sent after the reference, says where the built-in people put theirs.
        XCTAssertTrue(Reference.manner(manner.text).contains("## A person's face"))
        XCTAssertTrue(Reference.manner(try XCTUnwrap(Manner.of(style: "tooled", styles: TooledPreset.styles)).text).contains("## A person's face"))
        XCTAssertTrue(ClaudeCode.casting(manner).hasSuffix(ClaudeCode.makingFaces))
    }

    /// What the assistant is told names a cast member's key `cast-member` and its tools for a cast member: no
    /// instruction, through either connection, says the key or a tool by the old word. The reference and the manner's
    /// text are left out, being the docs' own words.
    func testNoInstructionNamesTheOldKeyOrAnOldTool() throws {
        let tools = try [AnthropicAPI.tools, AnthropicAPI.castMemberTools].map { String(decoding: try JSONSerialization.data(withJSONObject: $0), as: UTF8.self) }
        let texts = [
            "scene": ClaudeCode.systemPrompt(scene: scene, reference: ref, checker: checker, pictures: pictures),
            "cast member": ClaudeCode.castMemberPrompt(castMember: castMember, reference: ref, checker: checker, pictures: pictures),
            "api scene": blocks(AnthropicAPI.system(reference: nil)),
            "api cast member": blocks(AnthropicAPI.castMemberSystem(reference: nil)),
            "tools": tools[0],
            "cast member tools": tools[1],
        ]
        let old = try NSRegularExpression(pattern: #"\bprop\b|\w+_prop\b|\bprop_\w+"#)
        for (name, text) in texts {
            let whole = text as NSString
            var found: [String] = []
            for match in old.matches(in: text, range: NSRange(location: 0, length: whole.length)).prefix(3) {
                let from = max(0, match.range.location - 30), to = min(whole.length, match.range.location + match.range.length + 30)
                found.append(whole.substring(with: NSRange(location: from, length: to - from)))
            }
            XCTAssertEqual(found, [String](), name)
        }
    }

    func testNoMannerNamesNoTooled() throws {
        let scene = ClaudeCode.systemPrompt(scene: self.scene, reference: ref, checker: checker, pictures: pictures)
        let member = ClaudeCode.castMemberPrompt(castMember: self.castMember, reference: ref, checker: checker, pictures: pictures)
        for (name, text) in [("scene", scene), ("cast member", member)] {
            XCTAssertFalse(text.contains("Tooled"), name)
            XCTAssertFalse(text.contains("--style tooled"), name)
            XCTAssertFalse(text.contains("the drawing manner\n"), name)
        }
        XCTAssertTrue(scene.contains(ClaudeCode.drawing(nil, own: true)))
        XCTAssertTrue(member.contains(ClaudeCode.castMemberDrawing(nil)))
        XCTAssertTrue(scene.contains("--style tug --size <px>"))
    }

    func testAStyleWithItsOwnMannerSpeaksForItself() throws {
        let styles = scratch.appendingPathComponent("styles", isDirectory: true)
        try write("[ground]\ncolor = \"#f4f1ea\"\n", to: styles.appendingPathComponent("ink/style.toml"))
        try write("name = \"Ink\"\nrules = \"with every line one stroke of the brush\"\nshape = \"a cast member of `path` shapes alone\"\n", to: styles.appendingPathComponent("ink/manner.toml"))
        try write("# Ink\n\n## The rules\n\nOne stroke of the brush.\n", to: styles.appendingPathComponent("ink/manner.md"))
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"ink\"\n", to: card)
        let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: styles))
        XCTAssertEqual(resolved.manner.name, "Ink")
        XCTAssertTrue(resolved.own)
        XCTAssertEqual(resolved.manner.day, "ink")
        XCTAssertEqual(resolved.manner.night, "ink", "one look is both grounds")
        XCTAssertFalse(resolved.manner.twoGrounds)
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
        XCTAssertTrue(told.contains("This movie is in Ink, whose rules are given after the reference: follow them, with every line one stroke of the brush."))
        XCTAssertTrue(told.contains("# Ink, the drawing manner\n\n# Ink\n\n## The rules\n\nOne stroke of the brush."))
        XCTAssertTrue(told.contains("write it in the Ink manner"))
        XCTAssertTrue(told.contains("--style ink --size <px> --out /fixed/pictures/<name>.png`, on its manner's one ground"))
        XCTAssertFalse(told.contains("<name>-night.png"))
        XCTAssertFalse(told.contains("tooled"))
        XCTAssertFalse(told.contains("Tooled"))
        let api = blocks(AnthropicAPI.system(reference: reference, manner: resolved.manner, own: resolved.own))
        XCTAssertTrue(api.contains("Ink, the drawing manner of the movie's style:"))
        XCTAssertFalse(api.contains("Tooled"))
        // Ink carries no cast, so a cast member drawn in it is told there are no members to write from, not an empty list.
        XCTAssertEqual(ClaudeCode.members(resolved.manner), "# The built-in members\n\nThe Ink style carries no members yet: write a cast member from the reference and Ink's rules alone.")
        let api2 = blocks(AnthropicAPI.castMemberSystem(reference: reference, manner: resolved.manner))
        XCTAssertFalse(api2.contains("whole: ."))
        XCTAssertFalse(api2.contains("the same way: ."))
    }

    /// A manner whose style folder has a day and a night look draws a member alone on both, through both connections.
    func testAMannerWithTwoLooksDrawsAMemberOnBothGrounds() throws {
        let styles = scratch.appendingPathComponent("styles", isDirectory: true)
        try write("twin = \"ink-night\"\n[ground]\ncolor = \"#f4f1ea\"\n", to: styles.appendingPathComponent("ink/style.toml"))
        try write("twin = \"ink\"\n[ground]\ncolor = \"#101010\"\n", to: styles.appendingPathComponent("ink/style-night.toml"))
        try write("name = \"Ink\"\nrules = \"with every line one stroke of the brush\"\nshape = \"a cast member of `path` shapes alone\"\n", to: styles.appendingPathComponent("ink/manner.toml"))
        try write("# Ink\n\n## The rules\n\nOne stroke of the brush.\n", to: styles.appendingPathComponent("ink/manner.md"))
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"ink\"\n", to: card)
        let manner = try XCTUnwrap(Manner.resolve(scene: card, styles: styles)).manner
        XCTAssertTrue(manner.twoGrounds)
        XCTAssertEqual(manner.day, "ink")
        XCTAssertEqual(manner.night, "ink-night")
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: manner, own: true)
        XCTAssertTrue(told.contains("--style ink --size <px> --out /fixed/pictures/<name>-day.png` for the day ground and the same with `--style ink-night` and `<name>-night.png` for the night"))
        XCTAssertTrue(told.contains("draw it standing alone on the day and the night ground, look at both"))
        let member = ClaudeCode.castMemberPrompt(castMember: self.castMember, reference: ref, checker: checker, pictures: pictures, text: reference, manner: manner)
        XCTAssertTrue(member.contains("and on the night ground, `/fixed/liven still /fixed/project/props/lamp.toml --style ink-night --size <px> --out /fixed/pictures/<name>-night.png`"))
        XCTAssertTrue(member.contains("prints Ink's day look, its palette's colors among them, and `/fixed/liven style ink-night` its night look."))
        XCTAssertTrue(blocks(AnthropicAPI.system(reference: reference, manner: manner, own: true)).contains("call draw_cast_member with its name and `ground` `day`, then `night`, and look at both."))
        XCTAssertTrue(blocks(AnthropicAPI.castMemberSystem(reference: reference, manner: manner)).contains("call it again with `ground` `night`"))
    }

    /// A scene in `neomod` is told Neomod, its own manner, cut before its known gaps, and checks on its own look.
    func testANeomodSceneIsToldItsOwnManner() throws {
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"neomod\"\n", to: card)
        let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: nil))
        XCTAssertEqual(resolved.manner.name, "Neomod")
        XCTAssertTrue(resolved.own)
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
        XCTAssertTrue(told.contains("This movie is in Neomod, whose rules are given after the reference: follow them, "))
        XCTAssertTrue(told.contains("# Neomod, the drawing manner\n\n" + Reference.manner(resolved.manner.text)))
        XCTAssertTrue(told.contains("--style neomod --size <px>"))
        XCTAssertFalse(Reference.manner(resolved.manner.text).contains("## Known gaps in the engine"))
        // Its cast member is written from its own members: the folder, the boy and the cat whole, as Neomod draws them, the rest by name.
        let members = ClaudeCode.members(resolved.manner)
        XCTAssertTrue(members.contains("Three of the built-in members, whole: an object, `folder`; a person, `boy`; and an animal, `cat`."))
        XCTAssertTrue(members.contains("## `folder`\n\n```toml\n# A folder in the neomod manner"))
        XCTAssertTrue(members.contains("## `boy`\n\n```toml\n# The boy in Neomod"))
        XCTAssertTrue(members.contains("## `cat`\n\n```toml\n# The cat in Neomod"))
        XCTAssertTrue(members.contains("`robot`"))
        XCTAssertTrue(members.contains("`dude`"))
    }

    /// A style with no manner of its own is told the fallback's, Neomod's, whose folder holds the fallback cast: `liven`,
    /// the old look, and `default`, the dropped Default, which no folder carries any more.
    func testALivenOrDefaultSceneFallsBackToNeomod() throws {
        for style in ["liven", "default"] {
            let card = scratch.appendingPathComponent("card.liven")
            try write("size = [960, 540]\n[style]\nname = \"\(style)\"\n", to: card)
            let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: nil), style)
            XCTAssertEqual(resolved.manner, Manner.fallback, style)
            XCTAssertEqual(resolved.manner.name, "Neomod", style)
            XCTAssertFalse(resolved.own, style)
            let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
            XCTAssertTrue(told.contains("The cast falls back to Neomod, whose rules are given after the reference: a thing drawn in Neomod follows them, "), style)
            XCTAssertTrue(told.contains("# Neomod, the drawing manner\n\n" + Reference.manner(resolved.manner.text)), style)
            XCTAssertTrue(told.contains("--style neomod --size <px>"), style)
            XCTAssertTrue(blocks(AnthropicAPI.system(reference: reference, manner: resolved.manner, own: resolved.own)).contains("Neomod, the drawing manner the cast falls back to:"), style)
        }
    }
}
