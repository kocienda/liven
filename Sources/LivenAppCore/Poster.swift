// A movie's poster frame: its top-level `poster`, the moment an exported movie shows as its picture in Finder,
// Quick Look and Photos, and, in a `.mov`, as its poster time. Score ▸ Set Poster Frame at Playhead writes it where
// the playhead stands, as the name of a marker the playhead stands on, so it follows the marker when the markers are
// retimed, and otherwise as seconds to two places; Clear Poster Frame takes it out. On the Score it is a tag on the
// ruler, which a drag or an arrow moves in the terms it is written in and Delete takes out. Each is one edit.

import Foundation
import LivenKit

public enum Poster {
    static let address = SceneFile.Address([.key("poster")])

    /// The poster's time as the file writes it, `3.6` or `connected`; nil where the movie writes none.
    public static func text(in file: SceneFile) -> String? {
        file.value(at: address).map { TimeText.text($0) }
    }

    /// The second the poster names; nil where the movie writes none, or names a marker it does not write.
    public static func time(in file: SceneFile) -> Double? {
        Stills.time(at: address, in: file)
    }

    /// Set Poster Frame at Playhead: the poster at `time`, written as a marker's name where a marker stands within
    /// half a frame of it at `fps`, else as seconds to two places, not below 0.
    public static func set(at time: Double, fps: Double, in file: SceneFile) -> Edit {
        let near = 0.5 / max(fps, 1)
        let marker = TimelineBeats.beats(in: file)
            .filter { abs($0.value - time) <= near }
            .min { abs($0.value - time) == abs($1.value - time) ? $0.key < $1.key : abs($0.value - time) < abs($1.value - time) }?.key
        return Edit("Set Poster Frame") { file in
            if let marker {
                try file.set(marker, at: address)
            } else {
                try file.set(Placing.hundredths(max(time, 0)), at: address)
            }
        }
    }

    /// Clear Poster Frame: the movie's `poster` taken out.
    public static let clear = Edit("Clear Poster Frame", needs: [address]) { try $0.remove(at: address) }

    /// Move Poster Frame: the poster `delta` seconds later, in the terms it is written in (a marker keeps its marker
    /// and changes the offset), not before 0.
    public static func move(by delta: Double, in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        guard file.value(at: address) != nil else { return .failure(Placing.Refusal(message: "The movie has no poster frame")) }
        return Stills.move(at: address, by: delta, in: file, title: "Move Poster Frame",
                           unread: "The poster frame is timed to something the file does not write: change it in the text")
    }

    /// Delete with the poster's tag selected: Clear Poster Frame.
    public static func remove(in file: SceneFile) -> Result<Edit, Placing.Refusal> {
        file.value(at: address) == nil ? .failure(Placing.Refusal(message: "The movie has no poster frame")) : .success(clear)
    }
}
