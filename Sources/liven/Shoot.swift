// liven shoot — a shoot file checked, or run against its subject.
//
//     liven shoot check <file.shoot.toml>
//     liven shoot run <file.shoot.toml> [--out <dir>]
//
// The verb takes its own options and is handled before the general parser. A shoot file's times may name its movie's
// beats, so the movie is read, leniently and with its bake left for later, for its `[beats]` alone; everything else
// about the shoot is `LivenShoot`'s, which knows nothing of the movie language.

import Foundation
import LivenKit
import LivenShoot

let shootUsage = """
usage: liven shoot check <file.shoot.toml>
       liven shoot run <file.shoot.toml> [--out <dir>]
"""

/// The `shoot` verb: never returns.
func runShoot(_ args: [String]) -> Never {
    guard let sub = args.first else { fail(shootUsage, code: 2) }
    let rest = Array(args.dropFirst())
    switch sub {
    case "check":
        guard rest.count == 1, !rest[0].hasPrefix("--") else { fail(shootUsage, code: 2) }
        let spec = checkShoot(rest[0])
        print(shootSummary(spec))
        exit(0)
    case "run":
        var path: String?
        var out: String?
        var i = 0
        while i < rest.count {
            let a = rest[i]
            if a == "--out" {
                guard i + 1 < rest.count, out == nil else { fail(shootUsage, code: 2) }
                out = rest[i + 1]
                i += 2
            } else if a.hasPrefix("--") || path != nil {
                fail(shootUsage, code: 2)
            } else {
                path = a
                i += 1
            }
        }
        guard let path else { fail(shootUsage, code: 2) }
        let spec = checkShoot(path)
        runShootFile(spec, path: path, out: out)
    default:
        fail(shootUsage, code: 2)
    }
}

/// Reads and checks a shoot file, printing each scheduled act to stderr; on any problem, prints each as
/// `liven: <file>: <where>: <what>` and exits 1.
func checkShoot(_ path: String) -> ShootSpec {
    let url = URL(fileURLWithPath: path).standardizedFileURL
    guard SceneFiles.isShoot(url) else { fail("\(path): a shoot file's name ends `.shoot.toml`") }
    let values: [String: Any]
    do {
        values = try SceneFile(contentsOf: url).values
    } catch {
        fail("\(path): \(error)")
    }
    var beats: [String: Double]?
    if let movie = values["movie"] as? String, !movie.isEmpty {
        let movieURL = movie.hasPrefix("/") ? URL(fileURLWithPath: movie)
            : url.deletingLastPathComponent().appendingPathComponent(movie).standardizedFileURL
        do {
            let drawing = try loadDrawing(scene: movieURL, lenient: true, bake: .later)
            var table: [String: Double] = [:]
            for beat in (drawing as? Scene)?.schedule.beats ?? [] { table[beat.name] = beat.time }
            beats = table
        } catch {
            fail("\(path): movie: \(movieURL.path) could not be read: \(error)")
        }
    }
    let (spec, problems) = ShootSpec.read(values, file: url, beats: beats)
    guard let spec, problems.isEmpty else {
        for problem in problems { complain("liven: \(path): \(problem)") }
        exit(1)
    }
    for act in spec.acts {
        complain(String(format: "  %7.3f  ", act.at) + shootActLine(act))
    }
    return spec
}

/// One act as its schedule line says it: `act key`, a verb alone, or a mark; a mark beside a sent act follows it.
func shootActLine(_ act: ShootSpec.Act) -> String {
    var words: [String] = []
    if let verb = act.verb {
        words.append(verb)
        if verb == "act", let kind = act.fields["kind"] as? String { words.append(kind) }
    }
    if let mark = act.mark { words.append("mark \(mark)") }
    words.append("(\(act.time))")
    return words.joined(separator: " ")
}

/// Conducts a checked shoot against its subject and writes its bundle, `--out` or `<stem>-shoot/` beside the shoot
/// file, printing Spec S06's line; never returns. A failure prints `liven: shoot: <phase>: <reason>` and exits 1, an
/// interrupt exits 130, and neither leaves a bundle: the conductor quits the subject either way.
func runShootFile(_ spec: ShootSpec, path: String, out: String?) -> Never {
    let file = URL(fileURLWithPath: path).standardizedFileURL
    let stem = String(file.lastPathComponent.dropLast(".shoot.toml".count))
    let bundle = out.map { URL(fileURLWithPath: $0).standardizedFileURL }
        ?? file.deletingLastPathComponent().appendingPathComponent("\(stem)-shoot")
    let conductor = Conductor(spec: spec)
    // `run()` holds this thread to its end, so the signals are taken on a queue of their own; each asks the conductor
    // to stop, which ends its current wait and quits the subject before it throws.
    var sources: [DispatchSourceSignal] = []
    for number in [SIGINT, SIGTERM] {
        signal(number, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: number, queue: .global())
        source.setEventHandler { conductor.cancel() }
        source.resume()
        sources.append(source)
    }
    let record: ShootRecord
    do {
        record = try conductor.run()
    } catch let failure as ShootFailure {
        complain("liven: shoot: \(failure.phase): \(failure.reason)")
        exit(failure.reason == "interrupted" ? 130 : 1)
    } catch {
        complain("liven: shoot: \(error)")
        exit(1)
    }
    do {
        try record.write(to: bundle)
    } catch {
        complain("liven: shoot: write: \(bundle.path): \(error)")
        exit(1)
    }
    let summary: [String: Any] = [
        "bundle": bundle.path,
        "anchors": record.anchors.count,
        "acts": record.acts.count,
        "marks": record.marks.count,
        "notes": record.notes.count,
        "length": record.length,
        "late": record.late,
    ]
    let data = (try? JSONSerialization.data(withJSONObject: summary, options: [.sortedKeys])) ?? Data("{}".utf8)
    print(String(decoding: data, as: UTF8.self))
    withExtendedLifetime(sources) {}
    exit(0)
}

/// The one JSON line `shoot check` prints.
func shootSummary(_ spec: ShootSpec) -> String {
    let summary: [String: Any] = [
        "acts": spec.acts.filter { $0.verb != nil }.count,
        "marks": spec.acts.filter { $0.mark != nil }.count,
        "anchors": spec.anchors.count,
        "length": spec.end,
        "setup": spec.setup != nil,
    ]
    let data = (try? JSONSerialization.data(withJSONObject: summary, options: [.sortedKeys])) ?? Data("{}".utf8)
    return String(decoding: data, as: UTF8.self)
}
