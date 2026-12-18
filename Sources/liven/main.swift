// liven — draw a scene file as frames, a movie, or a still, or every scene of a folder.
//
//     liven render <scene> --frames <dir>     one PNG with alpha per frame, for a composer
//     liven render <scene> --movie <file> [--codec prores|h264|hevc]
//                                             one movie: ProRes 4444 with alpha for Final Cut unless --codec says
//                                             H.264 (an .mp4, no alpha) or HEVC with alpha (a .mov)
//     liven still  <scene> --out <png> [--at <t> | --still <name>] [--scale <n> | --width <px> | --height <px>]
//                          [--no-ground] [--guides]
//                                             one frame as a PNG
//     liven still  <scene> --out <png> --state <name> [--scale <n> | --width <px> | --height <px>] [--no-ground]
//                                             the scene as it stands in one of its `[state.*]`, with no timing:
//                                             every thing at rest with the state's values (`rest`: as written)
//     liven still  <scene> --out <png> --panel <t>,<scale>,<from>,<to>…     a poster of several moments
//     liven still  <scene> --out <png> --strip <from>,<to>[,<count>] [--guides]
//                                             several moments of a stretch in one
//                                             picture, each over its time; from and to are seconds or stills' names
//     liven check  <scene>                    read it, say what is in it and what it needs
//     liven check|still|render <member.toml>|<built-in cast member> [--size <px>] [--with <name>=<value>]…
//                          [--expression <name>] [--view <name>] [--jaunt <n>]
//                                             a cast member file drawn standing alone, one use of it on a frame fitted to
//                                             it, in the built-in look or `--style`; `--size` is the use's height
//                                             and `--with` gives a param, read as a number, true or false, or a word;
//                                             `--expression` names one of its face set's expressions, drawn on its face;
//                                             `--jaunt` is the use's `jaunt`, 0 to 2;
//                                             a set is seen through its first view, or the one `--view` names;
//                                             a built-in cast member's name with no file of that name draws the member
//     liven export <folder> --out <dir> (--movie [--codec …] | --frames | --stills [--scale … | --width … |
//                          --height …] [--no-ground])
//                                             every scene of a folder: a movie, the frames, or the stills of each
//     liven export-shots <scene> --out <dir> [--no-movies] [--no-list] [--no-animatic] [--codec …]
//                                             a movie with shots for an editor: a movie for each shot Liven draws, in
//                                             ProRes 4444 unless --codec says, the shot list as shots.md and
//                                             shots.json, and animatic.mp4, the whole video with the camera's cards
//                                             and a slate before every shot; then what it wrote and left out
//     liven storyboard <scene> [--out <png>]  a movie with shots as one picture of boards, one a shot: each its head, the
//                                             scene drawn at its board frame with the camera's cards, its length bar
//                                             with its markers and pin, and its words and note; beside the scene as
//                                             `<scene>.storyboard.png` unless --out says
//     liven shapes                            the vocabulary
//     liven curves                            the curves an act's `ease` can name
//     liven materials [<style> | <movie>]     the materials a thing can name: each with its five numbers, the style's
//                                             own over those lent to every style, a movie's own over its style's
//     liven bingo                             Bingo: the `=` values, `each` and the `bingo` block a scene or cast member
//                                             is worked out with when it is read
//     liven bingo --bench [--runs <n>] [--only <name>]… [--list]
//                                             Bingo's workloads timed, a line each: processor ns an operation, the
//                                             least of `--runs` runs (7); `Scripts/bench-bingo.sh` runs base against head
//     liven bingo --eval '<formula>' [--scene <scene>] [--at <t>] [--thing <name>] [--key <frame key>]
//                                             one formula worked out, its value printed: with a scene, its block,
//                                             beats and things in scope; `--at` the time (0 where not given);
//                                             `--thing` reads as that thing's own, `pose` its acts' value of `--key`
//     liven trace  <scene> <thing> [--key <key>] [--every <seconds>]
//                                             a thing's values down the scene's time, one line every 0.25 s unless
//                                             `--every` says: its formulas' keys and a simulated thing's place,
//                                             velocity and states, or the one `--key`; then each thing it touched
//     liven moves [<scene>]                   the named moves a shape or group can enter, leave or accent with:
//                                             the built-ins, the library's (`--moves`, `--library`) and the scene's
//     liven behaviors [<scene>]               the behaviors a shape, cast member or group can `behave` by: the built-ins,
//                                             the library's (`--behaviors`, `--library`) and the scene's
//     liven fonts [<scene>]                   the fonts a text shape's `font` can name: those in `fonts/` beside the
//                                             scene, the library's (`--fonts`, `--library`) and the Mac's
//     liven outline <scene> <shape>           write a text shape as a group of paths, one a glyph, in the scene
//                                             file: `<shape>` is the text's `id` or its address (`shape[3]`). It
//                                             is one way, and refused for a font whose file restricts it
//     liven outline <scene> <shape> --pen     write a text written by hand as its pen path: a hidden `path` with
//                                             the text's `draw`, and a `trace` on the text naming it, refused as
//                                             `outline` is for a font whose file restricts it
//     liven style [<name> | <file>]           a style's values as TOML: a built-in or library style by name, a style
//                                             file, or the style a scene file is drawn in; with none, `tug`
//     liven take <scene> <name> --library <dir>
//                                             copy the library's cast member, picture or font `<name>` beside the scene, with the
//                                             files it carries; where the scene already has a `<name>`, that is the
//                                             one used and nothing is copied
//     liven shoot check <file.shoot.toml>     read a shoot file, its times resolved through its movie's beats, and
//                                             say each act and when; launches nothing
//     liven shoot run <file.shoot.toml> [--out <dir>]
//                                             launch the subject, stage it, measure its anchors, perform its acts,
//                                             and write a shoot bundle whose `shoot.json` a movie binds to
//     liven grants [--request | --open <grant>] [--json]
//                                             what Liven's agent holds of Screen Recording and Accessibility; with
//                                             --request, ask macOS for what it lacks and open its Settings pane
//
//     liven transcribe <scene>                make the scene's `<scene>.words.json` from its `[narration]`: its take
//                                             heard; its script and its take, the script's words at the take's times;
//                                             or its script alone, the times estimated at its `rate`. It says what a
//                                             script and a take could not pair, and fails rather than estimate where
//                                             the take cannot be heard
//     liven words <scene> [--find "<phrase>"] the scene's narration as lines with their times; with `--find`, each
//                                             place the phrase is spoken, as a beat's `cue` matches it
//     liven reference <video | image> --out <dir>
//                                             a reference read for a treatment, with no model: each shot's strip as
//                                             `shot-<n>.png`, the cut times and each shot's span in `shots.json`,
//                                             and the words heard in `words.json` where it has speech. A movie is
//                                             read up to 3 minutes. It writes no treatment
//     liven sheet --style <s>[,<s>…] --out <png> [--category <word> | <member>…] [--size <px> | --sizes] [--columns <n>]
//     liven sheet --faces --style <s> --out <png> [<member>…]
//                                             members of the built-in cast drawn together as one labeled picture, on
//                                             each style's ground: every member, a category's, or those named. With
//                                             several styles, a member's cells stand side by side, a style each. Each
//                                             is drawn `--size` px tall (160 unless given), from the style folders of
//                                             the tree this `liven` was built from, which it names. `--sizes` draws
//                                             each member's full form at 48 px beside its small form at 48, and its
//                                             small form at 24 beside its mark at 24, each form forced and its 2×
//                                             pixels enlarged; a form the member does not have is left empty
//                                             `--faces` draws one style's face set instead: a column a member (the
//                                             people `adult`, `kid`, `elder`, `lady` and `face` unless named), a row
//                                             each state of each part over
//                                             the neutral face and then a row each expression, each cell the
//                                             member's head drawn large
//     liven swatch <material> --out <png> [--size <w>[,<h>]] [--density <px>] [--real <a>,<b>,…]
//                          [--picture <file> [--picture-mm <w>]] [--scene <movie>] [--style <s>]
//                                             a material drawn as flat swatches `--size` millimeters (100 unless given)
//                                             at `--density` px a millimeter (4) under the stage's own studio light,
//                                             a sized light, a fill, panels and a light gray ground, one at each stop
//                                             of `real` (0, 0.3 and 1 unless given); with `--picture`, that picture
//                                             beside them at the same scale, showing `--picture-mm` across (the
//                                             swatch's width unless given), read where it is and copied nowhere. A
//                                             material is the style's, or one `--scene`'s `[material.*]` tables write
//     liven spike <name> [--round] [--spikes <dir>]
//                                             a spike's round drawn as sheets into its `out/r<n>/`: one sheet a movie,
//                                             of its `[stills]` by name or else a strip across its length, and
//                                             `index.png`, every movie's pictures under its name with the spike's
//                                             question at its head, whose path is printed last. `--round` starts the
//                                             next round first, leaving the last one's pictures alone. `<name>` is a
//                                             folder of `--spikes` (`spikes/` under the current directory unless
//                                             given) or a path to a spike's folder. It reads the carried styles from
//                                             the tree this `liven` was built from, as `sheet` does, and names them
//     liven spike --list [--spikes <dir>]     every spike, one line each: its name, state, round and question
//     liven looks [--set <looks.toml>] [--references <dir>] [--out <dir>] [--only <name>]… [--accept | --list]
//                                             the looks check: each look of the set (`Looks/looks.toml` of the tree
//                                             this `liven` was built from) drawn again and compared, by how it looks,
//                                             with its reference in `--references` (`$LIVEN_LOOKS`, else
//                                             `~/Library/Caches/liven/looks`), a line a look, `pass` or `FAIL` and why,
//                                             a failing look's reference, now and diff pictures written into `--out`
//                                             (a temporary folder, kept and named on a failure). `--accept` draws them
//                                             as the references instead, stamped with the tree's commit; `--only`
//                                             names the looks to draw; `--list` prints their names
//
//     --style <name|path>    draw in this style, whatever the scene names
//     --styles <dir>         where `<name>.toml` styles are (else `styles/overture` under the current directory,
//                            if there is one; with none, only the built-in `tug` look)
//     --library <dir>        a library folder: its styles are `<dir>/styles`, as `--styles <dir>/styles` says;
//                            `--styles` wins where both are given
//     --props <dir>          where `<name>.toml` cast members are (else `props/` beside the scene file)
//     --moves <dir>          where `<name>.toml` moves are, after `moves/` beside the scene file and before the
//                            built-ins; `--library <dir>` gives `<dir>/moves`, and `--moves` wins where both are given
//     --fonts <dir>          where font files are, after `fonts/` beside the scene file and before the Mac's
//                            faces; `--library <dir>` gives `<dir>/fonts`, and `--fonts` wins where both are given
//     --behaviors <dir>      where `<name>.toml` behaviors are, after `behaviors/` beside the scene file and before
//                            the built-ins; `--library <dir>` gives `<dir>/behaviors`, and `--behaviors` wins
//     --bingo <dir>          where shared `<name>.bingo` programs are, after `bingo/` beside the scene file;
//                            `--library <dir>` gives `<dir>/bingo`, and `--bingo` wins where both are given
//     --bind <file.json>     the rects of the real picture: {"cells": {name: [x, y, w, h]}, "crops": {…},
//                            "source": "dir/frame-%04d.png", "point": pixels-per-point}
//     --bind <bundle>        or a shoot bundle, a folder holding the `shoot.json` `liven shoot run` wrote: its
//                            anchors give the crops and the point, and the cells with `--shoot-view`
//     --shoot-view x,y,w,h   where the shot window's frame is drawn in the movie's frame, in frame pixels; each
//                            anchor's cell is its place in the window scaled into this rect. Only with a bundle
//     --data <name>=<file>   draw the scene's data `name` from a `.csv` or `.json` file in the place of its own;
//                            given again for another name. The scene must hold `name` (export passes over a scene
//                            that does not). Without it, `<scene>.data.json` beside the scene, an object of name to
//                            list, stands in where there is one, and the scene's own `[data]` holds the rest
//     --words <file>         the scene's narration from this words file, in the place of `<scene>.words.json` beside
//                            it; read only where a beat quotes the narration. For `transcribe`, where to write it
//
// A still's moment is `--at` in seconds or `--still`, a name of the scene's `[stills]`. Its size is the frame's,
// or the frame's times `--scale`, or `--width` or `--height` in pixels with the other side following, to 16,384 a
// side; shapes and shadows are drawn at that size, not enlarged. `--no-ground` leaves the ground out, so the
// frame is transparent wherever nothing stands. `--guides` draws over a still or each frame of a strip every path's
// anchors as dots, its control points as smaller dots on hairlines to their anchors, and each move's `along` as a
// hairline, in one color no style has.
//
// An H.264 movie has no alpha: it is drawn on the style's ground color wherever the frame would be transparent,
// and a frame with an odd side is refused.
//
// `export` writes, for every `.liven`, `.toml` and `.json` directly in the folder that reads as a scene, `<scene>.mov` or
// `<scene>.mp4` (`--movie`), a folder `<scene>/` of frames (`--frames`), or `<scene> <still>.png` for each of its
// stills (`--stills`, with a still's size and ground options) into `--out`, replacing what is there under those
// names. A scene of one frame asked for a movie or frames is written as `<scene>.png`. Folders within the folder
// are not entered. Each scene is drawn as `render` draws it, with `<scene>.bind.json` beside it as its bindings
// where there is one, or `--bind` for them all. A scene that fails is said and the rest go on; it prints a line
// for each file written, passed over and failed, and exits 1 if any failed.
//
// `render` and `check` end with one line of JSON on stdout: size, fps, frames, until, a `fade` the composer is
// to apply, and the cells the scene `needs`. The arguments are the ones `vid scene` takes in vids.

