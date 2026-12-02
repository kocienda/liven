// Where a scene's transcript is kept: never beside the scene or in it, but in Liven's Application Support folder,
// one folder per scene under `Transcripts/`, named by a hash of the scene's standardized path. The folder holds the
// transcript as JSON, the pictures its image blocks show (copied in, since what drew them keeps them in a temporary
// folder removed at quit), the pictures pasted on the prompt with no file behind them, kept under `pasted/` so a
// link can name them, and a small file naming the scene's path for a person looking in the folder.
// Beside the transcript is the conversation each connection needs to go on with it: the Claude Code session's id and
// the API's message history, and the scene's own AI settings and allow rules (`SceneAI`). A scene saved under another
// name starts with a copy of its folder, settings and all, with the old scene's path named as one the conversation
// has left (`Conversation.formerScenes`) and the allow rules that named it naming the new one; Clear Transcript
// removes it, and the scene goes back to the defaults.

import Underling
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct TranscriptStore {
    /// The folder each scene's folder is made in.
    public var root: URL

    public init(root: URL = TranscriptStore.standardRoot) {
        self.root = root
    }

    /// `~/Library/Application Support/Liven/Transcripts`, the folder named for the running app (`Product`).
    public static var standardRoot: URL { standardRoot() }

    /// The transcripts folder of the app named `product`.
    public static func standardRoot(product: String = Product.name) -> URL {
        Product.support(product: product).appendingPathComponent("Transcripts", isDirectory: true)
    }

    static let transcriptName = "transcript.json"
    static let conversationName = "conversation.json"
    static let aiName = "ai.json"
    static let sceneName = "scene.txt"
    static let picturesName = "pictures"
    static let pastedName = "pasted"

    /// A scene's folder name: the hash of its standardized path, so the same file is the same folder however it was
    /// reached.
    public static func key(_ scene: URL) -> String {
        let digest = SHA256.hash(data: Data(scene.standardizedFileURL.path.utf8))
        return digest.prefix(16).map { String(format: "%02x", $0) }.joined()
    }

    public func folder(for scene: URL) -> URL {
        root.appendingPathComponent(Self.key(scene), isDirectory: true)
    }

    public func transcriptFile(for scene: URL) -> URL {
        folder(for: scene).appendingPathComponent(Self.transcriptName)
    }

    public func picturesFolder(for scene: URL) -> URL {
        folder(for: scene).appendingPathComponent(Self.picturesName, isDirectory: true)
    }

    /// Where a picture pasted on the scene's prompt with no file behind it is kept, for its link to name.
    public func pastedFolder(for scene: URL) -> URL {
        folder(for: scene).appendingPathComponent(Self.pastedName, isDirectory: true)
    }

    /// A pasted picture kept as a PNG of its own under the scene's pasted folder, named afresh; throws where the data
    /// is no picture ImageIO reads or the file cannot be written.
    public func keepPasted(_ data: Data, for scene: URL) throws -> URL {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw CocoaError(.fileReadCorruptFile) }
        let folder = pastedFolder(for: scene)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appendingPathComponent(UUID().uuidString + ".png")
        guard let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { throw CocoaError(.fileWriteUnknown) }
        return file
    }

    /// A prompt with each link to a file under one folder linking the same file under another.
    static func relinking(_ prompt: String, from old: String, to new: String) -> String {
        let string = prompt as NSString
        var out = "", at = 0
        for link in UnderlingLinks.ranges(in: prompt) {
            out += string.substring(with: NSRange(location: at, length: link.range.location - at))
            let path = link.url.standardizedFileURL.path
            out += path.hasPrefix(old + "/")
                ? UnderlingLinks.text(for: URL(fileURLWithPath: new + path.dropFirst(old.count)))
                : string.substring(with: link.range)
            at = NSMaxRange(link.range)
        }
        return out + string.substring(from: at)
    }

    /// The transcript kept for the scene; an empty one when none is kept or what is kept does not read.
    public func load(for scene: URL) -> Transcript {
        guard let data = try? Data(contentsOf: transcriptFile(for: scene)),
              let transcript = try? JSONDecoder().decode(Transcript.self, from: data) else { return Transcript() }
        return transcript
    }

    /// The transcript with its pictures in the scene's folder: each image block's picture that is not there yet is
    /// copied in, and the block shows the copy. A picture already gone is left as it was, for the block to say so.
    public func keepingPictures(_ transcript: Transcript, for scene: URL) -> Transcript {
        let pictures = picturesFolder(for: scene)
        var kept = transcript
        for t in kept.turns.indices {
            for b in kept.turns[t].blocks.indices {
                guard case .tool(var call) = kept.turns[t].blocks[b].kind,
                      case .image(let path)? = call.presentation?.body else { continue }
                let source = URL(fileURLWithPath: path)
                guard source.deletingLastPathComponent().standardizedFileURL.path != pictures.standardizedFileURL.path,
                      FileManager.default.fileExists(atPath: path) else { continue }
                let copy = pictures.appendingPathComponent(Self.pictureName(call.id, source.pathExtension))
                do {
                    try FileManager.default.createDirectory(at: pictures, withIntermediateDirectories: true)
                    if FileManager.default.fileExists(atPath: copy.path) { try FileManager.default.removeItem(at: copy) }
                    try FileManager.default.copyItem(at: source, to: copy)
                } catch {
                    continue
                }
                call.presentation?.body = .image(path: copy.path)
                kept.turns[t].blocks[b].kind = .tool(call)
            }
        }
        return kept
    }

    /// A picture's name in the folder: the call's id, made safe for a file name, with the picture's own extension.
    static func pictureName(_ id: String, _ ext: String) -> String {
        let safe = String(id.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" ? $0 : "_" })
        return (safe.isEmpty ? "picture" : safe) + "." + (ext.isEmpty ? "png" : ext)
    }

    /// Writes the transcript for the scene, its pictures copied in first, and gives back what was written. A turn
    /// still running is written as stopped, since nothing will finish it once the app has quit. An empty transcript
    /// writes nothing.
    @discardableResult
    public func save(_ transcript: Transcript, for scene: URL, at now: Date = Date()) throws -> Transcript {
        guard !transcript.turns.isEmpty else { return transcript }
        var saved = keepingPictures(transcript, for: scene)
        saved.finish(.stopped, at: now)
        let folder = folder(for: scene)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(saved).write(to: transcriptFile(for: scene), options: .atomic)
        try Data((scene.standardizedFileURL.path + "\n").utf8)
            .write(to: folder.appendingPathComponent(Self.sceneName), options: .atomic)
        return saved
    }

    /// The conversation kept for the scene; an empty one when none is kept.
    public func loadConversation(for scene: URL) -> Conversation {
        let file = folder(for: scene).appendingPathComponent(Self.conversationName)
        guard let data = try? Data(contentsOf: file),
              let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return Conversation() }
        return Conversation(claudeSession: object["claudeSession"] as? String,
                            claudeForks: object["claudeFork"] as? Bool ?? false,
                            apiHistory: object["apiHistory"] as? [[String: Any]] ?? [],
                            formerScenes: object["formerScenes"] as? [String] ?? [])
    }

    /// Writes the conversation beside the scene's transcript; nothing when there is none to go on with.
    public func saveConversation(_ conversation: Conversation, for scene: URL) throws {
        let file = folder(for: scene).appendingPathComponent(Self.conversationName)
        guard !conversation.isEmpty else {
            try? FileManager.default.removeItem(at: file)
            return
        }
        var object: [String: Any] = ["apiHistory": conversation.apiHistory]
        if let session = conversation.claudeSession {
            object["claudeSession"] = session
            if conversation.claudeForks { object["claudeFork"] = true }
        }
        if !conversation.formerScenes.isEmpty { object["formerScenes"] = conversation.formerScenes }
        guard JSONSerialization.isValidJSONObject(object) else { return }
        try FileManager.default.createDirectory(at: folder(for: scene), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]).write(to: file, options: .atomic)
    }

    /// The scene's own AI settings and allow rules; none when nothing is kept or what is kept does not read.
    public func loadSceneAI(for scene: URL) -> SceneAI {
        guard let data = try? Data(contentsOf: folder(for: scene).appendingPathComponent(Self.aiName)),
              let kept = try? JSONDecoder().decode(SceneAI.self, from: data) else { return SceneAI() }
        return kept
    }

    /// Writes the scene's AI settings beside its transcript; with none of its own, removes what was kept.
    public func saveSceneAI(_ ai: SceneAI, for scene: URL) throws {
        let file = folder(for: scene).appendingPathComponent(Self.aiName)
        guard !ai.isEmpty else {
            try? FileManager.default.removeItem(at: file)
            return
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try FileManager.default.createDirectory(at: folder(for: scene), withIntermediateDirectories: true)
        try encoder.encode(ai).write(to: file, options: .atomic)
        try Data((scene.standardizedFileURL.path + "\n").utf8)
            .write(to: folder(for: scene).appendingPathComponent(Self.sceneName), options: .atomic)
    }

    /// Save As…: the scene's folder copied to the new scene's, its pictures with it and the copy's blocks showing
    /// them there, and each prompt's links to its pasted pictures linking the copies. The copy's Claude Code session
    /// is marked to be forked, so the new scene's next prompt begins a
    /// conversation of its own from it rather than going on in the old scene's. A folder the new scene had is
    /// replaced; a scene with nothing kept copies nothing.
    public func copy(from scene: URL, to other: URL) throws {
        let source = folder(for: scene), target = folder(for: other)
        guard source.standardizedFileURL != target.standardizedFileURL,
              FileManager.default.fileExists(atPath: source.path) else { return }
        try? FileManager.default.removeItem(at: target)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: source, to: target)
        let old = picturesFolder(for: scene).standardizedFileURL.path, new = picturesFolder(for: other).standardizedFileURL.path
        var transcript = load(for: other)
        let pastedOld = pastedFolder(for: scene).standardizedFileURL.path, pastedNew = pastedFolder(for: other).standardizedFileURL.path
        for t in transcript.turns.indices {
            transcript.turns[t].prompt = Self.relinking(transcript.turns[t].prompt, from: pastedOld, to: pastedNew)
            for b in transcript.turns[t].blocks.indices {
                guard case .tool(var call) = transcript.turns[t].blocks[b].kind,
                      case .image(let path)? = call.presentation?.body, path.hasPrefix(old + "/") else { continue }
                call.presentation?.body = .image(path: new + path.dropFirst(old.count))
                transcript.turns[t].blocks[b].kind = .tool(call)
            }
        }
        try save(transcript, for: other)
        var conversation = loadConversation(for: other)
        if conversation.claudeSession != nil { conversation.claudeForks = true }
        // The conversation goes on about the new scene; the old one, named all through what came before, is a file
        // it has left, which every run is told of and kept from changing.
        let from = scene.standardizedFileURL.path, to = other.standardizedFileURL.path
        conversation.formerScenes = conversation.formerScenes.filter { $0 != from && $0 != to } + [from]
        try saveConversation(conversation, for: other)
        // Always Allow for This Movie's rules that named the old scene name the new one.
        var ai = loadSceneAI(for: other)
        if ai.allowed.contains(where: { $0.contains(from) }) {
            ai.allowed = ai.allowed.map { $0.replacingOccurrences(of: from, with: to) }
            try saveSceneAI(ai, for: other)
        }
    }

    /// Clear Transcript: the scene's folder removed, transcript, pictures, conversation and AI settings.
    public func clear(for scene: URL) {
        try? FileManager.default.removeItem(at: folder(for: scene))
    }
}

/// What a connection needs to go on with a scene's conversation after the app has quit.
public struct Conversation {
    /// The Claude Code session to resume.
    public var claudeSession: String?
    /// Whether `claudeSession` is another scene's, copied by Save As…, which the next prompt forks.
    public var claudeForks: Bool
    /// The API's messages so far.
    public var apiHistory: [[String: Any]]
    /// The scene files the conversation was about before Save As… moved it to this one, oldest first, by their
    /// standardized paths: what came before names them, and they are no longer the scene.
    public var formerScenes: [String]

    public init(claudeSession: String? = nil, claudeForks: Bool = false, apiHistory: [[String: Any]] = [], formerScenes: [String] = []) {
        self.claudeSession = claudeSession
        self.claudeForks = claudeForks
        self.apiHistory = apiHistory
        self.formerScenes = formerScenes
    }

    public var isEmpty: Bool { claudeSession == nil && apiHistory.isEmpty }
}
