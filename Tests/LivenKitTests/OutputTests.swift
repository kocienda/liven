import AVFoundation
import XCTest
@testable import LivenKit

/// The two writers over `Examples/hello.toml`: with no callback they write what they always wrote; with one they
/// report each frame, and a callback that answers stop leaves nothing behind.
final class OutputTests: XCTestCase {
    let package = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-output-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func hello() throws -> Drawing {
        try loadDrawing(scene: package.appendingPathComponent("Examples/hello.toml"))
    }

    func names(in dir: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dir.path).sorted()
    }

    /// The video frames a movie holds, counted by reading every sample.
    func movieFrames(_ url: URL) async throws -> Int {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: nil)
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var count = 0
        while let sample = output.copyNextSampleBuffer() {
            if CMSampleBufferGetNumSamples(sample) > 0 { count += 1 }
        }
        XCTAssertEqual(reader.status, .completed)
        return count
    }

    func testFramesWithNoCallbackAreEveryFrameAsWriteFrameDrawsIt() throws {
        let d = try hello()
        let dir = scratch.appendingPathComponent("frames")
        try writeFrames(d, to: dir)
        let expected = (0..<d.frames).map { String(format: "frame-%04d.png", $0) }
        XCTAssertEqual(try names(in: dir), expected)
        for f in [0, d.frames / 2, d.frames - 1] {
            let one = scratch.appendingPathComponent("one-\(f).png")
            try d.writeFrame(at: Double(f) / d.env.fps, to: one)
            XCTAssertEqual(try Data(contentsOf: dir.appendingPathComponent(expected[f])), try Data(contentsOf: one), "frame \(f)")
        }
    }

    func testFramesReportEachFrameWithARisingCount() throws {
        let d = try hello()
        var seen: [Int] = []
        try writeFrames(d, to: scratch.appendingPathComponent("frames")) { done, total in
            XCTAssertEqual(total, d.frames)
            seen.append(done)
            return true
        }
        XCTAssertEqual(seen, Array(1...d.frames))
    }

    func testFramesStoppedLeaveNothingTheyWrote() throws {
        let d = try hello()
        // Into a folder this call makes: the folder goes too.
        let made = scratch.appendingPathComponent("made")
        var calls = 0
        XCTAssertThrowsError(try writeFrames(d, to: made) { done, _ in calls += 1; return done < 5 }) {
            XCTAssertTrue($0 is CancellationError, "\($0)")
        }
        XCTAssertEqual(calls, 5)
        XCTAssertFalse(FileManager.default.fileExists(atPath: made.path))

        // Into a folder that was there: what was in it before stays, and only that.
        let there = scratch.appendingPathComponent("there")
        try FileManager.default.createDirectory(at: there, withIntermediateDirectories: true)
        try Data("keep".utf8).write(to: there.appendingPathComponent("notes.txt"))
        try Data("old".utf8).write(to: there.appendingPathComponent("frame-0002.png"))
        XCTAssertThrowsError(try writeFrames(d, to: there) { done, _ in done < 5 }) {
            XCTAssertTrue($0 is CancellationError, "\($0)")
        }
        XCTAssertEqual(try names(in: there), ["frame-0002.png", "notes.txt"])
    }

    func testMovieWithNoCallbackHoldsEveryFrame() async throws {
        let d = try hello()
        let url = scratch.appendingPathComponent("hello.mov")
        try writeMovie(d, to: url)
        let frames = try await movieFrames(url)
        XCTAssertEqual(frames, d.frames)
    }

    func testMovieReportsEachFrameAndStoppedLeavesNoFile() throws {
        let d = try hello()
        let url = scratch.appendingPathComponent("stopped.mov")
        var seen: [Int] = []
        XCTAssertThrowsError(try writeMovie(d, to: url) { done, total in
            XCTAssertEqual(total, d.frames)
            seen.append(done)
            return done < 8
        }) {
            XCTAssertTrue($0 is CancellationError, "\($0)")
        }
        XCTAssertEqual(seen, Array(1...8))
        XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
    }

    // MARK: The formats

    /// A small scene that moves, with shapes over part of the frame, on a ground of the given pattern.
    func small(size: [Int] = [320, 240], pattern: String = "none", fps: String = "30", poster: String? = nil) throws -> Drawing {
        let url = scratch.appendingPathComponent("small-\(UUID().uuidString).toml")
        let text = """
        \(poster.map { "poster = \($0)" } ?? "")
        size = [\(size[0]), \(size[1])]
        fps = \(fps)
        end = 0.5

        [style.ground]
        pattern = "\(pattern)"

        [[shape]]
        kind = "rect"
        color = "blue"
        radius = 12
        at = [\(size[0] / 2), \(size[1] / 2)]
        size = [\(size[0] / 2), \(size[1] / 2)]
        fly = { land = 0.2, from = [-60, 0] }

        [[shape]]
        kind = "text"
        text = "Hi"
        color = "white"
        at = [\(size[0] / 2), \(size[1] / 2)]
        size = [\(size[0] / 3), \(size[1] / 3)]
        """
        try Data(text.utf8).write(to: url)
        return try loadDrawing(scene: url)
    }

    /// Every frame of a movie, decoded to BGRA bytes a row at a time with no padding.
    func decoded(_ url: URL) async throws -> [[UInt8]] {
        let asset = AVURLAsset(url: url)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
        reader.add(output)
        XCTAssertTrue(reader.startReading())
        var frames: [[UInt8]] = []
        while let sample = output.copyNextSampleBuffer() {
            guard let buffer = CMSampleBufferGetImageBuffer(sample) else { continue }
            CVPixelBufferLockBaseAddress(buffer, .readOnly)
            defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
            let w = CVPixelBufferGetWidth(buffer), h = CVPixelBufferGetHeight(buffer), stride = CVPixelBufferGetBytesPerRow(buffer)
            let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(buffer)).assumingMemoryBound(to: UInt8.self)
            var bytes = [UInt8](repeating: 0, count: w * h * 4)
            for y in 0..<h { for x in 0..<(w * 4) { bytes[y * w * 4 + x] = base[y * stride + x] } }
            frames.append(bytes)
        }
        XCTAssertEqual(reader.status, .completed)
        return frames
    }

    /// The frame at `f` as the engine draws it, in premultiplied BGRA bytes, over `under` where one is given.
    func drawn(_ d: Drawing, _ f: Int, under: CGColor? = nil) throws -> [UInt8] {
        let w = Int(d.env.width), h = Int(d.env.height)
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        let image = try d.image(at: Double(f) / d.env.fps, panels: [])
        try bytes.withUnsafeMutableBytes { raw in
            let ctx = try XCTUnwrap(CGContext(
                data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))
            if let under {
                ctx.setFillColor(under)
                ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
            }
            if let fade = d.fadeOut { ctx.setAlpha(1 - clamp((Double(f) / d.env.fps - fade.at) / fade.dur)) }
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        }
        return bytes
    }

    /// How far two frames are apart: the mean difference of a channel, of 255, over the color channels and over alpha.
    func distance(_ a: [UInt8], _ b: [UInt8]) -> (color: Double, alpha: Double) {
        var color = 0, alpha = 0
        for i in stride(from: 0, to: min(a.count, b.count), by: 4) {
            for c in 0..<3 { color += abs(Int(a[i + c]) - Int(b[i + c])) }
            alpha += abs(Int(a[i + 3]) - Int(b[i + 3]))
        }
        let pixels = Double(a.count / 4)
        return (Double(color) / (pixels * 3), Double(alpha) / pixels)
    }

    /// The four letters of the codec a movie's video is in.
    func codec(_ url: URL) async throws -> String {
        let tracks = try await AVURLAsset(url: url).loadTracks(withMediaType: .video)
        let descriptions = try await XCTUnwrap(tracks.first).load(.formatDescriptions)
        let description = try XCTUnwrap(descriptions.first)
        let code = CMFormatDescriptionGetMediaSubType(description)
        return String(decoding: (0..<4).map { UInt8((code >> (24 - 8 * UInt32($0))) & 0xff) }, as: UTF8.self)
    }

    /// The alpha of the pixel at `x`, `y` of a decoded frame `width` wide.
    func alpha(_ frame: [UInt8], _ x: Int, _ y: Int, width: Int) -> UInt8 { frame[(y * width + x) * 4 + 3] }

    func testProResIsWhatAMovieIsWhenNoFormatIsSaid() async throws {
        let d = try small()
        let url = scratch.appendingPathComponent("plain.mov")
        try writeMovie(d, to: url)
        let said = scratch.appendingPathComponent("said.mov")
        try writeMovie(d, to: said, format: .prores)
        for movie in [url, said] {
            let name = try await codec(movie)
            XCTAssertEqual(name, "ap4h", "ProRes 4444")
            let frames = try await decoded(movie)
            XCTAssertEqual(frames.count, d.frames)
            for f in [0, 3, d.frames - 1] {
                // Transparent where nothing stands, and the drawn frame elsewhere.
                let far = distance(frames[f], try drawn(d, f))
                XCTAssertLessThan(far.color, 1, "frame \(f)")
                XCTAssertEqual(far.alpha, 0, "frame \(f)")
                XCTAssertEqual(alpha(frames[f], 0, 0, width: 320), 0)
                XCTAssertEqual(alpha(frames[f], 160, 80, width: 320), 255)
            }
        }
    }

    func testH264IsAnMP4OfTheFramesOnTheGroundColor() async throws {
        let d = try small()
        XCTAssertEqual(MovieFormat.h264.fileExtension, "mp4")
        XCTAssertFalse(MovieFormat.h264.hasAlpha)
        let url = scratch.appendingPathComponent("small.mp4")
        try writeMovie(d, to: url, format: .h264)
        let name = try await codec(url)
        XCTAssertEqual(name, "avc1")
        let frames = try await decoded(url)
        XCTAssertEqual(frames.count, d.frames)
        let ground = rgb(d.env.style.ground.color)
        for f in [0, 3, d.frames - 1] {
            // The ground is of pattern `none`, so the frame is transparent round the shapes: there the movie is
            // the ground's color, and the whole is the drawn frame laid over it, within what the encoder loses.
            let far = distance(frames[f], try drawn(d, f, under: ground))
            XCTAssertLessThan(far.color, 3, "frame \(f)")
            XCTAssertEqual(far.alpha, 0, "frame \(f)")
            XCTAssertGreaterThan(distance(frames[f], try drawn(d, f)).color, 10, "frame \(f) is not on black")
        }
        let corner = Array(frames[0][0..<3]).map(Double.init)
        let want = (ground.components ?? []).prefix(3).reversed().map { Double($0) * 255 }
        for (got, wanted) in zip(corner, want) { XCTAssertEqual(got, wanted, accuracy: 4) }
    }

    /// The artwork a movie's metadata carries: its identifier and its picture.
    func artwork(_ url: URL) async throws -> (identifier: String, image: CGImage)? {
        let items = try await AVURLAsset(url: url).load(.metadata)
        for item in items where item.identifier == .quickTimeMetadataArtwork || item.identifier == .iTunesMetadataCoverArt {
            guard let data = try await item.load(.dataValue), let source = CGImageSourceCreateWithData(data as CFData, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
            return (item.identifier!.rawValue, image)
        }
        return nil
    }

    func testAPosterIsTheMovieArtworkAndItsPosterTime() async throws {
        // At 0.2 s the rect has landed; the poster is the frame there, frame 6 at 30 fps.
        let d = try small(poster: "0.2")
        XCTAssertEqual(d.poster, 0.2)
        let mov = scratch.appendingPathComponent("poster.mov")
        try writeMovie(d, to: mov)
        let posterTime = try XCTUnwrap(try MoviePoster.posterTime(in: mov))
        XCTAssertEqual(posterTime, 0.2, accuracy: 0.001)
        let art = try await artwork(mov)
        XCTAssertEqual(art?.identifier, AVMetadataIdentifier.quickTimeMetadataArtwork.rawValue)
        XCTAssertEqual(art?.image.width, 320)
        XCTAssertEqual(art?.image.height, 240)
        // The movie still holds every frame.
        let frames = try await movieFrames(mov)
        XCTAssertEqual(frames, d.frames)

        // An MPEG-4 file has no poster time; it carries the artwork alone.
        let mp4 = scratch.appendingPathComponent("poster.mp4")
        try writeMovie(d, to: mp4, format: .h264)
        let cover = try await artwork(mp4)
        XCTAssertEqual(cover?.identifier, AVMetadataIdentifier.iTunesMetadataCoverArt.rawValue)

        // A movie with no poster carries no artwork and a poster time of 0.
        let plain = scratch.appendingPathComponent("plain.mov")
        try writeMovie(try small(), to: plain)
        let none = try await artwork(plain)
        XCTAssertNil(none)
        XCTAssertEqual(try MoviePoster.posterTime(in: plain), 0)
    }

    func testAPosterOutsideAStretchIsLeftOut() async throws {
        let d = try small(poster: "0.4")
        let url = scratch.appendingPathComponent("stretch.mov")
        try writeMovie(d, to: url, frames: 0..<5)
        let art = try await artwork(url)
        XCTAssertNil(art)
        // Inside the stretch, its time is counted from the stretch's start: frame 12 of 10..<15 is 2 frames in.
        try writeMovie(d, to: url, frames: 10..<15)
        XCTAssertEqual(try XCTUnwrap(try MoviePoster.posterTime(in: url)), 2.0 / 30, accuracy: 0.002)
    }

    func testAPosterNamesAMarkerOrSecondsFromZero() throws {
        let url = scratch.appendingPathComponent("marked.toml")
        try "poster = \"land\"\nsize = [64, 64]\nfps = 30\nend = 1\n\n[beats]\nland = 0.5\n\n[[shape]]\nkind = \"rect\"\nat = [32, 32]\nsize = [10, 10]\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertEqual(try loadDrawing(scene: url).poster, 0.5)
        try "poster = -1\nsize = [64, 64]\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(scene: url))
        try "poster = \"nowhere\"\nsize = [64, 64]\n".write(to: url, atomically: true, encoding: .utf8)
        XCTAssertThrowsError(try loadDrawing(scene: url))
    }

    func testHEVCIsAMovOfTheFramesWithTheirAlpha() async throws {
        let d = try small()
        XCTAssertEqual(MovieFormat.hevc.fileExtension, "mov")
        XCTAssertTrue(MovieFormat.hevc.hasAlpha)
        let url = scratch.appendingPathComponent("small.mov")
        try writeMovie(d, to: url, format: .hevc)
        let name = try await codec(url)
        XCTAssertEqual(name, "hvc1")
        let frames = try await decoded(url)
        XCTAssertEqual(frames.count, d.frames)
        for f in [0, 3, d.frames - 1] {
            let far = distance(frames[f], try drawn(d, f))
            XCTAssertLessThan(far.color, 3, "frame \(f)")
            XCTAssertLessThan(far.alpha, 1, "frame \(f)")
            XCTAssertEqual(alpha(frames[f], 0, 0, width: 320), 0, "clear where nothing stands")
            XCTAssertEqual(alpha(frames[f], 160, 80, width: 320), 255, "solid on the rect")
        }
    }

    func testAFrameWithAnOddSideIsRefusedByH264AndHEVCAndWrittenByProRes() async throws {
        let d = try small(size: [321, 241])
        for format in [MovieFormat.h264, .hevc] {
            let url = scratch.appendingPathComponent("odd.\(format.fileExtension)")
            XCTAssertThrowsError(try writeMovie(d, to: url, format: format)) {
                XCTAssertTrue("\($0)".contains("even sides") && "\($0)".contains("321 × 241"), "\($0)")
            }
            XCTAssertFalse(FileManager.default.fileExists(atPath: url.path))
        }
        let url = scratch.appendingPathComponent("odd.mov")
        try writeMovie(d, to: url)
        let frames = try await decoded(url)
        XCTAssertEqual(frames.first?.count, 321 * 241 * 4)
    }

    func testEachFormatReportsItsFramesAndStoppedLeavesNoFile() throws {
        let d = try small()
        for format in MovieFormat.allCases {
            let url = scratch.appendingPathComponent("stopped.\(format.fileExtension)")
            var seen: [Int] = []
            XCTAssertThrowsError(try writeMovie(d, to: url, format: format) { done, _ in seen.append(done); return done < 4 }) {
                XCTAssertTrue($0 is CancellationError, "\($0)")
            }
            XCTAssertEqual(seen, [1, 2, 3, 4], "\(format)")
            XCTAssertFalse(FileManager.default.fileExists(atPath: url.path), "\(format)")
        }
    }

    // MARK: The clock

    func testTheFractionalRatesTakeTheirRationalTimebaseAndEveryOtherRateAHundredTicksAFrame() {
        let fractional: [(Double, CMTimeScale)] = [(23.976, 24000), (29.97, 30000), (59.94, 60000), (24000.0 / 1001, 24000), (29.975, 30000)]
        for (fps, scale) in fractional {
            XCTAssertEqual(MovieTimebase(fps: fps), MovieTimebase(scale: scale, ticksPerFrame: 1001), "\(fps)")
        }
        for fps in [24.0, 25, 30, 50, 60, 12, 23.9, 29.95] {
            XCTAssertEqual(MovieTimebase(fps: fps), MovieTimebase(scale: CMTimeScale(fps * 100), ticksPerFrame: 100), "\(fps)")
        }
        // At 30 fps frame 7 is where it always was.
        XCTAssertEqual(MovieTimebase(fps: 30).time(ofFrame: 7), CMTime(value: 700, timescale: 3000))
        XCTAssertEqual(MovieTimebase(fps: 29.97).time(ofFrame: 7), CMTime(value: 7007, timescale: 30000))
        // Only a fractional rate tells the writer its timescale; every other movie is written on the writer's own.
        XCTAssertEqual(MovieTimebase(fps: 59.94).fileTimescale, 60000)
        XCTAssertNil(MovieTimebase(fps: 30).fileTimescale)
    }

    func testAMovieAtAFractionalRateRunsAtThatRateExactly() async throws {
        for (fps, scale) in [("23.976", Int32(24000)), ("29.97", 30000), ("59.94", 60000)] { for format in [MovieFormat.prores, .h264] {
            let d = try small(fps: fps)
            let url = scratch.appendingPathComponent("rate-\(fps).\(format.fileExtension)")
            try writeMovie(d, to: url, format: format)
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration)
            XCTAssertEqual(CMTimeCompare(duration, CMTime(value: CMTimeValue(d.frames * 1001), timescale: scale)), 0, "\(fps) \(format): \(duration)")
            let tracks = try await asset.loadTracks(withMediaType: .video)
            let track = try XCTUnwrap(tracks.first)
            let reader = try AVAssetReader(asset: asset)
            // Decoded, so the frames come in the order they are shown and on the movie's own timeline, which an
            // H.264's reordered samples, read raw, are not.
            let output = AVAssetReaderTrackOutput(track: track, outputSettings: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA])
            reader.add(output)
            XCTAssertTrue(reader.startReading())
            var times: [CMTime] = []
            while let sample = output.copyNextSampleBuffer() {
                if CMSampleBufferGetNumSamples(sample) > 0 { times.append(CMSampleBufferGetPresentationTimeStamp(sample)) }
            }
            XCTAssertEqual(times.count, d.frames, "\(fps) \(format)")
            for (f, time) in times.enumerated() {
                XCTAssertEqual(CMTimeCompare(time, CMTime(value: CMTimeValue(f * 1001), timescale: scale)), 0, "\(fps) \(format) frame \(f): \(time)")
            }
        } }
    }
}
