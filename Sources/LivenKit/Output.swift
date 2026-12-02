import AVFoundation
import AppKit
import VideoToolbox

/// Called by a writer after each frame with the frames written so far and the total; answering `false` stops it.
public typealias WriteProgress = (_ done: Int, _ total: Int) -> Bool

/// Every frame of a drawing as `frame-0000.png` onward in `dir`, for a composer to lay over a movie.
///
/// `frames`, when given, is a stretch of the drawing's frame numbers to write in its place: each is drawn at the
/// drawing's own time for it, `f / fps`, and the files are numbered from `frame-0000.png` in the stretch's order,
/// so a stretch's files are, byte for byte, the same frames of the whole drawing. It is clamped to the drawing.
///
/// `progress`, when given, is called once per frame, after the frame is written. When it answers `false` the writer
/// stops, removes the frames it wrote (a file that was in `dir` before the call is left alone, and `dir` itself goes
/// if this call made it), and throws `CancellationError`. With no `progress` it writes every frame.
public func writeFrames(_ drawing: Drawing, to dir: URL, frames: Range<Int>? = nil, progress: WriteProgress? = nil) throws {
    let fm = FileManager.default
    let madeDir = !fm.fileExists(atPath: dir.path)
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let stretch = drawing.stretch(frames)
    let total = stretch.count
    var written: [URL] = []
    for (n, f) in stretch.enumerated() {
        let url = dir.appendingPathComponent(String(format: "frame-%04d.png", n))
        let fresh = !fm.fileExists(atPath: url.path)
        try autoreleasepool {
            try drawing.writeFrame(at: Double(f) / drawing.env.fps, to: url)
        }
        if fresh { written.append(url) }
        if let progress, !progress(n + 1, total) {
            if madeDir {
                try? fm.removeItem(at: dir)
            } else {
                for url in written { try? fm.removeItem(at: url) }
            }
            throw CancellationError()
        }
    }
}

/// What a movie is written as.
public enum MovieFormat: String, CaseIterable, Sendable {
    /// ProRes 4444 with alpha in a `.mov`, for Final Cut. What `writeMovie` writes when it is not told.
    case prores
    /// H.264 in an `.mp4`, which plays everywhere and has no alpha.
    case h264
    /// HEVC with alpha in a `.mov`, the small transparent movie Keynote and Safari play.
    case hevc

    /// The file's extension, with no dot.
    public var fileExtension: String { self == .h264 ? "mp4" : "mov" }

    /// Whether a frame keeps its transparency.
    public var hasAlpha: Bool { self != .h264 }

    /// The format's name as a person reads it in a menu.
    public var title: String {
        switch self {
        case .prores: return "ProRes 4444 with alpha"
        case .h264: return "H.264"
        case .hevc: return "HEVC with alpha"
        }
    }

    var fileType: AVFileType { self == .h264 ? .mp4 : .mov }

    /// The writer's codec and what it is told beside the size and the color tags. Neither new format has a control
    /// for its quality: these are the one quality each is written at.
    var codec: [String: Any] {
        switch self {
        case .prores:
            return [AVVideoCodecKey: AVVideoCodecType.proRes4444]
        case .h264:
            return [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoCompressionPropertiesKey: [
                    AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                    AVVideoQualityKey: MovieFormat.quality,
                ] as [String: Any],
            ]
        case .hevc:
            return [
                AVVideoCodecKey: AVVideoCodecType.hevcWithAlpha,
                AVVideoCompressionPropertiesKey: [
                    AVVideoQualityKey: MovieFormat.quality,
                    kVTCompressionPropertyKey_TargetQualityForAlpha as String: MovieFormat.quality,
                ] as [String: Any],
            ]
        }
    }

    /// The quality H.264 and HEVC are written at, from 0 to 1.
    static let quality = 0.85
}

/// The clock a movie's frames are stamped on. NTSC's three fractional rates, 24000/1001, 30000/1001 and
/// 60000/1001, are written on their own rational timebase, so a movie at 29.97 runs at exactly 30000/1001 frames a
/// second; any rate within 0.01 of one of them is taken to mean it. Every other rate is written on a scale of a
/// hundred ticks a frame, as movies always were here, so a movie at 30 fps is stamped exactly as before.
public struct MovieTimebase: Equatable, Sendable {
    /// Ticks in a second.
    public let scale: CMTimeScale
    /// Ticks in a frame.
    public let ticksPerFrame: CMTimeValue

    public init(scale: CMTimeScale, ticksPerFrame: CMTimeValue) {
        self.scale = scale
        self.ticksPerFrame = ticksPerFrame
    }

    /// The timebase a movie at `fps` frames a second is written on.
    public init(fps: Double) {
        for whole in [24000, 30000, 60000] where abs(fps - Double(whole) / 1001) < 0.01 {
            scale = CMTimeScale(whole)
            ticksPerFrame = 1001
            return
        }
        scale = CMTimeScale(fps * 100)
        ticksPerFrame = 100
    }

