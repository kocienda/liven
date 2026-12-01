// Find and replace in a text view, as Tug's editors have it: one bar over `UnderlingFind`, shown in the text view's
// scroll view above the text, with the find field, a replace field when opened for replace, the case, whole word and
// regular expression toggles, the count with the current match, Find Previous and Find Next, and Done. Every match is
// highlighted in the text and the current one is the selection. The query and its options are app-wide, the options
// kept in the defaults, so ⌘G in one editor finds what was typed in the other. Edit ▸ Find's seven items reach the
// editor with the keys through one action, `performFindCommand(_:)`, each naming its command in `representedObject`;
// the bar answers them too, so they work while its fields have the keys.
import AppKit

/// Edit ▸ Find's seven commands, in menu order.
public enum UnderlingFindCommand: String, CaseIterable, Sendable {
    case find, findNext, findPrevious, useSelection, findAndReplace, replace, replaceAll

    public var title: String {
        switch self {
        case .find: return "Find…"
        case .findNext: return "Find Next"
        case .findPrevious: return "Find Previous"
        case .useSelection: return "Use Selection for Find"
        case .findAndReplace: return "Find and Replace…"
        case .replace: return "Replace"
        case .replaceAll: return "Replace All"
        }
    }

    /// The action of every Edit ▸ Find item.
    public static let action = #selector(UnderlingScriptTextView.performFindCommand(_:))

    /// The command a menu item names.
    public static func of(_ sender: Any?) -> UnderlingFindCommand? {
        ((sender as? NSMenuItem)?.representedObject as? String).flatMap(UnderlingFindCommand.init(rawValue:))
    }

    /// Whether a key is ⌘E alone, Use Selection for Find, which an editor takes before the menu bar sees it: the
    /// app's File menu may hold ⌘E for something else, which keeps it wherever no editor has the keys.
    static func isUseSelection(_ event: NSEvent) -> Bool {
        event.type == .keyDown && event.charactersIgnoringModifiers?.lowercased() == "e"
            && event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
    }
}

/// What every find bar shares: the query, the replacement and the options, the options kept in the defaults.
public enum UnderlingFindState {
    static let optionsKey = "UnderlingFindOptions"
    static let changed = Notification.Name("UnderlingFindStateChanged")

    /// The defaults the options are kept in; tests give their own.
    nonisolated(unsafe) static var defaults = UserDefaults.standard

    public static var options: UnderlingFind.Options {
        get {
            guard let data = defaults.data(forKey: optionsKey),
                  let options = try? JSONDecoder().decode(UnderlingFind.Options.self, from: data) else { return .init() }
            return options
        }
        set {
            defaults.set(try? JSONEncoder().encode(newValue), forKey: optionsKey)
            NotificationCenter.default.post(name: changed, object: nil)
        }
    }

    nonisolated(unsafe) public static var pattern = "" {
        didSet { if pattern != oldValue { NotificationCenter.default.post(name: changed, object: nil) } }
    }

    nonisolated(unsafe) public static var replacement = ""

    /// The query as a search over the options.
    public static var find: UnderlingFind { UnderlingFind(pattern, options: options) }

    /// What the bar's count says.
    public static func countText(_ info: UnderlingFind.Info, problem: String?, pattern: String) -> String {
        if problem != nil { return "Not valid" }
        if pattern.isEmpty { return "" }
        if info.count == 0 { return "No matches" }
        let total = info.capped ? "\(info.count)+" : "\(info.count)"
        guard let current = info.current else { return info.count == 1 && !info.capped ? "1 match" : "\(total) matches" }
        return "\(current + 1) of \(total)"
    }
}

/// A text view the finder can search and change: it makes a find's edit as one change and one undo step.
@MainActor
protocol UnderlingFindable: NSTextView {
    func applyFound(_ edit: UnderlingLineEditing.Edit, named name: String)
}

/// The find bar of one text view and what it does there.
@MainActor
public final class UnderlingFinder: NSObject, NSSearchFieldDelegate {
    weak var textView: NSTextView?
    public let bar = UnderlingFindBar()
    /// Where a search typed into the field lands from: the selection's start when the bar was opened.
    private var anchor = 0
    private var observers: [NSObjectProtocol] = []
    private var pendingUpdate = false

