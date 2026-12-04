// What a row of the Audition draws, the same in both its halves: the member's takes, read from its text, in three
// parts. The stage, the full form large, which every play runs on and which may show a pose held; the strip, each pose
// of a rigged member small; and the ladder at 240, 96, 48 and 24 px, each in the form a use that size would draw. Its
// gestures, and its poses gone to from rest and back, are listed beside them as things a press plays. The stage, a pose
// shown on it and every play are drawn in the member's steady frame, so it is one size still and moving; the strip and
// the ladder are each fitted to what they show. Before is drawn from the kept bytes and
// Now from the file, each through the cast member document's own draw from text in hand, on the ground the pane's foot
// chooses: the movie manner's day, its night where the manner has both, or the movie's own look. A text the engine
// refuses yields the message `liven check` prints in the place of a picture. A picture is kept by the member, its
// bytes, the ground and the size it is drawn at, so a change to any of them draws it again and nothing else does.

import CryptoKit
import Foundation
import LivenKit

public enum AuditionTakes {
    /// One picture of a row: what it shows of the member.
    public enum Take: Hashable, Sendable {
        /// The member at its own height, its full form.
        case full
        /// The member as a use of this height draws it, in the form that height chooses.
        case height(Double)
        /// The member standing in one of its rig's poses.
        case pose(String)

        /// The take's caption.
        public var title: String {
            switch self {
            case .full: return "Full"
            case .height(let h): return "\(Int(h)) px"
            case .pose(let name): return name
            }
        }
    }

    /// The heights of the ladder, largest first.
    public static let ladder: [Double] = [240, 96, 48, 24]

    /// What each part of a row holds.
    public struct Parts: Equatable, Sendable {
        /// The stage's take: the full form, which a pose may be shown on held and every play runs on.
        public var stage: Take = .full
        /// The strip under the stage: each pose but `rest`, small.
        public var strip: [Take] = []
        /// The ladder folded under Sizes: a rung for each of `ladder`'s heights.
        public var ladder: [Take] = []

        public init(strip: [Take] = [], ladder: [Take] = []) {
            self.strip = strip
            self.ladder = ladder
        }

        /// Every take of the row: the stage, the ladder, then the strip.
        public var all: [Take] { [stage] + ladder + strip }

        /// What the stage shows while `held` is the pose clicked in the strip: that pose, held still, where the strip
        /// still has it, and else the full form at rest.
        public func stage(holding held: String?) -> Take {
            guard let held, strip.contains(.pose(held)) else { return .full }
            return .pose(held)
        }

        /// The pose the stage holds after a click: the pose clicked in the strip, or rest again where that pose was
        /// already held or the stage itself was clicked (`clicked` nil).
        public static func held(_ held: String?, clicked: String?) -> String? {
            clicked == held ? nil : clicked
        }
    }

    /// The parts of a member's text: the full form on the stage, each pose its rig names in the strip, and the ladder
    /// only for a member that states its `height`, the one a use can set a size on. The stage alone for a text that does
    /// not read as a cast member.
    public static func parts(in text: String) -> Parts {
        guard let read = try? CastMemberFile(name: "member", text: text) else { return Parts() }
        return Parts(strip: read.poses.filter { $0 != "rest" }.map(Take.pose), ladder: read.height == nil ? [] : ladder.map(Take.height))
    }

    /// The frame a picture is drawn in.
    public enum Frame: Hashable, Sendable {
        /// Fitted to what the picture shows alone: a strip's pose, a rung of the ladder.
        case fitted
        /// The member's steady frame, the same for the stage at rest, a pose shown on it and every play.
        case steady

        /// The frame a take is drawn in where nothing says otherwise: the stage's full form and every play in the
        /// steady frame, a pose or a rung fitted. A pose shown on the stage asks for `steady` itself.
        public static func of(_ take: Take, play: String? = nil, visit: String? = nil) -> Frame {
            take == .full || play != nil || visit != nil ? .steady : .fitted
        }
    }

    /// What a row's button plays in the full form: a gesture, or a pose gone to from rest and back.
    public enum Played: Hashable, Sendable {
        case gesture(String)
        case pose(String)

        /// The button's title: the gesture's or the pose's name.
        public var title: String {
            switch self {
            case .gesture(let name), .pose(let name): return name
            }
        }

        /// What the button's tip says it plays.
        public var help: String {
            switch self {
            case .gesture(let name): return "Play \(name) in both halves"
            case .pose(let name): return "Go to the pose \(name) and back in both halves"
            }
        }
    }

    /// What a row's buttons play, in order: each gesture, then each pose but `rest`.
    public static func played(in text: String) -> [Played] {
        guard let read = try? CastMemberFile(name: "member", text: text) else { return [] }
        return read.gestures.map(Played.gesture) + read.poses.filter { $0 != "rest" }.map(Played.pose)
    }

    /// The gestures a press plays, by name in the rig's order.
    public static func gestures(in text: String) -> [String] {
        (try? CastMemberFile(name: "member", text: text).gestures) ?? []
    }

    /// A row's parts and gestures, the same in both halves: Now's, then any Before has that Now does not, part by part,
    /// so a pose taken out is still seen beside the drawing that had it. A half lacking a take draws the engine's refusal.
    public static func row(before beforeText: String?, now nowText: String?) -> (parts: Parts, gestures: [String], played: [Played]) {
        func union<T: Hashable>(_ a: [T], _ b: [T]) -> [T] { a + b.filter { !a.contains($0) } }
        let now = nowText.map(parts(in:)) ?? Parts(), before = beforeText.map(parts(in:)) ?? Parts()
        let parts = Parts(strip: union(now.strip, before.strip), ladder: union(now.ladder, before.ladder))
        return (parts, union(nowText.map(gestures(in:)) ?? [], beforeText.map(gestures(in:)) ?? []),
                union(nowText.map(played(in:)) ?? [], beforeText.map(played(in:)) ?? []))
    }

