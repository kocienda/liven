// Liven ▸ Settings…: one window with two panes, General and AI, chosen from its toolbar. General shows the styles
// folder the File menu also sets; AI says which connection the prompt reaches the AI through, with that connection's
// own settings beneath the choice. Every control writes to `Settings` at once, and each pane redraws from `Settings`
// whenever the defaults change, so the menu and the window never disagree.

import AppKit
import LivenAppCore

@MainActor
final class SettingsWindowController: NSWindowController {
    static let shared = SettingsWindowController()

    private init() {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.addTabViewItem(Self.pane(GeneralPane(), "General", "gearshape"))
        tabs.addTabViewItem(Self.pane(AIPane(), "AI", "sparkles"))
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.setFrameAutosaveName("Settings")
        super.init(window: window)
    }

    required init?(coder: NSCoder) { fatalError("the settings window is made in code") }

    private static func pane(_ controller: NSViewController, _ label: String, _ symbol: String) -> NSTabViewItem {
        // The tab controller titles the window with the shown pane's title, as a settings window is titled.
        controller.title = label
        let item = NSTabViewItem(viewController: controller)
        item.label = label
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: label)
        return item
    }

    enum Pane: Int {
        case general, ai
    }

    func show(pane: Pane? = nil) {
        if let pane, let tabs = contentViewController as? NSTabViewController { tabs.selectedTabViewItemIndex = pane.rawValue }
        if window?.isVisible != true { window?.center() }
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
    }
}

/// A pane that redraws from the settings whenever the defaults change, whoever changed them.
@MainActor
class SettingsPane: NSViewController {
    private var observer: NSObjectProtocol?

    override func viewDidLoad() {
        super.viewDidLoad()
        observer = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        refresh()
    }

    func refresh() {}

    static func pane(_ rows: [NSView]) -> NSView {
        let stack = NSStackView(views: rows)
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        stack.edgeInsets = NSEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.setHuggingPriority(.defaultHigh, for: .vertical)
        let view = NSView()
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            // The rows sit at the top of a pane taller than they are.
            stack.bottomAnchor.constraint(lessThanOrEqualTo: view.bottomAnchor),
            {
                let fit = stack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
                fit.priority = NSLayoutConstraint.Priority(1)
                return fit
            }(),
            view.widthAnchor.constraint(equalToConstant: 480),
        ])
        return view
    }

    static func note(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.textColor = .secondaryLabelColor
        field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        return field
    }
}