    init(textView: NSTextView) {
        self.textView = textView
        super.init()
        bar.finder = self
        bar.findField.delegate = self
        bar.replaceField.delegate = self
        bar.onToggle = { [weak self] options in UnderlingFindState.options = options; self?.searchAgain() }
        bar.onStep = { [weak self] forward in self?.step(forward: forward) }
        bar.onReplace = { [weak self] all in all ? self?.replaceAll() : self?.replace() }
        bar.onDone = { [weak self] in self?.close() }
    }

    /// Whether the bar shows.
    public var isShown: Bool { scrollView?.isFindBarVisible == true && scrollView?.findBarView === bar }

    private var scrollView: NSScrollView? { textView?.enclosingScrollView }

    /// Called when the bar shows, hides or changes its height, for a host that sizes the scroll view to its text.
    var onBarChange: (() -> Void)?

    func barChanged() { onBarChange?() }

    /// The height the bar takes from the scroll view while it shows.
    var barHeight: CGFloat { isShown ? bar.frame.height : 0 }

    // MARK: Commands

    public func validate(_ command: UnderlingFindCommand) -> Bool {
        guard let textView else { return false }
        let editable = textView.isEditable && !textView.hasMarkedText()
        switch command {
        case .find: return true
        case .findAndReplace: return editable
        case .useSelection: return textView.selectedRange().length > 0
        case .findNext, .findPrevious: return UnderlingFindState.find.isActive
        case .replace, .replaceAll: return editable && UnderlingFindState.find.isActive
        }
    }

    public func perform(_ command: UnderlingFindCommand) {
        guard validate(command) else { return }
        switch command {
        case .find: show(replace: false)
        case .findAndReplace: show(replace: true)
        case .findNext: step(forward: true)
        case .findPrevious: step(forward: false)
        case .useSelection: useSelection()
        case .replace: replace()
        case .replaceAll: replaceAll()
        }
    }

    // MARK: Showing

    /// Shows the bar with its field selected, for replace or not.
    public func show(replace: Bool) {
        guard let textView, let scrollView else { return }
        if UnderlingFindState.pattern.isEmpty,
           let found = NSPasteboard(name: .find).string(forType: .string), !found.contains("\n") {
            UnderlingFindState.pattern = found
        }
        anchor = textView.selectedRange().location
        bar.showsReplace = replace || (isShown && bar.showsReplace)
        bar.load(pattern: UnderlingFindState.pattern, replacement: UnderlingFindState.replacement,
                 options: UnderlingFindState.options)
        if scrollView.findBarView !== bar { scrollView.findBarView = bar }
        scrollView.findBarPosition = .aboveContent
        scrollView.isFindBarVisible = true
        scrollView.findBarViewDidChangeHeight()
        observe()
        onBarChange?()
        update()
        textView.window?.makeFirstResponder(bar.findField)
        bar.findField.currentEditor()?.selectAll(nil)
    }

    /// Hides the bar, takes the highlights off, and gives the keys back to the text.
    public func close() {
        guard let textView, let scrollView, isShown else { return }
        scrollView.isFindBarVisible = false
        clearHighlights()
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        onBarChange?()
        textView.window?.makeFirstResponder(textView)
    }

