// A reference read by the Mac alone, with no model: a movie's picture cut into its shots, each drawn as one labeled
// strip of its frames with their times, and an image as the one shot it is. This is what an assistant is handed to
// write a treatment from, since a model cannot watch a movie but can read strips. Only the picture is read here; a
// movie's words are heard as a take's are.
//
// A cut is found by frame difference. Every frame of the movie is decoded and boiled down to a small grid of mean
// colors, and each frame is scored by how far its grid lies from the frame before. A cut is a score that is large in
// itself and stands far above the scores around it, so a shot whose picture changes steadily, slowly or fast, has no
// cut inside it: its scores are high together, and a cut is one alone.
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import LivenKit
import Underling
import UniformTypeIdentifiers

public enum ReferenceReading {
    /// What is said while a reference is read, a line at a time.
    public typealias Status = @Sendable (String) -> Void

    /// The longest reference read frame by frame, in seconds: about three minutes, what a single prompt can carry as
    /// strips and still be read well. A longer one is read across its whole length by frames sampled at a coarser
    /// step (`sampling`), so its reading holds about as many pictures.
    public static let longest: Double = 180

    /// How many frames a second of `longest` a long movie is sampled at: its whole length is read as this many
    /// frames as a three-minute movie's would be at this rate.
    static let samplesPerSecond = 2.0

    /// What the reference is: a picture, a movie, or a markdown document, read as text alone.
    public enum Kind: String, Sendable {
        case image, movie, document
    }

    /// One shot: its span in the reference's time, the times of the frames its strip shows, and the strip. An
    /// image's one shot has no span and no times, and its strip is the image at the size a Stage frame is sent at.
    public struct Shot {
        public var start: Double
        public var end: Double
        public var times: [Double]
        public var strip: CGImage
    }

    /// A reference read: what it is, its length (0 for an image), the size its picture is shown at, the times its
    /// cuts fall at and its shots in order. A document has no picture, cuts or shots: it is its headings, paragraphs
    /// and figures in order, each figure Liven draws already written as its `[[diagram]]` table.
    public struct Reading {
        public var kind: Kind
        public var duration: Double
        public var width: Int
        public var height: Int
        public var cuts: [Double]
        public var shots: [Shot]
        public var document: [TugDiagrams.Block] = []
        /// Where a movie past `longest` was read by sampled frames, the seconds between them; nil where every frame
        /// was read.
        public var step: Double? = nil
    }

    /// The tuning of the cut finder. A frame is a cut when its score is at least `least`, and at least `above` times
    /// the middle score of the `window` frames on each side of it; a cut closer than `shortest` seconds after the one
    /// before is not taken.
    public struct Tuning: Sendable {
        public var least: Double = 0.08
        public var above: Double = 3
        public var window: Int = 5
        public var shortest: Double = 0.3

        public init() {}
    }

    /// The side of the grid a frame is boiled down to.
    static let grid = (columns: 32, rows: 18)

