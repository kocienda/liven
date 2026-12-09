// The recorder: a subject's pictures taken with ScreenCaptureKit, the agent's alone.
//
// One stream, filtered to the subject's whole application by default, so its menus, popovers and sheets, each a window
// of its own, are in the picture, or to its one window where the shoot says the subject draws everything there. Either
// way the picture is the subject's main window's frame, found by the window number `window.get` gave, and its buffer is
// sized from that frame so the window is never scaled; a window drawn smaller than its buffer, as one with its shadow
// is, has its buffer grown to match once its first frame says so. It asks for 60 frames a second and keeps each
// complete frame with its own time; choosing the frames of a movie is the reader's job (`RecordedMovie` in LivenKit). A
// stream the system stops is started again on the window as it then stands, and each stop is kept in the recording,
// except a stop a person asked for from the menu bar's recording control, which ends the recording for good and fails
// the shoot it was filming. The subject is found by its process where the shoot knows it, so another instance of the
// same app, the one a person is using, is never what is filmed. The cursor is left out unless asked for.
//
// Frames are written as PNG by several encoders at once; a frame that arrives while every encoder is busy is dropped and
// counted, never queued without bound.

import AppKit
import CoreMedia
import Foundation
import ImageIO
import ScreenCaptureKit
import UniformTypeIdentifiers

/// What the recorder is asked to film.
public struct RecorderSettings {
    /// What the stream's filter takes in.
    public enum Filter: String, CaseIterable {
        /// Every window of the subject's application, inside its main window's frame: the default ([B05]).
        case application
        /// The main window alone, for a subject that draws everything in one window.
        case window
    }

    /// The subject's application.
    public var bundleID: String
    /// The subject's process, where it is known: its windows are the ones filmed, whatever other instance of the app
    /// is running. Nil films the windows of `bundleID`.
    public var pid: Int32?
    /// The subject's window numbers, main first, as `window.get` gives them; empty takes its largest window.
    public var windows: [Int]
    public var filter: Filter
    /// Frames a second asked of the stream.
    public var rate: Int
    public var cursor: Bool
    /// Whether a lone window's shadow is in the picture; an application's picture is cropped to the window's frame.
    public var shadow: Bool

    public static let defaultRate = 60

    public init(bundleID: String, pid: Int32? = nil, windows: [Int] = [], filter: Filter = .application, rate: Int = defaultRate, cursor: Bool = false, shadow: Bool = false) {
        self.bundleID = bundleID
        self.pid = pid
        self.windows = windows
        self.filter = filter
        self.rate = rate
        self.cursor = cursor
        self.shadow = shadow
    }
}

/// How large a stream's buffer is, in pixels.
public enum RecorderSizing {
    /// The buffer for a picture `points` across at `scale` pixels a point, grown by a frame's `contentScale` where the
    /// system drew the content smaller than the buffer, and rounded up to even sides, which H.264 and HEVC need.
    public static func pixels(points: CGSize, scale: Double, contentScale: Double = 1) -> (width: Int, height: Int) {
        let grow = contentScale > 0 && contentScale < 1 ? 1 / contentScale : 1
        func side(_ p: CGFloat) -> Int {
            let n = Int((Double(p) * scale * grow - 0.001).rounded(.up))
            return max(2, n + n % 2)
        }
        return (side(points.width), side(points.height))
    }

    /// Whether a frame drawn at `contentScale` is scaled enough to start the stream again with a larger buffer: a
    /// difference under a pixel in a thousand is the system's rounding, not a scale.
    public static func needsGrowing(contentScale: Double) -> Bool {
        contentScale > 0 && contentScale < 0.999
    }

