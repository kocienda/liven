// The words the Settings window shows that need no window to work out: the AI connection's status row, its colour and
// the account behind it; what Test Connection found; and the titles of the pop-ups whose items are counts.

import Foundation

/// The AI pane's status row: a dot of a tone and a short state, with what is too long for the row in its tooltip.
public struct ConnectionStatus: Equatable, Sendable {
    public enum Tone: Equatable, Sendable {
        /// Ready to send a prompt: green.
        case ready
        /// Not ready, and the user can do something about it: red.
        case needed
        /// Not known yet, or not answering: grey.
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
}
