// The sheet an export runs under: what is being written, a bar that fills as the frames are, and Cancel. Cancel
// asks the writer to stop at its next frame; the writer removes what it wrote, and the sheet goes when it has.
// Export Folder… shows the same sheet as a window of its own, its heading the scene under way.

import AppKit
import LivenAppCore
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
    private let noteLabel = NSTextField(labelWithString: "")
    private let bar = NSProgressIndicator()
    private let cancel = NSButton(title: "Cancel", target: nil, action: nil)
    let flag = StopFlag()

    /// A line under the count: how many hidden things the export leaves out, or none.
    var note: String? {
        get { noteLabel.stringValue.isEmpty ? nil : noteLabel.stringValue }
        set { noteLabel.stringValue = newValue ?? "" }
    }

    /// What is counted under the bar: frames, or stills.
    private let noun: String

    init(heading text: String, counting noun: String = "frame") {
        self.noun = noun
        super.init(contentRect: NSRect(x: 0, y: 0, width: 420, height: 128), styleMask: [.titled], backing: .buffered, defer: true)
        heading.stringValue = text
        heading.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        heading.lineBreakMode = .byTruncatingMiddle
        detail.textColor = .secondaryLabelColor
        detail.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        noteLabel.textColor = .secondaryLabelColor
        noteLabel.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        bar.style = .bar
        bar.isIndeterminate = false
        bar.minValue = 0
        bar.maxValue = 1
        cancel.target = self
        cancel.action = #selector(cancelExport(_:))
        cancel.keyEquivalent = "\u{1b}"

        let content = NSView()
        for v in [heading, detail, noteLabel, bar, cancel] as [NSView] {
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
            noteLabel.topAnchor.constraint(equalTo: detail.bottomAnchor, constant: 2),
            noteLabel.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            cancel.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            cancel.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
        ])
        contentView = content
        progress(done: 0, total: 0)
    }

    /// The same, under a heading that changes: the scene of a folder that is under way.
    func progress(done: Int, total: Int, heading text: String) {
        if heading.stringValue != text { heading.stringValue = text }
        progress(done: done, total: total)
    }

    /// `done` frames of `total` written.
    func progress(done: Int, total: Int) {
        bar.doubleValue = total > 0 ? Double(done) / Double(total) : 0
        detail.stringValue = total > 0 ? "\(noun) \(done) of \(total)" : "starting…"
    }

    @objc func cancelExport(_ sender: Any?) {
        flag.stop()
        cancel.isEnabled = false
        detail.stringValue = "stopping…"
    }
}

/// The Size and Background an exported frame is written with, under a save panel: 1×, 2×, or Custom with one side
/// typed in pixels and the other following, the pixels that makes said beside it, and whether the ground is drawn,
/// grayed where the style draws none. The panel is not accepted while the size is one that cannot be written. Made
/// with no frame, for a folder of scenes that need not be one size, it says the size in words and leaves each
/// scene's own limit to the export.
final class ExportOptionsView: NSView, NSTextFieldDelegate, NSOpenSavePanelDelegate {
    private(set) var options: Exporting.Options
    private let width: Double?
    private let height: Double?
    private let size = NSPopUpButton(frame: .zero, pullsDown: false)
    private let side = NSPopUpButton(frame: .zero, pullsDown: false)
    private let pixels = NSTextField(string: "")
    private let px = NSTextField(labelWithString: "px")
    private let result = NSTextField(labelWithString: "")
    private let ground = NSButton(checkboxWithTitle: "Background", target: nil, action: nil)

    /// For a frame of `width` by `height`, starting from `options`; `hasGround` is whether the style draws one.
    init(_ options: Exporting.Options, width: Double?, height: Double?, hasGround: Bool) {
        self.options = options
        self.width = width
        self.height = height
        super.init(frame: .zero)
        size.addItems(withTitles: Exporting.Options.Size.allCases.map(\.title))
        size.selectItem(at: Exporting.Options.Size.allCases.firstIndex(of: options.size) ?? 0)
        side.addItems(withTitles: Exporting.Options.Side.allCases.map(\.title))
        side.selectItem(at: Exporting.Options.Side.allCases.firstIndex(of: options.side) ?? 0)
        pixels.stringValue = options.pixels.map(String.init) ?? ""
        pixels.alignment = .right
        pixels.delegate = self
        pixels.widthAnchor.constraint(equalToConstant: 64).isActive = true
        result.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        result.lineBreakMode = .byTruncatingTail
        ground.state = options.ground ? .on : .off
        ground.isEnabled = hasGround
        ground.toolTip = hasGround ? "Without it the picture is transparent where nothing stands" : "The style draws no ground"
        for control in [size, side, ground] as [NSControl] {
            control.target = self
            control.action = #selector(changed(_:))
        }
        let row = NSStackView(views: [size, side, pixels, px])
        row.spacing = 6
        let grid = NSGridView(views: [[NSTextField(labelWithString: "Size:"), row], [NSGridCell.emptyContentView, result], [NSGridCell.emptyContentView, ground]])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.rowSpacing = 6
        grid.translatesAutoresizingMaskIntoConstraints = false
        addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            grid.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            grid.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            grid.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
            widthAnchor.constraint(greaterThanOrEqualToConstant: 380),
        ])
        show()
        frame.size = fittingSize
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func changed(_ sender: Any?) { show() }

    func controlTextDidChange(_ obj: Notification) { show() }

    /// Why the size as it stands cannot be written, if it cannot.
    private var problem: String? {
        do {
            let text = pixels.stringValue.trimmingCharacters(in: .whitespaces)
            if options.size == .custom, !text.isEmpty { _ = try Exporting.pixels(typed: text) }
            if let width, let height { _ = try Exporting.pixels(options, width: width, height: height) }
            return nil
        } catch {
            return "\(error)"
        }
    }

    /// Reads the controls into the options and says the pixels they make.
    private func show() {
        options.size = Exporting.Options.Size.allCases[max(0, size.indexOfSelectedItem)]
        options.side = Exporting.Options.Side.allCases[max(0, side.indexOfSelectedItem)]
        let text = pixels.stringValue.trimmingCharacters(in: .whitespaces)
        options.pixels = text.isEmpty ? nil : try? Exporting.pixels(typed: text)
        if ground.isEnabled { options.ground = ground.state == .on }
        let custom = options.size == .custom
        for view in [side, pixels, px] as [NSView] { view.isHidden = !custom }
        pixels.placeholderString = (options.side == .width ? width : height).map { String(Int($0.rounded())) } ?? "its own"
        let problem = problem
        if let width, let height {
            result.stringValue = problem ?? Exporting.label(options, width: width, height: height) + " pixels"
        } else {
            result.stringValue = problem ?? BatchExport.label(options)
        }
        result.textColor = problem == nil ? .secondaryLabelColor : .systemRed
    }

    func panel(_ sender: Any, validate url: URL) throws {
        show()
        if let problem { throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError, userInfo: [NSLocalizedDescriptionKey: problem]) }
    }
}
