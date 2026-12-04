// The sidebar down a document window's left, the full height, with a segmented control at its head choosing between
// its tabs: the assistant, which is Underling's transcript, its status bar and its prompt entry, top to bottom; the
// Cast; and the Shots tab, a scene's shots, which a cast member's window does not show. Its trailing edge drags to
// make it wider or narrower within `SidebarWidth`'s limits, and the window keeps what it was dragged to for every
// window.
//
// The assistant's entry is Underling's, styled as typed and growing to half the sidebar's height before it scrolls, with
// Liven's keys: Return makes a new line and Shift-Return (or ⌘Return) sends; Escape or ⌘. stops a request. A prompt
// sent while a request runs waits its turn, and a plus beside the square sends it so. ⌘↑ at the start of the text and
// ⌘↓ at its end, or ⌥↑ and ⌥↓ anywhere, walk the prompts sent before (`PromptHistory`). Under the entry is its toolbar,
// with a chip at its center, the connection in use in capitals over its model, effort and mode, which opens the panel
// that sets them for the scene, and the send button at its trailing end, a square to stop while a request
// runs. With no connection ready, the entry gives way to one line and a button to the AI settings.

import AppKit
import Underling
import LivenAppCore

final class SidebarView: NSView {
    let assistant = AssistantView()
    let library = LibraryPanel()
    let shots = ShotsPanel()
    /// A tab chosen from the control at the head.
    var onTab: ((SidebarTab) -> Void)?
    /// The edge dragged to a width, and whether the drag has ended.
    var onWidth: ((CGFloat, Bool) -> Void)?
    /// Whether the window is a cast member's, which has no Shots tab: the window says so before it first shows.
    var castMember = false {
        didSet {
            guard castMember != oldValue else { return }
            setSegments()
            show(tab: tab.shown(castMember: castMember))
        }
    }

    private let tabs = NSSegmentedControl(labels: SidebarTab.shown(castMember: false).map(\.title), trackingMode: .selectOne,
                                          target: nil, action: nil)
    /// The tabs the control's segments stand for, in order.
    private var shownTabs: [SidebarTab] { SidebarTab.shown(castMember: castMember) }
    private let edge = SidebarEdge()
    private(set) var tab = SidebarTab.assistant
    /// The wait before a mention held over the tabs springs the sidebar to the assistant.
    private var spring: Timer?
    static let springDelay: TimeInterval = 0.5

    override init(frame: NSRect) {
        super.init(frame: frame)
        tabs.target = self
        tabs.action = #selector(choseTab)
        tabs.controlSize = .regular
        tabs.font = Pane.label
        tabs.segmentDistribution = .fillEqually
        tabs.setAccessibilityLabel("Sidebar")
        registerForDraggedTypes([UnderlingMentions.pasteboardType])
        let line = NSBox()
        line.boxType = .separator
        let headRule = RailRule()
        edge.onDrag = { [weak self] dx, ended in
            guard let self else { return }
            self.onWidth?(self.edge.startWidth + dx, ended)
        }
        edge.width = { [weak self] in self?.bounds.width ?? 0 }
        for v in [tabs, headRule, assistant, library, shots, line, edge] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            // The top rail: the tabs centered in it, its hairline inside its height.
            tabs.centerYAnchor.constraint(equalTo: topAnchor, constant: Pane.rail / 2),
            tabs.leadingAnchor.constraint(equalTo: leadingAnchor, constant: Pane.railInset),
            tabs.trailingAnchor.constraint(equalTo: line.leadingAnchor, constant: -Pane.railInset),
            headRule.bottomAnchor.constraint(equalTo: topAnchor, constant: Pane.rail),
            headRule.heightAnchor.constraint(equalToConstant: 1),
            headRule.leadingAnchor.constraint(equalTo: leadingAnchor),
            headRule.trailingAnchor.constraint(equalTo: line.leadingAnchor),
            line.topAnchor.constraint(equalTo: topAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.widthAnchor.constraint(equalToConstant: SidebarWidth.line),
            edge.topAnchor.constraint(equalTo: topAnchor),
            edge.bottomAnchor.constraint(equalTo: bottomAnchor),
            edge.centerXAnchor.constraint(equalTo: line.centerXAnchor),
            edge.widthAnchor.constraint(equalToConstant: 7),
        ])
        for v in [assistant, library, shots] as [NSView] {
            NSLayoutConstraint.activate([
                v.topAnchor.constraint(equalTo: headRule.bottomAnchor),
                v.leadingAnchor.constraint(equalTo: leadingAnchor),
                v.trailingAnchor.constraint(equalTo: line.leadingAnchor),
                v.bottomAnchor.constraint(equalTo: bottomAnchor),
            ])
        }
        show(tab: .assistant)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    // MARK: Springing to the assistant

