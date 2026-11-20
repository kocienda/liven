import AVFoundation
import AppKit

/// Every frame of a drawing as `frame-0000.png` onward in `dir`, for a composer to lay over a movie.
public func writeFrames(_ drawing: Drawing, to dir: URL) throws {
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    for f in 0..<drawing.frames {
        try autoreleasepool {
            try drawing.writeFrame(at: Double(f) / drawing.env.fps, to: dir.appendingPathComponent(String(format: "frame-%04d.png", f)))
        }
    }
}

/// A drawing as one ProRes 4444 movie with alpha, for Final Cut. A fade the composer would have applied
/// (`fadeOut`) is drawn into the frames here, so the movie stands on its own.
public func writeMovie(_ drawing: Drawing, to url: URL) throws {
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
    }
    input.markAsFinished()
    writer.endSession(atSourceTime: CMTime(value: CMTimeValue(drawing.frames * 100), timescale: scale))
    let done = DispatchSemaphore(value: 0)
    writer.finishWriting { done.signal() }
    done.wait()
    guard writer.status == .completed else { throw LivenError("cannot finish \(url.path): \(writer.error?.localizedDescription ?? "unknown")") }
}
