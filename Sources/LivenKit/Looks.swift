import CoreGraphics
import Foundation

// The looks check: two pictures of one thing, a reference and one drawn now, compared by how they look rather than by
// their bytes. A painter may move an edge by a pixel or two, or antialias it differently, and no viewer will notice;
// the check passes that and fails only a difference a viewer would see: a thing moved by several pixels, a changed
// color, a mark that appears or vanishes, a broad shift of tone. It is what a change to the painter is accepted
// against, so a faster painter need not reproduce the old one byte for byte.
//
// The thresholds are all in `LookTolerance.standard`, one place. They were fixed by synthetic pictures (a sub-pixel
// shift and antialiasing pass; a 6 px move, a color change, a missing 4×4 dot and a ground 10 levels off fail), and
// the GPU painter is to recalibrate them against its first pictures beside the Core Graphics ones.

/// How far two pictures may differ and still look the same.
public struct LookTolerance: Equatable, Sendable {
    /// How far, in pixels, a pixel's match may be looked for in the other picture: a window of `2 × radius + 1` pixels
    /// square about the same position. It absorbs antialiasing and sub-pixel placement.
    public var radius: Int
    /// How far, in levels of 255, a channel may lie outside the range the other picture's window holds and still match.
    public var color: Int
    /// The side, in pixels, of the tiles off pixels are counted in.
    public var tile: Int
    /// How many off pixels a tile may hold before it fails: it fails at this many.
    public var count: Int
    /// The side, in pixels, of the tiles a broad shift of tone is measured over.
    public var toneTile: Int
    /// How far, in levels of 255, a tone tile's mean signed difference may run in any channel before it fails. A whole
    /// picture drawn without antialiasing shifts a tile crossed by a thin diagonal line by about 6 levels, which passes;
    /// a ground 10 levels off fails.
    public var tone: Int

    public init(radius: Int, color: Int, tile: Int, count: Int, toneTile: Int, tone: Int) {
        self.radius = radius
        self.color = color
        self.tile = tile
        self.count = count
        self.toneTile = toneTile
        self.tone = tone
    }

    /// The tolerance the looks check runs with.
    public static let standard = LookTolerance(radius: 2, color: 40, tile: 16, count: 6, toneTile: 64, tone: 8)
}

/// A picture as the looks check compares it: 8 bits a channel, RGBA with alpha premultiplied, in sRGB, rows from the
/// top, with no padding. Every picture is put in this one form first, so a PNG read back and a frame just drawn are
/// compared by what they show rather than by how their bytes are laid out.
public struct LookBitmap: Equatable, Sendable {
    public let width: Int
    public let height: Int
    /// `width × height × 4` bytes, RGBA, premultiplied.
    public let bytes: [UInt8]

    public init(width: Int, height: Int, bytes: [UInt8]) {
        precondition(bytes.count == width * height * 4, "a \(width) × \(height) bitmap holds \(width * height * 4) bytes")
        self.width = width
        self.height = height
        self.bytes = bytes
    }

    /// The image drawn into an 8-bit premultiplied sRGB context of its own size, the format `makeCanvas` draws in, so
    /// this is the identity on a frame the engine drew.
    public init(_ image: CGImage) throws {
        let w = image.width, h = image.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
            guard let ctx = CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            ctx.interpolationQuality = .none
            ctx.setBlendMode(.copy)
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        guard drawn else { throw LivenError("could not read a \(w) × \(h) picture") }
        self.init(width: w, height: h, bytes: bytes)
    }

    /// The bitmap as an image.
    public var image: CGImage {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue), provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

/// How a picture drawn now compares with its reference.
public enum LookResult: Equatable, Sendable {
    /// The same bytes.
    case identical
    /// Different bytes that look the same: `off` pixels differ, but no tile fails.
    case within(off: Int)
    /// A difference a viewer would see: `off` pixels differ, `tiles` tiles fail, and `box`, in pixels from the top
    /// left, holds every failing tile.
    case visible(off: Int, tiles: Int, box: CGRect)
    /// The two pictures are not the same size, so they were not compared.
    case sized(reference: (width: Int, height: Int), now: (width: Int, height: Int))

    /// Whether the picture drawn now passes.
    public var passes: Bool {
        switch self {
        case .identical, .within: true
        case .visible, .sized: false
        }
    }

