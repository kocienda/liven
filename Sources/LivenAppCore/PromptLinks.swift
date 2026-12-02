// What a prompt's links are sent as. The prompt's text goes with each link written as its path in backticks
// (`UnderlingLinks.plain`). Through Claude Code that is all: the model reads a file with its own tools when the
// request needs it. The Anthropic API connection has no tool that reads a file, so each linked text file's words and
// each linked picture go with the request, and a link to anything else refuses the prompt. A link to nothing refuses it
// through either connection. Every problem is said at once, as `ScriptMentions.definitions` says the `#` mentions'.
import CoreGraphics
import Foundation
import ImageIO
import LivenKit
import Underling
import UniformTypeIdentifiers

public enum PromptLinks {
    /// The most text a linked file may hold to be sent through the API: 256 KB.
    public static let textLimit = 256 * 1024
    /// The longest side a linked picture is sent at.
    public static let pictureSide = 2576
    /// The most bytes a linked picture may be sent in; past it a PNG is tried as a JPEG.
    public static let pictureBytes = 5_000_000
    /// The JPEG qualities tried in turn on a picture too large as a PNG.
    static let jpegQualities: [Double] = [0.85, 0.7, 0.5]
    /// How much of a file's start is read for a NUL, which says it is not text.
    static let sniff = 8 * 1024

    /// A linked file and what goes with the request of it.
    public struct Linked: Equatable, Sendable {
        public enum Kind: Equatable, Sendable {
            /// A text file's words, sent through the API.
            case text(String)
            /// A picture, sent through the API as an image block.
            case picture(Data, mediaType: String)
            /// Named by its path alone, which Claude Code reads with its tools.
            case named
        }

        public let url: URL
        public let kind: Kind

        public init(url: URL, kind: Kind) {
            self.url = url
            self.kind = kind
        }
    }

    /// What is sent: the text with each link as its path in backticks, and each linked file once, in the order linked.
    public struct Sent: Equatable {
        public let text: String
        public let files: [Linked]
    }

    /// Every link the prompt cannot send, each on its line.
    public struct Problems: Error, Equatable, CustomStringConvertible {
        public var problems: [String]
        public var description: String {
            (problems.count == 1 ? "The prompt links a file that cannot be sent, so nothing was sent:"
                : "The prompt links \(problems.count) files that cannot be sent, so nothing was sent:")
                + "\n" + problems.map { "- \($0)" }.joined(separator: "\n")
        }
    }

    /// The prompt's links read for the connection; throws every problem at once.
    public static func read(_ prompt: String, connection: AIConnectionKind) throws -> Sent {
        var seen = Set<String>()
        let urls = UnderlingLinks.ranges(in: prompt).map(\.url).filter { seen.insert($0.standardizedFileURL.path).inserted }
        var files: [Linked] = []
        var problems: [String] = []
        for url in urls {
            let name = "`\(url.lastPathComponent)`"
            var folder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder) else {
                problems.append("\(name) is linked, but nothing is there now.")
                continue
            }
            if connection == .claudeCode {
                files.append(Linked(url: url, kind: .named))
                continue
            }
            if folder.boolValue {
                problems.append("\(name) is a folder, which the Anthropic API connection cannot read; Claude Code can.")
                continue
            }
            switch read(file: url) {
            case .success(let kind): files.append(Linked(url: url, kind: kind))
            case .failure(let problem): problems.append("\(name) \(problem.words)")
            }
        }
        guard problems.isEmpty else { throw Problems(problems: problems) }
        return Sent(text: UnderlingLinks.plain(prompt), files: files)
    }

    /// Why one file cannot go through the API.
    enum Problem: Error {
        case neither, tooLong, tooLarge

        var words: String {
            switch self {
            case .neither: "is neither text nor a picture, which is all the Anthropic API connection can read."
            case .tooLong: "is more than 256 KB of text."
            case .tooLarge: "is a picture too large to send even as a JPEG."
            }
        }
    }

    /// A file as the API is sent it: a picture, else text, else refused.
    static func read(file url: URL) -> Result<Linked.Kind, Problem> {
        if ReferenceReading.isImage(url), let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let image = CGImageSourceCreateImageAtIndex(source, 0, nil) {
            guard let picture = picture(image) else { return .failure(.tooLarge) }
            return .success(.picture(picture.data, mediaType: picture.mediaType))
        }
        guard let data = try? Data(contentsOf: url) else { return .failure(.neither) }
        guard !data.prefix(sniff).contains(0), let text = String(data: data, encoding: .utf8) else { return .failure(.neither) }
        guard data.count <= textLimit else { return .failure(.tooLong) }
        return .success(.text(text))
    }

    /// A picture at the longest side the API takes: a PNG where it fits in `pictureBytes`, else the first JPEG that
    /// does; nil where none does.
    static func picture(_ image: CGImage) -> (data: Data, mediaType: String)? {
        guard let scaled = PromptFrame.scaled(image, longest: pictureSide) else { return nil }
        if let png = encode(scaled, as: .png), png.count <= pictureBytes { return (png, "image/png") }
        for quality in jpegQualities {
            if let jpeg = encode(scaled, as: .jpeg, quality: quality), jpeg.count <= pictureBytes { return (jpeg, "image/jpeg") }
        }
        return nil
    }

    static func encode(_ image: CGImage, as type: UTType, quality: Double? = nil) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil) else { return nil }
        let options = quality.map { [kCGImageDestinationLossyCompressionQuality: $0] as CFDictionary }
        CGImageDestinationAddImage(destination, image, options)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }

    /// The prompt with each link replaced by as many spaces as it is long, so a `#`, `!` or `&` inside a path is never
    /// read as a mention, and every other place stays where it was.
    public static func blanked(_ prompt: String) -> String {
        let string = NSMutableString(string: prompt)
        for link in UnderlingLinks.ranges(in: prompt) {
            string.replaceCharacters(in: link.range, with: String(repeating: " ", count: link.range.length))
        }
        return string as String
    }
}

/// What a click on a link chip in the transcript opens: a scene as a document, a cast member as Edit Cast Member opens
/// one, and anything else, a folder among them, as the Finder would.
public enum LinkOpening: Equatable {
    case scene
    case castMember
    case other

    public static func target(of url: URL) -> LinkOpening {
        var folder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), !folder.boolValue else { return .other }
        if url.pathExtension.lowercased() == SceneFiles.own { return .scene }
        if SceneFiles.isScene(url) { return CastMemberFile.isCastMember(url) ? .castMember : .scene }
        return .other
    }
}
