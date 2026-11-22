// What the AI is told about what the user is looking at, with each prompt: the playhead's time, what is selected on
// the canvas, and one frame of the canvas at the playhead, so "make this one blue" and "that looks crowded" mean
// something. Both connections send the same context; only how the frame travels differs.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// The canvas as the user sees it when they send a prompt.
public struct PromptContext: Equatable, Sendable {
    /// The playhead, in seconds; none when the scene draws nothing.
    public var time: Double?
    /// The addresses of what is selected, as the file writes them: `shapes[7]`, `groups.cable`.
    public var selection: [String]
    /// The frame at the playhead, a PNG at a modest size (`PromptFrame`); none when it could not be drawn.
    public var frame: Data?
    /// What each `!name` the prompt mentions means, a paragraph each (`MotionMentions`).
    public var motions: [String]

    public init(time: Double? = nil, selection: [String] = [], frame: Data? = nil, motions: [String] = []) {
        self.time = time
        self.selection = selection
        self.frame = frame
        self.motions = motions
    }

    /// How a frame reaches the model: in the request beside the text, or as a file it is told to read.
    public enum Picture: Equatable {
        case attached
        case file(URL)
    }

    /// The lines that go before the prompt: the playhead, the selection, and where the frame is, if one goes.
    public func lines(picture: Picture? = nil) -> [String] {
        var lines: [String] = []
        if let time { lines.append("The playhead is at \(Self.seconds(time)) s.") }
        if selection.isEmpty {
            lines.append("Nothing is selected on the canvas.")
        } else {
            let names = selection.map { "`\($0)`" }.joined(separator: ", ")
            lines.append("Selected on the canvas: \(names). \"This\" or \"these\" in the request means \(selection.count == 1 ? "it" : "them").")
        }
        switch picture {
        case .attached:
            lines.append("The image is the canvas at the playhead, drawn as the scene stands now.")
        case .file(let url):
            lines.append("A picture of the canvas at the playhead, drawn as the scene stands now, is `\(url.path)`. Read it to see what the scene draws.")
        case nil:
            break
        }
        return lines
    }

    /// The prompt as the model gets it: the context, a blank line, then what the user typed, and after it what each
    /// motion it names means.
    public func text(before prompt: String, picture: Picture? = nil) -> String {
        let motion = motions.isEmpty ? [] : ["Motion named in this prompt:\n\n" + motions.joined(separator: "\n\n")]
        return (lines(picture: picture) + [prompt] + motion).joined(separator: "\n\n")
    }

    /// A time in seconds as a person writes it: `0`, `2.5`, `1.25`.
    static func seconds(_ t: Double) -> String {
        var s = String(format: "%.2f", t)
        while s.hasSuffix("0") { s.removeLast() }
        if s.hasSuffix(".") { s.removeLast() }
        return s
    }
}

/// The frame sent with a prompt: the image the engine draws at the playhead, as `liven still` draws it, scaled down so
/// its longer side is at most `longest` pixels. One frame at this size is what its cost in tokens buys.
public enum PromptFrame {
    public static let longest = 800

    /// The image's size once scaled: unchanged when it already fits, else its longer side at `longest`.
    public static func size(width: Int, height: Int, longest: Int = longest) -> (width: Int, height: Int) {
        let side = max(width, height)
        guard side > longest, side > 0 else { return (width, height) }
        let scale = Double(longest) / Double(side)
        return (max(1, Int((Double(width) * scale).rounded())), max(1, Int((Double(height) * scale).rounded())))
    }

    /// The image as a PNG at the modest size; nil if it cannot be drawn or written.
    public static func png(_ image: CGImage, longest: Int = longest) -> Data? {
        let (width, height) = size(width: image.width, height: image.height, longest: longest)
        var scaled = image
        if width != image.width || height != image.height {
            guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                  let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            ctx.interpolationQuality = .high
            ctx.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let made = ctx.makeImage() else { return nil }
            scaled = made
        }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(destination, scaled, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
