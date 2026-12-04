// What a row of the Audition draws, the same in both its halves: the member's takes, read from its text. The full
// form large, then the ladder at 240, 96, 48 and 24 px, each in the form a use that size would draw, then each pose of
// a rigged member; its gestures, and its poses gone to from rest and back, are listed beside them as things a press plays. Before is drawn from the kept bytes and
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

    /// The takes of a member's text: the full form, the ladder, then each pose its rig names. The ladder only for a
    /// member that states its `height`, the one a use can set a size on; the full form alone for a text that does not
    /// read as a cast member.
    public static func takes(in text: String) -> [Take] {
        guard let read = try? CastMemberFile(name: "member", text: text) else { return [.full] }
        return [.full] + (read.height == nil ? [] : ladder.map(Take.height)) + read.poses.filter { $0 != "rest" }.map(Take.pose)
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

    /// A row's takes and gestures, the same in both halves: Now's, then any Before has that Now does not, so a pose
    /// taken out is still seen beside the drawing that had it. A half lacking a take draws the engine's refusal.
    public static func row(before: String?, now: String?) -> (takes: [Take], gestures: [String], played: [Played]) {
        func union<T: Hashable>(_ a: [T], _ b: [T]) -> [T] { a + b.filter { !a.contains($0) } }
        let takes = union(now.map(takes(in:)) ?? [.full], before.map(takes(in:)) ?? [])
        return (takes, union(now.map(gestures(in:)) ?? [], before.map(gestures(in:)) ?? []),
                union(now.map(played(in:)) ?? [], before.map(played(in:)) ?? []))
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

    /// What a take on `ground` is drawn with: the setting round the member, and the look.
    public static func drawing(_ take: Take, on ground: Ground, scene: URL, styles: URL?, play: String? = nil, visit: String? = nil,
                               wear: FaceWear = FaceWear()) -> (setting: CastMemberDocument.Setting, look: CastMemberDocument.Look) {
        var look = CastMemberDocument.Look(play: play, visit: visit, wear: wear)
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
                            wear: FaceWear = FaceWear(), bake: BakeExtent = .whole) -> Result<LoadedScene, LoadFailure> {
        let (setting, look) = drawing(take, on: ground, scene: scene, styles: styles, play: play, visit: visit, wear: wear)
        return CastMemberDocument.draw(text: text, at: file, in: setting, look: look, bake: bake)
    }

    /// The face a member's full form wears as `text` draws it on `ground` with `wear` laid over it, for the Face
    /// section; nil where the member wears none or the text does not draw.
    public static func face(text: String, file: URL, on ground: Ground, scene: URL, styles: URL?, wear: FaceWear) -> FaceListing? {
        guard case .success(let loaded) = draw(.full, text: text, file: file, on: ground, scene: scene, styles: styles, wear: wear, bake: .later)
        else { return nil }
        return loaded.drawing.faces.first { $0.form == nil }
    }

    /// What a picture is kept by: the member's file, its bytes, the ground, the face it wears and the take at the size
    /// it is drawn.
    public struct Key: Hashable, Sendable {
        public let file: String
        public let bytes: String
        public let ground: Ground
        public let wear: FaceWear
        public let take: Take
        /// The picture's height in pixels.
        public let pixels: Int

        public init(file: URL, text: String?, ground: Ground, wear: FaceWear = FaceWear(), take: Take, pixels: Int) {
            self.file = file.standardizedFileURL.path
            self.bytes = text.map { SHA256.hash(data: Data($0.utf8)).prefix(16).map { String(format: "%02x", $0) }.joined() } ?? ""
            self.ground = ground
            self.wear = wear
            self.take = take
            self.pixels = pixels
        }
    }
}
