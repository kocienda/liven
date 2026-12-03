// A script brought in a format other than plain text: RTF, Word and PDF read for their text, and a caption file (SRT,
// WebVTT) read for its lines with its timings dropped. What each gives is the plain text `<movie>.script.md` holds, a
// paragraph a block of prose and a blank line between, so the Script and the words made from it read it as a script
// written by hand is read.
import AppKit
import Foundation
import LivenKit
import PDFKit
import Underling

public enum ScriptFormats {
    /// The documents read for their text.
    static let documents: Set<String> = ["rtf", "doc", "docx", "pdf"]
    /// The caption files read for their lines.
    static let captions: Set<String> = ["srt", "vtt"]

    /// Whether a file is a script in one of these formats, by its extension.
    public static func isScript(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        return documents.contains(ext) || captions.contains(ext)
    }

    /// A script's text as `<movie>.script.md` holds it: a file in one of these formats converted, any other read as
    /// UTF-8 as it stands.
    public static func text(of url: URL) throws -> String {
        let ext = url.pathExtension.lowercased()
        if captions.contains(ext) { return captionText(try String(contentsOf: url, encoding: .utf8)) }
        if ext == "pdf" {
            guard let pdf = PDFDocument(url: url) else { throw LivenError("\(url.lastPathComponent) is not a PDF Liven can read") }
            return pdfText((0..<pdf.pageCount).compactMap { pdf.page(at: $0)?.string })
        }
        if documents.contains(ext) {
            let type: NSAttributedString.DocumentType = ext == "rtf" ? .rtf : ext == "doc" ? .docFormat : .officeOpenXML
            let read = try NSAttributedString(url: url, options: [.documentType: type], documentAttributes: nil)
            return paragraphs(read.string)
        }
        return try String(contentsOf: url, encoding: .utf8)
    }

    /// A word processor's text, where each line is a paragraph: every line that holds anything a paragraph of its own.
    static func paragraphs(_ text: String) -> String {
        let lines = text.components(separatedBy: CharacterSet(charactersIn: "\n\r\u{2028}\u{2029}"))
            .map { $0.replacingOccurrences(of: "\u{FFFC}", with: "").trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.isEmpty ? "" : lines.joined(separator: "\n\n") + "\n"
    }

    /// A PDF's pages, where a line is a line of the page and not a paragraph: lines joined into paragraphs, one ending
    /// at a blank line, at a page's end, or at a sentence's end on a line short of the page's measure. A line ending
    /// in a hyphen is joined to the next with no space.
    static func pdfText(_ pages: [String]) -> String {
        var out: [String] = []
        for page in pages {
            let lines = page.components(separatedBy: CharacterSet(charactersIn: "\n\r\u{2028}\u{2029}"))
                .map { $0.trimmingCharacters(in: .whitespaces) }
            let measure = lines.map(\.count).max() ?? 0
            var paragraph = ""
            func end() {
                if !paragraph.isEmpty { out.append(paragraph) }
                paragraph = ""
            }
            for line in lines {
                guard !line.isEmpty else { end(); continue }
                if paragraph.isEmpty { paragraph = line } else if paragraph.hasSuffix("-") { paragraph += line } else { paragraph += " " + line }
                if TakeScript.endsSentence(line), Double(line.count) < Double(measure) * 0.8 { end() }
            }
            end()
        }
        return out.isEmpty ? "" : out.joined(separator: "\n\n") + "\n"
    }

    /// A caption file's lines as a script: each cue's text with its tags and speaker dashes taken off, its index,
    /// timings, header and notes dropped, and the cues set as paragraphs by the rule a script made from a take is.
    public static func captionText(_ text: String) -> String {
        let blocks = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n\n")
        var cues: [Narration.Word] = []
        for block in blocks {
            let lines = block.split(separator: "\n").map { $0.trimmingCharacters(in: .whitespaces) }
            // A block with no timing is the header, a note, a style or a stray line.
            guard let timing = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let ends = lines[timing].components(separatedBy: "-->")
            let start = seconds(ends[0]) ?? cues.last?.end ?? 0
            let end = seconds(ends.count > 1 ? ends[1] : "") ?? start
            let said = lines[(timing + 1)...].map(cleaned).filter { !$0.isEmpty }.joined(separator: " ")
            if !said.isEmpty { cues.append(Narration.Word(said, start, end, heard: true)) }
        }
        return TakeScript.text(cues)
    }

    /// A cue line with its markup taken off: tags, a speaker's dash, and the common entities.
    static func cleaned(_ line: String) -> String {
        var text = line.replacingOccurrences(of: "<[^>]*>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "\\{[^}]*\\}", with: "", options: .regularExpression)
        for (entity, char) in [("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&nbsp;", " "), ("&quot;", "\""), ("&#39;", "'")] {
            text = text.replacingOccurrences(of: entity, with: char)
        }
        text = text.trimmingCharacters(in: .whitespaces)
        while text.hasPrefix("-") || text.hasPrefix("–") || text.hasPrefix("—") { text = String(text.dropFirst()).trimmingCharacters(in: .whitespaces) }
        return text.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
    }

    /// A cue time, `hh:mm:ss,mmm` or `mm:ss.mmm`, in seconds; the first word of `text` is read and the rest ignored.
    static func seconds(_ text: String) -> Double? {
        guard let word = text.split(separator: " ").first else { return nil }
        let parts = word.replacingOccurrences(of: ",", with: ".").split(separator: ":").map { Double($0) }
        guard !parts.isEmpty, parts.allSatisfy({ $0 != nil }) else { return nil }
        return parts.reduce(0) { $0 * 60 + $1! }
    }
}