    /// When frame `f` is shown.
    public func time(ofFrame f: Int) -> CMTime {
        CMTime(value: CMTimeValue(f) * ticksPerFrame, timescale: scale)
    }

    /// When frame `f` is shown, in seconds.
    public func seconds(ofFrame f: Int) -> Double {
        Double(CMTimeValue(f) * ticksPerFrame) / Double(scale)
    }

    /// The timescale the movie and its track are told to keep, where the writer's own would round the stamps: a
    /// fractional rate's, since the writer's default of 600 ticks a second holds no multiple of 1001. Every other
    /// rate leaves the writer to its default, as it always has.
    public var fileTimescale: CMTimeScale? { ticksPerFrame == 1001 ? scale : nil }
}

/// A drawing as one movie: ProRes 4444 with alpha for Final Cut unless `format` says otherwise. A fade the
/// composer would have applied (`fadeOut`) is drawn into the frames here, so the movie stands on its own.
///
/// H.264 has no alpha, so its frames are drawn on the style's ground color wherever they would be transparent:
/// under a ground of pattern `none`, and behind a `fadeOut`, which ends on that color. H.264 and HEVC both take
/// pixels two at a time, and HEVC writes a frame with an odd side one pixel short without saying so, so either
/// refuses such a frame. Both are encoded by whatever the Mac has, and are not promised to be the same bytes twice.
///
/// `progress`, when given, is called once per frame, after the frame is appended. When it answers `false` the
/// writer is canceled rather than finished, the movie file is removed, and `CancellationError` is thrown. With no
/// `progress` it writes the whole movie.
///
/// `frames`, when given, is a stretch of the drawing's frame numbers to write in its place, as `writeFrames` takes
/// one: each frame is drawn at the drawing's own time for it, `f / fps`, and stamped in the movie from zero, so the
/// movie is that stretch alone, starting at its first frame.
public func writeMovie(_ drawing: Drawing, to url: URL, format: MovieFormat = .prores, frames: Range<Int>? = nil, progress: WriteProgress? = nil) throws {
    let env = drawing.env
    let stretch = drawing.stretch(frames)
    try writeMovie(width: Int(env.width), height: Int(env.height), fps: env.fps, ground: env.style.ground.color, frames: stretch.count, to: url, format: format, progress: progress) { n in
        let t = Double(stretch.lowerBound + n) / env.fps
        let image = try drawing.image(at: t, panels: [])
        guard let fade = drawing.fadeOut else { return (image, 1) }
        return (image, 1 - clamp((t - fade.at) / fade.dur))
    }
}

/// One frame a movie is written from: its picture, and the opacity it is laid down at over the movie's ground.
public typealias MovieFrame = (image: CGImage, alpha: Double)