import AppKit
import LivenKit
import LivenAppCore
import Underling

func complain(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

/// The command's load stop (`LoadStop`), which an interrupt stops: installed on the main thread, where every load and
/// formula of a command runs, once the commands that take their own signals have been dispatched.
let commandStop = LoadStop()

func fail(_ message: String, code: Int32 = 1) -> Never {
    // A load ended by an interrupt says so, and exits as an interrupted command does, whatever its reader made of it.
    if commandStop.isStopped {
        complain("liven: interrupted")
        exit(130)
    }
    complain("liven: \(message)")
    exit(code)
}

/// `liven measure`'s usage, which `liven measure --help` prints alone.
let measureUsage = "liven measure <movie | member.toml | name.measure.toml> [--surface <name>] [--over <name>]… [--floor <px>] [--angle <degrees>] [--mm <px a mm>] [--light <x>,<y>,<z>] [--area <px²>] [--window <px>] [--depth <px>] [--also <name>]… [--seam <name>]… [--reach <px>] [--places <n>] [--except <x>,<y>,<z>,<radius>]… [--grid <rings a..b> <round c..d> [--every]] [--section <x>,<y>,<z>,<nx>,<ny>,<nz>]… [--points] [--from <x>,<y>,<z>]… [--sweep <name>=<from>..<to>/<count>] [--at <t>] [--size <px>] [--expression <name>] [--view <name>] [--jaunt <n>] [--with [<setting>:]<name>=<value>[,<name>=<value>…]]…"

let usage = """
usage: liven render <movie> (--frames <dir> | --movie <file> [--codec prores|h264|hevc]) [--cards] [--style <s>] [--styles <dir>] [--props <dir>] [--moves <dir>] [--fonts <dir>] [--behaviors <dir>] [--bingo <dir>] [--bind <json | bundle>] [--shoot-view <x,y,w,h>] [--data <name>=<file>] [--words <file>]
       liven still <movie> --out <png> [--at <t> | --still <name> | --state <name>] [--scale <n> | --width <px> | --height <px>] [--no-ground] [--guides] [--cards] [--style …] [--bind …] [--data …] [--words …]
       liven still <movie> --out <png> --panel <t>,<scale>,<from>,<to>… [--style …] [--bind …] [--data …] [--words …]
       liven still <movie> --out <png> --strip <from>,<to>[,<count>] [--guides] [--style …] [--bind …] [--data …] [--words …]
       liven check <movie> [--style <s>] [--styles <dir>] [--props <dir>] [--moves <dir>] [--fonts <dir>] [--behaviors <dir>] [--bingo <dir>] [--bind <json | bundle>] [--shoot-view <x,y,w,h>] [--data <name>=<file>] [--words <file>]
       liven check|still|render <member.toml>|<built-in member> [the options above but --still, --bind, --data, --words and --props] [--size <px>] [--with <name>=<value>]… [--state <pose>] [--expression <name>] [--view <name>] [--jaunt <n>]
       liven export <folder> --out <dir> (--movie [--codec prores|h264|hevc] | --frames | --stills [--scale <n> | --width <px> | --height <px>] [--no-ground]) [--style <s>] [--styles <dir>] [--props <dir>] [--moves <dir>] [--fonts <dir>] [--behaviors <dir>] [--bingo <dir>] [--bind <json | bundle>] [--shoot-view <x,y,w,h>] [--data <name>=<file>]
       liven export-shots <movie> --out <dir> [--no-movies] [--no-list] [--no-animatic] [--codec prores|h264|hevc] [--style <s>] [--styles <dir>] [--props <dir>] [--moves <dir>] [--fonts <dir>] [--behaviors <dir>] [--bingo <dir>] [--bind <json | bundle>] [--shoot-view <x,y,w,h>] [--data <name>=<file>] [--words <file>]
       liven storyboard <movie> [--out <png>] [--style <s>] [--styles <dir>] [--props <dir>] [--moves <dir>] [--fonts <dir>] [--behaviors <dir>] [--bingo <dir>] [--bind <json | bundle>] [--shoot-view <x,y,w,h>] [--data <name>=<file>] [--words <file>]
       liven shapes
       liven curves
       liven bingo
       liven bingo --eval '<formula>' [--scene <movie>] [--at <t>] [--thing <id | shape[n]>] [--key <frame key>] [--style …] [--bind …] [--data …] [--words …]
       liven bingo --bench [--runs <n>] [--only <name>]… [--list]
       liven trace <movie> <id | shape[n]> [--key <key>] [--every <seconds>] [--style …] [--bind …] [--data …] [--words …]
       liven moves [<movie>] [--moves <dir>] [--library <dir>]
       liven behaviors [<movie>] [--behaviors <dir>] [--library <dir>]
       liven fonts [<movie>] [--fonts <dir>] [--library <dir>]
       liven outline <movie> <id | shape[n]> [--pen] [--style <s>] [--styles <dir>] [--props <dir>] [--moves <dir>] [--fonts <dir>] [--behaviors <dir>] [--bingo <dir>] [--bind <json | bundle>] [--shoot-view <x,y,w,h>] [--data <name>=<file>] [--words <file>]
       liven style [<name> | <style file> | <movie>] [--style <s>] [--styles <dir>]
       liven materials [<name> | <style file> | <movie>] [--style <s>] [--styles <dir>]
       liven transcribe <movie> [--words <file>]
       liven words <movie> [--find "<phrase>"] [--words <file>]
       liven shots <movie> [--words <file>]
       liven reference <video | image> --out <dir>
       liven take <movie> <name> --library <dir>
       liven import <drawing.svg> --out <member.toml>
       liven import <transcript.md> [--out <diagrams.toml>]
       liven upgrade <file | folder>… [--dry-run]
       liven shoot check <file.shoot.toml>
       liven shoot run <file.shoot.toml> [--out <dir>]
       liven grants [--request | --open screen-recording|accessibility] [--json]
       liven sheet --style <s>[,<s>…] --out <png> [--category <word> | <member>…] [--size <px> | --sizes] [--columns <n>] [--styles <dir>]
       liven sheet --faces --style <s> --out <png> [<member>…] [--styles <dir>]
       liven swatch <material> --out <png> [--size <w>[,<h>]] [--density <px>] [--real <a>,<b>,…] [--picture <file> [--picture-mm <w>]] [--scene <movie>] [--style <s>]
       liven spike <name> [--round] [--spikes <dir>]
       liven spike --list [--spikes <dir>]
       liven looks [--set <looks.toml>] [--references <dir>] [--out <dir>] [--sheets <dir>] [--only <name>]… [--accept | --list]
       liven timing <movie> [--at <t>]… [--frames <a>..<b>] [--repeat <n>] [--moved <dx>,<dy> | --deep] [--surfaces] [--rebuild-cages] [--load [--bingo-calls] [--workers <n>]] [--style …] [--bind …] [--data …] [--words …]
       liven timing <movie> --load [--at <t>]… [--frames <a>..<b>] [--style …] [--bind …] [--data …] [--words …]
       \(measureUsage)
       --library <dir> stands for --styles <dir>/styles, --moves <dir>/moves, --fonts <dir>/fonts, --behaviors <dir>/behaviors and --bingo <dir>/bingo wherever they are taken
"""

var args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else { fail(usage, code: 2) }
args.removeFirst()
// Work that survives a relaunch, occlusion among it, is kept on disk by content (`DiskCaching`).
DiskCaching.useStandard()

// `liven measure --help` prints the command's own usage, and nothing else, as a request rather than a refusal.
if command == "measure", args.contains("--help") {
    print("usage: " + measureUsage)
    exit(0)
}

if command == "shapes" {
    print(ShapeKinds.listing)
    exit(0)
}

if command == "curves" {
    for line in MotionCatalog.text() { print(line) }
    exit(0)
}

if command == "bingo", args.first == "--bench" { exit(BingoBench.command(Array(args.dropFirst()))) }
if command == "bingo" && args.isEmpty {
    for line in Bingo.listing { print(line) }
    exit(0)
}

// `shoot` takes its own options: it checks or runs a shoot file, and its movie is read only for its beats.
if command == "shoot" { runShoot(args) }

// `grants` reads no movie: it asks Liven's agent what it holds.
if command == "grants" { runGrants(args) }

// `upgrade` draws nothing and loads no scene: it rewrites the files given in today's names.
if command == "upgrade" {
    let dryRun = args.contains("--dry-run")
    let paths = args.filter { $0 != "--dry-run" }
    guard !paths.isEmpty, !paths.contains(where: { $0.hasPrefix("--") }) else { fail(usage, code: 2) }
    let run = Upgrade.run(paths, dryRun: dryRun)
    for line in run.lines { print(line) }
    print(run.summary)
    exit(run.status)
}

// An interrupt (`SIGINT`, `SIGTERM` or `SIGHUP`) stops the load or formula in hand, which ends at its next check and
// exits 130 through `fail`; what is no load, a movie's frames being written, ends a moment later all the same.
LoadStop.install(commandStop)
let interrupts: [DispatchSourceSignal] = [SIGINT, SIGTERM, SIGHUP].map { number in
    signal(number, SIG_IGN)
    let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
    source.setEventHandler {
        commandStop.stop()
        DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) {
            complain("liven: interrupted")
            exit(130)
        }
    }
    source.resume()
    return source
}

