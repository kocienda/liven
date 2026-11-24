// What Export Frame and Export Stills write: one moment of the drawing as a PNG at 1×, at 2×, or at a set size, with
// its ground or without. A set size is one side in pixels, the other following so the frame keeps its shape, up to
// `StillSize.largest` a side. The choices are remembered between exports in the app's settings. A frame is offered
// the name `<scene> <frame>.png`, or `<scene> <name>.png` where a still of the scene names that frame, which is also
// the name each still is written under by Export Stills. The file is the one `liven still` writes with the same
// options: both are the engine's `writeFrame(at:scale:ground:to:)`.

import Foundation
import LivenKit

public enum Exporting {
    /// The size and ground a frame is exported with.
    public struct Options: Equatable {
        public enum Size: String, Equatable, CaseIterable {
            case one, two, custom

            /// The choice as the panel's pop-up names it.
            public var title: String {
                switch self {
                case .one: return "1×"
                case .two: return "2×"
                case .custom: return "Custom"
                }
            }
        }

        /// The side a custom size gives in pixels.
        public enum Side: String, Equatable, CaseIterable {
            case width, height

            public var title: String { self == .width ? "Width" : "Height" }
        }

        public var size: Size
        public var side: Side
        /// The custom side's pixels; nil until one is typed, when the frame's own are used.
        public var pixels: Int?
        /// Whether the ground is drawn; without it the picture is transparent where nothing stands.
        public var ground: Bool

        public init(size: Size = .one, side: Side = .width, pixels: Int? = nil, ground: Bool = true) {
            self.size = size
            self.side = side
            self.pixels = pixels
            self.ground = ground
        }

        /// The size as the engine takes it, for a frame of `width` by `height`.
        public func stillSize(width: Double, height: Double) -> StillSize {
            switch size {
            case .one: return .scale(1)
            case .two: return .scale(2)
            case .custom:
                switch side {
                case .width: return .width(pixels ?? Int(width.rounded()))
                case .height: return .height(pixels ?? Int(height.rounded()))
                }
            }
        }
    }

    /// What a typed custom side is: a whole number of pixels from 1 to `StillSize.largest`.
    public static func pixels(typed text: String) throws -> Int {
        let s = text.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty, s.allSatisfy({ $0.isASCII && $0.isNumber }), let n = Int(s), n >= 1, n <= StillSize.largest else {
            throw Placing.Refusal(message: "A side is a whole number of pixels from 1 to \(StillSize.largest)")
        }
        return n
    }

    /// The pixels a frame of `width` by `height` is exported at with these options; refused where a side would pass
    /// `StillSize.largest`.
    public static func pixels(_ options: Options, width: Double, height: Double) throws -> (width: Int, height: Int) {
        let scale = try options.stillSize(width: width, height: height).scale(width: width, height: height)
        return (max(1, Int((width * scale).rounded())), max(1, Int((height * scale).rounded())))
    }

    /// The pixels as the panel says them, `2160 × 3840`, or why there are none.
    public static func label(_ options: Options, width: Double, height: Double) -> String {
        do {
            let px = try pixels(options, width: width, height: height)
            return "\(px.width) × \(px.height)"
        } catch {
            return "\(error)"
        }
    }

    /// Whether there is a ground to leave out: a style whose pattern is `none` draws none, and the choice is grayed.
    public static func hasGround(_ style: Style) -> Bool { style.ground.pattern != "none" }

    /// Whether the drawing is more than one frame, so a movie or a folder of frames can be made of it.
    public static func moves(_ drawing: Drawing) -> Bool { drawing.frames > 1 }

    // MARK: names

    /// The file a still is written as: `<scene> <name>.png`.
    public static func name(scene: String, still: String) -> String { "\(scene) \(still).png" }

    /// The name Export Frame offers for a frame: the still's where one of the scene's names that frame, and otherwise
    /// the frame's number.
    public static func name(scene: String, frame: Int, stills: [SceneSchedule.Still], fps: Double) -> String {
        if let still = Stills.still(onFrame: frame, of: stills, fps: fps) { return name(scene: scene, still: still.name) }
        return "\(scene) \(frame).png"
    }

    /// The scene's stills, earliest first; none for a pile, which keeps none.
    public static func stills(of drawing: Drawing) -> [SceneSchedule.Still] { (drawing as? Scene)?.schedule.stills ?? [] }

    // MARK: writing

    /// One moment of the drawing as a PNG with these options.
    public static func write(_ drawing: Drawing, at t: Double, options: Options, to url: URL) throws {
        let scale = try drawing.scale(for: options.stillSize(width: drawing.env.width, height: drawing.env.height))
        try drawing.writeFrame(at: t, scale: scale, ground: options.ground, to: url)
    }

    /// Every still of the scene into `folder`, each as `<scene> <name>.png`, earliest first. `progress` is told after
    /// each and stops the work by answering false, when what this call wrote is taken away again.
    public static func writeStills(_ drawing: Drawing, scene: String, options: Options, to folder: URL, progress: WriteProgress? = nil) throws {
        let stills = stills(of: drawing)
        guard !stills.isEmpty else { throw Placing.Refusal(message: "The scene has no stills: Timeline ▸ Add Still at Playhead makes one") }
        let fm = FileManager.default
        let madeFolder = !fm.fileExists(atPath: folder.path)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        var written: [URL] = []
        for (i, still) in stills.enumerated() {
            let url = folder.appendingPathComponent(name(scene: scene, still: still.name))
            let fresh = !fm.fileExists(atPath: url.path)
            try autoreleasepool { try write(drawing, at: still.time, options: options, to: url) }
            if fresh { written.append(url) }
            if let progress, !progress(i + 1, stills.count) {
                if madeFolder { try? fm.removeItem(at: folder) } else { for url in written { try? fm.removeItem(at: url) } }
                throw CancellationError()
            }
        }
    }
}

public extension Settings {
    private static var exportKey: String { "ExportFrame" }

    /// The options the last export used, for the next: 1× with the ground until one is made.
    var exportOptions: Exporting.Options {
        get {
            let d = defaults.dictionary(forKey: Self.exportKey) ?? [:]
            return Exporting.Options(size: (d["size"] as? String).flatMap(Exporting.Options.Size.init(rawValue:)) ?? .one,
                                     side: (d["side"] as? String).flatMap(Exporting.Options.Side.init(rawValue:)) ?? .width,
                                     pixels: (d["pixels"] as? Int).flatMap { (1...StillSize.largest).contains($0) ? $0 : nil },
                                     ground: d["ground"] as? Bool ?? true)
        }
        nonmutating set {
            var d: [String: Any] = ["size": newValue.size.rawValue, "side": newValue.side.rawValue, "ground": newValue.ground]
            if let px = newValue.pixels { d["pixels"] = px }
            defaults.set(d, forKey: Self.exportKey)
        }
    }
}