    /// A mention held over the tabs while another tab shows springs the sidebar to the assistant, Finder's spring-
    /// loaded folder, so it can be dropped on the prompt.
    private func springs(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingPasteboard.string(forType: UnderlingMentions.pasteboardType) != nil else { return [] }
        let over = tabs.frame.insetBy(dx: 0, dy: -4).contains(convert(sender.draggingLocation, from: nil))
        if over, tab != .assistant {
            if spring == nil {
                spring = Timer.scheduledTimer(withTimeInterval: Self.springDelay, repeats: false) { [weak self] _ in
                    self?.spring = nil
                    self?.onTab?(.assistant)
                }
            }
        } else {
            cancelSpring()
        }
        return []
    }

    private func cancelSpring() {
        spring?.invalidate()
        spring = nil
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { springs(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { springs(sender) }
    override func draggingExited(_ sender: NSDraggingInfo?) { cancelSpring() }
    override func draggingEnded(_ sender: NSDraggingInfo) { cancelSpring() }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        cancelSpring()
        return false
    }

    /// The control's segments, one for each tab the window shows.
    private func setSegments() {
        tabs.segmentCount = shownTabs.count
        for (i, tab) in shownTabs.enumerated() { tabs.setLabel(tab.title, forSegment: i) }
    }

    /// Shows a tab, or the assistant where the window does not show that one. The Cast lists and watches its folders
    /// only while it shows.
    func show(tab: SidebarTab) {
        let tab = tab.shown(castMember: castMember)
        self.tab = tab
        tabs.selectedSegment = shownTabs.firstIndex(of: tab) ?? 0
        assistant.isHidden = tab != .assistant
        library.isHidden = tab != .cast
        shots.isHidden = tab != .shots
        library.shown(!isHidden && tab == .cast)
    }

    /// The sidebar shown or hidden; hidden, the Cast reads and watches nothing.
    func shown(_ shown: Bool) {
        isHidden = !shown
        library.shown(shown && tab == .cast)
    }

    @objc private func choseTab() {
        guard shownTabs.indices.contains(tabs.selectedSegment) else { return }
        onTab?(shownTabs[tabs.selectedSegment])
    }
}

/// The sidebar's trailing edge, which drags.
private final class SidebarEdge: NSView {
    var onDrag: ((CGFloat, Bool) -> Void)?
    var width: () -> CGFloat = { 0 }
    private(set) var startWidth: CGFloat = 0
    private var startX: CGFloat = 0

    override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }

    override func mouseDown(with event: NSEvent) {
        startWidth = width()
        startX = event.locationInWindow.x
    }

    override func mouseDragged(with event: NSEvent) { onDrag?(event.locationInWindow.x - startX, false) }

    override func mouseUp(with event: NSEvent) { onDrag?(event.locationInWindow.x - startX, true) }
}

/// The assistant's tab: the transcript, the status bar and the entry, top to bottom.
final class AssistantView: NSView, NSTextViewDelegate {
    /// A prompt to send: what is typed, and the files attached to it.
    var onSend: ((String, [Attachment]) -> Void)?
    var onStop: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    /// The chip was pressed: the scene's AI settings, in a sheet.
    var onConfigure: (() -> Void)?
    /// What is typed changed, or the prompts sent before did: the window keeps both for the scene.
    var onDraft: ((String) -> Void)?
    var onHistory: ((PromptHistory) -> Void)?
    /// A picture pasted on the prompt with no file behind it: the window keeps it and gives back the file it wrote.
    var onKeepPicture: ((Data) -> URL?)?
    /// A link chip in the transcript was clicked: the window opens the file.
    var onOpenLink: ((URL) -> Void)?
    /// What Next? was pressed, in the prompt's foot or the invitation.
    var onWhatNext: (() -> Void)?
    /// The prompts sent before, which the arrows walk.
    var history = PromptHistory()
    /// The prompt's own undo, apart from the window's, which is the document's: ⌘Z with the prompt's keys undoes what
    /// was typed, and never a change to the scene.
    private let promptUndo = UndoManager()
    /// What `!` completes in the prompt: the scene's moves and the curves. The window holds it.
    weak var completion: UnderlingCompletionProvider? {
        didSet { complete() }
    }
    /// What `@` completes in the prompt: the files under the scene's folder, its referred folders and the library.
    /// The window holds it too.
    weak var fileCompletion: UnderlingFileCompletion? {
        didSet { complete() }
    }
    /// What `&` completes in the prompt: the faces a scene may name. The window holds it too.
    weak var fontCompletion: UnderlingCompletionProvider? {
        didSet { complete() }
    }