var options: [String: [String]] = [:]
var positional: [String] = []
// `export` says what to write with a flag; `render` says where to write it.
let kinds = ["--frames", "--movie"]
let valued = (command == "export" ? [] : kinds) + ["--codec", "--out", "--at", "--still", "--state", "--scale", "--width", "--height", "--panel", "--strip", "--style", "--styles", "--library", "--props", "--moves", "--fonts", "--behaviors", "--bingo", "--bind", "--shoot-view", "--data", "--words"]
    + (command == "words" ? ["--find"] : []) + (command == "bingo" ? ["--eval", "--scene", "--thing", "--key"] : []) + (command == "trace" ? ["--key", "--every"] : [])
    + (["check", "still", "render", "measure"].contains(command) ? ["--size", "--with", "--expression", "--view", "--jaunt"] : []) + (command == "measure" ? ["--surface", "--over", "--floor", "--angle", "--mm", "--light", "--area", "--window", "--depth", "--also", "--seam", "--reach", "--places", "--except", "--from", "--sweep", "--section"] : [])
    + (command == "sheet" ? ["--size", "--category", "--columns"] : []) + (command == "spike" ? ["--spikes"] : [])
    + (command == "swatch" ? ["--size", "--density", "--real", "--picture", "--picture-mm", "--scene"] : [])
    + (command == "looks" ? ["--set", "--references", "--only", "--sheets"] : [])
    + (command == "timing" ? ["--repeat", "--moved", "--workers"] : [])
let flags = ["--no-ground"] + (command == "still" ? ["--guides", "--folio"] : []) + (["still", "render"].contains(command) ? ["--cards"] : []) + (command == "sheet" ? ["--sizes", "--faces"] : []) + (command == "outline" ? ["--pen"] : []) + (command == "export" ? kinds + ["--stills"] : [])
    + (command == "export-shots" ? ["--no-movies", "--no-list", "--no-animatic"] : []) + (command == "spike" ? ["--round", "--list"] : [])
    + (command == "looks" ? ["--accept", "--list"] : []) + (command == "timing" ? ["--load", "--deep", "--surfaces", "--bingo-calls", "--rebuild-cages"] : [])
    + (command == "measure" ? ["--every", "--points"] : [])
var i = 0
while i < args.count {
    let a = args[i]
    if command == "measure", a == "--grid" {
        // The grid's block is two values, its rings and its places round.
        guard i + 2 < args.count else { fail("--grid needs <rings a..b> <round c..d>\n\(usage)", code: 2) }
        options[a] = [args[i + 1], args[i + 2]]
        i += 3
    } else if valued.contains(a) {
        guard i + 1 < args.count else { fail("\(a) needs a value\n\(usage)", code: 2) }
        options[a, default: []].append(args[i + 1])
        i += 2
    } else if flags.contains(a) {
        options[a] = []
        i += 1
    } else if a.hasPrefix("--") {
        fail("unknown option \(a)\n\(usage)", code: 2)
    } else {
        positional.append(a)
        i += 1
    }
}

// `--shoot-view x,y,w,h` says where a shoot bundle's window is drawn in the movie's frame, in frame pixels, which the
// bundle cannot know; it is for a bundle alone, so it is refused beside a bindings file or with no `--bind`.
let shootView: [Double]? = options["--shoot-view"]?.last.map { text in
    let parts = text.split(separator: ",", omittingEmptySubsequences: false).map { Double($0.trimmingCharacters(in: .whitespaces)) }
    guard parts.count == 4, parts.allSatisfy({ $0 != nil }), let w = parts[2], let h = parts[3], w > 0, h > 0 else {
        fail("--shoot-view is four numbers, x,y,w,h in frame pixels, with w and h positive", code: 2)
    }
    return parts.map { $0! }
}
if shootView != nil, !(options["--bind"]?.last.map { Bindings.isShootBundle(URL(fileURLWithPath: $0)) } ?? false) {
    fail("--shoot-view is for a shoot bundle: give --bind a folder holding shoot.json", code: 2)
}

/// The bindings `--bind` names: a shoot bundle's, a folder holding `shoot.json`, seen through `view`, or a bindings
/// file's.
func readBindings(at path: String, view: [Double]?) throws -> Bindings {
    let url = URL(fileURLWithPath: path)
    return Bindings.isShootBundle(url) ? try Bindings(shoot: url, view: view) : try Bindings(json: url)
}

// `take` copies a member of the library's cast beside a scene, and draws nothing. Its library is named once, so an
// allow rule that names it holds the command to that library.
if command == "take" {
    guard positional.count == 2, let library = options["--library"] else { fail(usage, code: 2) }
    guard library.count == 1 else { fail("--library is named once for take", code: 2) }
    if let one = options.keys.sorted().first(where: { $0 != "--library" }) { fail("\(one) is not for take: it copies a member and draws nothing", code: 2) }
    do {
        print(try Cast.take(positional[1], into: URL(fileURLWithPath: positional[0]), library: Library(URL(fileURLWithPath: library[0], isDirectory: true))))
        exit(0)
    } catch {
        fail("\(error)")
    }
}
// `import` converts an SVG drawing once into a cast member of `path` shapes, and says what it could not carry; given
// markdown, it writes each `tugdiagram` figure Liven draws as a `[[diagram]]` table, and names each it cannot.
if command == "import" {
    if positional.count == 1, ["md", "markdown"].contains(URL(fileURLWithPath: positional[0]).pathExtension.lowercased()) {
        let out = options["--out"]
        if out.map({ $0.count != 1 }) ?? false { fail("--out is named once for import", code: 2) }
        if let one = options.keys.sorted().first(where: { $0 != "--out" }) { fail("\(one) is not for import: it converts figures and draws nothing", code: 2) }
        do {
            let markdown = try String(contentsOf: URL(fileURLWithPath: positional[0]), encoding: .utf8)
            let box = TugDiagrams.box(in: TugDiagrams.frame)
            let reading = TugDiagrams.read(markdown, at: box.at, size: box.size)
            if let out = out?.first {
                if !reading.figures.isEmpty {
                    try reading.figures.map(\.toml).joined(separator: "\n").write(to: URL(fileURLWithPath: out), atomically: true, encoding: .utf8)
                    let n = reading.figures.count
                    print("wrote \(out): \(n) figure\(n == 1 ? "" : "s"), " + reading.figures.map { "`\($0.id)` (\($0.form))" }.joined(separator: ", "))
                }
                for line in reading.lines { print(line) }
            } else {
                print(TugDiagrams.importText(reading), terminator: "")
            }
            if reading.figures.isEmpty { fail("\(positional[0]) holds no figure Liven draws") }
            exit(0)
        } catch {
            fail("\(error)")
        }
    }
    guard positional.count == 1, let out = options["--out"], out.count == 1 else { fail(usage, code: 2) }
    if let one = options.keys.sorted().first(where: { $0 != "--out" }) { fail("\(one) is not for import: it converts a drawing and draws nothing", code: 2) }
    do {
        let drawing = try SVGImport(contentsOf: URL(fileURLWithPath: positional[0]))
        try drawing.text.write(to: URL(fileURLWithPath: out[0]), atomically: true, encoding: .utf8)
        print("wrote \(out[0]): " + drawing.report.joined(separator: "; "))
        exit(0)
    } catch {
        fail("\(error)")
    }
}
/// Points the carried styles at the `Sources/LivenKit/Styles/` of the tree this `liven` was built from, not the bundle
/// beside it, which a build may have left behind the tree, so a picture is never of a stale cast; a `liven` whose tree
/// is gone reads the bundle's. Gives the folder read, which the command names; it fails where there is neither.
func readTreeStyles() -> URL {
    let tree = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("LivenKit/Styles", isDirectory: true)
    var isDir: ObjCBool = false
    if FileManager.default.fileExists(atPath: tree.path, isDirectory: &isDir), isDir.boolValue {
        setenv(StyleFolder.rootVariable, tree.path, 0)
    }
    guard let root = StyleFolder.carriedRoot else { fail("no carried styles: neither \(tree.path) nor the engine's bundle, \(EngineBundle.name), was found") }
    return root
}

