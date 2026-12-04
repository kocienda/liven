// `#` in the prompt: one list of the cast's names, the script and its shots, in that order. The cast is
// `CastCompletion`'s and the script and shots `ScriptCompletion`'s; this provider merges them and says which one a
// chip names. A member and a shot of the same name are both offered: choosing the shot writes `#<name>` and choosing
// the member writes `#cast:<name>`, drawn as the chip `#<name>`, so a sent prompt is never ambiguous; a bare name
// that is both names the shot, as it did before the cast came to `#`.
import CoreGraphics
import Foundation
import Underling

/// The prompt's `#` provider over the cast, the script and the shots.
public final class MentionCompletion: UnderlingCompletionProvider {
    public let cast: CastCompletion
    /// The script and the shots; nil in a cast member's window, whose `#` lists the cast alone.
    public let script: ScriptCompletion?

    public init(cast: CastCompletion, script: ScriptCompletion?) {
        self.cast = cast
        self.script = script
    }

    /// Set by the entry; the cast says through it when a fresh read of its folders changed it.
    public var onChange: (() -> Void)? {
        didSet { cast.onChange = onChange }
    }

    /// What a member's mention starts with where its name is also a shot's.
    public static let castPrefix = "cast:"
    public static let castSection = "Cast"

    public var trigger: Character { "#" }
    public var sections: [String] { [Self.castSection] + (script?.sections ?? []) }

    /// The cast's members first, under one Cast heading, each with its kind, its part and its note; then the script
    /// and the shots.
    public func items() -> [UnderlingCompletionItem] {
        let members = cast.entries().map { entry in
            var detail = "\(entry.kind.word) · \(entry.part.title)"
            if let note = entry.note { detail += " · \(note)" }
            return UnderlingCompletionItem(name: entry.name, detail: detail, section: Self.castSection)
        }
        return members + (script?.items() ?? [])
    }

    /// The names a bare `#<name>` gives to the shots before the cast: its shots' and its scenes'.
    private var shotNames: Set<String> { Set((script?.shots?.shots.map(\.name) ?? []) + (script?.shots?.scenes.map(\.name) ?? [])) }

    public func knows(_ name: String) -> Bool {
        if name.hasPrefix(Self.castPrefix) { return cast.knows(String(name.dropFirst(Self.castPrefix.count))) }
        return script?.knows(name) == true || cast.knows(name)
    }

    /// Letters and digits of any case, `-`, `_`, `.` and `:`, so a picture's name and a mention of lines both stand.
    public func isNameCharacter(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.alphanumerics.contains(scalar) || c == 0x2D || c == 0x5F || c == 0x2E || c == 0x3A
    }

    public func previewFrames(for item: UnderlingCompletionItem, side: CGFloat, scale: CGFloat) -> [CGImage] {
        item.section == Self.castSection ? cast.previewFrames(for: item, side: side, scale: scale) : []
    }

    /// A member written `#cast:<name>` shows as its name; kept lines as the lines they name now.
    public func title(of name: String) -> String? {
        name.hasPrefix(Self.castPrefix) ? String(name.dropFirst(Self.castPrefix.count)) : script?.title(of: name)
    }

    /// Kept lines whose words are gone.
    public func caution(of name: String) -> Bool {
        script?.caution(of: name) ?? false
    }

    /// Kept lines' words.
    public func tip(of name: String) -> String? {
        script?.tip(of: name)
    }

    /// The script's own ranking where it has one: lines typed by number, a run after `..`, a shot's parts after `:`.
    public func ranked(for query: String) -> [UnderlingCompletionItem]? {
        script?.ranked(for: query)
    }

    /// The script's chips and the cast's, merged in order; a trailing `.` or `:` is the sentence's and stays outside.
    public func chipRanges(in text: String) -> [NSRange]? {
        let string = text as NSString
        var chips = script?.chipRanges(in: text) ?? []
        var at = 0
        while at < string.length {
            guard string.character(at: at) == 0x23, UnderlingCompletion.opens(string, before: at) else { at += 1; continue }
            var end = at + 1
            while end < string.length, isNameCharacter(string.character(at: end)) { end += 1 }
            var nameEnd = end
            while nameEnd > at + 1, [0x2E, 0x3A].contains(string.character(at: nameEnd - 1)) { nameEnd -= 1 }
            let range = NSRange(location: at, length: nameEnd - at)
            if nameEnd > at + 1, !chips.contains(where: { NSIntersectionRange($0, range).length > 0 || $0.location == at }),
               cast.knows(title(of: string.substring(with: NSRange(location: at + 1, length: nameEnd - at - 1)))
                          ?? string.substring(with: NSRange(location: at + 1, length: nameEnd - at - 1))) {
                chips.append(range)
            }
            at = max(end, at + 1)
        }
        return chips.sorted { $0.location < $1.location }
    }

    /// A member whose name is also a shot's or a scene's is written `#cast:<name>`; everything else as usual.
    public func acceptance(of item: UnderlingCompletionItem, replacing range: NSRange, in text: String,
                           descending: Bool) -> UnderlingCompletionAcceptance? {
        guard item.section == Self.castSection else { return script?.acceptance(of: item, replacing: range, in: text, descending: descending) }
        guard shotNames.contains(item.name) else { return nil }
        let written = UnderlingCompletionItem(name: Self.castPrefix + item.name, detail: item.detail, section: item.section)
        return .init(edit: UnderlingCompletion.accept(written, replacing: range, in: text, trigger: trigger))
    }
}