    /// The window's frame inside a picture `width` × `height` pixels with `window` pixels across, in captured pixels.
    /// A picture no larger than the window is the window. One larger holds the window with its shadow, which is not
    /// even, deeper below than above, so where the window stands is read from the picture: its top row and left
    /// column are the first whose pixels are opaque for at least half the window's width or height, since a shadow is
    /// never opaque and a window's rounded corners take only a few pixels. Nil where no such row or column is found.
    /// `alpha(x, y)` is the pixel's alpha, 0 to 255.
    public static func window(in width: Int, _ height: Int, window: (width: Int, height: Int),
                              alpha: (Int, Int) -> UInt8) -> Rect? {
        let (w, h) = (min(window.width, width), min(window.height, height))
        guard w > 0, h > 0 else { return nil }
        if width - w <= 1, height - h <= 1 { return Rect(x: 0, y: 0, w: Double(w), h: Double(h)) }
        var rows = [Int](repeating: 0, count: height), columns = [Int](repeating: 0, count: width)
        for y in 0..<height {
            for x in 0..<width where alpha(x, y) == 255 {
                rows[y] += 1
                columns[x] += 1
            }
        }
        guard let top = rows.firstIndex(where: { $0 * 2 >= w }),
              let left = columns.firstIndex(where: { $0 * 2 >= h }) else { return nil }
        return Rect(x: Double(min(left, width - w)), y: Double(min(top, height - h)), w: Double(w), h: Double(h))
    }

    /// The window's frame inside the picture in `pixels`, a 32-bit BGRA buffer, as `window(in:_:window:alpha:)` reads it.
    static func window(in pixels: CVPixelBuffer, window: (width: Int, height: Int)) -> Rect? {
        CVPixelBufferLockBaseAddress(pixels, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixels, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixels)?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let row = CVPixelBufferGetBytesPerRow(pixels)
        return Self.window(in: CVPixelBufferGetWidth(pixels), CVPixelBufferGetHeight(pixels), window: window) { x, y in
            base[y * row + x * 4 + 3]
        }
    }
}

/// Which of a recording's frames are kept: only those of the stream in place, and none from a frame's request to grow
/// the buffer until the grown stream is in place, so every kept picture is one size and the recording's content is
/// read from the stream its pictures come from. Frames still queued from a stream being replaced arrive after it is
/// stopped and before the next is in place; they are dropped here rather than kept at the old size.
struct RecorderGate<Stream: Hashable> {
    enum Verdict: Equatable {
        /// Keep the frame as a picture.
        case keep
        /// Not from the stream in place, or arriving while the buffer is being grown.
        case drop
        /// The frame asks for a larger buffer; it is not kept, and nothing is until the grown stream is in place.
        case grow(Double)
    }

    /// The stream whose frames are kept, nil while none is in place.
    private(set) var current: Stream?
    /// A frame asked for a larger buffer and the grown stream is not yet in place.
    private(set) var growing = false
    private(set) var grownOnce = false
    /// The content rectangle and scale of the first frame kept from the stream in place.
    private(set) var content: Rect?
    private(set) var contentScale: Double = 1

    /// A stream put in place, or nil when it stopped with none to follow yet.
    mutating func swapped(to stream: Stream?) {
        current = stream
        if stream != nil { growing = false }
    }

    /// What to do with a frame from `stream` drawn at `contentScale` within `contentRect`.
    mutating func frame(from stream: Stream, contentScale: Double, contentRect: CGRect?) -> Verdict {
        guard stream == current, !growing else { return .drop }
        if !grownOnce, RecorderSizing.needsGrowing(contentScale: contentScale) {
            grownOnce = true
            growing = true
            content = nil
            return .grow(contentScale)
        }
        if content == nil, let r = contentRect {
            content = Rect(x: r.minX, y: r.minY, w: r.width, h: r.height)
            self.contentScale = contentScale
        }
        return .keep
    }
}

/// What a recording took: its frames with their times and every time the stream stopped or started again.
public struct Recording: Equatable {
    public struct Frame: Equatable {
        /// The frame's file, relative to the recording's folder.
        public var file: String
        /// Seconds from the recording's start, by the frame's own presentation time.
        public var time: Double

        public init(file: String, time: Double) {
            self.file = file
            self.time = time
        }
    }

    /// Something that happened to the stream.
    public struct Event: Equatable {
        public enum Kind: String {
            /// A stream began on the window; `width` and `height` are its buffer.
            case started
            /// The system stopped the stream; `code` and `message` say why.
            case stopped
            /// The stream was started again with a larger buffer, the window having been drawn smaller than it.
            case grown
            /// The stream could not be started, or the window was not found to start it on.
            case failed
        }

        public var time: Double
        public var kind: Kind
        public var code: Int?
        public var message: String?
        public var width: Int?
        public var height: Int?

        public init(time: Double, kind: Kind, code: Int? = nil, message: String? = nil, width: Int? = nil, height: Int? = nil) {
            self.time = time
            self.kind = kind
            self.code = code
            self.message = message
            self.width = width
            self.height = height
        }
    }