// `spike` draws a spike's round as sheets, or lists every spike; the walk and the sheets are the engine's
// (`Spike`, `SpikeRound`), and this prints what they did.
if command == "spike" {
    if let one = options.keys.sorted().first(where: { !["--spikes", "--round", "--list"].contains($0) }) {
        fail("\(one) is not for spike: it draws a spike's movies from the spike's own folder", code: 2)
    }
    let spikes = URL(fileURLWithPath: options["--spikes"]?.last ?? "spikes", isDirectory: true)
    if options["--list"] != nil {
        guard positional.isEmpty, options["--round"] == nil else { fail("--list lists every spike and draws none: give it no name and no --round", code: 2) }
        do {
            let entries = try Spikes.list(in: spikes)
            if entries.isEmpty { print("no spikes in \(spikes.path)") }
            for line in Spikes.listing(entries) { print(line) }
            let refused = entries.contains { if case .refused = $0 { return true } else { return false } }
            exit(refused ? 1 : 0)
        } catch {
            fail("\(error)")
        }
    }
    guard positional.count == 1 else { fail(usage, code: 2) }
    // A name is a folder of the spikes folder; anything that is itself a spike's folder is taken as one.
    let given = URL(fileURLWithPath: positional[0], isDirectory: true)
    let folder = Spike.isSpike(given) && (positional[0].contains("/") || !Spike.isSpike(spikes.appendingPathComponent(positional[0])))
        ? given : spikes.appendingPathComponent(positional[0], isDirectory: true)
    guard Spike.isSpike(folder) else {
        fail("no spike `\(positional[0])`: \(folder.path) has no \(Spike.file) (`liven spike --list` names the spikes in \(spikes.path))")
    }
    let root = readTreeStyles()
    do {
        var spike = try Spike(folder: folder)
        if options["--round"] != nil {
            spike = try spike.nextRound()
            print("\(spike.name): started round \(spike.round)")
        }
        let round = try SpikeRound(spike)
        if !round.movies.isEmpty { print("read the styles of \(root.path)") }
        let report = try round.run()
        for line in report.lines { print(line) }
        exit(report.broken.isEmpty ? 0 : 1)
    } catch {
        fail("\(error)")
    }
}

// `looks` checks the looks against their references, or accepts them; the run is the engine's (`LookSet`, `LookRun`),
// and this prints what it says as each look finishes.
if command == "looks" {
    if let one = options.keys.sorted().first(where: { !["--set", "--references", "--out", "--only", "--accept", "--list", "--sheets"].contains($0) }) {
        fail("\(one) is not for looks: each look says how it is drawn in the set", code: 2)
    }
    guard positional.isEmpty else { fail(usage, code: 2) }
    guard options["--accept"] == nil || options["--list"] == nil else { fail("--list draws nothing and --accept draws every look: give one", code: 2) }
    for key in ["--set", "--references", "--out", "--sheets"] where (options[key]?.count ?? 0) > 1 { fail("\(key) is given once", code: 2) }
    if options["--accept"] != nil, options["--sheets"] != nil { fail("--sheets is for a check: --accept compares nothing", code: 2) }
    let tree = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    let setFile = options["--set"].map { URL(fileURLWithPath: $0[0]) } ?? tree.appendingPathComponent("Looks/looks.toml")
    guard FileManager.default.fileExists(atPath: setFile.path) else { fail("no looks set at \(setFile.path)") }
    let set: LookSet
    do { set = try LookSet(contentsOf: setFile) } catch { fail("\(error)") }
    if options["--list"] != nil {
        for look in set.looks { print(look.name) }
        exit(0)
    }
    let references = options["--references"].map { URL(fileURLWithPath: $0[0], isDirectory: true) }
        ?? ProcessInfo.processInfo.environment["LIVEN_LOOKS"].map { URL(fileURLWithPath: $0, isDirectory: true) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Caches/liven/looks", isDirectory: true)
    let run = LookRun(set: set, references: references)
    let only = options["--only"] ?? []
    func emit(_ line: String) {
        print(line)
        fflush(stdout)
    }
    do {
        _ = try run.selected(only)
        _ = readTreeStyles()
        if options["--accept"] != nil { exit(try run.accept(only: only, emit: emit)) }
        let given = options["--out"].map { URL(fileURLWithPath: $0[0], isDirectory: true) }
        let out = given ?? FileManager.default.temporaryDirectory.appendingPathComponent("liven-looks-\(UUID().uuidString)", isDirectory: true)
        let sheets = options["--sheets"].map { URL(fileURLWithPath: $0[0], isDirectory: true) }
        let status = try run.check(only: only, out: out, sheets: sheets, emit: emit)
        if status == 0, given == nil { try? FileManager.default.removeItem(at: out) }
        exit(status)
    } catch {
        fail("\(error)")
    }
}

// `sheet` draws members of the built-in cast together as one picture, from the carried styles of the tree this
// `liven` was built from (`readTreeStyles`), and says which it read.
if command == "sheet" {
    if let one = options.keys.sorted().first(where: { !["--style", "--styles", "--library", "--out", "--size", "--sizes", "--category", "--columns", "--faces"].contains($0) }) {
        fail("\(one) is not for sheet: it draws members of the cast together and nothing else", code: 2)
    }
    guard let out = options["--out"]?.last else { fail("sheet needs --out <png>", code: 2) }
    let looks = (options["--style"] ?? []).flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }.filter { !$0.isEmpty }
    guard !looks.isEmpty else { fail("sheet needs --style <s>, or several as --style <s>,<s>", code: 2) }
    let category = options["--category"]?.last
    if category != nil, !positional.isEmpty { fail("a sheet draws a category or the members named, not both", code: 2) }
    let members: CastSheet.Members = category.map { .category($0) } ?? (positional.isEmpty ? .all : .names(positional))
    var size = 160.0
    let sizes = options["--sizes"] != nil
    if sizes, options["--size"] != nil { fail("--size is for the members view: --sizes draws each form at 48 and 24 px", code: 2) }
    if let text = options["--size"]?.last {
        guard let px = Double(text), px.isFinite else { fail("--size is the height in pixels each member is drawn at, not `\(text)`", code: 2) }
        size = px
    }
    var columns: Int?
    if let text = options["--columns"]?.last {
        guard let n = Int(text) else { fail("--columns is a whole number, not `\(text)`", code: 2) }
        columns = n
    }
    let folder = options["--styles"]?.last.map { URL(fileURLWithPath: $0) } ?? options["--library"]?.last.map { URL(fileURLWithPath: $0).appendingPathComponent("styles") }
    let root = readTreeStyles()
    if options["--faces"] != nil {
        if let one = ["--sizes", "--category", "--size", "--columns"].first(where: { options[$0] != nil }) {
            fail("\(one) is not for --faces: a faces sheet draws one style's states and expressions on the members named", code: 2)
        }
        guard looks.count == 1 else { fail("a faces sheet is of one style: --style <s>", code: 2) }
        do {
            let sheet = try CastSheet.Faces(look: looks[0], members: positional, styles: folder)
            let drawn = try sheet.image()
            try writePNG(drawn.image, to: URL(fileURLWithPath: out))
            print("read the styles of \(root.path)")
            let states = sheet.layout.states, expressions = sheet.rows.count - states
            print("\(out): the face set `\(sheet.set.name)` on \(sheet.names.joined(separator: ", ")), \(states) state\(states == 1 ? "" : "s") and \(expressions) expression\(expressions == 1 ? "" : "s") (\(sheet.rows.filter { $0.part == nil }.map(\.name).joined(separator: ", "))), \(drawn.image.width) × \(drawn.image.height) px")
            for failure in drawn.failures { complain("liven: `\(failure.member)` in `\(failure.look)` was not drawn: \(failure.reason)") }
            exit(drawn.failures.isEmpty ? 0 : 1)
        } catch {
            fail("\(error)")
        }
    }
    do {
        let sheet = try CastSheet(looks: looks, members: members, styles: folder, view: sizes ? .sizes : .members, size: size, columns: columns)
        let drawn = try sheet.image()
        try writePNG(drawn.image, to: URL(fileURLWithPath: out))
        print("read the styles of \(root.path)")
        print("\(out): \(sheet.names.count) members in \(looks.joined(separator: ", ")), \(drawn.image.width) × \(drawn.image.height) px")
        for failure in drawn.failures { complain("liven: `\(failure.member)` in `\(failure.look)` was not drawn: \(failure.reason)") }
        exit(drawn.failures.isEmpty ? 0 : 1)
    } catch {
        fail("\(error)")
    }
}
// `swatch` draws a material as a flat swatch of a known size in millimeters under the stage's own studio light, once a
// stop of the `real` dial, with a picture beside it at the same scale; the stage is the engine's (`Swatch`).
if command == "swatch" {
    if let one = options.keys.sorted().first(where: { !["--out", "--size", "--density", "--real", "--picture", "--picture-mm", "--scene", "--style", "--styles", "--library"].contains($0) }) {
        fail("\(one) is not for swatch: it draws a material on the swatch stage and nothing else", code: 2)
    }
    guard positional.count == 1 else { fail(usage, code: 2) }
    guard let out = options["--out"]?.last else { fail("swatch needs --out <png>", code: 2) }
    func numbers(_ option: String, _ what: String) -> [Double]? {
        guard let text = options[option]?.last else { return nil }
        let parts = text.split(separator: ",", omittingEmptySubsequences: false).map { Double($0.trimmingCharacters(in: .whitespaces)) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil }) else { fail("\(option) is \(what), not `\(text)`", code: 2) }
        return parts.map { $0! }
    }
    var swatch = Swatch(material: positional[0])
    if let size = numbers("--size", "the swatch's width in millimeters, or its width and height as <w>,<h>") {
        guard size.count <= 2 else { fail("--size is <w> or <w>,<h> in millimeters", code: 2) }
        swatch.width = size[0]
        swatch.height = size.count == 2 ? size[1] : size[0]
    }
    if let d = numbers("--density", "px a millimeter") {
        guard d.count == 1 else { fail("--density is one number, px a millimeter", code: 2) }
        swatch.density = d[0]
    }
    if let stops = numbers("--real", "the stops of the `real` dial, as <a>,<b>,…") { swatch.reals = stops }
    if let w = numbers("--picture-mm", "how many millimeters across the picture shows") {
        guard w.count == 1 else { fail("--picture-mm is one number of millimeters", code: 2) }
        swatch.pictureWidth = w[0]
    }
    if let path = options["--picture"]?.last {
        guard FileManager.default.fileExists(atPath: path) else { fail("the picture \(path) is not there") }
        swatch.picture = URL(fileURLWithPath: path).standardizedFileURL
    }
    if let path = options["--scene"]?.last {
        guard FileManager.default.fileExists(atPath: path) else { fail("the movie \(path) is not there") }
        swatch.scene = URL(fileURLWithPath: path).standardizedFileURL
    }
    swatch.style = options["--style"]?.last
    let folder = options["--styles"]?.last.map { URL(fileURLWithPath: $0) } ?? options["--library"]?.last.map { URL(fileURLWithPath: $0).appendingPathComponent("styles") }
    _ = readTreeStyles()
    do {
        let image = try swatch.image(styles: folder)
        try writePNG(image, to: URL(fileURLWithPath: out))
        let n = swatch.reals.count
        print("\(out): `\(swatch.material)` at \(n) stop\(n == 1 ? "" : "s") of real" + (swatch.picture.map { " beside \($0.lastPathComponent)" } ?? "") + ", \(image.width) × \(image.height) px")
        exit(0)
    } catch {
        fail("\(error)")
    }
}
guard ["render", "still", "check", "measure", "export", "export-shots", "storyboard", "timing", "style", "materials", "moves", "behaviors", "fonts", "outline", "bingo", "trace", "transcribe", "words", "reference", "shots"].contains(command),
      ["outline", "trace"].contains(command) ? positional.count == 2 : command == "bingo" ? positional.isEmpty : positional.count == 1 || (["style", "materials", "moves", "behaviors", "fonts"].contains(command) && positional.isEmpty) else {
    fail(usage, code: 2)
}
/// The words file `--words` names: the scene's narration in the place of the `<scene>.words.json` beside it, and for
/// `transcribe`, where the words are written.
let wordsGiven = options["--words"]?.last.map { URL(fileURLWithPath: $0) }
if command == "export", wordsGiven != nil {
    fail("--words is not for export: each movie's narration is the `<movie>.words.json` beside it", code: 2)
}