    /// Whether `url` names an image: what the prompt and the menu item read as a picture rather than a movie.
    public static func isImage(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) ?? false
    }

    /// Whether `url` names a markdown document: what the menu item reads as text rather than as a picture.
    public static func isDocument(_ url: URL) -> Bool {
        ["md", "markdown"].contains(url.pathExtension.lowercased())
    }

    /// The reading of an image, a movie or a markdown document at `url`. A movie longer than `longest` seconds is
    /// read by frames sampled across its whole length; a file with no picture is refused. A document's figures are
    /// placed in a frame of `frame`, at its center in a box of the frame less `TugDiagrams.margin`.
    public static func read(_ url: URL, longest: Double = longest, tuning: Tuning = Tuning(), frame: [Double] = TugDiagrams.frame,
                            status: @escaping Status = { _ in }) async throws -> Reading {
        if isDocument(url) { return try document(url, frame: frame) }
        if isImage(url) { return try image(url) }
        return try await movie(url, longest: longest, tuning: tuning, status: status)
    }

    /// A markdown document as text: its headings, paragraphs and figures in order, read with no model and nothing
    /// rendered.
    static func document(_ url: URL, frame: [Double]) throws -> Reading {
        let text: String
        do { text = try String(contentsOf: url, encoding: .utf8) } catch {
            throw LivenError("\(url.lastPathComponent) is not a text document that can be read")
        }
        let box = TugDiagrams.box(in: frame)
        return Reading(kind: .document, duration: 0, width: 0, height: 0, cuts: [], shots: [],
                       document: TugDiagrams.document(text, at: box.at, size: box.size))
    }

    /// An image as the one shot it is, scaled as a Stage frame is sent.
    static func image(_ url: URL) throws -> Reading {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let picture = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            throw LivenError("\(url.lastPathComponent) is not an image that can be read")
        }
        let (width, height) = PromptFrame.size(width: picture.width, height: picture.height)
        let strip = scaled(picture, width: width, height: height) ?? picture
        return Reading(kind: .image, duration: 0, width: picture.width, height: picture.height, cuts: [],
                       shots: [Shot(start: 0, end: 0, times: [], strip: strip)])
    }

    /// The seconds between the frames a movie of `duration` is read by, where it runs past `longest`: its whole
    /// length cut into as many steps as `longest` holds samples. Nil for a movie read frame by frame.
    public static func sampling(duration: Double, longest: Double = longest) -> Double? {
        guard duration > longest + 0.5 else { return nil }
        return duration / (longest * samplesPerSecond)
    }

    /// The times a long movie is sampled at, every `step` seconds, each at the middle of its step.
    public static func sampleTimes(duration: Double, step: Double) -> [Double] {
        let count = max(1, Int((duration / step).rounded()))
        return (0..<count).map { (Double($0) + 0.5) * duration / Double(count) }
    }

    /// A movie's shots: every frame scored where it runs up to `longest`, and frames sampled across its whole length
    /// where it runs past, the cut finder then taking no two cuts closer than a step.
    static func movie(_ url: URL, longest: Double, tuning: Tuning, status: @escaping Status) async throws -> Reading {
        let name = url.lastPathComponent
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw LivenError("\(name) has no picture to read: a reference is an image or a movie")
        }
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw LivenError("\(name) has no length to read") }
        let step = sampling(duration: duration, longest: longest)
        let (natural, transform) = try await track.load(.naturalSize, .preferredTransform)
        let shown = natural.applying(transform)
        let width = Int(abs(shown.width).rounded()), height = Int(abs(shown.height).rounded())

        var tuning = tuning
        let times: [Double], scores: [Double]
        if let step {
            status("reading \(name) across its whole length, a frame every \(UnderlingFormat.duration(step))")
            (times, scores) = try await sampledDifferences(asset: asset, times: sampleTimes(duration: duration, step: step), step: step)
            tuning.shortest = max(tuning.shortest, step)
        } else {
            status("reading the frames of \(name)")
            (times, scores) = try differences(asset: asset, track: track)
        }
        guard !times.isEmpty else { throw LivenError("\(name) has no frames that can be read") }
        let cutFrames = cuts(scores: scores, times: times, tuning: tuning)
        let cutTimes = cutFrames.map { times[$0] }
        let starts = [0] + cutTimes
        let ends = cutTimes + [duration]
        status("\(starts.count == 1 ? "1 shot" : "\(starts.count) shots") in \(name); drawing \(starts.count == 1 ? "its strip" : "their strips")")

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.requestedTimeToleranceBefore = .zero
        generator.requestedTimeToleranceAfter = .zero
        let cell = StripSheet.cell(width: Double(width), height: Double(height))
        generator.maximumSize = CGSize(width: cell.width, height: cell.height)

        var shots: [Shot] = []
        for (start, end) in zip(starts, ends) {
            let shown = frameTimes(start: start, end: end)
            var pictures: [CGImage] = []
            for t in shown {
                try Task.checkCancellation()
                let (picture, _) = try await generator.image(at: CMTime(seconds: t, preferredTimescale: 600))
                // The generator never draws larger than the movie, so a small movie's frame is fitted to its cell here.
                let fitted = (Int((Double(width) * cell.scale).rounded()), Int((Double(height) * cell.scale).rounded()))
                pictures.append(scaled(picture, width: fitted.0, height: fitted.1) ?? picture)
            }
            let strip = try StripSheet.draw(width: Double(width), height: Double(height), times: shown) { k, _ in pictures[k] }
            shots.append(Shot(start: start, end: end, times: shown, strip: strip))
        }
        return Reading(kind: .movie, duration: duration, width: width, height: height, cuts: cutTimes, shots: shots, step: step)
    }

    /// The times a shot's strip shows: one frame a second of its length, rounded up, at least two once it lasts half a
    /// second and at most eight, each at the middle of an equal part of the shot so none falls on a cut.
    public static func frameTimes(start: Double, end: Double) -> [Double] {
        let length = max(0, end - start)
        let count = length < 0.5 ? 1 : min(8, max(2, Int(length.rounded(.up))))
        return (0..<count).map { k in start + length * (Double(k) + 0.5) / Double(count) }
    }

    /// The indexes of the frames that begin a new shot, from each frame's score against the frame before it (the
    /// first frame's score is 0) and its time.
    public static func cuts(scores: [Double], times: [Double], tuning: Tuning = Tuning()) -> [Int] {
        var found: [Int] = []
        for i in scores.indices where i > 0 && scores[i] >= tuning.least {
            let around = (max(1, i - tuning.window)...min(scores.count - 1, i + tuning.window)).filter { $0 != i }.map { scores[$0] }.sorted()
            let middle = around.isEmpty ? 0 : around[around.count / 2]
            guard scores[i] >= tuning.above * middle else { continue }
            if let last = found.last, times[i] - times[last] < tuning.shortest {
                if scores[i] > scores[last] { found[found.count - 1] = i }
                continue
            }
            guard times[i] >= tuning.shortest else { continue }
            found.append(i)
        }
        return found
    }

    /// The frames at `times`, each read near its time (within half a step) at a small size, and each one's score
    /// against the one before it, as `differences` scores every frame.
    static func sampledDifferences(asset: AVAsset, times: [Double], step: Double) async throws -> (times: [Double], scores: [Double]) {
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let slack = CMTime(seconds: step / 2, preferredTimescale: 600)
        generator.requestedTimeToleranceBefore = slack
        generator.requestedTimeToleranceAfter = slack
        generator.maximumSize = CGSize(width: grid.columns * 8, height: grid.rows * 8)
        var read: [Double] = [], scores: [Double] = []
        var before: [Double]?
        for t in times {
            try Task.checkCancellation()
            guard let got = try? await generator.image(at: CMTime(seconds: t, preferredTimescale: 600)) else { continue }
            let grid = means(got.image)
            read.append(got.actualTime.seconds.isFinite ? got.actualTime.seconds : t)
            scores.append(before.map { difference($0, grid) } ?? 0)
            before = grid
        }
        return (read, scores)
    }

    /// A picture boiled down to the grid of mean colors `means` makes of a decoded frame: drawn at four pixels a side
    /// for each cell, each cell the mean of its pixels.
    static func means(_ picture: CGImage) -> [Double] {
        let lattice = 4, width = grid.columns * lattice, height = grid.rows * lattice
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = pixels.withUnsafeMutableBytes { bytes in
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: bytes.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return Array(repeating: 0, count: grid.columns * grid.rows * 3) }
        var out: [Double] = []
        out.reserveCapacity(grid.columns * grid.rows * 3)
        for gy in 0..<grid.rows {
            for gx in 0..<grid.columns {
                var r = 0, g = 0, b = 0
                for sy in 0..<lattice {
                    for sx in 0..<lattice {
                        let p = ((gy * lattice + sy) * width + gx * lattice + sx) * 4
                        r += Int(pixels[p]); g += Int(pixels[p + 1]); b += Int(pixels[p + 2])
                    }
                }
                let n = Double(lattice * lattice * 255)
                out.append(Double(r) / n)
                out.append(Double(g) / n)
                out.append(Double(b) / n)
            }
        }
        return out
    }

    /// Every frame's time and its score against the frame before it: the mean difference of the two frames' grids of
    /// mean colors, each channel from 0 to 1.
    static func differences(asset: AVAsset, track: AVAssetTrack) throws -> (times: [Double], scores: [Double]) {
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        ])
        output.alwaysCopiesSampleData = false
        reader.add(output)
        guard reader.startReading() else {
            throw LivenError("cannot read the frames: \(reader.error?.localizedDescription ?? "unknown")")
        }
        var times: [Double] = [], scores: [Double] = []
        var before: [Double]?
        while let sample = output.copyNextSampleBuffer() {
            // Stop ends a reading between frames rather than after the whole movie is decoded.
            if Task.isCancelled { reader.cancelReading(); throw CancellationError() }
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            let grid = means(buffer)
            times.append(CMSampleBufferGetPresentationTimeStamp(sample).seconds)
            scores.append(before.map { difference($0, grid) } ?? 0)
            before = grid
        }
        if reader.status == .failed {
            throw LivenError("cannot read the frames: \(reader.error?.localizedDescription ?? "unknown")")
        }
        return (times, scores)
    }

    /// A frame boiled down to a grid of mean colors, red, green and blue from 0 to 1 for each cell in reading order,
    /// each cell's mean taken over a 4 × 4 lattice of its pixels.
    static func means(_ buffer: CVPixelBuffer) -> [Double] {
        CVPixelBufferLockBaseAddress(buffer, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        let width = CVPixelBufferGetWidth(buffer), height = CVPixelBufferGetHeight(buffer)
        let row = CVPixelBufferGetBytesPerRow(buffer)
        guard let base = CVPixelBufferGetBaseAddress(buffer)?.assumingMemoryBound(to: UInt8.self), width > 0, height > 0 else {
            return Array(repeating: 0, count: grid.columns * grid.rows * 3)
        }
        var out: [Double] = []
        out.reserveCapacity(grid.columns * grid.rows * 3)
        let lattice = 4
        for gy in 0..<grid.rows {
            for gx in 0..<grid.columns {
                var r = 0, g = 0, b = 0
                for sy in 0..<lattice {
                    let y = min(height - 1, (gy * lattice + sy) * height / (grid.rows * lattice) + height / (grid.rows * lattice * 2))
                    for sx in 0..<lattice {
                        let x = min(width - 1, (gx * lattice + sx) * width / (grid.columns * lattice) + width / (grid.columns * lattice * 2))
                        let p = base + y * row + x * 4
                        b += Int(p[0]); g += Int(p[1]); r += Int(p[2])
                    }
                }
                let n = Double(lattice * lattice * 255)
                out.append(Double(r) / n)
                out.append(Double(g) / n)
                out.append(Double(b) / n)
            }
        }
        return out
    }

    /// The mean absolute difference of two grids.
    static func difference(_ a: [Double], _ b: [Double]) -> Double {
        guard a.count == b.count, !a.isEmpty else { return 0 }
        var sum = 0.0
        for i in a.indices { sum += abs(a[i] - b[i]) }
        return sum / Double(a.count)
    }

    /// `picture` drawn at `width` × `height`; nil when it cannot be.
    static func scaled(_ picture: CGImage, width: Int, height: Int) -> CGImage? {
        if width == picture.width && height == picture.height { return picture }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.interpolationQuality = .high
        ctx.draw(picture, in: CGRect(x: 0, y: 0, width: width, height: height))
        return ctx.makeImage()
    }
}