    public var filter: RecorderSettings.Filter
    public var rate: Int
    /// The host clock's time, in seconds, the recording's times count from.
    public var origin: Double
    /// The time the recording was asked to run for.
    public var length: Double
    public var frames: [Frame]
    public var events: [Event]
    /// Complete frames that arrived while every encoder was busy.
    public var dropped: Int
    /// The window's frame in the picture's points, by the first frame that says so.
    public var content: Rect?
    /// Pixels a point.
    public var scale: Double
    /// The scale the first frame says the window was drawn at in its buffer, 1 where it was not scaled.
    public var contentScale: Double
    /// The window's frame inside the picture, in captured pixels, read from the first kept frame: the picture's own
    /// frame unless the window was filmed with its shadow, where `content` is the whole picture and says nothing of
    /// where the window stands in it.
    public var window: Rect?

    public init(filter: RecorderSettings.Filter, rate: Int, origin: Double, length: Double, frames: [Frame] = [], events: [Event] = [], dropped: Int = 0, content: Rect? = nil, scale: Double = 1, contentScale: Double = 1, window: Rect? = nil) {
        self.filter = filter
        self.rate = rate
        self.origin = origin
        self.length = length
        self.frames = frames
        self.events = events
        self.dropped = dropped
        self.content = content
        self.scale = scale
        self.contentScale = contentScale
        self.window = window
    }

    /// The times the system stopped the stream.
    public var stops: [Event] { events.filter { $0.kind == .stopped } }

    /// `SCStreamError.userStopped`'s code: a person stopped the recording from the menu bar.
    public static let userStoppedCode = -3817

    /// Why a recording a person stopped ends, and the shoot it was filming with it.
    public static let stoppedByUserReason = "the recording was stopped from the menu bar"

    /// Whether a person stopped the recording, which ends it for good.
    public var stoppedByUser: Bool { stops.contains { $0.code == Self.userStoppedCode } }

    /// The record as a JSON object, `recording.json`'s or the part of `shoot.json` that holds the pictures.
    public var raw: [String: Any] {
        var out: [String: Any] = [
            "filter": filter.rawValue, "rate": rate, "origin": origin, "length": length, "dropped": dropped, "scale": scale,
            "contentScale": contentScale,
            "frames": frames.map { ["file": $0.file, "time": $0.time] as [String: Any] },
            "events": events.map { e -> [String: Any] in
                var o: [String: Any] = ["time": e.time, "kind": e.kind.rawValue]
                if let c = e.code { o["code"] = c }
                if let m = e.message { o["message"] = m }
                if let w = e.width { o["width"] = w }
                if let h = e.height { o["height"] = h }
                return o
            },
        ]
        if let content { out["content"] = ["x": content.x, "y": content.y, "w": content.w, "h": content.h] }
        if let window { out["window"] = ["x": window.x, "y": window.y, "w": window.w, "h": window.h] }
        return out
    }

    /// A record read back from `raw`'s object, nil where it is not one.
    public init?(_ raw: Any) {
        guard let o = raw as? [String: Any],
              let f = (o["filter"] as? String).flatMap(RecorderSettings.Filter.init(rawValue:)),
              let rate = o["rate"] as? Int, let origin = o["origin"] as? Double, let length = o["length"] as? Double,
              let frames = o["frames"] as? [[String: Any]], let events = o["events"] as? [[String: Any]] else { return nil }
        var made = Recording(filter: f, rate: rate, origin: origin, length: length, dropped: o["dropped"] as? Int ?? 0,
                             scale: o["scale"] as? Double ?? 1, contentScale: o["contentScale"] as? Double ?? 1)
        for frame in frames {
            guard let file = frame["file"] as? String, let time = frame["time"] as? Double else { return nil }
            made.frames.append(Frame(file: file, time: time))
        }
        for e in events {
            guard let time = e["time"] as? Double, let kind = (e["kind"] as? String).flatMap(Event.Kind.init(rawValue:)) else { return nil }
            made.events.append(Event(time: time, kind: kind, code: e["code"] as? Int, message: e["message"] as? String,
                                     width: e["width"] as? Int, height: e["height"] as? Int))
        }
        if let c = o["content"] as? [String: Double], let x = c["x"], let y = c["y"], let w = c["w"], let h = c["h"] {
            made.content = Rect(x: x, y: y, w: w, h: h)
        }
        if let c = o["window"] as? [String: Double], let x = c["x"], let y = c["y"], let w = c["w"], let h = c["h"] {
            made.window = Rect(x: x, y: y, w: w, h: h)
        }
        self = made
    }