    private func observe() {
        guard observers.isEmpty, let textView else { return }
        let center = NotificationCenter.default
        if let storage = textView.textStorage {
            observers.append(center.addObserver(forName: NSTextStorage.didProcessEditingNotification, object: storage,
                                                queue: .main) { [weak self] note in
                guard let storage = note.object as? NSTextStorage, storage.editedMask.contains(.editedCharacters) else { return }
                MainActor.assumeIsolated { self?.scheduleUpdate() }
            })
        }
        observers.append(center.addObserver(forName: NSTextView.didChangeSelectionNotification, object: textView,
                                            queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleUpdate() }
        })
        observers.append(center.addObserver(forName: UnderlingFindState.changed, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.isShown else { return }
                if self.bar.findField.currentEditor() == nil {
                    self.bar.load(pattern: UnderlingFindState.pattern, replacement: UnderlingFindState.replacement,
                                  options: UnderlingFindState.options)
                }
                self.scheduleUpdate()
            }
        })
    }

    private func scheduleUpdate() {
        guard !pendingUpdate else { return }
        pendingUpdate = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.pendingUpdate = false
            self.update()
        }
    }

    // MARK: Searching

    /// The count and the highlights, for the text and its selection as they stand.
    func update() {
        guard let textView, isShown else { return }
        let find = UnderlingFindState.find
        let text = textView.string
        let info = find.info(in: text, selection: textView.selectedRange())
        bar.showCount(UnderlingFindState.countText(info, problem: find.problem, pattern: find.pattern),
                      problem: find.problem)
        highlight(find.matches(in: text).ranges)
    }

    /// The query typed or an option changed: the count and highlights again, and the selection on the match the
    /// search lands on from where the bar was opened.
    private func searchAgain() {
        guard let textView else { return }
        let find = UnderlingFindState.find
        if let landing = find.landing(in: textView.string, anchor: anchor) { reveal(landing, indicate: false) }
        update()
    }

    private func step(forward: Bool) {
        guard let textView else { return }
        let find = UnderlingFindState.find
        let selection = textView.selectedRange()
        let found = forward ? find.next(in: textView.string, after: selection)
            : find.previous(in: textView.string, before: selection)
        guard let found else { NSSound.beep(); return }
        anchor = found.location
        reveal(found, indicate: true)
    }

    private func useSelection() {
        guard let textView else { return }
        let text = (textView.string as NSString).substring(with: textView.selectedRange())
        // The selection is found as written, so under a regular expression its special characters are escaped.
        let selected = UnderlingFindState.options.regex ? NSRegularExpression.escapedPattern(for: text) : text
        UnderlingFindState.pattern = selected
        let board = NSPasteboard(name: .find)
        board.clearContents()
        board.setString(text, forType: .string)
        anchor = textView.selectedRange().location
        if isShown {
            bar.load(pattern: selected, replacement: UnderlingFindState.replacement, options: UnderlingFindState.options)
            update()
        }
    }

    private func replace() {
        guard let textView = textView as? (NSTextView & UnderlingFindable) else { return }
        guard let edit = UnderlingFindState.find.replacing(in: textView.string, selection: textView.selectedRange(),
                                                             with: UnderlingFindState.replacement) else { NSSound.beep(); return }
        textView.applyFound(edit, named: UnderlingFindCommand.replace.title)
        anchor = edit.selection.location
        update()
    }

    private func replaceAll() {
        guard let textView = textView as? (NSTextView & UnderlingFindable) else { return }
        guard let edit = UnderlingFindState.find.replacingAll(in: textView.string, selection: textView.selectedRange(),
                                                                with: UnderlingFindState.replacement) else { NSSound.beep(); return }
        textView.applyFound(edit, named: UnderlingFindCommand.replaceAll.title)
        update()
    }

    private func reveal(_ range: NSRange, indicate: Bool) {
        guard let textView else { return }
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
        if indicate { textView.showFindIndicator(for: range) }
    }

    // MARK: Highlights

    private var highlighted: [NSRange] = []

    private func highlight(_ ranges: [NSRange]) {
        guard let manager = textView?.layoutManager else { return }
        clearHighlights()
        let length = textView?.textStorage?.length ?? 0
        let color = NSColor.systemYellow.withAlphaComponent(0.35)
        for range in ranges where NSMaxRange(range) <= length {
            manager.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: range)
        }
        highlighted = ranges
    }

    private func clearHighlights() {
        guard let manager = textView?.layoutManager else { return }
        let length = textView?.textStorage?.length ?? 0
        if !highlighted.isEmpty, length > 0 {
            manager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: NSRange(location: 0, length: length))
        }
        highlighted = []
    }

    /// The ranges highlighted now, for tests.
    var highlightedRanges: [NSRange] { highlighted }

    // MARK: The fields

    public func controlTextDidChange(_ note: Notification) {
        guard let field = note.object as? NSTextField else { return }
        if field === bar.findField {
            UnderlingFindState.pattern = field.stringValue
            searchAgain()
        } else if field === bar.replaceField {
            UnderlingFindState.replacement = field.stringValue
        }
    }

    /// Return finds the next (Shift-Return the previous) in the find field and replaces in the replace field; Escape
    /// closes the bar.
    public func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(NSResponder.insertNewline(_:)):
            let shift = NSApp.currentEvent?.modifierFlags.contains(.shift) == true
            if control === bar.replaceField { replace() } else { step(forward: !shift) }
            return true
        case #selector(NSResponder.cancelOperation(_:)):
            close()
            return true
        default:
            return false
        }
    }
}

