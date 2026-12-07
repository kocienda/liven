import CoreGraphics
import Foundation

/// A movie's `shutter`: the share of each frame's time the camera stays open, and how many pictures are averaged
/// across it. Only a written picture honors it (a movie, its frames, a still, a shot's video, the animatic); the
/// Stage plays one picture a frame.
public struct Shutter: Equatable, Sendable {
    /// The share of a frame's time it is open, above 0 and at most 1; 0.5 is film's half-open shutter.
    public let open: Double
    /// How many pictures a frame averages, 2 to 32.
    public let samples: Int

    public static let defaultSamples = 8
    public static let sampleRange = 2...32

    /// The line `liven check` prints for a movie with a shutter.
    public var line: String { "shutter: \(open) open, \(samples) samples a frame (written pictures only)" }

    public init(open: Double, samples: Int = Shutter.defaultSamples) {
        self.open = open
        self.samples = samples
    }

    /// The movie's top-level `shutter` and `samples`, with their refusals; nil where `shutter` is absent or 0, the
    /// picture of one instant a frame.
    static func read(_ t: Table) throws -> Shutter? {
        var samples = Shutter.defaultSamples
        if t.has("samples") {
            guard let n = Table.double(t.values["samples"]), n == n.rounded(), Shutter.sampleRange.contains(Int(exactly: n) ?? 0) else {
                throw LivenError("\(t.here("samples")) is how many pictures a shuttered frame averages, a whole number from \(sampleRange.lowerBound) to \(sampleRange.upperBound)" + t.note("samples"))
            }
            samples = Int(n)
        }
        guard t.has("shutter") else { return nil }
        guard let open = Table.double(t.values["shutter"]), open.isFinite, (0...1).contains(open) else {
            throw LivenError("\(t.here("shutter")) is the share of a frame's time the shutter is open, a number from 0 to 1 (0.5 is film's half-open shutter)" + t.note("shutter"))
        }
        return open == 0 ? nil : Shutter(open: open, samples: samples)
    }

    /// The times the pictures of the frame at `t` are drawn at: `samples` of them spread evenly across its open
    /// time, the first at `t` itself.
    public func times(at t: Double, fps: Double) -> [Double] {
        let span = open / fps
        return (0..<samples).map { t + span * Double($0) / Double(samples) }
    }

    /// The premultiplied average of pictures of one size, each byte rounded to the nearest. `next(k)` gives the
    /// `k`th of `count`, so only one is held at a time.
    static func average(count: Int, _ next: (Int) throws -> CGImage) throws -> CGImage {
        let first = try next(0)
        guard count > 1 else { return first }
        let width = first.width, height = first.height
        let space = (first.colorSpace?.model == .rgb ? first.colorSpace : nil) ?? CGColorSpace(name: CGColorSpace.sRGB)!
        let info = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        let length = width * height * 4
        var sums = [UInt32](repeating: 0, count: length)
        var bytes = [UInt8](repeating: 0, count: length)
        func add(_ image: CGImage) throws {
            guard image.width == width, image.height == height else {
                throw LivenError("a shuttered frame's pictures are \(width) × \(height) and \(image.width) × \(image.height): they must be one size")
            }
            try bytes.withUnsafeMutableBytes { raw in
                guard let ctx = CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4, space: space, bitmapInfo: info) else {
                    throw LivenError("a shuttered frame's picture could not be read")
                }
                ctx.setBlendMode(.copy)
                ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            }
            sums.withUnsafeMutableBufferPointer { s in
                bytes.withUnsafeBufferPointer { b in
                    for i in 0..<length { s[i] &+= UInt32(b[i]) }
                }
            }
        }
        try add(first)
        for k in 1..<count { try autoreleasepool { try add(try next(k)) } }
        let n = UInt32(count), half = n / 2
        bytes.withUnsafeMutableBufferPointer { b in
            sums.withUnsafeBufferPointer { s in
                for i in 0..<length { b[i] = UInt8((s[i] + half) / n) }
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                                  bitmapInfo: CGBitmapInfo(rawValue: info), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        else { throw LivenError("a shuttered frame's average could not be made") }
        return image
    }
}

public extension Drawing {
    /// The times the written picture at `t` is the average of: `t` alone with no shutter, or where the frame's open
    /// time lies inside one quiet span and every sample would show the same picture; else the shutter's samples.
    func exposureTimes(at t: Double) -> [Double] {
        guard let shutter else { return [t] }
        let times = shutter.times(at: t, fps: env.fps)
        return holdsPicture(from: times.first!, to: times.last!) ? [t] : times
    }

    /// The picture written for the frame at `t`, `scale` times its size: with a `shutter`, the premultiplied average
    /// of its samples across the frame's open time (`exposureTimes`), and else `image(at:scale:ground:)`, byte for
    /// byte. Every written picture goes through here; the Stage does not.
    func exposure(at t: Double, scale: Double = 1, ground: Bool = true) throws -> CGImage {
        let times = exposureTimes(at: t)
        if times.count == 1 {
            return scale == 1 && ground ? try image(at: t, panels: []) : try image(at: t, scale: scale, ground: ground)
        }
        if needsBake { try bake(through: times.last!, progress: nil) }
        return try Shutter.average(count: times.count) { try image(at: times[$0], scale: scale, ground: ground) }
    }
}
