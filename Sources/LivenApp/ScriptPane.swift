// The Script: the scene's script written in the Stage's place, in Underling's script view. Typing is committed at a
// pause, 0.4 s after the last key, as one change of the document, and sooner where something else is about to read
// the files: the window's commands, a prompt, the Stage shown again, Undo and Redo, the view giving up the keyboard,
// and the document saving or closing. The text last committed is the document's; the pane holds only what was typed
// since. The parts the reader leaves out of the words, headings, comments, rules, table rows and fences, are drawn
// quiet. The word spoken at the playhead and the selected shot's first word are marked over them, and the caret,
// moved by the user while nothing waits to be committed, is handed to the window as a place. A movie's shots
// stand as heads above their first words, one view a shot kept across reloads, each head and the words of its shot
// drawn as one section: a full-width bar under a rule, and the shot's text under it, the sections tiling the
// script so every line stands under one head, the selected shot's tinted whole; a shot that starts inside a line
// starts a row of its own on screen. A head dragged lands on a word's
// start, sentence and paragraph starts pulling harder (`ScriptSnap`); a ghost of it stands above the line it would
// land on, and the words the shot would gain or lose are tinted. Its cast annotations are checked at the same pause,
// each problem underlined in the caution tone over its line, and inside a `cast:` or `not cast:` comment the cast's
// names are completed. A scene whose narration names no script says so in the pane's place; the window's one bar
// stands over it.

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
    var onHeadEdit: (String, ShotsPanel.Change) -> Void = { _, _ in }
    /// A head was pressed.
    var onHeadSelect: (String) -> Void = { _ in }
    /// A head was dropped on a character of the text.
    var onHeadDrop: (String, Int) -> Void = { _, _ in }
    /// The stretches of the text a shot's head dropped on a character would gain or lose; nil tints nothing.
    var dropChange: ((String, Int) -> [(range: NSRange, gained: Bool)])?
    /// A key a head took while it had the keys.
    var onHeadKey: (String, ScriptHeadView.Key) -> Void = { _, _ in }
    /// The problems with a text's cast annotations, each a range and its words.
    var annotationProblems: ((String) -> [(range: NSRange, text: String)])?
    /// The cast's names, completed inside a `cast:` comment, and a comment's opener, `shot` or `cast:`, completed just
    /// inside `<!--`; nil completes nothing.
    var castCompletion: CastCompletion? {
        didSet { script.completer = castCompletion == nil ? nil : { [weak self] text, caret in self?.complete(text, caret) } }
    }
    /// The heads shown, by shot name, kept so a reload does not rebuild a field being typed in.
    private var heads: [String: ScriptHeadView] = [:]
    /// Make Shot pressed on a pending shot's head.
    var onMakePending: (ScriptShotComments.Pending) -> Void = { _ in }
    /// The heads of the shots the script's comments ask for, kept by line and name, and the bands of both kinds of head.
    private var pendingHeads: [String: PendingShotHeadView] = [:]
    private var headBands: [UnderlingScriptBand] = []
    /// Each scene's band, by the scene's name.
    private var sceneBands: [String: ScriptSceneBandView] = [:]
    private var pendingBands: [UnderlingScriptBand] = []
    /// A ghost of a dragged head, above the line it would land on.
    private let ghost = NSImageView()
    /// The character a dragged head would land on, while one is dragged.
    private var landing: Int?
    /// The spoken words' places in the text and how hard each start pulls, kept for the text they were read from.
    private var snapping: (text: String, words: [NSRange], pulls: [ScriptSnap.Pull])?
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
        // A narrower or wider Script wraps the heads' notes again, and each band takes its head's new height.
        script.textView.onBandWidth = { [weak self] _ in self?.refitHeads() }
        ghost.imageScaling = .scaleNone
        ghost.alphaValue = 0.55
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
        script.decorations = script.decorations.filter { $0.kind != .caution || $0.tip == ShotRows.wantsTakeHelp } + marks
    }

    /// The stretches rewritten after the take, in the committed text, each a caution saying the take wants recording
    /// again there.
    func want(_ ranges: [NSRange]) {
        let marks = ranges.map { UnderlingScriptDecoration(kind: .caution, range: $0, tip: ShotRows.wantsTakeHelp) }
        script.decorations = script.decorations.filter { $0.kind != .caution || $0.tip != ShotRows.wantsTakeHelp } + marks
    }

    private func cautions() -> [UnderlingScriptDecoration] {
        script.decorations.filter { $0.kind == .caution }
    }

    /// A comment's opener for the word typed at the caret just inside `<!--`, or the cast's names for the name typed
    /// inside a `cast:` or `not cast:` comment.
    private func complete(_ text: String, _ caret: Int) -> (range: NSRange, items: [UnderlingCompletionItem])? {
        let comments = places(of: text).comments
        if let opener = ScriptShotComments.openerToken(in: text, caret: caret, comments: comments) {
            let items = UnderlingCompletion.rank(ScriptShotComments.openers, query: opener.query)
            return items.isEmpty ? nil : (opener.range, items)
        }
        guard let castCompletion,
              let token = ScriptAnnotating.castToken(in: text, caret: caret, comments: comments,
                                                     isName: castCompletion.isNameCharacter) else { return nil }
        let items = UnderlingCompletion.rank(castCompletion.items(), query: token.query)
        return items.isEmpty ? nil : (token.range, items)
    }

    /// The shots' heads, each above its line, in the committed text: the selected one drawn so, the one whose added
    /// time the playhead is in marked current, and the first, `held`, not dragged. Each scene's band stands over the
    /// head of the shot it opens on, and its bracket runs down the gutter beside its shots.
    func show(heads shown: [ScriptHeads.Head], scenes: [ScriptHeads.SceneMark] = [], selected: String?, current: String?, held: String?) {
        var kept: [String: ScriptHeadView] = [:]
        var bands: [UnderlingScriptBand] = []
        var keptScenes: [String: ScriptSceneBandView] = [:]
        let opening = Dictionary(scenes.map { ($0.firstShot, $0) }, uniquingKeysWith: { first, _ in first })
        // A shot renamed keeps its head, so a field the keys are going to, as Tab takes them from the name to the
        // note, stays where it is: one name gone and one come is a rename.
        let names = Set(shown.map(\.row.name))
        let gone = heads.keys.filter { !names.contains($0) }
        let come = shown.map(\.row.name).filter { heads[$0] == nil }
        if gone.count == 1, come.count == 1 { heads[come[0]] = heads[gone[0]] }
        for head in shown {
            let name = head.row.name
            let view = heads[name] ?? makeHead()
            kept[name] = view
            view.draggable = name != held
            view.selected = name == selected
            view.current = name == current
            view.show(head.row)
            if let scene = opening[name] {
                let band = sceneBands[scene.name] ?? ScriptSceneBandView(frame: .zero)
                band.show(scene)
                keptScenes[scene.name] = band
                bands.append(UnderlingScriptBand(location: scene.standsAt, height: ScriptSceneBandView.height, view: band, ticks: false))
            }
            bands.append(UnderlingScriptBand(location: head.standsAt, height: fitted(view), view: view,
                                             covers: head.section ?? NSRange(location: head.standsAt, length: 0)))
        }
        heads = kept
        sceneBands = keptScenes
        headBands = bands
        script.bands = headBands + pendingBands
        script.ruler.brackets = scenes.compactMap { scene in scene.range.map { UnderlingRulerBracket(range: $0, title: scene.name) } }
        nameIfShown()
    }

    /// The shots the script's comments ask for, each a dashed head above its comment's line with Make Shot.
    func show(pending shown: [ScriptShotComments.Pending]) {
        var kept: [String: PendingShotHeadView] = [:]
        pendingBands = shown.map { pending in
            let key = "\(pending.line):\(pending.name)"
            let view = pendingHeads[key] ?? {
                let made = PendingShotHeadView(frame: .zero)
                made.onMake = { [weak self] pending in self?.onMakePending(pending) }
                return made
            }()
            view.show(pending)
            kept[key] = view
            return UnderlingScriptBand(location: pending.range.location, height: ScriptHeadView.height, view: view,
                                       covers: NSRange(location: pending.range.location, length: 0))
        }
        pendingHeads = kept
        script.bands = headBands + pendingBands
    }

    /// The shot whose name New Shot gave the keys to once its head shows, and the selection the keys go back to.
    private var naming: (shot: String, selection: NSRange)?

    /// New Shot made `shot`: its head is scrolled to and its name selected for typing, Tab going to its note and
    /// Return or Escape putting the keys back in the text at `selection`. The head may show only once the movie has
    /// read again, so this waits for it.
    func name(shot: String, returningTo selection: NSRange) {
        naming = (shot, selection)
        nameIfShown()
    }

    private func nameIfShown() {
        guard let (shot, selection) = naming, let view = heads[shot] else { return }
        naming = nil
        // After the bands are placed, which is the turn after they are set.
        DispatchQueue.main.async { [weak self, weak view] in
            guard let self, let view else { return }
            view.scrollToVisible(view.bounds.insetBy(dx: 0, dy: -8))
            view.beginNaming { [weak self] in
                guard let self else { return }
                let text = self.script.textView
                self.window?.makeFirstResponder(text)
                let length = (text.string as NSString).length
                text.setSelectedRange(NSRange(location: min(selection.location, length),
                                              length: min(selection.length, length - min(selection.location, length))))
            }
        }
    }

    /// The shot whose head has the keys, or nil where the text or anything else has them.
    var headWithKeys: String? {
        heads.first { $0.value.hasKeys }?.key
    }

    /// Goes to `shot`'s head, as ⌃⌘↑ and ⌃⌘↓ do: scrolled to and given the keys, once its band is placed.
    func focus(head shot: String) {
        DispatchQueue.main.async { [weak self] in
            guard let self, let view = self.heads[shot] else { return }
            view.scrollToVisible(view.bounds.insetBy(dx: 0, dy: -8))
            self.window?.makeFirstResponder(view)
        }
    }

    /// The selected shot's stretch of the text, drawn as a bar beside the line numbers; nil draws none.
    func showStretch(_ range: NSRange?) {
        script.ruler.bar = range
    }

    /// Only the marks of the heads, where nothing else about them changed.
    func mark(heads selected: String?, current: String?) {
        for (name, view) in heads {
            view.selected = name == selected
            view.current = name == current
        }
    }

    /// A head's band height at the Script's width as it stands: one line's before the Script has a width.
    private func fitted(_ view: ScriptHeadView) -> CGFloat {
        let width = script.textView.bandWidth
        return width > 0 ? view.fit(width: width) : ScriptHeadView.height
    }

    /// Each head's band given the height its head fits to now, where any changed.
    private func refitHeads() {
        var changed = false
        for i in headBands.indices {
            guard let view = headBands[i].view as? ScriptHeadView else { continue }
            let height = fitted(view)
            if height != headBands[i].height {
                headBands[i].height = height
                changed = true
            }
        }
        if changed { script.bands = headBands + pendingBands }
    }

    private func makeHead() -> ScriptHeadView {
        let view = ScriptHeadView(frame: .zero)
        view.onHeightChange = { [weak self] in self?.refitHeads() }
        view.onEdit = { [weak self] name, change in self?.onHeadEdit(name, change) }
        view.onSelect = { [weak self] name in self?.onHeadSelect(name) }
        view.onKey = { [weak self] name, key in self?.onHeadKey(name, key) }
        view.onDrag = { [weak self, weak view] name, point in
            guard let view else { return }
            self?.drag(view, name, to: point)
        }
        view.onDrop = { [weak self] name, point in
            guard let self, let character = self.target(at: point) else { return }
            self.onHeadDrop(name, character)
        }
        // Cue Shot at Caret: the shot cued as a drop on the caret's character is.
        view.onCueAtCaret = { [weak self] name in
            guard let self else { return }
            self.onHeadDrop(name, self.script.textView.selectedRange().location)
        }
        return view
    }

    /// The start of the spoken word a head dragged to `point`, in the text view's coordinates, lands on: the nearest,
    /// or a sentence's or paragraph's start that pulls from farther (`ScriptSnap`). Nil where the text says no word.
    private func target(at point: NSPoint) -> Int? {
        let text = script.textView
        guard let character = script.characterIndex(at: point) else { return nil }
        if snapping?.text != text.string {
            let words = Narration.scriptPlaces(script: text.string).words.map(\.range)
            snapping = (text.string, words, ScriptSnap.pulls(text: text.string, words: words))
        }
        guard let snapping else { return nil }
        // The words near the pointer's character; a start farther along the text is lines away.
        let near = snapping.words.indices.filter { abs(snapping.words[$0].location - character) <= 400 }
        let candidates = near.compactMap { i -> (word: Int, pull: ScriptSnap.Pull, distance: CGFloat)? in
            guard let box = glyphBox(at: snapping.words[i].location) else { return nil }
            return (i, snapping.pulls[i], hypot(point.x - box.minX, point.y - box.midY))
        }
        return ScriptSnap.snap(candidates).map { snapping.words[$0].location }
    }

    /// The box the glyph at a character is drawn in, in the text view's coordinates.
    private func glyphBox(at character: Int) -> NSRect? {
        let text = script.textView
        guard let manager = text.layoutManager, let container = text.textContainer else { return nil }
        let length = (text.string as NSString).length
        let glyph = manager.glyphIndexForCharacter(at: min(character, max(0, length - 1)))
        return manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
            .offsetBy(dx: text.textContainerOrigin.x, dy: text.textContainerOrigin.y)
    }

    /// A head dragged to `point`, in the text view's coordinates: its ghost above the line of the word it would land
    /// on, and the words the shot would gain or lose tinted. Nil takes both away.
    private func drag(_ head: ScriptHeadView, _ shot: String, to point: NSPoint?) {
        let text = script.textView
        guard let point, let character = target(at: point), let box = glyphBox(at: character) else {
            ghost.isHidden = true
            ghost.image = nil
            tint(nil, shot)
            return
        }
        if ghost.superview !== text { text.addSubview(ghost) }
        if ghost.image == nil { ghost.image = head.snapshot() }
        ghost.frame = NSRect(x: head.frame.minX, y: box.minY - head.frame.height, width: head.frame.width, height: head.frame.height)
        ghost.isHidden = false
        tint(character, shot)
    }

    /// The words `shot` would gain or lose dropped on `character` tinted, where they changed; nil takes the tint away.
    private func tint(_ character: Int?, _ shot: String) {
        guard character != landing else { return }
        landing = character
        let change = character.flatMap { c in dropChange?(shot, c) } ?? []
        let marks = change.map { UnderlingScriptDecoration(kind: $0.gained ? .gained : .lost, range: $0.range) }
        script.decorations = script.decorations.filter { $0.kind != .gained && $0.kind != .lost } + marks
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
        places(of: script.text).leftOut.map { UnderlingScriptDecoration(kind: .quiet, range: $0) }
    }

    /// The script's places, read once for each text: a keystroke's restyle and its completion, asked twice as the
    /// text changes and the caret moves, share one reading.
    private var read: (text: String, places: Narration.ScriptPlaces)?

    private func places(of text: String) -> Narration.ScriptPlaces {
        if let read, read.text == text { return read.places }
        let places = Narration.scriptPlaces(script: text)
        read = (text, places)
        return places
    }
}