/// The bar itself: two rows, the second shown for replace.
@MainActor
public final class UnderlingFindBar: NSView, NSMenuItemValidation {
    weak var finder: UnderlingFinder?
    public let findField = NSSearchField()
    public let replaceField = NSTextField()
    let count = NSTextField(labelWithString: "")
    let caseToggle = UnderlingFindBar.toggle("Aa", tip: "Match Case")
    let wordToggle = UnderlingFindBar.toggle("W", tip: "Whole Words")
    let regexToggle = UnderlingFindBar.toggle(".*", tip: "Regular Expression")
    private let steps = NSSegmentedControl()
    private let replaceOne = NSButton(title: "Replace", target: nil, action: nil)
    private let replaceEvery = NSButton(title: "All", target: nil, action: nil)
    private let done = NSButton(title: "Done", target: nil, action: nil)
    private let replaceRow: NSStackView
    private let rows: NSStackView

    var onToggle: ((UnderlingFind.Options) -> Void)?
    var onStep: ((Bool) -> Void)?
    var onReplace: ((Bool) -> Void)?
    var onDone: (() -> Void)?

    static let rowHeight: CGFloat = 30

    private static func toggle(_ title: String, tip: String) -> NSButton {
        let button = NSButton(title: title, target: nil, action: nil)
        button.setButtonType(.pushOnPushOff)
        button.bezelStyle = .accessoryBarAction
        button.controlSize = .small
        button.font = .monospacedSystemFont(ofSize: 11, weight: .medium)
        button.toolTip = tip
        button.setAccessibilityLabel(tip)
        return button
    }