    /// What `#` completes in the prompt: the cast's names, the script and the shots. The window holds it too.
    weak var mentionCompletion: UnderlingCompletionProvider? {
        didSet { complete() }
    }

    /// The entry completes each after its own trigger.
    private func complete() { input.completions = [fileCompletion, completion, fontCompletion, mentionCompletion].compactMap { $0 } }

    static let toolbarHeight: CGFloat = 44

    /// The text sizes and the prompt's face the views were last given, from Settings.
    private var text = Settings().assistantText
    private(set) lazy var transcriptView = UnderlingTranscriptView(tokens: text.tokens)
    let statusBar = UnderlingStatusBarView()
    private let input = PromptTextView()
    private lazy var entry = UnderlingEntryView(textView: input, tokens: text.tokens)
    private let sendButton = SubmitButton()
    private let queueButton = SubmitButton()
    private let attachButton = NSButton()
    private let whatNextButton = NSButton()
    /// The untitled window's invitation, in the empty transcript's place: what to drop, and What Next?.
    private let invitation = NSTextField(wrappingLabelWithString: Importing.invitation)
    private let invitationButton = NSButton(title: Importing.whatNext, target: nil, action: nil)
    private var inviting = false
    private let queued = NSTextField(labelWithString: "")
    private let connection = AIChip()
    private let settingsButton = NSButton(title: "AI Settings…", target: nil, action: nil)
    private let setUp = NSTextField(wrappingLabelWithString: "Set up an AI connection to use the prompt.")
    private let setUpButton = NSButton(title: "Open AI Settings…", target: nil, action: nil)
    private var running = false
    private var ready: Bool?

