// stage-spike: can one signed process hold the Screen Recording grant and record
// another app's window with ScreenCaptureKit, whoever asked it to?
//
//   StageSpike preflight --out <dir>
//   StageSpike request   --out <dir>
//   StageSpike windows   --bundle-id <id> --out <dir>
//   StageSpike record    --bundle-id <id> [--seconds 10] [--fps 30] [--shadow 1] --out <dir>
//
// Every mode writes <dir>/<mode>.json, since an app opened by LaunchServices has no stdout.

import AppKit
import ApplicationServices
import CoreImage
import CoreMedia
import ScreenCaptureKit

func arg(_ name: String) -> String? {
    let a = CommandLine.arguments
    if let i = a.firstIndex(of: name), i + 1 < a.count { return a[i + 1] }
    return nil
}

let mode = CommandLine.arguments.dropFirst().first ?? "preflight"
let outDir = URL(fileURLWithPath: arg("--out") ?? NSTemporaryDirectory() + "stage-spike-out")
try? FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

func finish(_ report: [String: Any], code: Int32 = 0) -> Never {
    var r = report
    r["mode"] = mode
    r["pid"] = getpid()
    r["ppid"] = getppid()
    r["bundleId"] = Bundle.main.bundleIdentifier ?? "none"
    // The process TCC charges a request to. Private, so read by name and reported only.
    typealias Fn = @convention(c) (pid_t) -> pid_t
    if let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") {
        let rp = unsafeBitCast(sym, to: Fn.self)(getpid())
        r["responsiblePid"] = rp
        r["responsibleApp"] = NSRunningApplication(processIdentifier: rp)?.bundleIdentifier
            ?? NSRunningApplication(processIdentifier: rp)?.executableURL?.path ?? "unknown"
    }
    let data = try! JSONSerialization.data(withJSONObject: r, options: [.prettyPrinted, .sortedKeys])
    try? data.write(to: outDir.appendingPathComponent("\(mode).json"))
    print(String(data: data, encoding: .utf8)!)
    exit(code)
}

final class Sink: NSObject, SCStreamOutput, SCStreamDelegate {
    var pts: [Double] = []
    var statuses: [String: Int] = [:]
    var first: [String: Any] = [:]
    var saved: [String] = []
    var stopError: String?
    var stopped = false
    let ctx = CIContext()

    func stream(_ stream: SCStream, didOutputSampleBuffer sb: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen,
              let arr = CMSampleBufferGetSampleAttachmentsArray(sb, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let info = arr.first, let raw = info[.status] as? Int else { return }
        let name: String
        switch SCFrameStatus(rawValue: raw) {
        case .complete: name = "complete"
        case .idle: name = "idle"
        case .blank: name = "blank"
        case .suspended: name = "suspended"
        case .started: name = "started"
        case .stopped: name = "stopped"
        default: name = "status-\(raw)"
        }
        statuses[name, default: 0] += 1
        guard name == "complete", let pb = sb.imageBuffer else { return }
        pts.append(sb.presentationTimeStamp.seconds)
        let n = pts.count - 1
        if n == 0 {
            first["bufferWidth"] = CVPixelBufferGetWidth(pb)
            first["bufferHeight"] = CVPixelBufferGetHeight(pb)
            if let rect = info[.contentRect] { first["contentRect"] = "\(rect)" }
            if let s = info[.scaleFactor] { first["scaleFactor"] = "\(s)" }
            if let s = info[.contentScale] { first["contentScale"] = "\(s)" }
            first["pixels"] = probe(pb)
        }
        if n % 600 == 0, saved.count < 12 {
            let url = outDir.appendingPathComponent(String(format: "frame-%04d.png", n))
            let ci = CIImage(cvPixelBuffer: pb)
            if let cg = ctx.createCGImage(ci, from: ci.extent),
               let png = NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:]) {
                try? png.write(to: url)
                saved.append(url.path)
            }
        }
    }

    // BGRA at a few points: is the outside of the window transparent, shadowed, or opaque?
    func probe(_ pb: CVPixelBuffer) -> [String: String] {
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddress(pb) else { return [:] }
        let w = CVPixelBufferGetWidth(pb), h = CVPixelBufferGetHeight(pb), row = CVPixelBufferGetBytesPerRow(pb)
        func px(_ x: Int, _ y: Int) -> String {
            let p = base.advanced(by: y * row + x * 4).assumingMemoryBound(to: UInt8.self)
            return "b\(p[0]) g\(p[1]) r\(p[2]) a\(p[3])"
        }
        return ["topLeft": px(0, 0), "topMiddle": px(w / 2, 0), "bottomMiddle": px(w / 2, h - 1),
                "leftMiddle": px(0, h / 2), "centre": px(w / 2, h / 2), "inset40": px(40, 40)]
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) { stopError = "\((error as NSError).code)"; stopped = true }
}

func describe(_ w: SCWindow) -> [String: Any] {
    ["id": w.windowID, "layer": w.windowLayer, "onScreen": w.isOnScreen, "active": w.isActive,
     "title": w.title ?? "", "frame": "\(w.frame)"]
}