    public static func == (a: LookResult, b: LookResult) -> Bool {
        switch (a, b) {
        case (.identical, .identical): true
        case let (.within(x), .within(y)): x == y
        case let (.visible(o1, t1, b1), .visible(o2, t2, b2)): o1 == o2 && t1 == t2 && b1 == b2
        case let (.sized(r1, n1), .sized(r2, n2)): r1 == r2 && n1 == n2
        default: false
        }
    }
}

/// The comparison of two pictures by how they look.
public enum LookComparison {
    /// What one comparison found: each position that is off, and the tiles that fail.
    struct Analysis {
        var off: [Bool]
        var offCount: Int
        /// Failing tiles, in pixels from the top left: those failing by count and those failing by tone.
        var failing: [CGRect]
    }

    /// Compares `now` with `reference`.
    ///
    /// A pixel of either picture is matched when it is within `color` of the other picture's pixel at its position, or
    /// else when every channel of it lies within the range the other picture holds in that channel across the window of
    /// `radius` pixels about its position, widened by `color` either way. The window's range rather than any one pixel
    /// in it is matched against because an antialiased edge pixel is a blend of the colors either side of the edge,
    /// which the other picture holds near it though perhaps not as any one pixel. A position is off when its pixel in
    /// either picture is unmatched, so a mark that vanishes is caught as surely as one that appears.
    ///
    /// A `tile`-square tile fails when it holds `count` off positions or more; a `toneTile`-square tile fails when the
    /// mean signed difference over it in any channel runs past `tone`. The picture fails when any tile does.
    public static func compare(_ reference: LookBitmap, _ now: LookBitmap, tolerance: LookTolerance = .standard) -> LookResult {
        guard reference.width == now.width, reference.height == now.height else {
            return .sized(reference: (reference.width, reference.height), now: (now.width, now.height))
        }
        if reference.bytes == now.bytes { return .identical }
        let analysis = analyze(reference, now, tolerance: tolerance)
        guard !analysis.failing.isEmpty else { return .within(off: analysis.offCount) }
        let box = analysis.failing.dropFirst().reduce(analysis.failing[0]) { $0.union($1) }
        return .visible(off: analysis.offCount, tiles: analysis.failing.count, box: box)
    }

    /// A picture to judge a comparison by at a glance, the reference's size: the reference at 30% opacity over white,
    /// every off pixel in opaque red and every failing tile outlined in red, 2 px wide.
    public static func diffPicture(_ reference: LookBitmap, _ now: LookBitmap, tolerance: LookTolerance = .standard) -> LookBitmap {
        let w = reference.width, h = reference.height
        var out = [UInt8](repeating: 255, count: w * h * 4)
        reference.bytes.withUnsafeBufferPointer { a in
            for i in 0 ..< w * h {
                let p = i * 4
                let alpha = Double(a[p + 3]) * 0.3
                for c in 0 ..< 3 {
                    out[p + c] = UInt8((Double(a[p + c]) * 0.3 + 255 * (1 - alpha / 255)).rounded().clamped(0, 255))
                }
                out[p + 3] = 255
            }
        }
        guard reference.width == now.width, reference.height == now.height, reference.bytes != now.bytes else {
            return LookBitmap(width: w, height: h, bytes: out)
        }
        let analysis = analyze(reference, now, tolerance: tolerance)
        func red(_ x: Int, _ y: Int) {
            let p = (y * w + x) * 4
            out[p] = 255; out[p + 1] = 0; out[p + 2] = 0; out[p + 3] = 255
        }
        for i in 0 ..< w * h where analysis.off[i] { red(i % w, i / w) }
        for tile in analysis.failing {
            let x0 = Int(tile.minX), y0 = Int(tile.minY), x1 = Int(tile.maxX), y1 = Int(tile.maxY)
            for y in y0 ..< y1 {
                for x in x0 ..< x1 where x < x0 + 2 || x >= x1 - 2 || y < y0 + 2 || y >= y1 - 2 { red(x, y) }
            }
        }
        return LookBitmap(width: w, height: h, bytes: out)
    }

