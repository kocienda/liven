// Settings ▸ AI: which connection the prompt reaches the AI through, and under it that connection's rows on the same
// grid. A status row, a coloured dot and a short state, with the account in its tooltip; for Claude Code where its
// `claude` was found and the model; for the Anthropic API the key, kept in the Keychain, and the model; and Test
// Connection, which sends one small request and says how long the reply took, or what went wrong, in one line.

import AppKit
import LivenAppCore

final class AIPane: SettingsPane, NSPathControlDelegate {
    /// The models Claude Code is offered: its own default, then the aliases it takes for the latest of each.
    static let claudeModels: [(title: String, alias: String?)] = [("Claude Code’s default", nil), ("Opus", "opus"), ("Sonnet", "sonnet"), ("Haiku", "haiku")]

    private var choices: [AIConnectionKind: NSButton] = [:]
    private var unchosenRow: NSGridRow?
    private var claudeRows: [NSGridRow] = []
    private var apiRows: [NSGridRow] = []
    private var sharedRows: [NSGridRow] = []

    private let dot = NSImageView()
    private let state = NSTextField(labelWithString: "")
    private let signIn = NSButton(title: "Sign In…", target: nil, action: nil)
    private let retry = NSButton(title: "Retry", target: nil, action: nil)
    private let get = NSButton(title: "Get Claude Code…", target: nil, action: nil)
    private let removeKey = NSButton(title: "Remove Key", target: nil, action: nil)
    private var statusRow: NSView!

    private let claude = NSPathControl()
    private var claudeModel: NSPopUpButton!
    private let key = NSSecureTextField()
    private let saveKey = NSButton(title: "Save", target: nil, action: nil)
    private let apiModel = NSPopUpButton(frame: .zero, pullsDown: false)

    private let test = NSButton(title: "Test Connection", target: nil, action: nil)
    private let spinner = NSProgressIndicator()
    private let outcome = NSImageView()
    private let answer = NSTextField(labelWithString: "")

    private var claudeState: ClaudeCodeState?
    private var probing: Task<Void, Never>?
    private var testing: Task<Void, Never>?
    private var shownKind: AIConnectionKind??