func run() async {
    switch mode {
    case "preflight":
        finish(["screenCapture": CGPreflightScreenCaptureAccess(), "accessibility": AXIsProcessTrusted()])
    case "request":
        let before = CGPreflightScreenCaptureAccess()
        let granted = CGRequestScreenCaptureAccess()
        _ = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        try? await Task.sleep(nanoseconds: UInt64((Double(arg("--hold") ?? "0") ?? 0) * 1_000_000_000))
        finish(["before": before, "requestReturned": granted, "after": CGPreflightScreenCaptureAccess()])
    case "windows", "record":
        guard CGPreflightScreenCaptureAccess() else { finish(["error": "no Screen Recording grant"], code: 2) }
        let bid = arg("--bundle-id") ?? ""
        let content: SCShareableContent
        do { content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false) }
        catch { finish(["error": "shareable content: \(error)"], code: 3) }
        let mine = content.windows.filter { $0.owningApplication?.bundleIdentifier == bid }
            .sorted { $0.frame.width * $0.frame.height > $1.frame.width * $1.frame.height }
        if mode == "windows" { finish(["windows": mine.map(describe)]) }
        guard var win = mine.first else { finish(["error": "no window of \(bid)"], code: 4) }

        let seconds = Double(arg("--seconds") ?? "10") ?? 10
        let fps = Int32(arg("--fps") ?? "30") ?? 30
        let filter = SCContentFilter(desktopIndependentWindow: win)
        let scale = CGFloat(filter.pointPixelScale)
        let cfg = SCStreamConfiguration()
        cfg.width = Int(filter.contentRect.width * scale)
        cfg.height = Int(filter.contentRect.height * scale)
        cfg.minimumFrameInterval = CMTime(value: 1, timescale: fps)
        cfg.showsCursor = false
        cfg.pixelFormat = kCVPixelFormatType_32BGRA
        cfg.ignoreShadowsSingleWindow = (arg("--shadow") ?? "1") != "1"
        cfg.queueDepth = 6

        let sink = Sink()
        let began = Date()
        var events: [[String: Any]] = []
        // A stream that the system stops is started again on the window as it now is, and each
        // stop is logged with the frame the window had, so the report says what ended it.
        while Date().timeIntervalSince(began) < seconds {
            let f = SCContentFilter(desktopIndependentWindow: win)
            let c = SCStreamConfiguration()
            c.width = Int(f.contentRect.width * CGFloat(f.pointPixelScale))
            c.height = Int(f.contentRect.height * CGFloat(f.pointPixelScale))
            c.minimumFrameInterval = cfg.minimumFrameInterval
            c.showsCursor = false
            c.pixelFormat = kCVPixelFormatType_32BGRA
            c.ignoreShadowsSingleWindow = cfg.ignoreShadowsSingleWindow
            c.queueDepth = 6
            sink.stopped = false
            let stream = SCStream(filter: f, configuration: c, delegate: sink)
            var started = true
            do {
                try stream.addStreamOutput(sink, type: .screen, sampleHandlerQueue: DispatchQueue(label: "stage-spike.frames"))
                try await stream.startCapture()
            } catch { started = false; events.append(["t": Date().timeIntervalSince(began), "what": "start failed \((error as NSError).code)"]) }
            if started {
                events.append(["t": (Date().timeIntervalSince(began) * 10).rounded() / 10, "what": "started", "window": describe(win), "frames": sink.pts.count])
                while !sink.stopped, Date().timeIntervalSince(began) < seconds { try? await Task.sleep(nanoseconds: 50_000_000) }
                if sink.stopped {
                    events.append(["t": (Date().timeIntervalSince(began) * 10).rounded() / 10, "what": "stopped \(sink.stopError ?? "")", "frames": sink.pts.count])
                } else { try? await stream.stopCapture() }
            }
            if Date().timeIntervalSince(began) >= seconds { break }
            try? await Task.sleep(nanoseconds: 250_000_000)
            if let again = try? await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false) {
                let now = again.windows.filter { $0.owningApplication?.bundleIdentifier == bid }
                    .sorted { $0.frame.width * $0.frame.height > $1.frame.width * $1.frame.height }
                if let w = now.first { win = w } else { events.append(["t": Date().timeIntervalSince(began), "what": "no window"]) }
            }
        }

        let gaps = zip(sink.pts.dropFirst(), sink.pts).map { ($0 - $1) * 1000 }.sorted()
        func pct(_ p: Double) -> Double { gaps.isEmpty ? 0 : (gaps[min(gaps.count - 1, Int(Double(gaps.count) * p))] * 10).rounded() / 10 }
        let span = (sink.pts.last ?? 0) - (sink.pts.first ?? 0)
        finish([
            "window": describe(win), "otherWindows": mine.dropFirst().map(describe),
            "asked": ["seconds": seconds, "fps": fps, "width": cfg.width, "height": cfg.height,
                      "pointPixelScale": scale, "filterContentRect": "\(filter.contentRect)",
                      "ignoreShadows": cfg.ignoreShadowsSingleWindow],
            "statuses": sink.statuses, "completeFrames": sink.pts.count, "events": events,
            "spanSeconds": (span * 100).rounded() / 100,
            "fpsOverSpan": span > 0 ? (Double(sink.pts.count - 1) / span * 10).rounded() / 10 : 0,
            "gapMs": ["p50": pct(0.5), "p95": pct(0.95), "p99": pct(0.99), "max": gaps.last.map { ($0 * 10).rounded() / 10 } ?? 0,
                      "over50": gaps.filter { $0 > 50 }.count, "over100": gaps.filter { $0 > 100 }.count],
            "pts": sink.pts.map { (($0 - (sink.pts.first ?? 0)) * 1000).rounded() / 1000 },
            "first": sink.first, "saved": sink.saved, "stopError": sink.stopError ?? "none",
        ])
    default:
        finish(["error": "unknown mode \(mode)"], code: 1)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
Task { await run() }
app.run()
