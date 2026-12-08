import Foundation
import ImageIO

/// A recording's frames as one movie, written by the writer every movie is (`writeMovie(width:height:fps:…)`).
///
/// A recording keeps each frame at its own time, as the system delivered it, about sixty a second and never evenly;
/// a movie shows one picture a frame at its own rate. So each frame of the movie shows the latest recorded picture at
/// or before its time, and the first picture before the first was taken: a picture that did not change is one the
/// system sent no new frame for, and holding the last one is what the window showed.
public enum RecordedMovie {
    /// For each frame of a movie at `fps` that runs as long as the recording, the place in `times` (seconds, rising)
    /// of the picture it shows. A time within a millionth of a second of a frame's counts as at it.
    public static func choice(times: [Double], fps: Double) -> [Int] {
        guard let last = times.last, fps > 0 else { return [] }
        let count = Int((last * fps + 1e-6).rounded(.down)) + 1
        var picked: [Int] = []
        picked.reserveCapacity(count)
        var k = 0
        for n in 0..<count {
            let t = Double(n) / fps + 1e-6
            while k + 1 < times.count, times[k + 1] <= t { k += 1 }
            picked.append(k)
        }
        return picked
    }

    /// Writes `frames`, PNG files with their times in seconds, rising, as a movie at `fps` in `format`, each frame the
    /// size of the first. Where the format has no alpha the pictures are laid on black.
    public static func write(frames: [(url: URL, time: Double)], fps: Double, to url: URL, format: MovieFormat = .prores, progress: WriteProgress? = nil) throws {
        guard let first = frames.first else { throw LivenError("a recording with no frames has no movie") }
        guard let firstImage = image(at: first.url) else { throw LivenError("cannot read \(first.url.path)") }
        if let most = largest(format), max(firstImage.width, firstImage.height) > most {
            throw LivenError("\(format.title) holds at most \(most) pixels a side, and this recording is \(firstImage.width) × \(firstImage.height): write it as \(format == .h264 ? "ProRes or HEVC" : "ProRes")")
        }
        let picked = choice(times: frames.map(\.time), fps: fps)
        var held: (index: Int, image: CGImage)?
        try writeMovie(width: firstImage.width, height: firstImage.height, fps: fps, ground: "#000000", frames: picked.count,
                       to: url, format: format, progress: progress) { n in
            let k = picked[n]
            if let held, held.index == k { return (held.image, 1) }
            guard let made = image(at: frames[k].url) else { throw LivenError("cannot read \(frames[k].url.path)") }
            held = (k, made)
            return (made, 1)
        }
    }

    /// The longest side a format's encoder takes, where it has a limit: AVFoundation throws an exception, which nothing
    /// in Swift can catch, at a larger one.
    public static func largest(_ format: MovieFormat) -> Int? {
        switch format {
        case .h264: return 4096
        case .hevc: return 8192
        case .prores: return nil
        }
    }

    static func image(at url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }
}