    override init(frame: NSRect) {
        super.init(frame: frame)
        statusBar.windowSize = ModelWindows.window(for:)
        // Files dragged over the assistant show the strip as a drop target; dropped on the strip, they are offered
        // as attachments. Over the text the text view takes the drag itself, and links them. A mention dropped
        // beside the text goes in at the caret.
        registerForDraggedTypes([.fileURL, UnderlingMentions.pasteboardType])

        input.delegate = self
        input.placeholder = "Say what to liven."
        NotificationCenter.default.addObserver(self, selector: #selector(appWillQuit), name: NSApplication.willTerminateNotification, object: nil)
        input.onSubmit = { [weak self] in self?.send() }
        input.onWalk = { [weak self] back in self?.walk(back: back) ?? false }
        // Typing undoes in the prompt's own manager, which `undoManager(for:)` gives the text view; the window's is
        // the document's, one step per saved change, and typing is never one of those.
        input.allowsUndo = true
        // A file dropped or pasted on the text is a link where it lands, and a picture pasted with no file behind it
        // is kept beside the scene's transcript and linked.
        input.linksFiles = true
        input.keepPicture = { [weak self] data in self?.onKeepPicture?(data) }
        // A script or a take chosen with the paperclip stands on the entry until it is sent.
        entry.accepting = { url in await Attaching.attachment(for: url) }
        entry.offer = { Attaching.offer(for: $0) }
        entry.role = { Attaching.role(of: $0) }
        // How Tab indents, and the line numbers, off until Settings ▸ Assistant turns them on.
        input.tabs = Settings().editorTabs.underling
        entry.showsLineNumbers = text.promptLineNumbers
        attachButton.isBordered = false
        attachButton.imagePosition = .imageOnly
        attachButton.image = NSImage(systemSymbolName: "paperclip", accessibilityDescription: "Attach")?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .regular))
        attachButton.contentTintColor = .secondaryLabelColor
        attachButton.toolTip = "Attach a script, a take or a reference picture"
        attachButton.setAccessibilityLabel("Attach a script, a take or a reference picture")
        attachButton.target = self
        attachButton.action = #selector(chooseAttachments)
        whatNextButton.isBordered = false
        whatNextButton.imagePosition = .imageOnly
        whatNextButton.image = NSImage(systemSymbolName: "sparkles", accessibilityDescription: Importing.whatNext)?
            .withSymbolConfiguration(.init(pointSize: 13, weight: .regular))
        whatNextButton.contentTintColor = .secondaryLabelColor
        whatNextButton.toolTip = "Ask what comes next for this movie"
        whatNextButton.setAccessibilityLabel(Importing.whatNext)
        whatNextButton.target = self
        whatNextButton.action = #selector(whatNext)
        invitationButton.target = self
        invitationButton.action = #selector(whatNext)
        invitation.alignment = .center
        invitation.textColor = .secondaryLabelColor
        invitation.font = Pane.label
        sendButton.target = self
        sendButton.action = #selector(sendOrStop)
        queueButton.kind = .queue
        queueButton.toolTip = "Queue prompt (⇧Return)"
        queueButton.setAccessibilityLabel("Queue prompt")
        queueButton.target = self
        queueButton.action = #selector(queue)
        queueButton.isHidden = true
        queued.font = .systemFont(ofSize: Pane.captionSize)
        queued.textColor = .secondaryLabelColor
        connection.toolTip = "The model, effort and mode this movie’s conversation runs with. Click to change them."
        connection.onPress = { [weak self] in self?.onConfigure?() }
        connection.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        for button in [settingsButton, setUpButton] {
            button.target = self
            button.action = #selector(openSettings)
        }
        settingsButton.isHidden = true
        setUp.textColor = .secondaryLabelColor
        setUp.font = .systemFont(ofSize: Pane.captionSize)
        // The transcript's own menu, sent up the responder chain to the window as View's item is.
        let menu = NSMenu(title: "Transcript")
        menu.addItem(withTitle: "Clear Transcript…", action: #selector(DocumentWindowController.clearTranscript(_:)), keyEquivalent: "")
        transcriptView.menu = menu
        // A script or a take shows the scene's narration as it stands now, its words corrected in place.
        transcriptView.attachmentBody = { [weak self] attachment in self?.narrationBody(for: attachment) }
        transcriptView.attachmentRole = { Attaching.role(of: $0) }
        // A link chip in a sent prompt opens its file through the window, or is put back in the prompt.
        transcriptView.onOpenLink = { [weak self] url in self?.onOpenLink?(url) }
        transcriptView.onInsertLink = { [weak self] url in self?.insertLinks([url]) }
        transcriptView.onInsertMention = { [weak self] mention in self?.insertMention(mention) }

        let rule = NSBox()
        rule.boxType = .separator
        for v in [transcriptView, statusBar, rule, entry, attachButton, whatNextButton, settingsButton, queued, connection, queueButton,
                  sendButton, setUp, setUpButton, invitation, invitationButton] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        NSLayoutConstraint.activate([
            transcriptView.topAnchor.constraint(equalTo: topAnchor),
            transcriptView.leadingAnchor.constraint(equalTo: leadingAnchor),
            transcriptView.trailingAnchor.constraint(equalTo: trailingAnchor),
            transcriptView.bottomAnchor.constraint(equalTo: statusBar.topAnchor),
            statusBar.leadingAnchor.constraint(equalTo: leadingAnchor),
            statusBar.trailingAnchor.constraint(equalTo: trailingAnchor),
            rule.topAnchor.constraint(equalTo: statusBar.bottomAnchor),
            rule.leadingAnchor.constraint(equalTo: leadingAnchor),
            rule.trailingAnchor.constraint(equalTo: trailingAnchor),
            entry.topAnchor.constraint(equalTo: rule.bottomAnchor),
            entry.leadingAnchor.constraint(equalTo: leadingAnchor),
            entry.trailingAnchor.constraint(equalTo: trailingAnchor),
            entry.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -Self.toolbarHeight),
            sendButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            sendButton.centerYAnchor.constraint(equalTo: bottomAnchor, constant: -Self.toolbarHeight / 2),
            queueButton.trailingAnchor.constraint(equalTo: sendButton.leadingAnchor, constant: -8),
            queueButton.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            attachButton.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            attachButton.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            whatNextButton.leadingAnchor.constraint(equalTo: attachButton.trailingAnchor, constant: 8),
            whatNextButton.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            settingsButton.leadingAnchor.constraint(equalTo: whatNextButton.trailingAnchor, constant: 8),
            settingsButton.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            queued.leadingAnchor.constraint(equalTo: whatNextButton.trailingAnchor, constant: 8),
            invitation.centerXAnchor.constraint(equalTo: transcriptView.centerXAnchor),
            invitation.centerYAnchor.constraint(equalTo: transcriptView.centerYAnchor, constant: -16),
            invitation.widthAnchor.constraint(lessThanOrEqualTo: transcriptView.widthAnchor, constant: -48),
            invitationButton.centerXAnchor.constraint(equalTo: transcriptView.centerXAnchor),
            invitationButton.topAnchor.constraint(equalTo: invitation.bottomAnchor, constant: 12),
            queued.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            connection.centerXAnchor.constraint(equalTo: centerXAnchor).withPriority(.defaultLow),
            connection.centerYAnchor.constraint(equalTo: sendButton.centerYAnchor),
            connection.leadingAnchor.constraint(greaterThanOrEqualTo: queued.trailingAnchor, constant: 8),
            connection.trailingAnchor.constraint(lessThanOrEqualTo: queueButton.leadingAnchor, constant: -8),
            setUp.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            setUp.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -12),
            setUp.topAnchor.constraint(equalTo: entry.topAnchor, constant: 12),
            setUpButton.leadingAnchor.constraint(equalTo: setUp.leadingAnchor),
            setUpButton.topAnchor.constraint(equalTo: setUp.bottomAnchor, constant: 8),
        ])
        show(Transcript(), running: false, ready: nil)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    /// The entry grows to a share of the sidebar's height, which is this view's and its head's.
    override func layout() {
        super.layout()
        let height = superview?.bounds.height ?? bounds.height
        if entry.hostHeight != height { entry.hostHeight = height }
    }