/// A movie of `frames` frames at `fps`, each the picture `frame(n)` answers for its place `n` from zero, the one
/// encoding path every movie is written by. `ground`, a hex color, is laid under each frame where the format has no
/// alpha. `sound`, where given, is written beside the picture as AAC, fed as the picture is so the writer can lay the
/// two together. Refusals, progress and cancellation are `writeMovie(_:to:format:frames:progress:)`'s.
public func writeMovie(width: Int, height: Int, fps: Double, ground: String, frames count: Int, to url: URL, format: MovieFormat = .prores, progress: WriteProgress? = nil, sound: MovieSound? = nil, frame: (Int) throws -> MovieFrame) throws {
    if format != .prores, width % 2 != 0 || height % 2 != 0 {
        throw LivenError("\(format == .h264 ? "an H.264" : "an HEVC") movie needs a frame with even sides, and this one is \(width) × \(height): change the scene's `size`, or write ProRes")
    }
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: format.fileType)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: format.codec.merging([
        AVVideoWidthKey: width,
        AVVideoHeightKey: height,
        AVVideoColorPropertiesKey: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
    ]) { _, new in new })
    input.expectsMediaDataInRealTime = false
    let timebase = MovieTimebase(fps: fps)
    if let kept = timebase.fileTimescale {
        writer.movieTimeScale = kept
        input.mediaTimeScale = kept
    }
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
    ])
    writer.add(input)
    var audio: AVAssetWriterInput?
    if let sound, sound.frames > 0 {
        let a = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: MovieSound.rate,
            AVNumberOfChannelsKey: MovieSound.channels,
            AVEncoderBitRateKey: 192_000,
        ])
        a.expectsMediaDataInRealTime = false
        writer.add(a)
        audio = a
    }
    // The sound's frames appended so far. Sound is fed up to a time only while its input will take it, so neither
    // input waits on the other: the writer says when it wants more of each.
    var fed = 0
    // Whether the sound's input still takes samples. It is closed the moment its last sample is appended, never left
    // open until the picture ends: the writer lays the two tracks together in time, the AAC encoder holds its last
    // packets until its input is closed, and so a sound fed whole but left open is one the writer waits on for good,
    // and the picture's input with it.
    var soundOpen = audio != nil
    // When the writer last took something, picture or sound. A wait that sees nothing taken for `MovieWriting.stall`
    // seconds gives up with what it was waiting on, rather than waiting for good.
    var took = Date()
    func feed(until t: Double) throws {
        guard let sound, let audio, soundOpen else { return }
        while fed < sound.frames, Double(fed) / Double(MovieSound.rate) < t, audio.isReadyForMoreMediaData {
            let n = min(MovieSound.rate / 10, sound.frames - fed)
            guard audio.append(try sound.sampleBuffer(from: fed, count: n)) else {
                throw LivenError("cannot write the sound of \(url.path): \(writer.error?.localizedDescription ?? "unknown")")
            }
            fed += n
            took = Date()
        }
        if fed >= sound.frames {
            audio.markAsFinished()
            soundOpen = false
        }
    }
    // One turn of a wait on the writer: refused once it has stopped writing, since a writer that has failed is never
    // ready again, and once it has taken nothing for `MovieWriting.stall` seconds.
    func wait(on what: String, frame n: Int) throws {
        guard writer.status == .writing else {
            throw LivenError("cannot write \(url.path): the writer stopped (\(writer.error?.localizedDescription ?? "status \(writer.status.rawValue)"))")
        }
        guard Date().timeIntervalSince(took) < MovieWriting.stall else {
            let heard = sound.map { ", \(fed) of its \($0.frames) sound frames fed" } ?? ""
            throw LivenError("cannot write \(url.path): the writer took nothing for \(Int(MovieWriting.stall)) seconds while waiting on \(what), at frame \(n) of \(count)\(heard)")
        }
        Thread.sleep(forTimeInterval: 0.005)
    }
    guard writer.startWriting() else { throw LivenError("cannot write \(url.path): \(writer.error?.localizedDescription ?? "unknown")") }
    writer.startSession(atSourceTime: .zero)
    // A movie that does not finish leaves nothing behind: whatever throws from here on cancels the writer, unless it is
    // already finishing, and removes the file it began.
    var finishing = false, finished = false
    defer {
        if !finished {
            if !finishing, writer.status == .writing { writer.cancelWriting() }
            try? FileManager.default.removeItem(at: url)
        }
    }
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let under = format.hasAlpha ? nil : rgb(ground)
    for n in 0..<count {
        try autoreleasepool {
            let (image, alpha) = try frame(n)
            guard let pool = adaptor.pixelBufferPool else { throw LivenError("no pixel buffers to write \(url.path)") }
            var made: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
            guard let buffer = made else { throw LivenError("no pixel buffer for frame \(n)") }
            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            guard let ctx = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else {
                throw LivenError("no context for frame \(n)")
            }
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            if let under {
                ctx.setFillColor(under)
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
            if alpha != 1 { ctx.setAlpha(alpha) }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            // The time a frame takes to draw is the drawing's, never the writer's.
            took = Date()
            try feed(until: timebase.seconds(ofFrame: n + 1))
            while !input.isReadyForMoreMediaData {
                try feed(until: .infinity)
                try wait(on: "the picture", frame: n)
            }
            guard adaptor.append(buffer, withPresentationTime: timebase.time(ofFrame: n)) else {
                throw LivenError("cannot write frame \(n): \(writer.error?.localizedDescription ?? "unknown")")
            }
            took = Date()
        }
        if let progress, !progress(n + 1, count) {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: url)
            throw CancellationError()
        }
    }
    input.markAsFinished()
    // A sound longer than the picture is fed to its end, which closes its input.
    while soundOpen {
        try feed(until: .infinity)
        if soundOpen { try wait(on: "the sound", frame: count) }
    }
    writer.endSession(atSourceTime: timebase.time(ofFrame: count))
    let done = DispatchSemaphore(value: 0)
    finishing = true
    writer.finishWriting { done.signal() }
    guard done.wait(timeout: .now() + MovieWriting.finish) == .success else {
        throw LivenError("cannot finish \(url.path): the writer did not finish within \(Int(MovieWriting.finish)) seconds")
    }
    guard writer.status == .completed else { throw LivenError("cannot finish \(url.path): \(writer.error?.localizedDescription ?? "unknown")") }
    finished = true
}

/// How long `writeMovie` waits on the writer before giving up with a reason: no wait on AVFoundation is unbounded, so a
/// writer that wedges fails the export, and the test that wrote it, instead of holding the process forever.
enum MovieWriting {
    /// The longest the writer may take no picture and no sound while a frame or the sound waits on it.
    static let stall: TimeInterval = 60
    /// The longest the writer may take to finish once every frame and sample is in.
    static let finish: TimeInterval = 300
}
