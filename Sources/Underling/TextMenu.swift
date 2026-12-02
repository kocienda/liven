// The Text menu as both editors answer it, the Script's text view and the prompt's: two actions on the responder chain,
// one for the twelve commands of `UnderlingTextCommands` and one for the line commands of `UnderlingLineEditing`,
// each menu item naming its command by its raw value in `representedObject`. Whichever editor has the keys answers
// them, so the menu reaches the Script or the prompt and is disabled where neither is first responder.
import AppKit

public enum UnderlingTextMenu {
    /// The action of a Text menu item that runs one of the twelve.
    public static let textAction = #selector(UnderlingScriptTextView.performTextCommand(_:))
    /// The action of a Text menu item that runs a line command.
    public static let lineAction = #selector(UnderlingScriptTextView.performLineCommand(_:))

    /// The command a Text menu item names.
    public static func textCommand(of sender: Any?) -> UnderlingTextCommands.Command? {
        ((sender as? NSMenuItem)?.representedObject as? String).flatMap(UnderlingTextCommands.Command.init(rawValue:))
    }

    /// The line command a Text menu item names.
    public static func lineCommand(of sender: Any?) -> UnderlingLineEditing.Command? {
        ((sender as? NSMenuItem)?.representedObject as? String).flatMap(UnderlingLineEditing.Command.init(rawValue:))
    }

    /// Edit's three variants, which both editors answer.
    public static let copyAsPlainText = #selector(UnderlingScriptTextView.copyAsPlainText(_:))
    public static let pasteAsQuote = #selector(UnderlingScriptTextView.pasteAsQuote(_:))
    public static let pasteAsPlainText = #selector(NSTextView.pasteAsPlainText(_:))

    /// The pasteboard the variants copy to and paste from: the general one, a private one in tests.
    nonisolated(unsafe) static var pasteboard = NSPasteboard.general

    /// Whether an editor can run a Text menu item or one of Edit's variants now; nil for any other item. Nothing runs
    /// where the text cannot be edited or an input method is composing; Un/Comment Lines needs a line comment, which
    /// markdown has none of; the case commands and Copy as Plain Text need a selection; a paste needs text to paste.
    static func validate(_ item: NSMenuItem, in textView: NSTextView) -> Bool? {
        switch item.action {
        case copyAsPlainText:
            return textView.selectedRange().length > 0
        case pasteAsQuote, pasteAsPlainText:
            return textView.isEditable && !textView.hasMarkedText() && pasteboard.string(forType: .string) != nil
        case textAction:
            guard let command = textCommand(of: item) else { return false }
            guard textView.isEditable, !textView.hasMarkedText(), UnderlingTextCommands.isAvailable(command) else {
                return false
            }
            if command == .makeUppercase || command == .makeLowercase { return textView.selectedRange().length > 0 }
            return true
        case lineAction:
            return lineCommand(of: item) != nil && textView.isEditable && !textView.hasMarkedText()
        default:
            return nil
        }
    }
}

extension NSTextView {
    /// What one of the twelve does to this text and its selection, with the soft wraps Add Line Breaks reads, the
    /// spans of `keep` left as they are by the case and quote commands.
    func textCommandEdit(_ command: UnderlingTextCommands.Command, keep: [NSRange] = []) -> UnderlingTextCommands.Edit? {
        let selection = selectedRange()
        let breaks = command == .addLineBreaks ? softWrapBreaks(touching: selection) : []
        return UnderlingTextCommands.edit(command, in: string, selection: selection, breaks: breaks, keep: keep)
    }

    /// Where the text view wraps the lines a selection touches now: the first character of each row that does not
    /// start a line.
    func softWrapBreaks(touching selection: NSRange) -> [Int] {
        guard let manager = layoutManager else { return [] }
        let length = (string as NSString).length
        let starts = Narration.lineStarts(of: string)
        guard !starts.isEmpty, length > 0 else { return [] }
        let touched = UnderlingLineEditing.touchedLines(selection, starts: starts)
        let from = starts[touched.lowerBound]
        let to = touched.upperBound + 1 < starts.count ? starts[touched.upperBound + 1] : length
        let characters = NSRange(location: from, length: to - from)
        manager.ensureLayout(forCharacterRange: characters)
        let glyphs = manager.glyphRange(forCharacterRange: characters, actualCharacterRange: nil)
        let lineStarts = Set(starts)
        var breaks: [Int] = []
        manager.enumerateLineFragments(forGlyphRange: glyphs) { _, _, _, glyphRange, _ in
            let start = manager.characterIndexForGlyph(at: glyphRange.location)
            if start > from, start < to, !lineStarts.contains(start) { breaks.append(start) }
        }
        return breaks
    }
}

extension UnderlingTextCommands {
    /// A text quoted for Paste as Quote: each line behind `> `, a blank line `>`, a closing line break kept as it is.
    public static func quoted(_ text: String) -> String {
        guard !text.isEmpty else { return text }
        var lines = text.components(separatedBy: "\n")
        let closing = lines.last == ""
        if closing { lines.removeLast() }
        let quoted = lines.map { line -> String in
            let bare = line.hasSuffix("\r") ? String(line.dropLast()) : line
            let ending = line.hasSuffix("\r") ? "\r" : ""
            return (bare.isEmpty ? ">" : "> " + bare) + ending
        }
        return quoted.joined(separator: "\n") + (closing ? "\n" : "")
    }
}

