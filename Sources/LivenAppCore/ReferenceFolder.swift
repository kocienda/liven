// What `liven shots` writes: a reference's reading laid out in a folder, the mechanical half of Make Treatment from
// Reference…. Each shot's strip as `shot-<n>.png`, `shots.json` with the cut times and each shot's span and frame
// times, and `words.json`, the words as heard in the words file's form, where the reference has speech. The command
// has no model, so it writes no treatment; the folder is what a person or an assistant reads to write one.
import Foundation
import LivenKit
import Underling

public enum ReferenceFolder {
    /// The file that holds the cut times and the shots.
    public static let shotsName = "shots.json"
    /// The file that holds the words heard, where there are any.
    public static let wordsName = "words.json"

    /// Whether `name` is a file this writes, so a folder it wrote before may be written again.
    static func isOurs(_ name: String) -> Bool {
        name == shotsName || name == wordsName || (name.hasPrefix("shot-") && name.hasSuffix(".png") && Int(name.dropFirst(5).dropLast(4)) != nil)
    }

    /// What `shots.json` holds: the reference, its kind and size, a movie's length and cut times, each shot's strip
    /// with a movie's span and frame times, and what was heard, with the rate where there were words.
    struct Record: Encodable {
        struct Shot: Encodable {
            var strip: String
            var start: Double?
            var end: Double?
            var times: [Double]?
        }
        var reference: String
        var kind: String
        var width: Int
        var height: Int
        var duration: Double?
        var cuts: [Double]?
        var shots: [Shot]
        var heard: String
        var rate: Double?
    }

    /// A time kept to the thousandth of a second, so the file reads as a person writes it.
    static func kept(_ t: Double) -> Double { (t * 1000).rounded() / 1000 }

    /// The files already in `folder` that a new reading clears, or why it is refused: a file where a folder goes, or
    /// a folder holding anything this did not write, so nothing of the user's is overwritten. A folder not there yet
    /// clears nothing. The command asks this before it reads, so a refusal costs no reading.
    public static func check(_ folder: URL) throws -> [String] {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDir) else { return [] }
        guard isDir.boolValue else { throw LivenError("\(folder.lastPathComponent) is a file: shots writes into a folder") }
        let there = try FileManager.default.contentsOfDirectory(atPath: folder.path).filter { !$0.hasPrefix(".") }
        if let other = there.sorted().first(where: { !isOurs($0) }) {
            throw LivenError("\(folder.lastPathComponent) holds `\(other)`: shots writes into a new or empty folder, or one it wrote before")
        }
        return there
    }

    /// Writes the reading of `reference` and its words into `folder`, made where it is missing. A folder `check`
    /// refuses is refused; one this wrote before is cleared first, so no strip of an earlier reading is left beside
    /// the new ones. Answers what it wrote, a line each: the folder, then each shot, then what was heard.
    @discardableResult
    public static func write(_ reading: ReferenceReading.Reading, heard: ReferenceReading.Heard, reference: URL, to folder: URL) throws -> [String] {
        let fm = FileManager.default
        for name in try check(folder) { try fm.removeItem(at: folder.appendingPathComponent(name)) }
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)

        var shots: [Record.Shot] = []
        var lines: [String] = []
        for (k, shot) in reading.shots.enumerated() {
            let name = Treatment.stripName(k)
            try writePNG(shot.strip, to: folder.appendingPathComponent(name))
            shots.append(reading.kind == .image ? Record.Shot(strip: name)
                : Record.Shot(strip: name, start: kept(shot.start), end: kept(shot.end), times: shot.times.map(kept)))
            lines.append(reading.kind == .image ? "\(name): the picture, as one shot"
                : "\(name): \(Strip.label(shot.start)) to \(Strip.label(shot.end)), \(shot.times.count == 1 ? "1 frame" : "\(shot.times.count) frames")")
        }
        let movie = reading.kind == .movie
        let record = Record(reference: reference.lastPathComponent, kind: reading.kind.rawValue, width: reading.width, height: reading.height,
                            duration: movie ? kept(reading.duration) : nil, cuts: movie ? reading.cuts.map(kept) : nil, shots: shots,
                            heard: heard.line, rate: heard.rate.map { ($0 * 10).rounded() / 10 })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(record).write(to: folder.appendingPathComponent(shotsName))

        var wrote = [reading.shots.count == 1 ? "1 strip" : "\(reading.shots.count) strips", shotsName]
        if !heard.words.isEmpty {
            try Narration(source: reference.lastPathComponent, duration: reading.duration, locale: heard.locale ?? "en-US", words: heard.words)
                .write(to: folder.appendingPathComponent(wordsName))
            wrote.append(wordsName)
        }
        let shotCount = reading.kind == .image ? "a picture, read as one shot"
            : "\(Strip.label(reading.duration)) in \(reading.shots.count == 1 ? "1 shot" : "\(reading.shots.count) shots")"
        let head = "wrote \(wrote.dropLast().joined(separator: ", ")) and \(wrote.last!) to \(folder.path): \(reference.lastPathComponent), \(shotCount)"
        return [head] + lines + [heard.line]
    }
}
