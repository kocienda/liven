import AVFoundation
import AppKit

/// Called by a writer after each frame with the frames written so far and the total; answering `false` stops it.
public typealias WriteProgress = (_ done: Int, _ total: Int) -> Bool

/// Every frame of a drawing as `frame-0000.png` onward in `dir`, for a composer to lay over a movie.
///
/// `progress`, when given, is called once per frame, after the frame is written. When it answers `false` the writer
/// stops, removes the frames it wrote (a file that was in `dir` before the call is left alone, and `dir` itself goes
/// if this call made it), and throws `CancellationError`. With no `progress` it writes every frame.
public func writeFrames(_ drawing: Drawing, to dir: URL, progress: WriteProgress? = nil) throws {
    let fm = FileManager.default
    let madeDir = !fm.fileExists(atPath: dir.path)
    try fm.createDirectory(at: dir, withIntermediateDirectories: true)
    let total = drawing.frames
    var written: [URL] = []
    for f in 0..<total {
        let url = dir.appendingPathComponent(String(format: "frame-%04d.png", f))
        let fresh = !fm.fileExists(atPath: url.path)
        try autoreleasepool {
            try drawing.writeFrame(at: Double(f) / drawing.env.fps, to: url)
        }
        if fresh { written.append(url) }
        if let progress, !progress(f + 1, total) {
            if madeDir {
                try? fm.removeItem(at: dir)
            } else {
                for url in written { try? fm.removeItem(at: url) }
            }
            throw CancellationError()
        }
    }
}

/// A drawing as one ProRes 4444 movie with alpha, for Final Cut. A fade the composer would have applied
/// (`fadeOut`) is drawn into the frames here, so the movie stands on its own.
///
/// `progress`, when given, is called once per frame, after the frame is appended. When it answers `false` the
/// writer is cancelled rather than finished, the movie file is removed, and `CancellationError` is thrown. With no
/// `progress` it writes the whole movie.
public func writeMovie(_ drawing: Drawing, to url: URL, progress: WriteProgress? = nil) throws {
    let env = drawing.env
    let width = Int(env.width), height = Int(env.height)
    try? FileManager.default.removeItem(at: url)
    let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
    let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
        AVVideoCodecKey: AVVideoCodecType.proRes4444,
        AVVideoWidthKey: width,
        AVVideoHeightKey: height,
        AVVideoColorPropertiesKey: [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
        ],
    ])
    input.expectsMediaDataInRealTime = false
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
        kCVPixelBufferWidthKey as String: width,
        kCVPixelBufferHeightKey as String: height,
    ])
    writer.add(input)
    guard writer.startWriting() else { throw LivenError("cannot write \(url.path): \(writer.error?.localizedDescription ?? "unknown")") }
    writer.startSession(atSourceTime: .zero)
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let scale = CMTimeScale(env.fps * 100)
    for f in 0..<drawing.frames {
        try autoreleasepool {
            let t = Double(f) / env.fps
            let image = try drawing.image(at: t, panels: [])
            guard let pool = adaptor.pixelBufferPool else { throw LivenError("no pixel buffers to write \(url.path)") }
            var made: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &made)
            guard let buffer = made else { throw LivenError("no pixel buffer for frame \(f)") }
            CVPixelBufferLockBaseAddress(buffer, [])
            defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
            guard let ctx = CGContext(
                data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: CVPixelBufferGetBytesPerRow(buffer), space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else {
                throw LivenError("no context for frame \(f)")
            }
            ctx.clear(CGRect(x: 0, y: 0, width: width, height: height))
            if let fade = drawing.fadeOut { ctx.setAlpha(1 - clamp((t - fade.at) / fade.dur)) }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.005) }
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(f * 100), timescale: scale)) else {
                throw LivenError("cannot write frame \(f): \(writer.error?.localizedDescription ?? "unknown")")
            }
        }
        if let progress, !progress(f + 1, drawing.frames) {
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: url)
            throw CancellationError()
        }
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: CMTime(value: CMTimeValue(drawing.frames * 100), timescale: scale))
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else { throw LivenError("cannot finish \(url.path): \(writer.error?.localizedDescription ?? "unknown")") }
}