// `words` prints a scene's narration as lines with their times, or with `--find` where a phrase is spoken, and draws
// nothing. It reads the words file alone, so a scene whose cue is refused can still be looked into.
if command == "words" {
    if let one = options.keys.sorted().first(where: { !["--words", "--find"].contains($0) }) {
        fail("\(one) is not for words: it prints a movie's narration and draws nothing", code: 2)
    }
    let scene = URL(fileURLWithPath: positional[0])
    let file = wordsGiven ?? FolderExport.wordsFile(for: scene)
    guard FileManager.default.fileExists(atPath: file.path) else {
        fail("\(positional[0]) has no words: there is no \(file.lastPathComponent) (`liven transcribe` makes one from the movie's `[narration]`)")
    }
    do {
        let narration = try NarrationWords.read(file)
        if let phrase = options["--find"]?.last {
            let found = narration.found(phrase, name: file.lastPathComponent)
            guard found.spoken else {
                complain("liven: " + found.lines.joined(separator: "\n"))
                exit(1)
            }
            for line in found.lines { print(line) }
        } else {
            for line in narration.listing(name: file.lastPathComponent) { print(line) }
        }
        exit(0)
    } catch {
        fail("\(error)")
    }
}

/// Holds what an async call gave, for the command's one wait on it.
final class Outcome<T>: @unchecked Sendable { var result: Result<T, Error>? }

/// Runs async work to its end on another thread while this one waits.
func waitFor<T>(_ work: @escaping @Sendable () async throws -> T) throws -> T {
    let outcome = Outcome<T>()
    let done = DispatchSemaphore(value: 0)
    Task.detached {
        do { outcome.result = .success(try await work()) } catch { outcome.result = .failure(error) }
        done.signal()
    }
    done.wait()
    return try outcome.result!.get()
}