/// The library folder, as File ▸ Choose Library Folder… sets it: where a scene's `[style] name` is looked up, in
/// its `styles`, and what the library panel lists. The buttons send the menu's own actions, so choosing here
/// reopens every scene just as the menu does.
final class GeneralPane: SettingsPane {
    private let folder = NSPathControl()
    private let none = NSTextField(labelWithString: "None")
    private let clear = NSButton(title: "Use No Library", target: nil, action: #selector(AppDelegate.clearLibrary(_:)))

    override func loadView() {
        folder.pathStyle = .standard
        folder.isEditable = false
        folder.setContentHuggingPriority(.defaultLow, for: .horizontal)
        none.lineBreakMode = .byTruncatingMiddle
        let value = NSStackView(views: [folder, none])
        let choose = NSButton(title: "Choose…", target: nil, action: #selector(AppDelegate.chooseLibraryFolder(_:)))
        let buttons = NSStackView(views: [choose, clear])
        view = Self.pane([
            NSTextField(labelWithString: "Library folder:"),
            value,
            buttons,
            Self.note("The library holds `styles`, `props` and `templates` for every scene. A scene whose `[style] name` is not built in is drawn with the style of that name from its `styles`."),
        ])
    }

    override func refresh() {
        let settings = Settings()
        let url = settings.libraryFolder
        folder.url = url
        folder.isHidden = url == nil
        none.isHidden = url != nil
        // A styles folder chosen before there was a library keeps working until one is chosen.
        none.stringValue = settings.stylesFolder.map { "None. Styles are read from \($0.path)." } ?? "None"
        clear.isEnabled = settings.stylesFolder != nil
    }
}

/// Which connection the prompt reaches the AI through, and beneath the choice that connection's settings. Neither is
/// chosen until the user chooses one here or the app chooses one on first use.
final class AIPane: SettingsPane {
    private var choices: [AIConnectionKind: NSButton] = [:]
    /// Each connection's own settings, shown beneath the choice while it is chosen.
    private(set) var sections: [AIConnectionKind: NSStackView] = [:]
    private let unchosen = SettingsPane.note("Choose how Liven reaches the AI that writes a scene from your prompt.")

    override func loadView() {
        var rows: [NSView] = [NSTextField(labelWithString: "Connect through:")]
        for kind in AIConnectionKind.allCases {
            let button = NSButton(radioButtonWithTitle: kind.title, target: self, action: #selector(choose(_:)))
            button.tag = AIConnectionKind.allCases.firstIndex(of: kind)!
            choices[kind] = button
            rows.append(button)
        }
        let box = NSBox()
        box.boxType = .separator
        rows.append(box)
        rows.append(unchosen)
        for kind in AIConnectionKind.allCases {
            let section = NSStackView()
            section.orientation = .vertical
            section.alignment = .leading
            section.setHuggingPriority(.defaultHigh, for: .vertical)
            sections[kind] = section
            section.addArrangedSubview(kind == .claudeCode ? ClaudeCodeSection() : APISection())
            rows.append(section)
        }
        view = Self.pane(rows)
        box.widthAnchor.constraint(equalTo: view.widthAnchor, constant: -40).isActive = true
    }

    @objc private func choose(_ sender: NSButton) {
        Settings().connection = AIConnectionKind.allCases[sender.tag]
    }

    override func refresh() {
        let chosen = Settings().connection
        for (kind, button) in choices { button.state = kind == chosen ? .on : .off }
        for (kind, section) in sections { section.isHidden = kind != chosen }
        unchosen.isHidden = chosen != nil
    }
}

/// Claude Code's settings: where it stands in one line, with Sign In when signed out and Retry when it did not answer;
/// the path of a `claude` that is not where the app looks; the model; and Test, which sends one small request and says
/// what came back. The state is read again each time the section is shown and after the path changes.
final class ClaudeCodeSection: NSStackView, NSTextFieldDelegate {
    /// The models offered: Claude Code's own default, then the aliases it takes for the latest of each.
    static let models: [(title: String, alias: String?)] = [("Claude Code’s default", nil), ("Opus", "opus"), ("Sonnet", "sonnet"), ("Haiku", "haiku")]

    private let state = NSTextField(labelWithString: "Checking…")
    private let signIn = NSButton(title: "Sign In…", target: nil, action: nil)
    private let retry = NSButton(title: "Retry", target: nil, action: nil)
    private let get = NSButton(title: "Get Claude Code…", target: nil, action: nil)
    private let path = NSTextField()
    private let model = NSPopUpButton()
    private let test = NSButton(title: "Test", target: nil, action: nil)
    private let answer = SettingsPane.note("")
    private var probing: Task<Void, Never>?
    private var testing: Task<Void, Never>?

    init() {
        super.init(frame: .zero)
        orientation = .vertical
        setHuggingPriority(.defaultHigh, for: .vertical)
        alignment = .leading
        spacing = 10
        for (button, action) in [(signIn, #selector(signInClicked)), (retry, #selector(probe)), (get, #selector(getClicked)), (test, #selector(testClicked))] {
            button.target = self
            button.action = action
        }
        state.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        path.placeholderString = "on the PATH, or ~/.local/bin/claude"
        path.delegate = self
        path.stringValue = Settings().claudePath ?? ""
        path.widthAnchor.constraint(equalToConstant: 300).isActive = true
        for (title, _) in Self.models { model.addItem(withTitle: title) }
        model.selectItem(at: Self.models.firstIndex { $0.alias == Settings().claudeModel } ?? 0)
        model.target = self
        model.action = #selector(modelChosen)
        answer.preferredMaxLayoutWidth = 440
        addArrangedSubview(NSStackView(views: [state, signIn, retry, get]))
        addArrangedSubview(NSStackView(views: [NSTextField(labelWithString: "Path:"), path]))
        addArrangedSubview(NSStackView(views: [NSTextField(labelWithString: "Model:"), model]))
        addArrangedSubview(NSStackView(views: [test]))
        addArrangedSubview(answer)
        addArrangedSubview(SettingsPane.note("Claude Code uses your own sign-in and plan. It edits the scene file in its folder, and may run Liven’s checker; it is allowed nothing else."))
        show(nil)
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { probe() }
    }

    /// The state line and the buttons that go with it; none while the state is being read.
    private func show(_ found: ClaudeCodeState?) {
        state.stringValue = found?.line ?? "Checking…"
        signIn.isHidden = found != .signedOut
        retry.isHidden = found != .noAnswer
        get.isHidden = found != .notInstalled
        test.isEnabled = found?.isReady == true && testing == nil
    }

    @objc private func probe() {
        probing?.cancel()
        show(nil)
        probing = Task { [weak self] in
            let found = await ClaudeCodeConnection.state()
            guard !Task.isCancelled else { return }
            self?.show(found)
        }
    }

    @objc private func signInClicked() {
        probing?.cancel()
        state.stringValue = "Signing in, in your browser…"
        signIn.isHidden = true
        probing = Task { [weak self] in
            let found = await ClaudeCodeConnection.signIn()
            guard !Task.isCancelled else { return }
            self?.show(found)
        }
    }

    @objc private func getClicked() {
        NSWorkspace.shared.open(ClaudeCode.homepage)
    }

    @objc private func modelChosen() {
        Settings().claudeModel = Self.models[model.indexOfSelectedItem].alias
    }

    func controlTextDidEndEditing(_ note: Notification) {
        let named = path.stringValue.trimmingCharacters(in: .whitespaces)
        guard named != (Settings().claudePath ?? "") else { return }
        Settings().claudePath = named
        probe()
    }

    @objc private func testClicked() {
        answer.stringValue = "Sending…"
        answer.textColor = .secondaryLabelColor
        test.isEnabled = false
        testing = Task { [weak self] in
            let connection = ClaudeCodeConnection()
            let said: String
            var failed = false
            do { said = try await connection.test() } catch {
                said = "\(error)"
                failed = true
            }
            guard let self else { return }
            self.testing = nil
            self.answer.stringValue = said
            self.answer.textColor = failed ? .systemRed : .secondaryLabelColor
            self.test.isEnabled = true
        }
    }
}

/// The Anthropic API's settings: the key, kept in the keychain and shown only as set or not; the model, from the
/// API's list once a key is set; and Test. Fallbacks are always on, and the section says so.
final class APISection: NSStackView {
    private let state = NSTextField(labelWithString: "")
    private let key = NSSecureTextField()
    private let save = NSButton(title: "Save Key", target: nil, action: nil)
    private let remove = NSButton(title: "Remove Key", target: nil, action: nil)
    private let model = NSPopUpButton()
    private let test = NSButton(title: "Test", target: nil, action: nil)
    private let answer = SettingsPane.note("")
    private var testing = false

    init() {
        super.init(frame: .zero)
        orientation = .vertical
        setHuggingPriority(.defaultHigh, for: .vertical)
        alignment = .leading
        spacing = 10
        for (button, action) in [(save, #selector(saveKey)), (remove, #selector(removeKey)), (test, #selector(testClicked))] {
            button.target = self
            button.action = action
        }
        state.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        key.placeholderString = "sk-ant-…"
        key.widthAnchor.constraint(equalToConstant: 260).isActive = true
        model.target = self
        model.action = #selector(modelChosen)
        answer.preferredMaxLayoutWidth = 440
        addArrangedSubview(NSStackView(views: [state, remove]))
        addArrangedSubview(NSStackView(views: [NSTextField(labelWithString: "Key:"), key, save]))
        addArrangedSubview(NSStackView(views: [NSTextField(labelWithString: "Model:"), model]))
        addArrangedSubview(NSStackView(views: [test]))
        addArrangedSubview(answer)
        addArrangedSubview(SettingsPane.note("Make a key in the Anthropic Console; the API bills each request to it, apart from any Claude plan. The key is kept in your keychain. Requests ask for high effort, and fallbacks are on: when a model declines, the API tries the one Anthropic recommends for the request."))
        showModels([(AnthropicAPI.defaultModel, "Claude Opus 5.5")])
        refresh()
    }

    required init?(coder: NSCoder) { fatalError("made in code") }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { refresh() }
    }

    private func refresh() {
        let set = AnthropicKey.isSet
        state.stringValue = set ? "A key is set" : "No key"
        remove.isHidden = !set
        test.isEnabled = set && !testing
        if set { loadModels() }
    }

    /// The popup filled with `models`, the chosen one kept in it even when the list does not name it.
    private func showModels(_ models: [(id: String, name: String)]) {
        var list = models
        let chosen = Settings().apiModel
        if !list.contains(where: { $0.id == chosen }) { list.insert((chosen, chosen), at: 0) }
        model.removeAllItems()
        for entry in list {
            model.addItem(withTitle: entry.name == entry.id ? entry.id : "\(entry.name) (\(entry.id))")
            model.lastItem?.representedObject = entry.id
        }
        model.selectItem(at: list.firstIndex { $0.id == chosen } ?? 0)
    }

    private func loadModels() {
        Task { [weak self] in
            guard let models = try? await AnthropicAPIConnection.models(), !models.isEmpty else { return }
            self?.showModels(models)
        }
    }

    @objc private func saveKey() {
        let entered = key.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entered.isEmpty else { return }
        do {
            try AnthropicKey.save(entered)
            key.stringValue = ""
            answer.stringValue = ""
        } catch {
            answer.stringValue = "\(error)"
            answer.textColor = .systemRed
        }
        refresh()
    }

    @objc private func removeKey() {
        AnthropicKey.remove()
        refresh()
    }

    @objc private func modelChosen() {
        if let id = model.selectedItem?.representedObject as? String { Settings().apiModel = id }
    }

    @objc private func testClicked() {
        answer.stringValue = "Sending…"
        answer.textColor = .secondaryLabelColor
        testing = true
        test.isEnabled = false
        Task { [weak self] in
            let said: String
            var failed = false
            do { said = try await AnthropicAPIConnection.test() } catch {
                said = "\(error)"
                failed = true
            }
            guard let self else { return }
            self.testing = false
            self.answer.stringValue = said
            self.answer.textColor = failed ? .systemRed : .secondaryLabelColor
            self.refresh()
        }
    }
}
