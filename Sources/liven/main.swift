// liven — draw a scene file as frames, a movie, or a still.
//
//     liven render <scene> --frames <dir>     one PNG with alpha per frame, for a composer
//     liven render <scene> --movie <file>     one ProRes 4444 movie with alpha, for Final Cut
//     liven still  <scene> --out <png> [--at <t> | --still <name>] [--scale <n> | --width <px> | --height <px>]
//                          [--no-ground]      one frame as a PNG
//     liven still  <scene> --out <png> --panel <t>,<scale>,<from>,<to>…     a poster of several moments
//     liven check  <scene>                    read it, say what is in it and what it needs
//     liven shapes                            the vocabulary
//
//     --style <name|path>    draw in this style, whatever the scene names
//     --styles <dir>         where `<name>.toml` styles are (else `styles/overture` under the current directory,
//                            if there is one; with none, only the built-in `tug` look)
//     --props <dir>          where `<name>.toml` props are (else `props/` beside the scene file)
//     --bind <file.json>     the rects of the real picture: {"cells": {name: [x, y, w, h]}, "crops": {…},
//                            "source": "dir/frame-%04d.png", "point": pixels-per-point}
//
// A still's moment is `--at` in seconds or `--still`, a name of the scene's `[stills]`. Its size is the frame's,
// or the frame's times `--scale`, or `--width` or `--height` in pixels with the other side following, to 16,384 a
// side; shapes and shadows are drawn at that size, not enlarged. `--no-ground` leaves the ground out, so the
// frame is transparent wherever nothing stands.
//
// `render` and `check` end with one line of JSON on stdout: size, fps, frames, until, a `fade` the composer is
// to apply, and the cells the scene `needs`. The arguments are the ones `vid scene` takes in vids.

import AppKit
import LivenKit

func complain(_ message: String) {
    FileHandle.standardError.write(Data((message + "\n").utf8))
}

func fail(_ message: String, code: Int32 = 1) -> Never {
    complain("liven: \(message)")
    exit(code)
}

let usage = """
usage: liven render <scene> (--frames <dir> | --movie <file.mov>) [--style <s>] [--styles <dir>] [--props <dir>] [--bind <json>]
       liven still <scene> --out <png> [--at <t> | --still <name>] [--scale <n> | --width <px> | --height <px>] [--no-ground] [--style …] [--bind …]
       liven still <scene> --out <png> --panel <t>,<scale>,<from>,<to>… [--style …] [--bind …]
       liven check <scene> [--style <s>] [--styles <dir>] [--props <dir>] [--bind <json>]
       liven shapes
"""

var args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first else { fail(usage, code: 2) }
args.removeFirst()

if command == "shapes" {
    for k in ShapeKinds.all {
        print("\(k.name.padding(toLength: 8, withPad: " ", startingAt: 0)) \(k.summary)")
        print("         keys: \(k.keys.joined(separator: ", "))")
    }
    exit(0)
}

var options: [String: [String]] = [:]
var positional: [String] = []
let valued = ["--frames", "--movie", "--out", "--at", "--still", "--scale", "--width", "--height", "--panel", "--style", "--styles", "--props", "--bind"]
let flags = ["--no-ground"]
var i = 0
while i < args.count {
    let a = args[i]
    if valued.contains(a) {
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
guard ["render", "still", "check"].contains(command), positional.count == 1 else { fail(usage, code: 2) }
let sceneURL = URL(fileURLWithPath: positional[0])
let styles: URL? = {
    if let given = options["--styles"]?.last { return URL(fileURLWithPath: given) }
    let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent("styles/overture")
    var isDir: ObjCBool = false
    return FileManager.default.fileExists(atPath: here.path, isDirectory: &isDir) && isDir.boolValue ? here : nil
}()

do {
    var bindings = Bindings()
    if let bind = options["--bind"]?.last { bindings = try Bindings(json: URL(fileURLWithPath: bind)) }
    let drawing = try loadDrawing(scene: sceneURL, style: options["--style"]?.last, styles: styles, props: options["--props"]?.last.map { URL(fileURLWithPath: $0) }, bindings: bindings, lenient: command == "check")
    switch command {
    case "check":
        for line in drawing.summary { complain(line) }
        print(drawing.report)
    case "render":
        if let dir = options["--frames"]?.last {
            try writeFrames(drawing, to: URL(fileURLWithPath: dir))
        } else if let movie = options["--movie"]?.last {
            try writeMovie(drawing, to: URL(fileURLWithPath: movie))
        } else {
            fail("render needs --frames <dir> or --movie <file.mov>", code: 2)
        }
        print(drawing.report)
    default:
        guard let out = options["--out"]?.last else { fail("still needs --out <png>", code: 2) }
        let panels: [Panel] = try (options["--panel"] ?? []).map { text in
            let n = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard n.count == 4 else { throw LivenError("--panel is <t>,<scale>,<from>,<to>, not `\(text)`") }
            return Panel(t: n[0], scale: n[1], from: n[2], to: n[3])
        }
        let sizes = ["--scale", "--width", "--height"].filter { options[$0] != nil }
        let ground = options["--no-ground"] == nil
        if !panels.isEmpty {
            let one = (["--at", "--still", "--no-ground"].filter { options[$0] != nil } + sizes).first
            if let one { fail("\(one) is for a still of one moment: a poster's panels each say their own time and scale", code: 2) }
            try writePNG(try drawing.image(at: 0, panels: panels), to: URL(fileURLWithPath: out))
        } else {
            guard options["--at"] == nil || options["--still"] == nil else { fail("a still is --at <t> or --still <name>, not both", code: 2) }
            guard sizes.count <= 1 else { fail("a still's size is one of --scale, --width and --height: the frame keeps its shape", code: 2) }
            let t = try options["--still"]?.last.map { try drawing.time(ofStill: $0) } ?? Double(options["--at"]?.last ?? "0") ?? 0
            var size = StillSize.scale(1)
            if let option = sizes.first, let text = options[option]?.last {
                if option == "--scale" {
                    guard let n = Double(text) else { fail("--scale is a number, not `\(text)`", code: 2) }
                    size = .scale(n)
                } else {
                    guard let px = Int(text) else { fail("\(option) is a whole number of pixels, not `\(text)`", code: 2) }
                    size = option == "--width" ? .width(px) : .height(px)
                }
            }
            try drawing.writeFrame(at: t, scale: try drawing.scale(for: size), ground: ground, to: URL(fileURLWithPath: out))
        }
        print(out)
    }
} catch {
    fail("\(error)")
}
exit(0)