// `reference` reads a reference as the app's Import… does, with no model: its shots' strips, its cut times
// and its words go into a folder, and no treatment is written. A movie past the reading's limit is refused before
// anything is written.
if command == "reference" {
    guard positional.count == 1, let out = options["--out"], out.count == 1 else { fail(usage, code: 2) }
    if let one = options.keys.sorted().first(where: { $0 != "--out" }) { fail("\(one) is not for reference: it reads a reference into a folder and draws nothing", code: 2) }
    let reference = URL(fileURLWithPath: positional[0])
    guard FileManager.default.fileExists(atPath: reference.path) else { fail("\(positional[0]) is not there") }
    if ReferenceReading.isDocument(reference) { fail("\(positional[0]) is a document, read as text with no shots to write: `liven import` writes its figures") }
    let folder = URL(fileURLWithPath: out[0], isDirectory: true)
    do {
        _ = try ReferenceFolder.check(folder)
        let read = try waitFor { () -> (ReferenceReading.Reading, ReferenceReading.Heard) in
            let status: ReferenceReading.Status = { complain("liven: \($0)") }
            let reading = try await ReferenceReading.read(reference, status: status)
            let heard = try await ReferenceReading.words(of: reference, status: status)
            return (reading, heard)
        }
        for line in try ReferenceFolder.write(read.0, heard: read.1, reference: reference, to: folder) {
            print(line)
        }
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `transcribe` makes a scene's words file from its `[narration]`, and draws nothing: a take alone is heard, a script
// and a take are heard and paired, and a script alone is estimated. Where the take cannot be heard it fails and writes
// nothing, since an estimate is not a take.
if command == "transcribe" {
    if let one = options.keys.sorted().first(where: { $0 != "--words" }) {
        fail("\(one) is not for transcribe: it makes a movie's words file and draws nothing", code: 2)
    }
    let scene = URL(fileURLWithPath: positional[0])
    let out = wordsGiven ?? FolderExport.wordsFile(for: scene)
    do {
        guard let settings = try NarrationSettings.read(scene: scene), settings.audio != nil || settings.script != nil else {
            fail("\(positional[0]) has nothing to make its words from: it needs a `[narration]` with `audio`, its take, `script`, its text, or both, as paths from the movie's folder")
        }
        let made: Transcribing.Made
        do {
            made = try waitFor {
                try await Transcribing.make(scene: scene, settings: settings, present: Transcribing.present(at: out),
                                            status: { complain("liven: \($0)") })
            }
        } catch let unheard as Transcribing.Unheard {
            fail("nothing was written: \(unheard)")
        }
        try made.narration.write(to: out)
        print("wrote \(out.lastPathComponent): " + made.report[0])
        for line in made.report.dropFirst() { print(line) }
        exit(0)
    } catch {
        fail("\(error)")
    }
}

let styles: URL? = {
    if let given = options["--styles"]?.last { return URL(fileURLWithPath: given) }
    if let library = options["--library"]?.last { return URL(fileURLWithPath: library).appendingPathComponent("styles") }
    let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("styles/overture")
    var isDir: ObjCBool = false
    return FileManager.default.fileExists(atPath: here.path, isDirectory: &isDir) && isDir.boolValue ? here : nil
}()
let props = options["--props"]?.last.map { URL(fileURLWithPath: $0) }
let moves = options["--moves"]?.last.map { URL(fileURLWithPath: $0) } ?? options["--library"]?.last.map { URL(fileURLWithPath: $0).appendingPathComponent("moves") }
let fonts = options["--fonts"]?.last.map { URL(fileURLWithPath: $0) } ?? options["--library"]?.last.map { URL(fileURLWithPath: $0).appendingPathComponent("fonts") }
let behaviors = options["--behaviors"]?.last.map { URL(fileURLWithPath: $0) } ?? options["--library"]?.last.map { URL(fileURLWithPath: $0).appendingPathComponent("behaviors") }
let bingo = options["--bingo"]?.last.map { URL(fileURLWithPath: $0) } ?? options["--library"]?.last.map { URL(fileURLWithPath: $0).appendingPathComponent("bingo") }

// `shots` prints a scene's shot list, read as `check` reads the scene, and draws nothing.
if command == "shots" {
    if let one = options.keys.sorted().first(where: { $0 != "--words" }) {
        fail("\(one) is not for shots: it prints a movie's shots and draws nothing", code: 2)
    }
    do {
        let drawing = try loadDrawing(scene: URL(fileURLWithPath: positional[0]), styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, words: wordsGiven, lenient: true)
        guard let shots = drawing.shots else {
            fail("`\(positional[0])` has no shots: add `[shot.<name>]` tables")
        }
        for line in shots.listing() { print(line) }
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `moves` lists the moves a scene may name, and draws nothing: with a scene, its own `moves/` comes first.
if command == "moves" {
    let beside = positional.first.map { URL(fileURLWithPath: $0).deletingLastPathComponent().appendingPathComponent("moves", isDirectory: true) }
    let catalog = MotionCatalog(folders: (beside.map { [$0] } ?? []) + (moves.map { [$0] } ?? []))
    for line in MotionCatalog.text(moves: catalog.moves) { print(line) }
    exit(0)
}

// `behaviors` lists the behaviors a thing may `behave` by, and draws nothing: with a scene, its own `behaviors/` comes first.
if command == "behaviors" {
    let beside = positional.first.map { URL(fileURLWithPath: $0).deletingLastPathComponent().appendingPathComponent("behaviors", isDirectory: true) }
    let catalog = BehaviorCatalog(folders: (beside.map { [$0] } ?? []) + (behaviors.map { [$0] } ?? []))
    for line in BehaviorCatalog.text(behaviors: catalog.entries) { print(line) }
    exit(0)
}

// `fonts` lists the fonts a text shape may name, and draws nothing: with a scene, its own `fonts/` comes first.
if command == "fonts" {
    let beside = positional.first.map { URL(fileURLWithPath: $0).deletingLastPathComponent().appendingPathComponent("fonts", isDirectory: true) }
    for line in FontCatalog.text(fonts: FontCatalog(beside: beside, library: fonts).faces) { print(line) }
    exit(0)
}

/// The data handed with `--data name=file`, each a file in the place of the scene's own list of that name. With
/// `forAll`, for every scene of a folder: a scene that holds no such name is passed over rather than refused.
func given(forAll: Bool = false) -> GivenData {
    var files: [String: URL] = [:]
    for pair in options["--data"] ?? [] {
        let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2, !parts[0].isEmpty, !parts[1].isEmpty else {
            fail("--data \(pair): it is <name>=<file>, the movie's data name and a .csv or .json file", code: 2)
        }
        files[String(parts[0])] = URL(fileURLWithPath: String(parts[1]))
    }
    return GivenData(files: files, forAll: forAll)
}

/// A scene read as `check` reads it, for the commands that read its values and draw nothing.
func readScene(_ path: String) throws -> Drawing {
    var bindings = Bindings()
    if let bind = options["--bind"]?.last { bindings = try readBindings(at: bind, view: shootView) }
    return try loadDrawing(scene: URL(fileURLWithPath: path), style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: given(), words: wordsGiven)
}

/// A number of seconds an option gives, or nil where it is not given.
func seconds(_ option: String) -> Double? {
    guard let text = options[option]?.last else { return nil }
    guard let d = Double(text) else { fail("\(option) is a number of seconds, not `\(text)`", code: 2) }
    return d
}

// `storyboard` draws a movie with shots as one picture of boards, read leniently as the Stage reads it so a broken shot's
// board says why, with the camera's cards on so a camera shot's board is its card.
if command == "storyboard" {
    let allowed = ["--out", "--style", "--styles", "--library", "--props", "--moves", "--fonts", "--behaviors", "--bingo", "--bind", "--shoot-view", "--data", "--words"]
    if let one = options.keys.sorted().first(where: { !allowed.contains($0) }) {
        fail("\(one) is not for storyboard: it draws each shot at its board frame and says its own times", code: 2)
    }
    let scene = URL(fileURLWithPath: positional[0])
    let out = options["--out"]?.last.map { URL(fileURLWithPath: $0) }
        ?? scene.deletingPathExtension().appendingPathExtension("storyboard.png")
    do {
        var bindings = Bindings()
        if let bind = options["--bind"]?.last { bindings = try readBindings(at: bind, view: shootView) }
        let drawing = try loadDrawing(scene: scene, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: given(), words: wordsGiven, lenient: true, cards: true)
        guard let storyboard = drawing.storyboard else {
            fail("`\(positional[0])` has no shots, so no storyboard: add `[shot.<name>]` tables")
        }
        let n = storyboard.boards.count
        let sheet = try drawing.storyboardSheet(title: StoryboardSheet.title(file: scene.lastPathComponent, storyboard: storyboard, until: drawing.until))
        try writePNG(sheet, to: out)
        for note in storyboard.notes { complain("note: " + note) }
        print("\(out.path): \(n) board\(n == 1 ? "" : "s"), \(sheet.width) × \(sheet.height) px")
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `bingo --eval` works one formula out and prints its value, and draws nothing: with `--scene` it reads that scene,
// with `--at` at that time, and with `--thing` as one of that thing's own formulas, `pose` its acts' value of `--key`.
if command == "bingo" {
    let drawn = ["--frames", "--movie", "--codec", "--out", "--still", "--state", "--scale", "--width", "--height", "--panel", "--strip", "--no-ground"]
    if let one = drawn.first(where: { options[$0] != nil }) { fail("\(one) is not for bingo: it works a formula out and draws nothing", code: 2) }
    guard let formula = options["--eval"]?.last else { fail("--scene, --at, --thing and --key go with --eval '<formula>'\n\(usage)", code: 2) }
    do {
        let drawing = try options["--scene"]?.last.map(readScene)
        print(try ValueText.eval(formula, scene: drawing, at: seconds("--at"), thing: options["--thing"]?.last, key: options["--key"]?.last ?? "at"))
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `trace` prints a thing's values down the scene's time, and when it touched what, and draws nothing.
if command == "trace" {
    let drawn = ["--frames", "--movie", "--codec", "--out", "--at", "--still", "--state", "--scale", "--width", "--height", "--panel", "--strip", "--no-ground"]
    if let one = drawn.first(where: { options[$0] != nil }) { fail("\(one) is not for trace: it prints a thing's values and draws nothing", code: 2) }
    do {
        for line in try ValueText.trace(try readScene(positional[0]), thing: positional[1], key: options["--key"]?.last, every: seconds("--every") ?? 0.25) { print(line) }
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `outline` writes a text shape of a scene as a group of paths, in the scene file, and draws nothing; with `--pen`, a
// text written by hand as its pen path. The scene is read as it will be drawn, so the glyphs are the ones its frames
// show, and read again before it is saved.
if command == "outline" {
    let other = ["--frames", "--movie", "--codec", "--out", "--at", "--still", "--scale", "--width", "--height", "--panel", "--strip", "--no-ground"]
    if let one = other.first(where: { options[$0] != nil }) { fail("\(one) is not for outline: it writes a text as paths and draws nothing", code: 2) }
    do {
        let url = URL(fileURLWithPath: positional[0])
        var file = try SceneFile(contentsOf: url)
        var bindings = Bindings()
        if let bind = options["--bind"]?.last { bindings = try readBindings(at: bind, view: shootView) }
        func drawing(_ text: String) throws -> Drawing {
            try loadDrawing(text: text, at: url, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: given(), words: wordsGiven)
        }
        let shapes = (file.value(at: "shape") as? [[String: Any]]) ?? []
        let address: SceneFile.Address
        if let n = shapes.firstIndex(where: { $0["id"] as? String == positional[1] }) {
            address = SceneFile.Address([.key("shape"), .index(n)])
        } else if let written = try? SceneFile.Address(parsing: positional[1]), file.value(at: written) != nil {
            address = written
        } else {
            fail("\(positional[0]) has no shape `\(positional[1])`: name a text by its `id` or its address, as `shape[3]`")
        }
        let report: String
        if options["--pen"] != nil {
            let pen = try PenPaths(address, in: file, drawing: try drawing(file.text))
            try pen.apply(to: &file)
            report = pen.report
        } else {
            let paths = try TextPaths(address, in: file, drawing: try drawing(file.text))
            try paths.apply(to: &file)
            report = paths.report
        }
        do { _ = try drawing(file.text) } catch { fail("nothing was written: converted, the movie no longer reads: \(error)") }
        try file.save(to: url)
        print(report)
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `materials` prints the materials a thing can name in a style or a movie, and writes nothing.
if command == "materials" {
    let other = ["--frames", "--movie", "--codec", "--out", "--at", "--still", "--scale", "--width", "--height", "--panel", "--strip", "--props", "--bind", "--shoot-view", "--data", "--words", "--no-ground"]
    if let one = other.first(where: { options[$0] != nil }) { fail("\(one) is not for materials: it prints the materials and draws nothing", code: 2) }
    do {
        for line in try Style.resolve(positional.first, style: options["--style"]?.last, styles: styles).materialsText { print(line) }
        exit(0)
    } catch {
        fail("\(error)")
    }
}

// `style` prints a style's values and writes nothing.
if command == "style" {
    let other = ["--frames", "--movie", "--codec", "--out", "--at", "--still", "--scale", "--width", "--height", "--panel", "--strip", "--props", "--bind", "--shoot-view", "--data", "--words", "--no-ground"]
    if let one = other.first(where: { options[$0] != nil }) { fail("\(one) is not for style: it prints a style and draws nothing", code: 2) }
    do {
        print(try Style.resolve(positional.first, style: options["--style"]?.last, styles: styles).toml, terminator: "")
        exit(0)
    } catch {
        fail("\(error)")
    }
}

/// A still's size from `--scale`, `--width` or `--height`: the frame's own with none of them.
func stillSize() -> StillSize {
    let sizes = ["--scale", "--width", "--height"].filter { options[$0] != nil }
    guard sizes.count <= 1 else { fail("a still's size is one of --scale, --width and --height: the frame keeps its shape", code: 2) }
    guard let option = sizes.first, let text = options[option]?.last else { return .scale(1) }
    if option == "--scale" {
        guard let n = Double(text) else { fail("--scale is a number, not `\(text)`", code: 2) }
        return .scale(n)
    }
    guard let px = Int(text) else { fail("\(option) is a whole number of pixels, not `\(text)`", code: 2) }
    return option == "--width" ? .width(px) : .height(px)
}

/// The format `--codec` names: ProRes with none.
func movieFormat() -> MovieFormat {
    let name = options["--codec"]?.last ?? MovieFormat.prores.rawValue
    guard let format = MovieFormat(rawValue: name) else { fail("--codec is one of prores, h264 and hevc, not `\(name)`", code: 2) }
    return format
}

if command == "export" {
    guard let out = options["--out"]?.last else { fail("export needs --out <dir>", code: 2) }
    let asked = ["--movie", "--frames", "--stills"].filter { options[$0] != nil }
    guard asked.count == 1 else { fail("export writes one of --movie, --frames and --stills for each movie", code: 2) }
    if asked[0] != "--stills", let one = ["--scale", "--width", "--height", "--no-ground"].first(where: { options[$0] != nil }) {
        fail("\(one) is for --stills: a video and its frames are the movie's own size, on its ground", code: 2)
    }
    if asked[0] != "--movie", options["--codec"] != nil { fail("--codec is for --movie", code: 2) }
    let what: FolderExport.What = asked[0] == "--movie" ? .movie(movieFormat()) : asked[0] == "--frames" ? .frames : .stills(size: stillSize(), ground: options["--no-ground"] == nil)
    do {
        let all = try options["--bind"]?.last.map { try readBindings(at: $0, view: shootView) }
        let reading = FolderExport.Reading(style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: all.map { all in { _ in all } }, data: given(forAll: true))
        let export = try FolderExport(folder: URL(fileURLWithPath: positional[0]), out: URL(fileURLWithPath: out), what: what, reading: reading)
        let result = export.run()
        for line in result.lines { print(line) }
        exit(result.failed.isEmpty ? 0 : 1)
    } catch {
        fail("\(error)")
    }
}
// `export-shots` writes a movie with shots for an editor into a folder: the shots' movies, the shot list and the animatic,
// each of which can be left out, and ends on the engine's report of what it wrote and left out.
if command == "export-shots" {
    guard let out = options["--out"]?.last else { fail("export-shots needs --out <dir>", code: 2) }
    let drawn = ["--frames", "--movie", "--stills", "--at", "--still", "--state", "--scale", "--width", "--height", "--panel", "--strip", "--no-ground"]
    if let one = drawn.first(where: { options[$0] != nil }) { fail("\(one) is not for export-shots: it writes the shots' videos, the list and the animatic", code: 2) }
    if options["--no-movies"] != nil, options["--codec"] != nil { fail("--codec is for the shots' videos, which --no-movies leaves out", code: 2) }
    let choices = ShotsExport.Choices(movies: options["--no-movies"] == nil, list: options["--no-list"] == nil, animatic: options["--no-animatic"] == nil, format: movieFormat())
    let scene = URL(fileURLWithPath: positional[0])
    do {
        var bindings = Bindings()
        if let bind = options["--bind"]?.last { bindings = try readBindings(at: bind, view: shootView) }
        let style = options["--style"]?.last, data = given()
        // The shots with its bindings, data and words; a slate is the engine's own small scene beside it, which
        // takes none of them.
        let load: Animatic.Loader = { text, url, cards in
            url.standardizedFileURL == scene.standardizedFileURL
                ? try loadDrawing(text: text, at: url, style: style, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: data, words: wordsGiven, cards: cards)
                : try loadDrawing(text: text, at: url, style: style, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, cards: cards)
        }
        let export = try ShotsExport(scene: scene, into: URL(fileURLWithPath: out, isDirectory: true), choices: choices, load: load)
        let report = try export.run()
        print("\(report.summary) of \(positional[0]) into \(out)")
        for line in report.lines { print(line) }
        exit(0)
    } catch {
        fail("\(error)")
    }
}
// `measure` loads its member once a setting, and a measure file names the member itself.
if command == "measure" { runMeasure() }
let sceneURL = URL(fileURLWithPath: positional[0])
// A member of a style's cast is named by its name where no file has that name: the member of the cast of the look
// `--style` names (`tug` with none), else of the fallback's, drawn as its cast member file is.
let builtInCastMember = FileManager.default.fileExists(atPath: sceneURL.path) || positional[0].contains("/") || positional[0].contains(".") ? nil
    : StyleCast.of(look: options["--style"]?.last ?? "tug", styles: styles).file(named: positional[0])
// A cast member file is drawn standing alone: one use of it, its params given by `--with`, at the height `--size` says.
let isCastMember = builtInCastMember != nil || CastMemberFile.isCastMember(sceneURL)
if isCastMember {
    for flag in ["--bind", "--data", "--words", "--props"] where options[flag] != nil {
        fail("`\(flag)` is for a movie: a cast member takes its values by `--with`, and its members' folder is its own", code: 2)
    }
    // A cast member's `--state` is one of its poses, which it is drawn standing in; it keeps no stills.
    if options["--still"] != nil { fail("a cast member has no stills: draw it at a time with --at, or in one of its poses with --state", code: 2) }
} else if options["--size"] != nil || options["--with"] != nil || options["--expression"] != nil || options["--view"] != nil {
    fail("--size, --with, --expression and --view are for a cast member's file", code: 2)
} else if options["--jaunt"] != nil {
    fail("--jaunt is for a cast member's file: a movie writes its own `jaunt`, at its top level or on a thing", code: 2)
}
/// The use's `jaunt` that `--jaunt` gives.
func castMemberJaunt() -> Double? {
    guard let text = options["--jaunt"]?.last else { return nil }
    guard let j = Double(text), j.isFinite, (0...Jaunt.most).contains(j) else { fail("--jaunt is how far past true the cast member moves, a number from 0 to 2, not `\(text)`", code: 2) }
    return j
}
/// The use's height `--size` gives.
func castMemberSize() -> Double? {
    guard let text = options["--size"]?.last else { return nil }
    guard let px = Double(text), px > 0, px.isFinite else { fail("--size is the height in pixels the cast member is drawn at, a number above 0, not `\(text)`", code: 2) }
    return px
}
/// The params `--with` gives, each `name=value`: a number where it reads as one, `true` or `false` as a flag, and
/// anything else as a word.
func castMemberWith() -> [String: Any] {
    var with: [String: Any] = [:]
    for pair in options["--with"] ?? [] {
        guard let eq = pair.firstIndex(of: "="), eq != pair.startIndex else { fail("--with is <name>=<value>, not `\(pair)`", code: 2) }
        let name = String(pair[..<eq]), text = String(pair[pair.index(after: eq)...])
        if let n = Int(text) { with[name] = n } else if let x = Double(text), x.isFinite { with[name] = x }
        else if text == "true" || text == "false" { with[name] = text == "true" } else { with[name] = text }
    }
    return with
}

do {
    var bindings = Bindings()
    if let bind = options["--bind"]?.last { bindings = try readBindings(at: bind, view: shootView) }
    let state = options["--state"]?.last
    if state != nil {
        if command != "still", !isCastMember { fail("--state is for still: it draws the movie as it stands in one state", code: 2) }
        if let one = ["--at", "--still", "--strip", "--panel"].first(where: { options[$0] != nil }) {
            fail("\(one) is not for --state: a state is a picture with no timing", code: 2)
        }
    }
    // A still works its simulation out only as far as the moment it draws; everything else, the whole of it.
    // `--cards` draws a movie's camera shots as placeholder cards; a member drawn alone has no shots.
    if isCastMember, options["--cards"] != nil { fail("--cards is for a movie with shots: a cast member has none", code: 2) }
    // `timing --load` reads the movie's load in place of the one load every other command makes: cold, after an
    // edit of one use's param with the load's memory, and after the same edit with none. Its frames, if asked, are
    // painted from the last of the three.
    let loadReading = command == "timing" && options["--load"] != nil
    if loadReading, isCastMember { fail("--load is for a movie: a cast member drawn alone is loaded with no memory", code: 2) }
    func timedLoads() throws -> Drawing {
        guard let text = try? String(contentsOf: sceneURL, encoding: .utf8) else { fail("\(positional[0]) is not there to read") }
        let edit = try LoadReading.edit(text)
        // The caller's memory, handed to the cold load and the warm one after it; the last load has none.
        let memory = LoadMemory()
        func load(_ text: String, _ label: String, _ note: String?, memory: LoadMemory? = nil) throws -> Drawing {
            let phases = LoadPhases()
            let wall = DispatchTime.now().uptimeNanoseconds, cpu = clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID)
            func made() throws -> Drawing {
                // With --workers, the load's splits use that many threads: 1 reads the load with no core waiting on another.
                let workers = options["--workers"]?.last.flatMap { Int($0) } ?? Cores.workers
                return try Cores.splitting(workers: workers) { try LoadPhases.during(phases) {
                    try loadDrawing(text: text, at: sceneURL, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: given(), words: wordsGiven, bake: .whole, memory: memory)
                } }
            }
            // With --bingo-calls, the load's calls of Bingo's functions are counted and timed, which slows the load itself.
            let (drawing, profile): (Drawing, [BingoProfile.Row]?) = try {
                guard options["--bingo-calls"] != nil else { return (try made(), nil) }
                let (d, rows) = try BingoProfile.during(made)
                return (d, rows)
            }()
            let wallMS = Double(DispatchTime.now().uptimeNanoseconds - wall) / 1_000_000
            let cpuMS = Double(clock_gettime_nsec_np(CLOCK_PROCESS_CPUTIME_ID) - cpu) / 1_000_000
            print(LoadReading.line(label, wall: wallMS, processor: cpuMS, note: note.map { memory == nil ? $0 : "\($0); \(memory!.carried) entries taken from the memory" }))
            if let line = LoadReading.line(phases: phases.phases) { print(line) }
            if let profile { for line in BingoProfile.lines(profile) { print(line) } }
            return drawing
        }
        _ = try load(text, "cold", nil, memory: memory)
        _ = try load(edit.text, "warm", edit.what, memory: memory)
        return try load(edit.text, "cold", edit.what)
    }
    // `timing --rebuild-cages` loads with every moving cage smoothed again from its points in each frame, the exact
    // path a cage blended on the GPU is held against, so a frame can be timed both ways.
    // `check` times each formula as the movie is read, and notes those past `BingoProfile.slowMilliseconds`.
    var slowFormulas: [BingoProfile.SlowFormula] = []
    func loading<T>(_ body: () throws -> T) rethrows -> T {
        if command == "check" {
            let (made, slow) = try BingoProfile.slowFormulas(body)
            slowFormulas = slow
            return made
        }
        return command == "timing" && options["--rebuild-cages"] != nil ? try CageMorphing.withheld(body) : try body()
    }
    var drawing: Drawing = try loading { isCastMember
        ? try loadDrawing(castMember: builtInCastMember ?? sceneURL, style: options["--style"]?.last, styles: styles, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, size: castMemberSize(), with: castMemberWith(), pose: state, expression: options["--expression"]?.last, view: options["--view"]?.last, jaunt: castMemberJaunt(), bake: command == "still" ? .later : .whole)
        : loadReading ? try timedLoads()
        : try loadDrawing(scene: sceneURL, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: given(), words: wordsGiven, lenient: command == "check", picture: state, bake: command == "still" ? .later : .whole, cards: options["--cards"] != nil)
    }
    // A folio's callouts are drawn in the color its drawing leaves them most visible in (`docs/folios.md`, rule 9):
    // where that is not the one the folio was read with, it is read again with that one handed in as `callout`.
    if command == "still", options["--folio"] != nil, !isCastMember, let pick = FolioCheck.callout(drawing, file: sceneURL) {
        FileHandle.standardError.write(Data("folio-callout: \(pick.line)\n".utf8))
        if !pick.standsOut {
            FileHandle.standardError.write(Data("folio: no callout color stands out by \(FolioCheck.floor) from what the leaders cross; the best is \(pick.color)\n".utf8))
        }
        if pick.index != pick.drawn {
            let handed = FileManager.default.temporaryDirectory.appendingPathComponent("liven-callout-\(ProcessInfo.processInfo.processIdentifier).json")
            try Data("[\(pick.index)]".utf8).write(to: handed)
            defer { try? FileManager.default.removeItem(at: handed) }
            var data = given()
            data.files["callout"] = handed
            drawing = try loadDrawing(scene: sceneURL, style: options["--style"]?.last, styles: styles, props: props, moves: moves, fonts: fonts, behaviors: behaviors, bingo: bingo, bindings: bindings, data: data, words: wordsGiven, picture: state, bake: .later, cards: options["--cards"] != nil)
        }
    }
    switch command {
    case "check":
        for line in drawing.summary { complain(line) }
        for line in BingoProfile.notes(slowFormulas) { complain(line) }
        if isCastMember, let rig = try? CastMemberFile(contentsOf: builtInCastMember ?? sceneURL).rigLine { complain(rig) }
        if isCastMember, let made = try? CastMemberFile(contentsOf: builtInCastMember ?? sceneURL).materialLine() { complain(made) }
        if isCastMember, let face = drawing.faces.first { complain(face.line) }
        if isCastMember, let set = (try? CastMemberFile(contentsOf: builtInCastMember ?? sceneURL))?.setLine { complain(set) }
        print(drawing.report)
    case "render":
        if let dir = options["--frames"]?.last {
            // As `export` says it: frames are PNGs, and a format named for them would be ignored without a word.
            if options["--codec"] != nil { fail("--codec is for --movie", code: 2) }
            try writeFrames(drawing, to: URL(fileURLWithPath: dir))
        } else if let movie = options["--movie"]?.last {
            try writeMovie(drawing, to: URL(fileURLWithPath: movie), format: movieFormat())
        } else {
            fail("render needs --frames <dir> or --movie <file>", code: 2)
        }
        print(drawing.report)
    case "timing":
        // Where a picture's time goes, a line a picture: the first of a moment cold, each repeat warm.
        let drawn = ["--movie", "--codec", "--out", "--still", "--state", "--scale", "--width", "--height", "--panel", "--strip", "--no-ground"]
        if let one = drawn.first(where: { options[$0] != nil }) { fail("\(one) is not for timing: it times whole frames at the movie's own size and writes none", code: 2) }
        var times = (options["--at"] ?? []).map { text -> Double in
            guard let t = Double(text) else { fail("--at is a number of seconds, not `\(text)`", code: 2) }
            return t
        }
        if let range = options["--frames"]?.last {
            let ends = range.components(separatedBy: "..").map { Int($0) }
            guard ends.count == 2, let a = ends[0], let b = ends[1], a >= 0, a <= b else { fail("--frames is <a>..<b>, two frame numbers, not `\(range)`", code: 2) }
            times += (a...b).map { Double($0) / drawing.env.fps }
        }
        // A load reading paints only the moments asked for.
        if times.isEmpty, !loadReading { times = [0] }
        let text = options["--repeat"]?.last ?? "1"
        guard let repeats = Int(text), repeats >= 1 else { fail("--repeat is a whole number of pictures, 1 or more, not `\(text)`", code: 2) }
        // With --moved, each moment is painted once more with the movie's first sprite set down that far away,
        // as the Stage paints a drag: a line marked `moved`.
        var shift: CGAffineTransform?
        if let moved = options["--moved"]?.last {
            let n = moved.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard n.count == 2, let dx = n[0], let dy = n[1] else { fail("--moved is <dx>,<dy>, two numbers of pixels, not `\(moved)`", code: 2) }
            guard drawing is Scene else { fail("--moved is for a movie of shapes", code: 2) }
            shift = CGAffineTransform(translationX: dx, y: dy)
        }
        // With --deep, each picture is painted in depth, through a camera that sees the frame face on, each
        // top-level thing a plane of its own (`Scene.deepImage`): what a deep picture costs, read on a flat movie.
        let deep = options["--deep"] != nil
        if deep {
            guard drawing is Scene else { fail("--deep is for a movie of shapes", code: 2) }
            if shift != nil { fail("--deep and --moved are two readings: ask for one", code: 2) }
        }
        for t in times {
            for pass in 0 ..< repeats {
                let timing = PaintTiming()
                _ = try PaintTiming.during(timing) {
                    if deep, let scene = drawing as? Scene { _ = try scene.deepImage(at: t) } else { _ = try drawing.image(at: t, scale: 1, ground: true) }
                }
                if let ms = timing.compile { print(PaintTiming.line(compile: ms)) }
                for picture in timing.pictures { print(PaintTiming.line(at: t, warm: pass > 0, picture)) }
            }
            // With --surfaces, what the moment's surfaces are made of: a line a surface, largest first, a total a
            // kind, and a total for each name's last part, so a sheet of one member many times reads by part.
            if options["--surfaces"] != nil, let scene = drawing as? Scene {
                let listing = scene.surfaceListing(at: t)
                print(listing.text(limit: 40))
                print("by part:")
                let parts = listing.totals(by: { name in
                    var words = (name.split(separator: "/").last ?? Substring(name)).split(separator: "-")
                    while words.count > 1, let last = words.last, Int(last) != nil { words.removeLast() }
                    return words.joined(separator: "-")
                })
                for part in parts {
                    print(String(format: "%9d  %4d  %@", part.triangles, part.surfaces, part.name as NSString))
                }
            }
            if let shift, let scene = drawing as? Scene {
                guard let address = scene.layout(at: t).items.first(where: { $0.parent == nil && $0.address != nil && $0.outline != nil })?.address else {
                    fail("--moved: nothing the movie writes stands in the frame at t = \(t)", code: 2)
                }
                let timing = PaintTiming()
                _ = try PaintTiming.during(timing) { try scene.image(at: t, moved: [address: shift]) }
                for picture in timing.pictures { print(PaintTiming.line(at: t, warm: true, moved: true, picture)) }
            }
        }
    default:
        guard let out = options["--out"]?.last else { fail("still needs --out <png>", code: 2) }
        let panels: [Panel] = try (options["--panel"] ?? []).map { text in
            let n = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard n.count == 4 else { throw LivenError("--panel is <t>,<scale>,<from>,<to>, not `\(text)`") }
            return Panel(t: n[0], scale: n[1], from: n[2], to: n[3])
        }
        let sizes = ["--scale", "--width", "--height"].filter { options[$0] != nil }
        let ground = options["--no-ground"] == nil
        let guides = options["--guides"] != nil
        // A folio's faults of layout, one line each on stderr (`docs/folios.md`, "Drawing them"); they fail nothing.
        if options["--folio"] != nil {
            for fault in FolioCheck.faults(drawing, file: sceneURL) { FileHandle.standardError.write(Data("folio: \(fault)\n".utf8)) }
        }
        if let strip = options["--strip"]?.last {
            let one = (["--at", "--still", "--panel", "--no-ground"].filter { options[$0] != nil } + sizes).first
            if let one { fail("\(one) is not for --strip: a strip says its own times and draws each frame 360 px on its longer side", code: 2) }
            let parts = strip.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            guard parts.count == 2 || parts.count == 3 else { fail("--strip is <from>,<to>[,<count>], not `\(strip)`", code: 2) }
            func time(_ s: String) throws -> Double { try Double(s) ?? drawing.time(ofStill: s) }
            guard parts.count == 2 || Int(parts[2]) != nil else { fail("--strip's count is a whole number, not `\(parts[2])`", code: 2) }
            let count = parts.count == 3 ? Int(parts[2])! : 8
            let (from, to) = (try time(parts[0]), try time(parts[1]))
            try drawing.bake(through: max(from, to), progress: nil)
            try writePNG(try drawing.strip(from: from, to: to, count: count, guides: guides), to: URL(fileURLWithPath: out))
        } else if !panels.isEmpty {
            let one = (["--at", "--still", "--no-ground", "--guides"].filter { options[$0] != nil } + sizes).first
            if let one { fail("\(one) is for a still of one moment: a poster's panels each say their own time and scale", code: 2) }
            try drawing.bake(through: panels.map(\.t).max()!, progress: nil)
            try writePNG(try drawing.image(at: 0, panels: panels), to: URL(fileURLWithPath: out))
        } else {
            guard options["--at"] == nil || options["--still"] == nil else { fail("a still is --at <t> or --still <name>, not both", code: 2) }
            let t = try options["--still"]?.last.map { try drawing.time(ofStill: $0) } ?? Double(options["--at"]?.last ?? "0") ?? 0
            // A `--state` picture builds no simulation, so this bakes nothing for it.
            try drawing.bake(through: t, progress: nil)
            let scale = try drawing.scale(for: stillSize())
            if guides {
                try writePNG(try drawing.image(at: t, scale: scale, ground: ground, guides: true), to: URL(fileURLWithPath: out))
            } else {
                try drawing.writeFrame(at: t, scale: scale, ground: ground, to: URL(fileURLWithPath: out))
            }
        }
        print(out)
    }
} catch {
    fail("\(error)")
}
exit(0)