    /// The gaps between frames, in milliseconds, sorted.
    public var gaps: [Double] {
        zip(frames.dropFirst(), frames).map { ($0.time - $1.time) * 1000 }.sorted()
    }

    /// One line of what the recording took: its frames, their rate over their span, the gaps between them and its stops.
    public var summary: String {
        let span = (frames.last?.time ?? 0) - (frames.first?.time ?? 0)
        let rate = span > 0 ? Double(frames.count - 1) / span : 0
        let g = gaps
        func at(_ p: Double) -> String {
            g.isEmpty ? "-" : String(format: "%.0f", g[min(g.count - 1, Int(Double(g.count) * p))])
        }
        let stops = self.stops.count
        return String(format: "%d frames over %.1f s, %.1f a second; gaps p50 %@ ms, p95 %@ ms, max %@ ms; %d dropped, %d stop%@",
                      frames.count, span, rate, at(0.5), at(0.95), g.last.map { String(format: "%.0f", $0) } ?? "-",
                      dropped, stops, stops == 1 ? "" : "s")
    }
}

/// A recording's failure before any frame: no grant, no window.
public struct RecorderError: Error, CustomStringConvertible {
    public var description: String
    public init(_ description: String) { self.description = description }
}

/// Records a subject into a folder, from `start` until `stop`. ScreenCaptureKit's window sizes are macOS 14's, as is
/// the agent.
@available(macOS 14.0, *)
public final class Recorder: NSObject, SCStreamOutput, SCStreamDelegate, @unchecked Sendable {
    public let settings: RecorderSettings
    public let folder: URL

    private let lock = NSLock()
    private var recording: Recording
    private var stream: SCStream?
    private var stopped = false
    private var ended = false
    private var streamStopped: (code: Int, message: String)?
    private var gate = RecorderGate<ObjectIdentifier>()
    private var wantGrow: Double?
    /// The content scale the buffer was grown by, kept so a stream started again after a stop is grown the same way.
    private var grownBy: Double = 1
    /// The subject's window in pixels, by the frame the stream in place was made from.
    private var windowPixels = (width: 0, height: 0)
    /// The window has been looked for in a kept frame, found or not, so no later frame is read for it.
    private var windowRead = false
    private var inFlight = 0
    private var taken = 0
    private let encoders = DispatchQueue(label: "liven.recorder.encode", attributes: .concurrent)
    private let encoded = DispatchGroup()
    private let frames = DispatchQueue(label: "liven.recorder.frames")
    private var runner: Task<Void, Never>?

    /// Encoders at work at once: the Mac's performance cores but two, which the stream and the subject keep.
    public static let encoderCount: Int = {
        var cores: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("hw.perflevel0.physicalcpu", &cores, &size, nil, 0) != 0 || cores <= 0 {
            cores = Int32(ProcessInfo.processInfo.activeProcessorCount / 2)
        }
        return max(2, Int(cores) - 2)
    }()

    public init(settings: RecorderSettings, folder: URL) {
        self.settings = settings
        self.folder = folder
        self.recording = Recording(filter: settings.filter, rate: settings.rate, origin: 0, length: 0)
    }

    /// The host clock's time now, in seconds, the clock a frame's presentation time is on and the conductor's.
    public static var hostNow: Double { Posix.now() }

    /// Called once, from the recorder's own task, when a person stops the recording from the menu bar.
    public var onUserStop: (@Sendable () -> Void)?

    /// Records for `seconds` and answers what it took; the frames are in `folder`.
    public static func record(_ settings: RecorderSettings, into folder: URL, seconds: Double) async throws -> Recording {
        let recorder = Recorder(settings: settings, folder: folder)
        try await recorder.start()
        try await Task.sleep(nanoseconds: UInt64(max(0, seconds) * 1_000_000_000))
        return await recorder.stop()
    }

