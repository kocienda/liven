// liven shoot record — one recording of an app's window by Liven's agent, with no shoot file.
//
// The agent films the app's main window, every window of the application inside that frame by default or the one
// window with `--one-window`, for `--seconds`, into `--out`: its frames as `frames/frame-NNNNN.png`, its record as
// `recording.json` and, with `--movie`, `recording.mov` or `.mp4` at `--fps`. The command never records itself: macOS
// would charge the request to whatever ran it.

import Foundation
import LivenShoot

/// `liven shoot record`: never returns.
func runShootRecord(_ args: [String]) -> Never {
    var app: String?
    var out: String?
    var seconds = 10.0
    var windows: [Int] = []
    var filter = RecorderSettings.Filter.application
    var movie: String?
    var fps = 30.0
    var cursor = false
    var shadow = false
    var i = 0
    func value() -> String {
        guard i + 1 < args.count else { fail(shootUsage, code: 2) }
        i += 1
        return args[i]
    }
    while i < args.count {
        switch args[i] {
        case "--app": app = value()
        case "--out": out = value()
        case "--seconds":
            guard let s = Double(value()), s > 0 else { fail("shoot record: --seconds is a number of seconds, more than 0", code: 2) }
            seconds = s
        case "--window":
            guard let n = Int(value()) else { fail("shoot record: --window is a window number", code: 2) }
            windows.append(n)
        case "--one-window": filter = .window
        case "--movie":
            let m = value()
            guard AgentRecord.movieFormats.contains(m) else { fail("shoot record: --movie is \(AgentRecord.movieFormats.joined(separator: ", "))", code: 2) }
            movie = m
        case "--fps":
            guard let f = Double(value()), f > 0 else { fail("shoot record: --fps is a rate, more than 0", code: 2) }
            fps = f
        case "--cursor": cursor = true
        case "--shadow": shadow = true
        default: fail(shootUsage, code: 2)
        }
        i += 1
    }
    guard let app, let out else { fail(shootUsage, code: 2) }
    let folder = URL(fileURLWithPath: out).standardizedFileURL
    let asked = AgentRecord(bundleID: app, windows: windows, filter: filter, seconds: seconds, out: folder.path,
                            movie: movie, fps: fps, cursor: cursor, shadow: shadow)
    let client = reachedAgent("shoot record")
    defer { client.close() }
    guard (try? client.grants())?.screenRecording ?? false else {
        fail("shoot record: Liven's agent has no Screen Recording grant: run `liven grants --request`")
    }
    do {
        let recording = try client.record(asked)
        print(recording.summary)
        for stop in recording.stops {
            print(String(format: "stopped at %.2f s: %@ %@", stop.time, stop.code.map(String.init) ?? "", stop.message ?? ""))
        }
        print(folder.appendingPathComponent(AgentRecord.fileName).path)
        exit(0)
    } catch {
        fail("shoot record: \(error)")
    }
}