    /// The editor, for the window to focus.
    var field: NSView { input }

    /// Links to these files at the prompt's caret, the prompt taking the keys.
    func insertLinks(_ urls: [URL]) {
        window?.makeFirstResponder(input)
        input.insertLinks(urls)
    }

    /// A mention at the prompt's caret, the prompt taking the keys.
    func insertMention(_ mention: String) {
        window?.makeFirstResponder(input)
        input.insertMention(mention)
    }

    /// What is typed and not sent.
    var draft: String {
        get { input.string }
        set {
            input.string = newValue
            // A walked or sent prompt is a new start: ⌘Z never brings back what was there before it.
            promptUndo.removeAllActions()
            edited()
        }
    }

    /// Shows the transcript as it stands, whether a request runs, and whether a connection is ready (none while that
    /// is still being found out, when the entry stays but cannot send), and how many prompts wait on the one running.
    func show(_ transcript: Transcript, running: Bool, ready: Bool?, queued count: Int = 0) {
        self.running = running
        self.ready = ready
        let name = Settings().connection?.title ?? ""
        transcriptView.connectionName = name.isEmpty ? "AI" : name
        transcriptView.show(transcript)
        statusBar.show(transcript)
        sendButton.kind = running ? .stop : .send
        sendButton.toolTip = running ? "Stop (Esc)" : "Send prompt (⇧Return)"
        sendButton.setAccessibilityLabel(running ? "Stop" : "Send prompt")
        sendButton.isEnabled = running || ready == true
        let unready = ready == false
        entry.isHidden = unready
        attachButton.isHidden = unready
        whatNextButton.isHidden = unready
        whatNextButton.isEnabled = !running
        invitationButton.isEnabled = !running
        invitation.isHidden = !inviting
        invitationButton.isHidden = !inviting
        sendButton.isHidden = unready
        connection.isHidden = unready
        setUp.isHidden = !unready
        setUpButton.isHidden = !unready
        input.isEditable = !unready
        queued.stringValue = running && count > 0 ? "\(count) queued" : ""
        let failed: Bool
        if case .failed = transcript.turns.last?.outcome { failed = true } else { failed = false }
        settingsButton.isHidden = !failed || running || unready
        queued.isHidden = !settingsButton.isHidden
        showQueueButton()
    }

