// What a tile on the prompt's strip says of its file, read with no window: a script's first spoken words and its
// count of lines, a take's length and a sliver of its waveform, a picture's size in pixels. A tile reads it off the
// main thread once, as it is made.
import AVFoundation
import Foundation
import ImageIO

public struct UnderlingTileSummary: Equatable, Sendable {
    /// A script's first spoken line, cut to `firstWordsLimit` characters; nil for any other kind.
    public var firstWords: String?
    /// A script's count of lines.
    public var lines: Int?
    /// A take's length in seconds.
    public var length: TimeInterval?
    /// A take's loudest sample in each of `peakCount` stretches, 0 to 1.
    public var peaks: [Float] = []
    /// A picture's width and height in pixels.
    public var pixels: (width: Int, height: Int)? {
        get { pixelWidth.flatMap { w in pixelHeight.map { (w, $0) } } }
        set { pixelWidth = newValue?.width; pixelHeight = newValue?.height }
    }
    private var pixelWidth: Int?
    private var pixelHeight: Int?

    public static let firstWordsLimit = 60
    public static let peakCount = 48

    public init() {}

    /// What a tile shows under its picture after the name, before the host's role: "12 lines", "0:42", "800 × 600".
    public var caption: String? {
        if let lines { return lines == 1 ? "1 line" : "\(lines) lines" }
        if let length { return Self.minutes(length) }
        if let pixels { return "\(pixels.width) × \(pixels.height)" }
        return nil
    }

    /// A take's length as a player shows it: `0:42`, `3:07`, `1:02:07`.
    static func minutes(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds.rounded())
        let pad = { (n: Int) in n < 10 ? "0\(n)" : "\(n)" }
        if total >= 3600 { return "\(total / 3600):\(pad((total % 3600) / 60)):\(pad(total % 60))" }
        return "\(total / 60):\(pad(total % 60))"
    }

    /// The summary of an attachment's file; empty where the file cannot be read.
    public static func read(_ attachment: Attachment) async -> UnderlingTileSummary {
        var summary = UnderlingTileSummary()
        let url = attachment.url
        switch attachment.kind {
        case .text:
            guard let text = try? String(contentsOf: url, encoding: .utf8) else { return summary }
            let script = Self.script(text)
            summary.firstWords = script.firstWords
            summary.lines = script.lines
        case .audio:
            summary.length = await length(of: url)
            summary.peaks = (try? UnderlingWaveform.peaks(of: url, count: peakCount)) ?? []
        case .image:
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int,
                  let height = properties[kCGImagePropertyPixelHeight] as? Int else { return summary }
            summary.pixels = (width, height)
        case .file:
            break
        }
        return summary
    }

    /// A script's first spoken line, read as the narration reads a script, else its first line with words on it, cut
    /// to `firstWordsLimit` characters; and its count of lines.
    static func script(_ text: String) -> (firstWords: String, lines: Int) {
        let string = text as NSString
        var lines = 0
        string.enumerateLines { _, _ in lines += 1 }
        let places = Narration.scriptPlaces(script: text)
        var first = ""
        if let word = places.words.first {
            let line = string.lineRange(for: NSRange(location: word.range.location, length: 0))
            first = places.words.filter { NSIntersectionRange($0.range, line).length > 0 }.map(\.text).joined(separator: " ")
        } else {
            first = text.components(separatedBy: .newlines).first { !$0.trimmingCharacters(in: .whitespaces).isEmpty } ?? ""
        }
        first = first.trimmingCharacters(in: .whitespaces)
        if first.count > firstWordsLimit { first = String(first.prefix(firstWordsLimit - 1)) + "…" }
        return (first, lines)
    }

    /// A take's length: the sound file's frames over its rate, else the asset's duration.
    static func length(of url: URL) async -> TimeInterval? {
        if let file = try? AVAudioFile(forReading: url), file.processingFormat.sampleRate > 0 {
            return Double(file.length) / file.processingFormat.sampleRate
        }
        guard let duration = try? await AVURLAsset(url: url).load(.duration), duration.isNumeric else { return nil }
        return duration.seconds
    }

    public static func == (a: UnderlingTileSummary, b: UnderlingTileSummary) -> Bool {
        a.firstWords == b.firstWords && a.lines == b.lines && a.length == b.length && a.peaks == b.peaks
            && a.pixelWidth == b.pixelWidth && a.pixelHeight == b.pixelHeight
    }
}