    /// Starts the first stream, failing where there is no grant or no window, and keeps a stopped one going until
    /// `stop`.
    public func start() async throws {
        guard CGPreflightScreenCaptureAccess() else {
            throw RecorderError("Liven's agent has no Screen Recording grant: run `liven grants --request`")
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let origin = Recorder.hostNow
        lock.withLock { recording.origin = origin }
        try await begin()
        runner = Task { [weak self] in await self?.keep() }
    }

    /// Ends the stream, waits for every frame being written, and answers the recording.
    public func stop() async -> Recording {
        lock.withLock { ended = true }
        await runner?.value
        if let stream = lock.withLock({ self.stream }) { try? await stream.stopCapture() }
        frames.sync {}
        await withCheckedContinuation { (done: CheckedContinuation<Void, Never>) in
            encoded.notify(queue: .global()) { done.resume() }
        }
        return lock.withLock {
            recording.length = Recorder.hostNow - recording.origin
            recording.frames.sort { $0.time < $1.time }
            return recording
        }
    }

    private func now() -> Double { Recorder.hostNow - lock.withLock { recording.origin } }

    private func note(_ event: Recording.Event) { lock.withLock { recording.events.append(event) } }

    /// The subject's main window and the filter and buffer to film it by, as the screen stands now.
    private func target(contentScale: Double = 1) async throws -> (SCContentFilter, SCStreamConfiguration) {
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        let subject = settings.pid.map { "process \($0) (\(settings.bundleID))" } ?? settings.bundleID
        let mine = content.windows.filter { window in
            if let pid = settings.pid { return window.owningApplication?.processID == pid }
            return window.owningApplication?.bundleIdentifier == settings.bundleID
        }
        let main: SCWindow?
        if let first = settings.windows.first {
            main = mine.first { Int($0.windowID) == first }
        } else {
            main = mine.filter { $0.windowLayer == 0 && $0.isOnScreen }
                .max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        }
        guard let window = main else {
            throw RecorderError("no window of \(subject)" + (settings.windows.first.map { " numbered \($0)" } ?? ""))
        }
        let config = SCStreamConfiguration()
        let filter: SCContentFilter
        let points: CGSize
        switch settings.filter {
        case .window:
            filter = SCContentFilter(desktopIndependentWindow: window)
            points = filter.contentRect.size
            config.ignoreShadowsSingleWindow = !settings.shadow
        case .application:
            // The subject window's own application: of several instances of one app, the one the subject is.
            guard let app = window.owningApplication else {
                throw RecorderError("no application for \(subject)")
            }
            let display = content.displays.max {
                $0.frame.intersection(window.frame).width * $0.frame.intersection(window.frame).height
                    < $1.frame.intersection(window.frame).width * $1.frame.intersection(window.frame).height
            }
            guard let display else { throw RecorderError("no display shows \(subject)'s window") }
            filter = SCContentFilter(display: display, including: [app], exceptingWindows: [])
            let local = window.frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
            config.sourceRect = local
            points = local.size
        }
        let scale = Double(filter.pointPixelScale)
        let size = RecorderSizing.pixels(points: points, scale: scale, contentScale: contentScale)
        config.width = size.width
        config.height = size.height
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(settings.rate))
        config.showsCursor = settings.cursor
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        config.queueDepth = 8
        let drawn = (width: Int((Double(points.width) * scale).rounded()), height: Int((Double(points.height) * scale).rounded()))
        lock.withLock {
            recording.scale = scale
            windowPixels = drawn
        }
        return (filter, config)
    }

    /// Starts a stream on the window as it stands, its buffer grown by `contentScale`; `growing` notes it as grown.
    private func begin(contentScale: Double = 1, growing: Bool = false) async throws {
        let (filter, config) = try await target(contentScale: contentScale)
        let made = SCStream(filter: filter, configuration: config, delegate: self)
        try made.addStreamOutput(self, type: .screen, sampleHandlerQueue: frames)
        lock.withLock {
            stream = made
            gate.swapped(to: ObjectIdentifier(made))
            streamStopped = nil
        }
        try await made.startCapture()
        note(.init(time: now(), kind: growing ? .grown : .started, width: config.width, height: config.height))
    }