    /// Whether the untitled window's invitation stands in the empty transcript's place (`Importing.invites`).
    func invite(_ shown: Bool) {
        inviting = shown
        invitation.isHidden = !shown
        invitationButton.isHidden = !shown
    }

    @objc private func whatNext() { onWhatNext?() }

    /// The scene's narration as it stands, which every narration block shows; and a correction made in one, which
    /// answers whether it was kept.
    var narration: (() -> NarrationBlock?)?
    var onCorrect: ((NarrationEdit) -> Bool)?
    /// A word clicked into in a block, and a word a drag or Shift-click reached, by place.
    var onPickWord: ((Int) -> Void)?
    var onReachWord: ((Int) -> Void)?
    /// The words selected, which every block outlines.
    var wordsSelected: ClosedRange<Int>? {
        didSet { for view in narrationBlocks.allObjects { view.chips.selected = wordsSelected } }
    }
    /// The narration blocks on show, each a view of the same words file.
    private let narrationBlocks = NSHashTable<NarrationBlockView>.weakObjects()

    /// The body under a script or a take: the narration block.
    private func narrationBody(for attachment: Attachment) -> NSView? {
        guard attachment.kind == .text || attachment.kind == .audio else { return nil }
        let view = NarrationBlockView(tokens: text.tokens)
        view.onEdit = { [weak self] edit in self?.onCorrect?(edit) ?? false }
        view.onPick = { [weak self] i in self?.onPickWord?(i) }
        view.onReach = { [weak self] i in self?.onReachWord?(i) }
        view.chips.selected = wordsSelected
        view.show(narration?())
        narrationBlocks.add(view)
        return view
    }

    /// The scene was read again: every narration block shows the words file as it is now.
    func narrationChanged() {
        guard narrationBlocks.count > 0 else { return }
        let block = narration?()
        for view in narrationBlocks.allObjects { view.show(block) }
    }

    /// A prompt went: the transcript follows its bottom again.
    func sent() { transcriptView.sent() }

    /// The chip's two lines: the connection in capitals, and its model, effort and mode as the scene runs them.
    func showChip(header: String, summary: String) {
        connection.show(header: header, summary: summary)
    }

    /// Settings changed: the transcript and the entry take the text sizes and the face now set, where they differ, and
    /// the entry its line numbers and how Tab indents.
    func settingsChanged() {
        input.tabs = Settings().editorTabs.underling
        let now = Settings().assistantText
        entry.showsLineNumbers = now.promptLineNumbers
        guard now != text else { return }
        let was = text
        text = now
        if now.transcriptSize != was.transcriptSize { transcriptView.tokens = now.tokens }
        if now.transcriptSize != was.transcriptSize || now.promptSize != was.promptSize || now.promptFace != was.promptFace {
            entry.use(now.tokens)
        }
    }

    @objc private func sendOrStop() {
        if running { onStop?() } else { send() }
    }

    @objc private func queue() { send() }

    @objc private func openSettings() { onOpenSettings?() }

    @objc private func chooseAttachments() { entry.chooseAttachments() }

    // MARK: Files dragged over the assistant