    /// The off positions and failing tiles of two pictures of one size.
    static func analyze(_ reference: LookBitmap, _ now: LookBitmap, tolerance t: LookTolerance) -> Analysis {
        let w = reference.width, h = reference.height
        var off = [Bool](repeating: false, count: w * h)
        var offCount = 0
        let tilesAcross = (w + t.tile - 1) / t.tile, tilesDown = (h + t.tile - 1) / t.tile
        var tileOff = [Int](repeating: 0, count: tilesAcross * tilesDown)
        let toneAcross = (w + t.toneTile - 1) / t.toneTile, toneDown = (h + t.toneTile - 1) / t.toneTile
        var toneSum = [Int](repeating: 0, count: toneAcross * toneDown * 4)

        reference.bytes.withUnsafeBufferPointer { a in
            now.bytes.withUnsafeBufferPointer { b in
                /// Whether each channel of `p`'s pixel in `mine` lies within the range `theirs` holds about it, widened.
                func matched(_ mine: UnsafeBufferPointer<UInt8>, _ theirs: UnsafeBufferPointer<UInt8>, _ x: Int, _ y: Int) -> Bool {
                    var low: (Int, Int, Int, Int) = (255, 255, 255, 255)
                    var high: (Int, Int, Int, Int) = (0, 0, 0, 0)
                    for yy in max(0, y - t.radius) ... min(h - 1, y + t.radius) {
                        for xx in max(0, x - t.radius) ... min(w - 1, x + t.radius) {
                            let q = (yy * w + xx) * 4
                            let r = Int(theirs[q]), g = Int(theirs[q + 1]), bl = Int(theirs[q + 2]), al = Int(theirs[q + 3])
                            low = (min(low.0, r), min(low.1, g), min(low.2, bl), min(low.3, al))
                            high = (max(high.0, r), max(high.1, g), max(high.2, bl), max(high.3, al))
                        }
                    }
                    let p = (y * w + x) * 4
                    let m = (Int(mine[p]), Int(mine[p + 1]), Int(mine[p + 2]), Int(mine[p + 3]))
                    return m.0 >= low.0 - t.color && m.0 <= high.0 + t.color
                        && m.1 >= low.1 - t.color && m.1 <= high.1 + t.color
                        && m.2 >= low.2 - t.color && m.2 <= high.2 + t.color
                        && m.3 >= low.3 - t.color && m.3 <= high.3 + t.color
                }

                for y in 0 ..< h {
                    let toneRow = (y / t.toneTile) * toneAcross
                    for x in 0 ..< w {
                        let i = y * w + x, p = i * 4
                        let dr = Int(a[p]) - Int(b[p]), dg = Int(a[p + 1]) - Int(b[p + 1])
                        let db = Int(a[p + 2]) - Int(b[p + 2]), da = Int(a[p + 3]) - Int(b[p + 3])
                        if dr == 0 && dg == 0 && db == 0 && da == 0 { continue }
                        let s = (toneRow + x / t.toneTile) * 4
                        toneSum[s] += dr; toneSum[s + 1] += dg; toneSum[s + 2] += db; toneSum[s + 3] += da
                        if max(abs(dr), abs(dg), abs(db), abs(da)) <= t.color { continue }
                        if matched(a, b, x, y) && matched(b, a, x, y) { continue }
                        off[i] = true
                        offCount += 1
                        tileOff[(y / t.tile) * tilesAcross + x / t.tile] += 1
                    }
                }
            }
        }

        var failing: [CGRect] = []
        for ty in 0 ..< tilesDown {
            for tx in 0 ..< tilesAcross where tileOff[ty * tilesAcross + tx] >= t.count {
                failing.append(tileRect(tx, ty, t.tile, w, h))
            }
        }
        for ty in 0 ..< toneDown {
            for tx in 0 ..< toneAcross {
                let rect = tileRect(tx, ty, t.toneTile, w, h)
                let pixels = Int(rect.width * rect.height)
                let s = (ty * toneAcross + tx) * 4
                if (0 ..< 4).contains(where: { abs(toneSum[s + $0]) > t.tone * pixels }) { failing.append(rect) }
            }
        }
        return Analysis(off: off, offCount: offCount, failing: failing)
    }

    /// The tile at column `tx` and row `ty` of `side`-square tiles, cut short at the picture's right and bottom edges.
    static func tileRect(_ tx: Int, _ ty: Int, _ side: Int, _ w: Int, _ h: Int) -> CGRect {
        let x = tx * side, y = ty * side
        return CGRect(x: x, y: y, width: min(side, w - x), height: min(side, h - y))
    }
}

private extension Double {
    func clamped(_ low: Double, _ high: Double) -> Double { Swift.min(Swift.max(self, low), high) }
}
