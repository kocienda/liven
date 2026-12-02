// The Script: the scene's script written in the Stage's place, in Underling's script view. Typing is committed at a
// pause, 0.4 s after the last key, as one change of the document, and sooner where something else is about to read
// the files: the window's commands, a prompt, the Stage shown again, Undo and Redo, the view giving up the keyboard,
// and the document saving or closing. The text last committed is the document's; the pane holds only what was typed
// since. The parts the reader leaves out of the words, headings, comments, rules, table rows and fences, are drawn
// quiet. The word spoken at the playhead and the selected shot's first word are marked over them, and the caret,
// moved by the user while nothing waits to be committed, is handed to the window as a place. A breakdown's shots
// stand as heads above their first words, one view a shot kept across reloads, and a head dragged shows a ghost tick
// at the word it would land on. Its cast annotations are checked at the same pause, each problem underlined in the
// caution tone over its line, and inside a `cast:` or `not cast:` comment the cast's names are completed. A scene
// whose narration names no script says so in the pane's place; the window's one bar stands over it.

import AppKit
import LivenAppCore
import Underling

final class ScriptPane: NSView {
    /// How long after the last key typing is committed.
    static let pause: TimeInterval = 0.4

    let script = UnderlingScriptView()
    /// The kept mention of a range of the script, which a drag of its selected lines from the ruler or of its
    /// selection carries to the prompt; nil drags none.
    var mentionOf: ((NSRange) -> String?)? {
        didSet {
            script.ruler.lineDrag = mentionOf
            script.textView.mentionOfSelection = mentionOf
        }
    }
    private let placeholder = NSTextField(wrappingLabelWithString: "")
    /// Start Script, under the placeholder: writes the scene a script and names it.
    private let startButton = NSButton(title: "Start Script", target: nil, action: nil)
    /// Commits the text: answers whether it was written.
    var onCommit: ((String) -> Bool)?
    /// Start Script was pressed.
    var onStart: (() -> Void)?
    /// A caret the user put down, collapsed, at a character of the committed text.
    var onPlace: ((Int) -> Void)?
    /// A head's field ended its edit.
    var onHeadEdit: (String, BreakdownPanel.Change) -> Void = { _, _ in }
    /// A head was pressed.
    var onHeadSelect: (String) -> Void = { _ in }
    /// A head was dropped on a character of the text.
    var onHeadDrop: (String, Int) -> Void = { _, _ in }
    /// The problems with a text's cast annotations, each a range and its words.
    var annotationProblems: ((String) -> [(range: NSRange, text: String)])?
    /// The cast's names, completed inside a `cast:` comment; nil completes nothing.
    var castCompletion: CastCompletion? {
        didSet { script.completer = castCompletion == nil ? nil : { [weak self] text, caret in self?.complete(text, caret) } }
    }
    /// The heads shown, by shot name, kept so a reload does not rebuild a field being typed in.
    private var heads: [String: ScriptHeadView] = [:]
    /// Where a dragged head would land.
    private let ghost = NSView()
    /// The text the document last committed, or nil where the scene names no script.
    private var committed: String?
    private var timer: Timer?
    /// The face and size the Script is set in, as the Editor Header chose them.
    var text = ScriptText() {
        didSet { if text != oldValue { script.textView.face = text.font } }
    }
    /// Set while the pane puts the caret itself, which is no place the user chose.
    private var placing = false