    init() {
        let font = NSFont.systemFont(ofSize: 12)
        findField.placeholderString = "Find"
        findField.font = font
        findField.sendsSearchStringImmediately = true
        (findField.cell as? NSSearchFieldCell)?.sendsWholeSearchString = false
        replaceField.placeholderString = "Replace"
        replaceField.font = font
        replaceField.bezelStyle = .roundedBezel
        count.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        count.textColor = .secondaryLabelColor
        count.alignment = .right
        steps.segmentCount = 2
        steps.trackingMode = .momentary
        steps.segmentStyle = .separated
        steps.controlSize = .small
        steps.setImage(NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "Find Previous"), forSegment: 0)
        steps.setImage(NSImage(systemSymbolName: "chevron.right", accessibilityDescription: "Find Next"), forSegment: 1)
        steps.setToolTip("Find Previous (⇧⌘G)", forSegment: 0)
        steps.setToolTip("Find Next (⌘G)", forSegment: 1)
        for button in [replaceOne, replaceEvery, done] {
            button.bezelStyle = .push
            button.controlSize = .small
            button.font = .systemFont(ofSize: 11)
        }
        let findRow = NSStackView(views: [findField, count, steps, caseToggle, wordToggle, regexToggle, done])
        replaceRow = NSStackView(views: [replaceField, replaceOne, replaceEvery])
        for row in [findRow, replaceRow] {
            row.orientation = .horizontal
            row.spacing = 6
            row.alignment = .centerY
            row.heightAnchor.constraint(equalToConstant: Self.rowHeight).isActive = true
        }
        findField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        replaceField.setContentHuggingPriority(.defaultLow, for: .horizontal)
        findField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        replaceField.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        count.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)
        count.widthAnchor.constraint(greaterThanOrEqualToConstant: 64).isActive = true
        findField.widthAnchor.constraint(greaterThanOrEqualToConstant: 60).isActive = true
        rows = NSStackView(views: [findRow, replaceRow])
        rows.orientation = .vertical
        rows.spacing = 0
        rows.alignment = .leading
        rows.translatesAutoresizingMaskIntoConstraints = false
        super.init(frame: NSRect(x: 0, y: 0, width: 400, height: Self.rowHeight + 4))
        addSubview(rows)
        NSLayoutConstraint.activate([
            rows.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            rows.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            rows.topAnchor.constraint(equalTo: topAnchor, constant: 2),
            findRow.widthAnchor.constraint(equalTo: rows.widthAnchor),
            replaceRow.widthAnchor.constraint(equalTo: rows.widthAnchor),
        ])
        for toggle in [caseToggle, wordToggle, regexToggle] {
            toggle.target = self
            toggle.action = #selector(toggled(_:))
        }
        steps.target = self
        steps.action = #selector(stepped(_:))
        replaceOne.target = self
        replaceOne.action = #selector(replaced(_:))
        replaceEvery.target = self
        replaceEvery.action = #selector(replaced(_:))
        replaceEvery.toolTip = "Replace All (⌥⇧⌘G)"
        replaceOne.toolTip = "Replace (⌥⌘G)"
        done.target = self
        done.action = #selector(finished(_:))
        done.keyEquivalent = ""
        // Tab goes between the two fields, which stand in no window's key view loop of their own.
        findField.nextKeyView = replaceField
        replaceField.nextKeyView = findField
        showsReplace = false
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Whether the replace row shows; the bar's height follows.
    public var showsReplace = false {
        didSet {
            replaceRow.isHidden = !showsReplace
            let height = (showsReplace ? 2 : 1) * Self.rowHeight + 4
            if frame.height != height {
                setFrameSize(NSSize(width: frame.width, height: height))
                (superview as? NSScrollView)?.findBarViewDidChangeHeight()
                finder?.barChanged()
            }
        }
    }

    func load(pattern: String, replacement: String, options: UnderlingFind.Options) {
        if findField.stringValue != pattern { findField.stringValue = pattern }
        if replaceField.stringValue != replacement { replaceField.stringValue = replacement }
        caseToggle.state = options.caseSensitive ? .on : .off
        wordToggle.state = options.wholeWord ? .on : .off
        regexToggle.state = options.regex ? .on : .off
    }

    func showCount(_ text: String, problem: String?) {
        count.stringValue = text
        count.textColor = problem == nil ? .secondaryLabelColor : .systemOrange
        count.toolTip = problem
    }

    var options: UnderlingFind.Options {
        .init(caseSensitive: caseToggle.state == .on, wholeWord: wordToggle.state == .on, regex: regexToggle.state == .on)
    }

    @objc private func toggled(_ sender: NSButton) { onToggle?(options) }
    @objc private func stepped(_ sender: NSSegmentedControl) { onStep?(sender.selectedSegment == 1) }
    @objc private func replaced(_ sender: NSButton) { onReplace?(sender === replaceEvery) }
    @objc private func finished(_ sender: NSButton) { onDone?() }

    public override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: isFlipped ? bounds.maxY - 1 : 0, width: bounds.width, height: 1).fill()
    }

    // MARK: Edit ▸ Find while the bar's fields have the keys

    @objc public func performFindCommand(_ sender: Any?) {
        guard let command = UnderlingFindCommand.of(sender) else { return }
        finder?.perform(command)
    }

    public func validateMenuItem(_ item: NSMenuItem) -> Bool {
        guard item.action == UnderlingFindCommand.action, let command = UnderlingFindCommand.of(item) else { return false }
        if command == .useSelection { return false }
        return finder?.validate(command) ?? false
    }

    /// Escape anywhere in the bar closes it.
    public override func cancelOperation(_ sender: Any?) { onDone?() }
}