    private func draggedFiles(_ sender: NSDraggingInfo) -> [URL] {
        (sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]) ?? []
    }

    /// What files dragged over the assistant but off the strip do: the window's, which imports them.
    var windowDrop: UnderlingFileDrop?

    /// The drop target shows while files are over the assistant, lit and taking them over the strip; anywhere else
    /// the window takes them (`DropRouting`).
    private func overStrip(_ sender: NSDraggingInfo) -> NSDragOperation {
        if sender.draggingPasteboard.string(forType: UnderlingMentions.pasteboardType) != nil {
            return entry.isHidden || !input.isEditable ? [] : .copy
        }
        let files = draggedFiles(sender)
        guard !files.isEmpty else { return [] }
        guard !entry.isHidden else { return windowDrop?.over(sender) ?? [] }
        entry.showDropTarget(files)
        let over = entry.strip(contains: sender.draggingLocation)
        entry.lightDropTarget(over)
        if over {
            windowDrop?.exited()
            return .copy
        }
        return windowDrop?.over(sender) ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { overStrip(sender) }
    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation { overStrip(sender) }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        entry.showDropTarget(nil)
        windowDrop?.exited()
    }
    override func draggingEnded(_ sender: NSDraggingInfo) {
        entry.showDropTarget(nil)
        windowDrop?.exited()
    }
    override func concludeDragOperation(_ sender: NSDraggingInfo?) { entry.showDropTarget(nil) }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        if let mention = sender.draggingPasteboard.string(forType: UnderlingMentions.pasteboardType) {
            guard !entry.isHidden, input.isEditable else { return false }
            insertMention(mention)
            return true
        }
        let files = draggedFiles(sender)
        guard !files.isEmpty else { return false }
        guard !entry.isHidden, entry.strip(contains: sender.draggingLocation) else { return windowDrop?.drop(sender) ?? false }
        entry.attach(files)
        return true
    }

    /// Sends what is typed, with what is attached; while a request runs the window queues the words behind that one,
    /// and a prompt with attachments is not queued but waits on the entry. Attachments go with nothing typed, and set
    /// the narration alone. With nothing typed or attached, or no connection, it does nothing and the draft stays.
    private func send() {
        let text = input.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty || !entry.attachments.isEmpty, running || ready == true else { return }
        if running, !entry.attachments.isEmpty { return NSSound.beep() }
        if !text.isEmpty {
            history.sent(text)
            onHistory?(history)
        }
        draft = ""
        onSend?(text, entry.takeAttachments())
    }

    /// One step through the prompts sent before, the caret left on the edge it walked toward so the same key walks
    /// on. False when there is nothing that way.
    private func walk(back: Bool) -> Bool {
        guard let text = back ? history.back(current: input.string) : history.forward(current: input.string) else { return false }
        draft = text
        input.setSelectedRange(NSRange(location: back ? 0 : (text as NSString).length, length: 0))
        input.scrollRangeToVisible(input.selectedRange())
        return true
    }

    /// Return makes a new line, as any text view's does; Escape or ⌘. stops the request under way.
    func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        guard selector == #selector(NSResponder.cancelOperation(_:)), running else { return false }
        onStop?()
        return true
    }

    func textDidChange(_ notification: Notification) { edited() }

    /// The prompt's own undo manager, never the window's.
    func undoManager(for view: NSTextView) -> UndoManager? { promptUndo }

    /// What is typed changed: the entry fits it, the plus comes or goes, and the window hears.
    private func edited() {
        entry.fit()
        showQueueButton()
        keepDraftSoon()
    }

    /// The draft is kept a moment after typing pauses, and at once as the window closes or the app quits, so a
    /// keystroke never writes the defaults.
    private var draftTimer: Timer?
    static let draftPause: TimeInterval = 0.5

    private func keepDraftSoon() {
        draftTimer?.invalidate()
        draftTimer = Timer.scheduledTimer(withTimeInterval: Self.draftPause, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.keepDraft() }
        }
    }

    /// Keeps the draft now, where one is waiting to be kept.
    func keepDraft() {
        guard let timer = draftTimer else { return }
        timer.invalidate()
        draftTimer = nil
        onDraft?(input.string)
    }

    @objc private func appWillQuit() { keepDraft() }

    /// The plus shows while a request runs and something is typed to send after it.
    private func showQueueButton() {
        queueButton.isHidden = !running || sendButton.isHidden
            || input.string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

private extension NSLayoutConstraint {
    func withPriority(_ priority: NSLayoutConstraint.Priority) -> NSLayoutConstraint {
        self.priority = priority
        return self
    }
}

/// The prompt's editor: Underling's entry, which styles its markdown as typed and shows a placeholder while empty, with
/// Liven's keys: it sends on Shift-Return or ⌘Return, and hands the arrows that walk the history to its owner
/// (`PromptKeys`).
final class PromptTextView: UnderlingEntryTextView {
    var onSubmit: (() -> Void)?
    /// A step through the history, back or forward; false when there was none to take.
    var onWalk: ((Bool) -> Bool)?

    private static func isReturn(_ event: NSEvent) -> Bool { event.keyCode == 36 || event.keyCode == 76 }

    override func keyDown(with event: NSEvent) {
        let keys = event.modifierFlags
        // While an input method composes, every key is its own.
        if hasMarkedText() { return super.keyDown(with: event) }
        // While the completion list is open, its keys are its own.
        if completionHandles(event) { return }
        if Self.isReturn(event), PromptKeys.enter(shift: keys.contains(.shift), command: keys.contains(.command),
                                                  option: keys.contains(.option), control: keys.contains(.control)) == .submit {
            onSubmit?()
            return
        }
        if event.keyCode == 126 || event.keyCode == 125 {
            let back = event.keyCode == 126, range = selectedRange()
            let atBoundary = range.length == 0 && range.location == (back ? 0 : (string as NSString).length)
            if PromptKeys.arrow(option: keys.contains(.option), command: keys.contains(.command), atBoundary: atBoundary,
                                shift: keys.contains(.shift), control: keys.contains(.control)) == .history,
               onWalk?(back) == true {
                return
            }
        }
        super.keyDown(with: event)
    }

    /// ⌘Return arrives as a key equivalent, which a text view otherwise lets pass.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if window?.firstResponder === self, Self.isReturn(event), event.modifierFlags.contains(.command) {
            onSubmit?()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }
}