    override init(frame: NSRect) {
        super.init(frame: frame)
        for v in [script, script.statusBar, placeholder, startButton] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        placeholder.alignment = .center
        placeholder.textColor = .secondaryLabelColor
        placeholder.font = Pane.label
        placeholder.stringValue = "This movie's narration names no script."
        startButton.bezelStyle = .rounded
        startButton.controlSize = .regular
        startButton.target = self
        startButton.action = #selector(startScript)
        startButton.toolTip = "Write a script beside the movie and name it as the movie's narration"
        NSLayoutConstraint.activate([
            script.leadingAnchor.constraint(equalTo: leadingAnchor),
            script.trailingAnchor.constraint(equalTo: trailingAnchor),
            script.topAnchor.constraint(equalTo: topAnchor),
            script.bottomAnchor.constraint(equalTo: script.statusBar.topAnchor),
            script.statusBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            script.statusBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            script.statusBar.bottomAnchor.constraint(equalTo: bottomAnchor),
            placeholder.centerXAnchor.constraint(equalTo: centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: centerYAnchor),
            placeholder.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -48),
            startButton.centerXAnchor.constraint(equalTo: centerXAnchor),
            startButton.topAnchor.constraint(equalTo: placeholder.bottomAnchor, constant: 12),
        ])
        script.onChange = { [weak self] _ in self?.typed() }
        script.onBeforeUndo = { [weak self] in self?.commit() }
        script.onResign = { [weak self] in self?.commit() }
        script.hasPendingChange = { [weak self] in self?.pending ?? false }
        script.onCaret = { [weak self] range in self?.caretMoved(range) }
        ghost.wantsLayer = true
        ghost.layer?.backgroundColor = NSColor.controlAccentColor.cgColor
        ghost.isHidden = true
        show(nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func startScript() {
        onStart?()
    }

    /// Whether typing waits to be committed.
    var pending: Bool { committed != nil && script.text != committed }

    /// The script as the document holds it, or nil where the scene names none. Typing not yet committed is kept where
    /// the committed text has not changed under it; `force` replaces it all the same.
    func show(_ text: String?, force: Bool = false) {
        placeholder.isHidden = text != nil
        startButton.isHidden = text != nil
        script.isHidden = text == nil
        script.statusBar.isHidden = text == nil
        guard committed != text || force else { return }
        let keep = pending && !force
        committed = text
        if !keep { take(text ?? "") }
        restyle()
        annotate()
    }

    /// Replaces the text the Script holds with `text`, which the document now holds, its caret at the end of what
    /// changed; answers whether typing not yet committed was dropped.
    @discardableResult
    func replace(with text: String) -> Bool {
        let dropped = pending
        timer?.invalidate()
        timer = nil
        placeholder.isHidden = true
        startButton.isHidden = true
        script.isHidden = false
        script.statusBar.isHidden = false
        committed = text
        take(text)
        restyle()
        annotate()
        return dropped
    }

    /// The typing that waits dropped: the text put back to the committed text.
    func revert() {
        guard let committed else { return }
        replace(with: committed)
    }

    /// Commits the typing that waits, now.
    func commit() {
        timer?.invalidate()
        timer = nil
        guard pending, let onCommit else { return }
        guard onCommit(script.text) else { return }
        // Typing moved the caret without moving the playhead; it follows now, from where the caret stands.
        let caret = script.textView.selectedRange()
        if caret.length == 0 { onPlace?(caret.location) }
    }

    private func typed() {
        restyle()
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: Self.pause, repeats: false) { [weak self] _ in
            self?.annotate()
            self?.commit()
        }
    }

    /// The text set whole, with the caret at the end of what changed from the text there before.
    private func take(_ text: String) {
        let old = script.text as NSString, new = text as NSString
        guard old != new else { return }
        var prefix = 0
        while prefix < old.length, prefix < new.length, old.character(at: prefix) == new.character(at: prefix) { prefix += 1 }
        var suffix = 0
        while suffix < old.length - prefix, suffix < new.length - prefix,
              old.character(at: old.length - 1 - suffix) == new.character(at: new.length - 1 - suffix) { suffix += 1 }
        let hadText = old.length > 0
        script.text = text
        if hadText {
            placing = true
            script.textView.setSelectedRange(NSRange(location: new.length - suffix, length: 0))
            placing = false
        }
    }

    /// The word spoken at the playhead and the selected shot's place, in the committed text, marked over the
    /// quiet parts; nil takes a mark away.
    func mark(current: NSRange?, shot: NSRange?) {
        var marks: [UnderlingScriptDecoration] = []
        if let shot { marks.append(UnderlingScriptDecoration(kind: .selectedShot, range: shot)) }
        if let current { marks.append(UnderlingScriptDecoration(kind: .current, range: current)) }
        script.decorations = quiet() + cautions() + marks
    }

    /// The annotations' problems as they stand in the text now, each a caution over its line with its words as the tip.
    func annotate() {
        let found = script.isHidden ? [] : (annotationProblems?(script.text) ?? [])
        let marks = found.map { UnderlingScriptDecoration(kind: .caution, range: $0.range, tip: $0.text) }
        script.decorations = script.decorations.filter { $0.kind != .caution || $0.tip == BreakdownList.wantsTakeHelp } + marks
    }