    override func build() {
        for (i, kind) in AIConnectionKind.allCases.enumerated() {
            let button = NSButton(radioButtonWithTitle: kind.title, target: self, action: #selector(choose(_:)))
            button.tag = i
            choices[kind] = button
            row(i == 0 ? "Connect through" : nil, button)
        }
        // The room under the radios stays when the line of help under them hides, as it does once one is chosen.
        gap()
        let unchosen = row(nil, Self.note("Choose how Liven reaches the AI that writes a scene from your prompt."))
        unchosen.topPadding = -16
        unchosen.bottomPadding = 12
        unchosenRow = unchosen

        for (button, action) in [(signIn, #selector(signInClicked)), (retry, #selector(probe)), (get, #selector(getClicked)),
                                 (removeKey, #selector(removeKeyClicked)), (saveKey, #selector(saveKeyClicked)), (test, #selector(testClicked))] {
            button.target = self
            button.action = action
        }
        for button in [signIn, retry, get, removeKey] { button.controlSize = .small }
        dot.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)
        dot.symbolConfiguration = .init(pointSize: 9, weight: .regular)
        let status = NSStackView(views: [dot, state, signIn, retry, get, removeKey])
        status.spacing = 6
        statusRow = status
        sharedRows.append(row("Status", status))

        claude.pathStyle = .popUp
        claude.isEditable = false
        claude.delegate = self
        claude.placeholderString = "Not found"
        claude.widthAnchor.constraint(lessThanOrEqualToConstant: Self.controls).isActive = true
        claudeRows.append(row("Claude Code", claude))
        claudeModel = Self.popUp(Self.claudeModels.map(\.title), target: self, action: #selector(claudeModelChosen))
        claudeRows.append(row("Model", claudeModel))
        claudeRows.append(help("Claude Code uses your own sign-in and plan. It edits the scene file in its folder and may run Liven’s checker, and is allowed nothing else."))

        key.placeholderString = "sk-ant-…"
        key.widthAnchor.constraint(equalToConstant: 240).isActive = true
        apiRows.append(row("API key", NSStackView(views: [key, saveKey])))
        apiRows.append(help("Stored in your Keychain. The API bills each request to the key, apart from any Claude plan."))
        apiModel.target = self
        apiModel.action = #selector(apiModelChosen)
        apiRows.append(row("Model", apiModel))

        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        outcome.symbolConfiguration = .init(pointSize: 12, weight: .regular)
        answer.textColor = .secondaryLabelColor
        answer.lineBreakMode = .byTruncatingTail
        answer.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        answer.widthAnchor.constraint(lessThanOrEqualToConstant: 190).isActive = true
        let testing = NSStackView(views: [test, spinner, outcome, answer])
        testing.spacing = 6
        sharedRows.append(row(nil, testing))
        grid.row(at: grid.numberOfRows - 1).topPadding = 6
        showModels([(AnthropicAPI.defaultModel, "Claude Opus 5.5")])
    }

    override func viewDidAppear() {
        super.viewDidAppear()
        if Settings().connection == .claudeCode { probe() } else { refreshAPI() }
    }

    override func refresh() {
        let chosen = Settings().connection
        for (kind, button) in choices { button.state = kind == chosen ? .on : .off }
        claude.url = ClaudeCode.find(Settings())
        claudeModel.selectItem(at: Self.claudeModels.firstIndex { $0.alias == Settings().claudeModel } ?? 0)
        guard shownKind != .some(chosen) else {
            showStatus()
            return
        }
        let first = shownKind == nil
        shownKind = .some(chosen)
        unchosenRow?.isHidden = chosen != nil
        for row in sharedRows { row.isHidden = chosen == nil }
        for row in claudeRows { row.isHidden = chosen != .claudeCode }
        for row in apiRows { row.isHidden = chosen != .anthropicAPI }
        clearOutcome()
        showStatus()
        if !first {
            if chosen == .claudeCode { probe() } else if chosen == .anthropicAPI { refreshAPI() }
            fit()
        }
    }

    // MARK: The status row

    private func showStatus() {
        let status: ConnectionStatus
        switch Settings().connection {
        case .claudeCode?: status = SettingsText.status(claudeState)
        case .anthropicAPI?: status = SettingsText.status(keySet: AnthropicKey.isSet)
        case nil: return
        }
        state.stringValue = status.text
        statusRow.toolTip = status.tooltip
        switch status.tone {
        case .ready: dot.contentTintColor = .systemGreen
        case .needed: dot.contentTintColor = .systemRed
        case .unknown: dot.contentTintColor = .tertiaryLabelColor
        }
        let onClaude = Settings().connection == .claudeCode
        signIn.isHidden = !onClaude || claudeState != .signedOut
        retry.isHidden = !onClaude || claudeState != .noAnswer
        get.isHidden = !onClaude || claudeState != .notInstalled
        removeKey.isHidden = onClaude || !AnthropicKey.isSet
        test.isEnabled = testing == nil && (onClaude ? claudeState?.isReady == true : AnthropicKey.isSet)
    }

    @objc private func choose(_ sender: NSButton) {
        Settings().connection = AIConnectionKind.allCases[sender.tag]
    }

    // MARK: Claude Code

    @objc private func probe() {
        probing?.cancel()
        claudeState = nil
        showStatus()
        probing = Task { [weak self] in
            let found = await ClaudeCodeConnection.state()
            guard !Task.isCancelled else { return }
            self?.claudeState = found
            self?.showStatus()
        }
    }

    @objc private func signInClicked() {
        probing?.cancel()
        state.stringValue = "Signing in, in your browser…"
        signIn.isHidden = true
        probing = Task { [weak self] in
            let found = await ClaudeCodeConnection.signIn()
            guard !Task.isCancelled else { return }
            self?.claudeState = found
            self?.showStatus()
        }
    }

    @objc private func getClicked() {
        NSWorkspace.shared.open(ClaudeCode.homepage)
    }

    @objc private func claudeModelChosen() {
        Settings().claudeModel = Self.claudeModels[claudeModel.indexOfSelectedItem].alias
    }

    /// The path's menu: Choose… a `claude`, Reveal it in the Finder, and Look on the PATH again once one is named.
    func pathControl(_ pathControl: NSPathControl, willPopUp menu: NSMenu) {
        menu.autoenablesItems = false
        if menu.numberOfItems > 0 { menu.addItem(.separator()) }
        for (title, action, enabled) in [("Choose…", #selector(chooseClaude), true),
                                         ("Reveal in Finder", #selector(revealClaude), claude.url != nil),
                                         ("Look on the PATH", #selector(forgetClaude), Settings().claudePath?.isEmpty == false)] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.isEnabled = enabled
            menu.addItem(item)
        }
    }

    @objc private func chooseClaude() {
        let panel = NSOpenPanel()
        panel.message = "Choose the claude command to run."
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.treatsFilePackagesAsDirectories = true
        panel.showsHiddenFiles = true
        panel.directoryURL = claude.url?.deletingLastPathComponent()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Settings().claudePath = url.path
        probe()
    }

    @objc private func revealClaude() {
        if let url = claude.url { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    }

    @objc private func forgetClaude() {
        Settings().claudePath = nil
        probe()
    }

    // MARK: The Anthropic API

    private func refreshAPI() {
        showStatus()
        guard AnthropicKey.isSet else { return }
        Task { [weak self] in
            guard let models = try? await AnthropicAPIConnection.models(), !models.isEmpty else { return }
            self?.showModels(models)
        }
    }

    /// The pop-up filled with `models`, the chosen one kept in it even when the list does not name it.
    private func showModels(_ models: [(id: String, name: String)]) {
        var list = models
        let chosen = Settings().apiModel
        if !list.contains(where: { $0.id == chosen }) { list.insert((chosen, chosen), at: 0) }
        apiModel.removeAllItems()
        for entry in list {
            apiModel.addItem(withTitle: entry.name == entry.id ? entry.id : "\(entry.name) (\(entry.id))")
            apiModel.lastItem?.representedObject = entry.id
        }
        apiModel.selectItem(at: list.firstIndex { $0.id == chosen } ?? 0)
    }

    @objc private func apiModelChosen() {
        if let id = apiModel.selectedItem?.representedObject as? String { Settings().apiModel = id }
    }

    @objc private func saveKeyClicked() {
        let entered = key.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !entered.isEmpty else { return }
        do {
            try AnthropicKey.save(entered)
            key.stringValue = ""
            clearOutcome()
        } catch {
            show(failure: "\(error)")
        }
        refreshAPI()
    }

    @objc private func removeKeyClicked() {
        AnthropicKey.remove()
        clearOutcome()
        refreshAPI()
    }

    // MARK: Test Connection

    @objc private func testClicked() {
        clearOutcome()
        spinner.startAnimation(nil)
        let onClaude = Settings().connection == .claudeCode
        let started = ContinuousClock.now
        testing = Task { [weak self] in
            var failure: String?
            do {
                if onClaude { _ = try await ClaudeCodeConnection().test() } else { _ = try await AnthropicAPIConnection.test() }
            } catch {
                failure = "\(error)"
            }
            let took = ContinuousClock.now - started
            guard let self else { return }
            self.testing = nil
            self.spinner.stopAnimation(nil)
            if let failure {
                self.show(failure: failure)
            } else {
                self.outcome.image = NSImage(systemSymbolName: "checkmark.circle.fill", accessibilityDescription: "Replied")
                self.outcome.contentTintColor = .systemGreen
                self.outcome.isHidden = false
                self.answer.stringValue = SettingsText.replied(after: Double(took.components.seconds) + Double(took.components.attoseconds) / 1e18)
                self.answer.toolTip = nil
            }
            self.showStatus()
        }
        showStatus()
    }

    private func show(failure: String) {
        outcome.image = NSImage(systemSymbolName: "exclamationmark.triangle.fill", accessibilityDescription: "Failed")
        outcome.contentTintColor = .systemRed
        outcome.isHidden = false
        answer.stringValue = SettingsText.failed(failure)
        answer.toolTip = failure
    }

    private func clearOutcome() {
        outcome.isHidden = true
        answer.stringValue = ""
        answer.toolTip = nil
    }
}
