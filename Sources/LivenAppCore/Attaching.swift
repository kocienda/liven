// What Liven takes on the prompt as an attachment: a script, as text, a take, as anything with sound in it that
// AVFoundation reads, a recording or a movie's audio track, and a picture, as an image ImageIO reads, which goes with
// the prompt as a reference, read for its story and never its look (`Treatment`). A markdown file holding a
// `tugdiagram` figure, a Tug transcript, is a reference too, read as a document; any other text file is a script. A
// picture, a document or a video sent with nothing typed is imported (`Importing`), read and proposed about.
// Anything else is refused, and the entry links it in the prompt's text instead.
import AVFoundation
import ImageIO
import Foundation
import LivenKit
import Underling
import UniformTypeIdentifiers

public enum Attaching {
    /// The attachment a file makes on Liven's prompt, or nil when Liven takes no such file.
    public static func attachment(for url: URL) async -> Attachment? {
        var folder: ObjCBool = false
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), !folder.boolValue,
              FileManager.default.isReadableFile(atPath: url.path) else { return nil }
        switch Attachment.Kind.guess(for: url) {
        case .text:
            return Attachment(kind: isFigured(url) ? .file : .text, url: url)
        case .audio, .file:
            return await hasSound(url) ? Attachment(kind: .audio, url: url) : nil
        case .image:
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 else { return nil }
            return Attachment(kind: .image, url: url)
        }
    }

    /// Whether the file has sound AVFoundation can read: a recording AVAudioFile opens, or an asset with an audio track.
    static func hasSound(_ url: URL) async -> Bool {
        if let file = try? AVAudioFile(forReading: url), file.length > 0 { return true }
        let asset = AVURLAsset(url: url)
        guard let tracks = try? await asset.loadTracks(withMediaType: .audio) else { return false }
        return !tracks.isEmpty
    }

    /// Whether `url` is a markdown document holding a `tugdiagram` figure: a reference, read as a document, rather
    /// than a script. One test over the file's text, so a tile says which it is before anything is sent.
    public static func isFigured(_ url: URL) -> Bool {
        guard ReferenceReading.isDocument(url), let text = try? String(contentsOf: url, encoding: .utf8) else { return false }
        return TugDiagrams.holdsFigure(text)
    }

    /// The word under an attachment's tile: a script or a take is the narration, a picture or a document a reference.
    public static func role(of attachment: Attachment) -> String {
        switch attachment.kind {
        case .text, .audio: "Narration"
        case .image: "Reference"
        case .file: ReferenceReading.isDocument(attachment.url) ? "Reference" : ""
        }
    }

    /// What the strip says it would do with files dragged over it, each file's words joined: a script or a take is the
    /// narration, and a picture, a document or a video is imported.
    public static func offer(for urls: [URL]) -> String {
        urls.map { url in
            switch Attachment.Kind.guess(for: url) {
            case .text: isFigured(url) ? "Import \(url.lastPathComponent)" : "Narration from \(url.lastPathComponent)"
            case .audio: isVideo(url) ? "Import \(url.lastPathComponent)" : "Narration from \(url.lastPathComponent)"
            case .image: "Import \(url.lastPathComponent)"
            case .file: "Link to \(url.lastPathComponent)"
            }
        }.joined(separator: " · ")
    }

    /// Whether a file's type is a movie rather than sound alone, by its name: what the strip can say while a drag is
    /// over it, before anything is opened.
    public static func isVideo(_ url: URL) -> Bool {
        UTType(filenameExtension: url.pathExtension)?.conforms(to: .movie) ?? false
    }
}