    /// The ground a row is drawn on, which writes nothing to any file.
    public enum Ground: Hashable, Sendable {
        /// The movie's manner's own look, its day or its night.
        case manner(night: Bool)
        /// The movie's own look.
        case movie

        public var title: String {
            switch self {
            case .manner(let night): return night ? "Night" : "Day"
            case .movie: return "Movie"
            }
        }
    }

    /// The grounds the foot offers for `scene`: its manner's day, its night only where the manner has both, and the
    /// movie's own look.
    public static func grounds(of scene: URL, styles: URL?) -> [Ground] {
        let manner = Manner.resolve(scene: scene, styles: styles)?.manner
        return [.manner(night: false)] + (manner?.twoGrounds == true ? [.manner(night: true)] : []) + [.movie]
    }

    /// What a take on `ground` is drawn with: the setting round the member, and the look, in `frame`, else the frame
    /// the take and the play ask (`Frame.of`).
    public static func drawing(_ take: Take, on ground: Ground, scene: URL, styles: URL?, play: String? = nil, visit: String? = nil,
                               wear: FaceWear = FaceWear(), frame: Frame? = nil) -> (setting: CastMemberDocument.Setting, look: CastMemberDocument.Look) {
        var look = CastMemberDocument.Look(play: play, visit: visit, wear: wear,
                                           steady: (frame ?? Frame.of(take, play: play, visit: visit)) == .steady)
        switch take {
        case .full: break
        case .height(let h): look.size = h
        case .pose(let name): look.pose = name
        }
        switch ground {
        case .movie:
            return (CastMemberDocument.Setting(scene: scene, styles: styles), look)
        case .manner(let night):
            let manner = Manner.resolve(scene: scene, styles: styles)?.manner
            look.style = manner.map { night ? $0.night : $0.day }
            return (CastMemberDocument.Setting(styles: styles), look)
        }
    }

    /// A take of the member's `text`, as the file at `file` would draw holding it, on `ground`: the drawing, or the
    /// message `liven check` prints where the engine refuses it.
    public static func draw(_ take: Take, text: String, file: URL, on ground: Ground, scene: URL, styles: URL?, play: String? = nil, visit: String? = nil,
                            wear: FaceWear = FaceWear(), frame: Frame? = nil, bake: BakeExtent = .whole) -> Result<LoadedScene, LoadFailure> {
        let (setting, look) = drawing(take, on: ground, scene: scene, styles: styles, play: play, visit: visit, wear: wear, frame: frame)
        return CastMemberDocument.draw(text: text, at: file, in: setting, look: look, bake: bake)
    }

    /// The face a member's full form wears as `text` draws it on `ground` with `wear` laid over it, for the Face
    /// section; nil where the member wears none or the text does not draw. Read in the fitted frame, since the face
    /// does not depend on it and the steady frame is measured through every pose and gesture.
    public static func face(text: String, file: URL, on ground: Ground, scene: URL, styles: URL?, wear: FaceWear) -> FaceListing? {
        guard case .success(let loaded) = draw(.full, text: text, file: file, on: ground, scene: scene, styles: styles, wear: wear, frame: .fitted,
                                               bake: .later)
        else { return nil }
        return loaded.drawing.faces.first { $0.form == nil }
    }

    /// What a picture is kept by: the member's file, its bytes, the ground, the face it wears and the take in the frame
    /// and at the size it is drawn, so a pose in the strip and the same pose shown on the stage are two pictures.
    public struct Key: Hashable, Sendable {
        public let file: String
        public let bytes: String
        public let ground: Ground
        public let wear: FaceWear
        public let take: Take
        public let frame: Frame
        /// The picture's height in pixels.
        public let pixels: Int

        public init(file: URL, text: String?, ground: Ground, wear: FaceWear = FaceWear(), take: Take, frame: Frame? = nil, pixels: Int) {
            self.file = file.standardizedFileURL.path
            self.bytes = text.map { SHA256.hash(data: Data($0.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined() } ?? ""
            self.ground = ground
            self.wear = wear
            self.take = take
            self.frame = frame ?? Frame.of(take)
            self.pixels = pixels
        }
    }
}

/// The Audition's values kept for every window, beside the size the pane's slider keeps.
public enum AuditionKept {
    static let sizesKey = "AuditionSizesOpen"
    static let sizeKey = "AuditionSize"

    /// The stage's heights in points the foot's slider runs between, and the height it starts at.
    public static let sizes: ClosedRange<Double> = 240...720
    public static let defaultSize: Double = 480

    /// The stage's height the slider sets, kept for every window: the default until one is set, and a height kept from
    /// an older, smaller range brought inside this one.
    public static var size: Double {
        get { size(in: .standard) }
        set { setSize(newValue, in: .standard) }
    }

    public static func size(in defaults: UserDefaults) -> Double {
        let kept = defaults.double(forKey: sizeKey)
        return kept == 0 ? defaultSize : min(max(kept, sizes.lowerBound), sizes.upperBound)
    }

    public static func setSize(_ size: Double, in defaults: UserDefaults) { defaults.set(size, forKey: sizeKey) }

    /// Whether a row's Sizes disclosure is open: one value for every window and every row, closed until opened.
    public static var sizesOpen: Bool {
        get { sizesOpen(in: .standard) }
        set { setSizesOpen(newValue, in: .standard) }
    }

    public static func sizesOpen(in defaults: UserDefaults) -> Bool { defaults.bool(forKey: sizesKey) }

    public static func setSizesOpen(_ open: Bool, in defaults: UserDefaults) { defaults.set(open, forKey: sizesKey) }
}
