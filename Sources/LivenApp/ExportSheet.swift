// The sheet an export runs under: what is being written, a bar that fills as the frames are, and Cancel. Cancel
// asks the writer to stop at its next frame; the writer removes what it wrote, and the sheet goes when it has.

import AppKit
import os

/// Whether an export has been asked to stop, read from the thread that writes and set from the main one.
final class StopFlag: @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock(initialState: false)
    var stopped: Bool { lock.withLock { $0 } }
    func stop() { lock.withLock { $0 = true } }
}

final class ExportSheet: NSWindow {
    private let heading = NSTextField(labelWithString: "")
    private let detail = NSTextField(labelWithString: "")
    private let bar = NSProgressIndicator()
    private let cancel = NSButton(title: "Cancel", target: nil, action: nil)
    let flag = StopFlag()

    init(heading text: String) {
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 128), styleMask: [.titled], backing: .buffered, defer: true)
        heading.stringValue = text
        heading.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        heading.lineBreakMode = .byTruncatingMiddle
        detail.textColor = .secondaryLabelColor
        detail.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        bar.style = .bar
        bar.isIndeterminate = false
        bar.minValue = 0
        bar.maxValue = 1
        cancel.target = self
        cancel.action = #selector(cancelExport(_:))
        cancel.keyEquivalent = "\u{1b}"

        let content = NSView()
        for v in [heading, detail, bar, cancel] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            heading.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            heading.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            heading.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            bar.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 12),
            bar.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            detail.topAnchor.constraint(equalTo: bar.bottomAnchor, constant: 6),
            detail.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            cancel.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            cancel.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
        ])
        contentView = content
        progress(done: 0, total: 0)
    }

    /// `done` frames of `total` written.
    func progress(done: Int, total: Int) {
        bar.doubleValue = total > 0 ? Double(done) / Double(total) : 0
        detail.stringValue = total > 0 ? "frame \(done) of \(total)" : "starting…"
    }

    @objc func cancelExport(_ sender: Any?) {
        flag.stop()
        cancel.isEnabled = false
        detail.stringValue = "stopping…"
    }
}