    /// Watches the stream until `stop`, starting it again where the system stopped it or the window was drawn small.
    private func keep() async {
        while !lock.withLock({ ended }) {
            try? await Task.sleep(nanoseconds: 50_000_000)
            let (stop, grow) = lock.withLock { (streamStopped, wantGrow) }
            if let grow {
                lock.withLock {
                    wantGrow = nil
                    grownBy = grow
                }
                if let old = lock.withLock({ stream }) { try? await old.stopCapture() }
                do { try await begin(contentScale: grow, growing: true) } catch { note(.init(time: now(), kind: .failed, message: "\(error)")) }
            } else if let stop {
                note(.init(time: now(), kind: .stopped, code: stop.code, message: stop.message))
                lock.withLock { streamStopped = nil; stream = nil; gate.swapped(to: nil) }
                // A person stopped it: the recording ends here, and what it was filming is told so.
                if stop.code == Recording.userStoppedCode {
                    onUserStop?()
                    return
                }
                // The window is found again before the stream is: a stop is often the window itself going.
                while !lock.withLock({ ended }) {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                    do {
                        try await begin(contentScale: lock.withLock { grownBy })
                        break
                    } catch {
                        note(.init(time: now(), kind: .failed, message: "\(error)"))
                    }
                }
            }
        }
    }

    public func stream(_ stream: SCStream, didStopWithError error: Error) {
        let e = error as NSError
        lock.withLock {
            if self.stream === stream { streamStopped = (e.code, e.localizedDescription) }
        }
    }

    public func stream(_ stream: SCStream, didOutputSampleBuffer buffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              let infos = CMSampleBufferGetSampleAttachmentsArray(buffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let info = infos.first, let status = info[.status] as? Int,
              SCFrameStatus(rawValue: status) == .complete, let pixels = buffer.imageBuffer else { return }
        let time = buffer.presentationTimeStamp.seconds - lock.withLock { recording.origin }
        let contentScale = (info[.contentScale] as? Double) ?? 1
        let rect = info[.contentRect].flatMap { CGRect(dictionaryRepresentation: $0 as! CFDictionary) }
        let (keep, measure): (Bool, (width: Int, height: Int)?) = lock.withLock {
            let verdict = gate.frame(from: ObjectIdentifier(stream), contentScale: contentScale, contentRect: rect)
            recording.content = gate.content
            recording.contentScale = gate.contentScale
            switch verdict {
            case .keep:
                defer { windowRead = true }
                return (true, windowRead ? nil : windowPixels)
            case .drop: return (false, nil)
            case .grow(let scale):
                wantGrow = scale
                recording.window = nil
                windowRead = false
                return (false, nil)
            }
        }
        guard keep else { return }
        if let measure, let found = RecorderSizing.window(in: pixels, window: measure) {
            lock.withLock { recording.window = found }
        }
        // An encoder is reserved before the pixels are copied out, so a frame that would be dropped costs no copy.
        let reserved: Bool = lock.withLock {
            guard inFlight < Recorder.encoderCount else {
                recording.dropped += 1
                return false
            }
            inFlight += 1
            return true
        }
        guard reserved else { return }
        guard let image = Recorder.copy(pixels) else {
            lock.withLock {
                inFlight -= 1
                recording.dropped += 1
            }
            return
        }
        let index: Int = lock.withLock {
            taken += 1
            return taken - 1
        }
        let name = String(format: "frame-%05d.png", index)
        let url = folder.appendingPathComponent(name)
        encoded.enter()
        encoders.async { [self] in
            let written = Recorder.writePNG(image, to: url)
            lock.withLock {
                inFlight -= 1
                if written { recording.frames.append(.init(file: name, time: time)) } else { recording.dropped += 1 }
            }
            encoded.leave()
        }
    }

    /// The buffer's pixels copied out, so the stream may have its buffer back at once.
    static func copy(_ pixels: CVPixelBuffer) -> CGImage? {
        CVPixelBufferLockBaseAddress(pixels, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pixels, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pixels) else { return nil }
        let width = CVPixelBufferGetWidth(pixels), height = CVPixelBufferGetHeight(pixels)
        let row = CVPixelBufferGetBytesPerRow(pixels)
        let data = Data(bytes: base, count: row * height)
        guard let provider = CGDataProvider(data: data as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: row,
                       space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }

    static func writePNG(_ image: CGImage, to url: URL) -> Bool {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return false }
        CGImageDestinationAddImage(dest, image, nil)
        return CGImageDestinationFinalize(dest)
    }
}