/// The prompt's buttons, round and filled as Tug's are: an arrow on the accent color to send, a square on red to
/// stop, a plus on the accent color to queue.
final class SubmitButton: NSButton {
    static let side: CGFloat = 28
    enum Kind { case send, stop, queue }
    var kind = Kind.send { didSet { needsDisplay = true } }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: Self.side, height: Self.side))
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    override var intrinsicContentSize: NSSize { NSSize(width: Self.side, height: Self.side) }
    override var isEnabled: Bool { didSet { needsDisplay = true } }

    override func draw(_ dirtyRect: NSRect) {
        let fill: NSColor = !isEnabled ? .quaternaryLabelColor : kind == .stop ? .systemRed : .controlAccentColor
        (isHighlighted ? fill.blended(withFraction: 0.2, of: .black) ?? fill : fill).setFill()
        NSBezierPath(ovalIn: bounds).fill()
        let name = switch kind { case .send: "arrow.up"; case .stop: "stop.fill"; case .queue: "plus" }
        let config = NSImage.SymbolConfiguration(pointSize: kind == .stop ? 10 : 13, weight: .bold)
            .applying(.init(paletteColors: [isEnabled ? .white : .tertiaryLabelColor]))
        guard let glyph = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else { return }
        let size = glyph.size
        glyph.draw(in: NSRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2, width: size.width, height: size.height))
    }
}

/// The two-line chip under the entry: the connection in small capitals over the summary of its settings, its
/// background showing under the pointer and while pressed.
final class AIChip: NSView {
    var onPress: (() -> Void)?
    private let header = NSTextField(labelWithString: "")
    private let summary = NSTextField(labelWithString: "")
    private var hovering = false { didSet { needsDisplay = true } }
    private var pressing = false { didSet { needsDisplay = true } }

    override init(frame: NSRect) {
        super.init(frame: frame)
        header.font = .systemFont(ofSize: Pane.captionSize, weight: .semibold)
        header.textColor = .tertiaryLabelColor
        header.alignment = .center
        summary.font = .systemFont(ofSize: Pane.captionSize)
        summary.textColor = .secondaryLabelColor
        summary.alignment = .center
        summary.lineBreakMode = .byTruncatingTail
        summary.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        let stack = NSStackView(views: [header, summary])
        stack.orientation = .vertical
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 3),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -3),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
        ])
        // One button to accessibility, its words its label.
        for label in [header, summary] { label.setAccessibilityElement(false) }
        setAccessibilityElement(true)
        setAccessibilityRole(.button)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect], owner: self))
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    func show(header text: String, summary words: String) {
        header.stringValue = text
        summary.stringValue = words
        setAccessibilityLabel("\(text): \(words)")
    }

    override func draw(_ dirtyRect: NSRect) {
        guard hovering || pressing else { return }
        NSColor.labelColor.withAlphaComponent(pressing ? 0.12 : 0.06).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 6, yRadius: 6).fill()
    }

    /// The chip takes every press in its bounds, its words included.
    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    override func mouseEntered(with event: NSEvent) { hovering = true }
    override func mouseExited(with event: NSEvent) { hovering = false }
    override func mouseDown(with event: NSEvent) { pressing = true }

    override func mouseUp(with event: NSEvent) {
        pressing = false
        if bounds.contains(convert(event.locationInWindow, from: nil)) { onPress?() }
    }

    override func accessibilityPerformPress() -> Bool {
        onPress?()
        return true
    }
}
