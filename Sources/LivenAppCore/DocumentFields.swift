// What the inspector's Document pane shows and writes: the canvas size, the frame rate and the scene's end, each one
// edit named for Undo, and the words for the scene's length and for a scene the app cannot write.

import Foundation
import LivenKit

/// A time as a field holds it: seconds, a beat's name, or a beat and an offset (`"snap+0.3"`), as the file says it.
public enum TimeText {
    /// What a field's text writes: a number when the text is one, and otherwise the text, which the engine reads as a
    /// beat. Only digits are a number: `Double` would also read `inf` and `0x10`, which are misspelled beats.
    public static func value(_ text: String) -> Any {
        let s = text.trimmingCharacters(in: .whitespaces)
        let digits = s.hasPrefix("-") ? s.dropFirst() : Substring(s)
        let plain = !digits.isEmpty && digits.allSatisfy { $0 == "." || ($0.isASCII && $0.isNumber) }
        if plain, let n = Double(s) { return n }
        return s
    }

    /// A value of the file as a field shows it: `4.2`, `4`, `snap+0.3`; nothing for a value that is no time.
    public static func text(_ value: Any?) -> String {
        switch value {
        case let s as String: return s
        case let n as Int where type(of: value!) == Int.self: return String(n)
        case let x as Double: return seconds(x)
        default: return ""
        }
    }

    /// Seconds to at most three places, with no zeros trailing: `4`, `4.2`, `0.133`.
    public static func seconds(_ t: Double) -> String {
        var s = String(format: "%.3f", t)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s == "-0" ? "0" : s
    }
}

public enum DocumentFields {
    /// Canvas: `size` set to these pixels, added where the file relied on the default. The shapes are not moved.
    public static func canvas(width: Int, height: Int) -> Edit {
        Edit("Stage Size") { try SceneText.setSize(&$0, width: width, height: height) }
    }

    /// Frame Rate: `fps` set to a rate of the pop-up, as `FrameRate.written` writes it. The file's own rate is
    /// already what the file says, so choosing it writes nothing.
    public static func frameRate(_ rate: FrameRate) -> Edit {
        Edit("Tempo") { file in
            guard !rate.isFiles else { return }
            try file.set(rate.written, at: "fps")
        }
    }

    /// End: `end` set to what was typed, a number or a beat; emptied, the key is removed, which the engine refuses
    /// where a shape never leaves.
    public static func end(_ text: String) -> Edit {
        Edit("End") { file in
            if text.trimmingCharacters(in: .whitespaces).isEmpty {
                if file.value(at: "end") != nil { try file.remove(at: "end") }
            } else {
                try file.set(TimeText.value(text), at: "end")
            }
        }
    }

    /// `end` as the file says it, or nothing where it leaves the end to the shapes.
    public static func end(in file: SceneFile) -> String {
        TimeText.text(file.value(at: "end"))
    }

    /// How long the scene runs: "4.2 s · 127 frames".
    public static func length(until: Double, frames: Int) -> String {
        "\(TimeText.seconds(until)) s · \(frames) frame\(frames == 1 ? "" : "s")"
    }

    /// Shutter: the top-level `shutter`, 0 to 1; 0 takes the key away, which is one instant a frame.
    public static func shutter(_ open: Double) -> Edit {
        Edit("Shutter") { file in
            let open = min(1, max(0, (open * 100).rounded() / 100))
            if open == 0 {
                if file.value(at: "shutter") != nil { try file.remove(at: "shutter") }
            } else {
                try file.set(open, at: "shutter")
            }
        }
    }

    /// Samples: the top-level `samples`, held to 2 to 32; the default, 8, takes the key away.
    public static func samples(_ count: Int) -> Edit {
        Edit("Samples") { file in
            let count = min(Shutter.sampleRange.upperBound, max(Shutter.sampleRange.lowerBound, count))
            if count == Shutter.defaultSamples {
                if file.value(at: "samples") != nil { try file.remove(at: "samples") }
            } else {
                try file.set(count, at: "samples")
            }
        }
    }

    /// What the Document pane says once under the shutter's fields: the Stage does not play it.
    public static let shutterNote = "The shutter blurs what is written: movies, frames and stills. The Stage plays one picture a frame."

    /// The style the scene is drawn in: "tug · built-in", "paper · paper.toml".
    public static func style(_ style: Style) -> String {
        "\(style.name) · \(style.file?.lastPathComponent ?? "built-in")"
    }

    /// Why the pane's controls write nothing for this scene, or nil when they do: a scene with no `SceneFile` (a
    /// `.json` one), or a file that does not read as it stands. A pile's size, rate and style are written as a
    /// scene's are; its times are the timeline's. A movie still `opening` has nothing to change until it has read.
    public static func unwritable(file: SceneFile?, drawing: Drawing?, failure: String?, opening: Bool = false) -> String? {
        if drawing == nil, opening { return "The movie is opening." }
        if drawing == nil { return "The movie did not open, so there is nothing to change." }
        if failure != nil { return "The file does not read as it stands. Fix it in the text to change it here." }
        if file == nil { return "A .json movie is shown and not changed here." }
        return nil
    }
}
