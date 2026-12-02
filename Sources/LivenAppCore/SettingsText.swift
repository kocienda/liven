// The words the Settings window shows that need no window to work out: the AI connection's status row, its color and
// the account behind it; what Test Connection found; the titles of the pop-ups whose items are counts; and the
// Presets row, its buttons and what Install and Remove say before and after.

import Foundation

/// The AI pane's status row: a dot of a tone and a short state, with what is too long for the row in its tooltip.
public struct ConnectionStatus: Equatable, Sendable {
    public enum Tone: Equatable, Sendable {
        /// Ready to send a prompt: green.
        case ready
        /// Not ready, and the user can do something about it: red.
        case needed
        /// Not known yet, or not answering: gray.
        case unknown
    }

    public let tone: Tone
    public let text: String
    public let tooltip: String?

    public init(tone: Tone, text: String, tooltip: String? = nil) {
        self.tone = tone
        self.text = text
        self.tooltip = tooltip
    }
}

public enum SettingsText {
    /// Claude Code's status: "Signed in · Max", with the account's address in the tooltip; "Checking…" while the state
    /// is being read.
    public static func status(_ state: ClaudeCodeState?) -> ConnectionStatus {
        switch state {
        case nil: return ConnectionStatus(tone: .unknown, text: "Checking…")
        case .notInstalled?: return ConnectionStatus(tone: .needed, text: "Not installed")
        case .signedOut?: return ConnectionStatus(tone: .needed, text: "Not signed in")
        case .noAnswer?: return ConnectionStatus(tone: .unknown, text: "No answer")
        case .signedIn(let email, let plan)?:
            var text = "Signed in"
            if let plan, !plan.isEmpty { text += " · " + plan.prefix(1).uppercased() + plan.dropFirst() }
            return ConnectionStatus(tone: .ready, text: text, tooltip: email.map { "Signed in as \($0)" })
        }
    }

    /// The Anthropic API's status: whether a key is kept.
    public static func status(keySet: Bool) -> ConnectionStatus {
        keySet ? ConnectionStatus(tone: .ready, text: "Key stored") : ConnectionStatus(tone: .needed, text: "No key")
    }

    /// Test Connection's answer when it came back: how long the reply took, to a tenth of a second.
    public static func replied(after seconds: Double) -> String {
        seconds < 0.05 ? "Replied in under 0.1 s" : "Replied in \(String(format: "%.1f", seconds)) s"
    }

    /// Test Connection's answer when it failed: the error's first line that says anything, cut to fit one line.
    public static func failed(_ error: String) -> String {
        let line = error.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.first { !$0.isEmpty } ?? ""
        guard !line.isEmpty else { return "The test failed." }
        let most = 90
        return line.count > most ? String(line.prefix(most - 1)).trimmingCharacters(in: .whitespaces) + "…" : line
    }

    /// A count of frames: "1 frame", "3 frames".
    public static func frames(_ n: Int) -> String {
        "\(n) frame\(n == 1 ? "" : "s")"
    }

    /// The onion skin's steps to choose from: 1 to 10 frames, and the one set when it is past them.
    public static func onionSteps(including step: Int) -> [Int] {
        let steps = Array(1...10)
        return steps.contains(step) || step < 1 ? steps : steps + [step]
    }

    /// An alert's two lines: what happened or is about to, and the detail under it.
    public struct Alert: Equatable, Sendable {
        public let message: String
        public let info: String

        public init(message: String, info: String) {
            self.message = message
            self.info = info
        }
    }

    /// The Presets row's button for a preset: Install, or Remove once it is installed.
    public static func presetAction(installed: Bool) -> String { installed ? "Remove" : "Install" }

    /// The line under a preset's name: what it brings, and that it is installed where it is.
    public static func presetLine(_ preset: Preset, installed: Bool) -> String {
        guard installed else { return preset.about }
        return preset.about.isEmpty ? "Installed." : "Installed. " + preset.about
    }

    /// The line under a remembered preset folder that is gone, or whose manifest no longer reads.
    public static func missingLine(_ folder: URL) -> String {
        "Missing: \(folder.path). It brings nothing until the folder is back."
    }

    /// The button that forgets a preset folder: shown where the preset is not installed, or its folder is missing.
    public static let forget = "Forget"

    /// The button that adds a preset folder, and the open panel's prompt.
    public static let addPreset = "Add Preset…"

    /// The open panel's message for Add Preset….
    public static let addPresetMessage = "Choose a preset’s folder: the one holding its preset.toml."

    /// The Presets row before any preset folder is added.
    public static let noPresets = "No presets added."

    /// The help under the Presets row.
    public static let presetsHelp = "A preset is a folder holding a preset.toml. Installing it copies its styles, cast members and templates into the library, and the app offers its shapes while it is installed. Movies that use them draw either way."

    /// Add Preset… on a folder that is not a preset: which folder, and why.
    public static func notAPreset(_ folder: URL, _ error: Error) -> Alert {
        Alert(message: "“\(folder.lastPathComponent)” is not a preset",
              info: "A preset’s folder holds a \(Preset.manifest) naming it. \(error)")
    }

    /// A file of the library as an alert names it: its path under the library folder.
    public static func relative(_ file: URL, in library: Library) -> String {
        let root = library.folder.standardizedFileURL.path
        let path = file.standardizedFileURL.path
        return path.hasPrefix(root + "/") ? String(path.dropFirst(root.count + 1)) : path
    }

    /// Install with no library chosen: the question before the folder is asked for.
    public static func needsLibrary(_ preset: Preset) -> Alert {
        Alert(message: "Installing \(preset.name) needs a library",
              info: "A preset’s styles, cast members and templates are copied into the library folder. Choose the folder to install \(preset.name) into.")
    }

    /// Install over files that differ: what it would replace, asked before it does.
    public static func replacing(_ preset: Preset, _ files: [URL], in library: Library) -> Alert {
        Alert(message: "Installing \(preset.name) replaces \(count(files.count)) in the library",
              info: (files.count == 1 ? "This file differs from \(preset.name)’s and will be replaced:" : "These files differ from \(preset.name)’s and will be replaced:")
                + "\n" + files.map { relative($0, in: library) }.joined(separator: "\n"))
    }

    /// Remove, where it left files the user changed: which, and why. Nil where it left none, so there is nothing to say.
    public static func removed(_ preset: Preset, left: [URL], in library: Library) -> Alert? {
        guard !left.isEmpty else { return nil }
        return Alert(message: "\(preset.name) is removed, and \(count(left.count)) \(left.count == 1 ? "is" : "are") kept",
                     info: (left.count == 1 ? "It was changed after \(preset.name) installed it, so it stays in the library:" : "They were changed after \(preset.name) installed them, so they stay in the library:")
                        + "\n" + left.map { relative($0, in: library) }.joined(separator: "\n"))
    }

    private static func count(_ n: Int) -> String { "\(n) file\(n == 1 ? "" : "s")" }
}