extension NSTextView {
    /// Copy as Plain Text: the selection on the pasteboard as a string and nothing else.
    func copySelectionAsPlainText() {
        let range = selectedRange()
        guard range.length > 0 else { return }
        let board = UnderlingTextMenu.pasteboard
        board.clearContents()
        board.setString((string as NSString).substring(with: range), forType: .string)
    }

    /// What a paste of the pasteboard's text makes: the selection replaced by it, quoted for Paste as Quote, with the
    /// caret after it. Nil where the pasteboard holds no text.
    func pasteEdit(quoting: Bool) -> UnderlingLineEditing.Edit? {
        guard var text = UnderlingTextMenu.pasteboard.string(forType: .string) else { return nil }
        if quoting { text = UnderlingTextCommands.quoted(text) }
        let range = selectedRange()
        return .init(range: range, replacement: text,
                     selection: NSRange(location: range.location + (text as NSString).length, length: 0))
    }

    /// The context menu both editors show, Tug's: the spelling guesses for a misspelled word under the pointer with
    /// Ignore Spelling and Learn Spelling, Look Up, Cut, Copy and Paste, Select All, and after a rule the host's own
    /// items, where it has any. A guess is made through `correct`, so the editor makes it as its own edit.
    func underlingContextMenu(for event: NSEvent, extra: NSMenu?, correct: @escaping (NSRange, String) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = true
        let point = convert(event.locationInWindow, from: nil)
        let index = characterIndexForInsertion(at: point)
        let length = (string as NSString).length
        var word = selectionRange(forProposedRange: NSRange(location: min(index, length), length: 0), granularity: .selectByWord)
        let selection = selectedRange()
        if selection.length > 0, NSLocationInRange(index, selection) { word = selection }
        let text = string as NSString
        let picked = word.length > 0 && NSMaxRange(word) <= length ? text.substring(with: word) : ""

        if isEditable, !picked.isEmpty, !picked.contains(where: \.isWhitespace) {
            let checker = NSSpellChecker.shared
            let tag = spellCheckerDocumentTag
            // The checker's own language, named: with none, a short word is read as of no language and passes.
            let language = checker.language()
            let wrong = checker.checkSpelling(of: picked, startingAt: 0, language: language, wrap: false,
                                              inSpellDocumentWithTag: tag, wordCount: nil)
            if wrong.location != NSNotFound {
                let guesses = checker.guesses(forWordRange: NSRange(location: 0, length: (picked as NSString).length),
                                              in: picked, language: language, inSpellDocumentWithTag: tag) ?? []
                if guesses.isEmpty {
                    let none = NSMenuItem(title: "No Guesses Found", action: nil, keyEquivalent: "")
                    none.isEnabled = false
                    menu.addItem(none)
                }
                for guess in guesses.prefix(8) {
                    menu.addItem(UnderlingMenuAction.item(guess) { correct(word, guess) })
                }
                menu.addItem(.separator())
                menu.addItem(UnderlingMenuAction.item("Ignore Spelling") { checker.ignoreWord(picked, inSpellDocumentWithTag: tag) })
                menu.addItem(UnderlingMenuAction.item("Learn Spelling") { checker.learnWord(picked) })
                menu.addItem(.separator())
            }
        }
        if !picked.isEmpty, !picked.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let shown = picked.count > 24 ? String(picked.prefix(24)) + "…" : picked
            menu.addItem(UnderlingMenuAction.item("Look Up “\(shown)”") { [weak self] in
                self?.lookUp(word)
            })
            menu.addItem(.separator())
        }
        menu.addItem(NSMenuItem(title: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: ""))
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: ""))
        if let extra, !extra.items.isEmpty {
            menu.addItem(.separator())
            for item in extra.items {
                extra.removeItem(item)
                menu.addItem(item)
            }
        }
        return menu
    }
}

extension NSTextView {
    /// Look Up: the dictionary's panel for a stretch of the text, at its first line.
    func lookUp(_ range: NSRange) {
        guard let window, NSMaxRange(range) <= (string as NSString).length,
              let text = attributedSubstring(forProposedRange: range, actualRange: nil) else { return }
        let screen = firstRect(forCharacterRange: range, actualRange: nil)
        let rect = convert(window.convertFromScreen(screen), from: nil)
        let descent = font?.descender ?? 0
        let baseline = isFlipped ? rect.maxY + descent : rect.minY - descent
        showDefinition(for: text, at: NSPoint(x: rect.minX, y: baseline))
    }
}

/// A menu item that runs a closure, the item holding it.
final class UnderlingMenuAction: NSObject {
    private let run: () -> Void

    private init(_ run: @escaping () -> Void) { self.run = run }

    @objc func chosen(_ sender: Any?) { run() }

    static func item(_ title: String, _ run: @escaping () -> Void) -> NSMenuItem {
        let action = UnderlingMenuAction(run)
        let item = NSMenuItem(title: title, action: #selector(UnderlingMenuAction.chosen(_:)), keyEquivalent: "")
        item.target = action
        item.representedObject = action
        return item
    }
}
