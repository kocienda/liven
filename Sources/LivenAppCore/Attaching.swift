// What Liven takes on the prompt as an attachment: a script, as text, a take, as anything with sound in it that
// AVFoundation reads, a recording or a movie's audio track, and a picture, as an image ImageIO reads, which goes with
// the prompt as a reference, read for its story and never its look (`Treatment`). A movie on the prompt stays a take;
// one is read as a reference only through Make Treatment from Reference…. Anything else is refused, with the words
// that say why.
import AVFoundation
import ImageIO
import Foundation
import Underling

public enum Attaching {
    /// The attachment a file makes on Liven's prompt, or nil when Liven takes no such file.
    public static func attachment(for url: URL) async -> Attachment? {
        var folder: ObjCBool = false
        guard url.isFileURL, FileManager.default.fileExists(atPath: url.path, isDirectory: &folder), !folder.boolValue,
              FileManager.default.isReadableFile(atPath: url.path) else { return nil }
        switch Attachment.Kind.guess(for: url) {
        case .text:
            return Attachment(kind: .text, url: url)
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

    /// What is said of a file Liven refused.
    public static func refusal(_ url: URL) -> String {
        "\(url.lastPathComponent) can’t be attached: the prompt takes a script as a text file, a take as a recording or a movie with sound, or a picture as a reference."
    }
}