    /// The stretches rewritten after the take, in the committed text, each a caution saying the take wants recording
    /// again there.
    func want(_ ranges: [NSRange]) {
        let marks = ranges.map { UnderlingScriptDecoration(kind: .caution, range: $0, tip: BreakdownList.wantsTakeHelp) }
        script.decorations = script.decorations.filter { $0.kind != .caution || $0.tip != BreakdownList.wantsTakeHelp } + marks
    }

    private func cautions() -> [UnderlingScriptDecoration] {
        script.decorations.filter { $0.kind == .caution }
    }

    /// The cast's names for the name typed at the caret inside a `cast:` or `not cast:` comment.
    private func complete(_ text: String, _ caret: Int) -> (range: NSRange, items: [UnderlingCompletionItem])? {
        guard let castCompletion,
              let token = ScriptAnnotating.castToken(in: text, caret: caret, comments: Narration.scriptPlaces(script: text).comments,
                                                     isName: castCompletion.isNameCharacter) else { return nil }
        let items = UnderlingCompletion.rank(castCompletion.items(), query: token.query)
        return items.isEmpty ? nil : (token.range, items)
    }

    /// The shots' heads, each above its line, in the committed text: the selected one drawn so, the one whose added
    /// time the playhead is in marked current, and the first, `held`, not dragged.
    func show(heads shown: [ScriptHeads.Head], selected: String?, current: String?, held: String?) {
        var kept: [String: ScriptHeadView] = [:]
        var bands: [UnderlingScriptBand] = []
        for head in shown {
            let name = head.row.name
            let view = heads[name] ?? makeHead()
            kept[name] = view
            view.draggable = name != held
            view.selected = name == selected
            view.current = name == current
            view.show(head.row)
            bands.append(UnderlingScriptBand(location: head.location, height: ScriptHeadView.height, view: view))
        }
        heads = kept
        script.bands = bands
    }

    /// Only the marks of the heads, where nothing else about them changed.
    func mark(heads selected: String?, current: String?) {
        for (name, view) in heads {
            view.selected = name == selected
            view.current = name == current
        }
    }

    private func makeHead() -> ScriptHeadView {
        let view = ScriptHeadView(frame: .zero)
        view.onEdit = { [weak self] name, change in self?.onHeadEdit(name, change) }
        view.onSelect = { [weak self] name in self?.onHeadSelect(name) }
        view.onDrag = { [weak self] _, point in self?.drag(to: point) }
        view.onDrop = { [weak self] name, point in
            guard let self, let character = self.script.characterIndex(at: point) else { return }
            self.onHeadDrop(name, character)
        }
        // Cue Shot at Caret: the shot cued as a drop on the caret's character is.
        view.onCueAtCaret = { [weak self] name in
            guard let self else { return }
            self.onHeadDrop(name, self.script.textView.selectedRange().location)
        }
        return view
    }

    /// The ghost tick at the character under `point`, in the text view's coordinates; nil takes it away.
    private func drag(to point: NSPoint?) {
        let text = script.textView
        guard let point, let character = script.characterIndex(at: point),
              let manager = text.layoutManager, let container = text.textContainer else {
            ghost.isHidden = true
            return
        }
        if ghost.superview !== text { text.addSubview(ghost) }
        let length = (text.string as NSString).length
        let glyph = manager.glyphIndexForCharacter(at: min(character, max(0, length - 1)))
        let box = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
            .offsetBy(dx: text.textContainerOrigin.x, dy: text.textContainerOrigin.y)
        ghost.frame = NSRect(x: box.minX - 1, y: box.minY, width: 2, height: box.height)
        ghost.isHidden = false
    }

    /// The caret the user moved: a place, where it is collapsed and nothing typed waits to be committed.
    private func caretMoved(_ range: NSRange) {
        guard range.length == 0, !pending, !placing else { return }
        onPlace?(range.location)
    }

    /// The parts the reader leaves out drawn quiet, the marks kept where the view has carried them through typing.
    private func restyle() {
        script.decorations = quiet() + script.decorations.filter { $0.kind != .quiet }
    }

    private func quiet() -> [UnderlingScriptDecoration] {
        Narration.scriptPlaces(script: script.text).leftOut.map { UnderlingScriptDecoration(kind: .quiet, range: $0) }
    }
}
