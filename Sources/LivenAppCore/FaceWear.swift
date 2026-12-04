// A face set only to look at: the expression, the parts' states, the gaze and the head's tilt a cast member is drawn
// wearing in its own window and in the Audition, written to no file. It is held as the one table a movie's sprite
// writes its face in, `expression`, `face` and `head`, so `Facing`'s edits make it exactly as they make a sprite's, the
// fewest keys that say it; the engine lays the table on the member's use (`loadDrawing(castMember:wearing:)`).

import Foundation
import LivenKit

public struct FaceWear: Hashable, Sendable {
    /// Where the table stands in the text it is held as: the address `Facing`'s edits are made at.
    public static let use: SceneFile.Address = "wear"
    private static let empty = "[wear]\n"

    /// The table as TOML text, which is what makes two settings the same.
    public let text: String

    /// The member's own resting face: nothing laid over it.
    public init() { text = Self.empty }

    private init(text: String) { self.text = text }

    /// The text as a file `Facing`'s edits can be made on.
    public var file: SceneFile {
        (try? SceneFile(text: text)) ?? (try! SceneFile(text: Self.empty))
    }

    /// The keys laid on the use: `expression`, `face` and `head`, each where it is set.
    public var keys: [String: Any] { file.value(at: Self.use) as? [String: Any] ?? [:] }

    /// Whether it lays nothing over the member's resting face.
    public var isRest: Bool { keys.isEmpty }

    /// The setting with `edit` made on it; as it was where the edit is refused. One that comes to nothing is the
    /// resting face, whatever text the edits left.
    public func applying(_ edit: Edit) -> FaceWear {
        var file = self.file
        do { try edit.make(&file) } catch { return self }
        let next = FaceWear(text: file.text)
        return next.isRest ? FaceWear() : next
    }
}
