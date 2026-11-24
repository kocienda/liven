// What a prompt's attachments say, apart from how they are drawn: the files standing on the entry before it is sent,
// a file's kind as its type first suggests it, and the words an attachment's chip and its block's header show.
import Foundation
import UniformTypeIdentifiers

/// The files attached to the prompt being typed, in the order they were attached. A file attached twice stands once.
public struct UnderlingAttachmentList: Equatable, Sendable {
    public private(set) var items: [Attachment] = []

    public init(_ items: [Attachment] = []) {
        items.forEach { add($0) }
    }

    public var isEmpty: Bool { items.isEmpty }

    /// Adds an attachment, unless a file at the same path stands already; true when it was added.
    @discardableResult
    public mutating func add(_ attachment: Attachment) -> Bool {
        let path = URL(fileURLWithPath: attachment.path).standardizedFileURL.path
        guard !items.contains(where: { URL(fileURLWithPath: $0.path).standardizedFileURL.path == path }) else { return false }
        items.append(attachment)
        return true
    }

    /// Takes the attachment with this id off.
    public mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    /// Everything attached, taken off: what a sent prompt carries.
    public mutating func take() -> [Attachment] {
        defer { items = [] }
        return items
    }
}

extension Attachment.Kind {
    /// The kind a file's type suggests: text for plain text and markdown, audio for sound and for a movie, an image,
    /// else a file. A host decides from there what it takes.
    public static func guess(for url: URL) -> Attachment.Kind {
        guard let type = UTType(filenameExtension: url.pathExtension) else { return .file }
        if type.conforms(to: .plainText) || type.identifier == "net.daringfireball.markdown" { return .text }
        if type.conforms(to: .audio) || type.conforms(to: .movie) || type.conforms(to: .audiovisualContent) { return .audio }
        if type.conforms(to: .image) { return .image }
        return .file
    }

    /// The kind's word on a chip and a header.
    public var word: String {
        switch self {
        case .text: return "Text"
        case .audio: return "Audio"
        case .image: return "Image"
        case .file: return "File"
        }
    }
}

/// The words of an attachment's chip on the entry and of its block's header in the transcript.
public enum UnderlingAttachmentText {
    /// The chip's words: the name, then the kind ("narration.txt · Text").
    public static func chip(_ attachment: Attachment) -> String {
        "\(attachment.name) \(UnderlingEndLine.separator) \(attachment.kind.word)"
    }

    /// The header's words: the name, then what the host says of it, else the kind ("take.m4a 0:42").
    public static func header(_ attachment: Attachment, detail: String? = nil) -> String {
        let after = detail ?? attachment.kind.word
        return after.isEmpty ? attachment.name : "\(attachment.name) \(after)"
    }

    /// The remove button's accessibility words.
    public static func remove(_ attachment: Attachment) -> String {
        "Remove \(attachment.name)"
    }
}
