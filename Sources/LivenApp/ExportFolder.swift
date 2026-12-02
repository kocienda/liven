// File ▸ Export Folder…: every scene of a folder written in one go (`BatchExport`, over the engine's `FolderExport`).
// It asks for the folder of scenes, then for the folder to write into with what to write under it, asks once before
// replacing what is there, and runs under a window of its own with the scene under way, a bar and Cancel, since the
// command belongs to no scene's window. It ends in the list of what was written, passed over and failed.
// Export Video…'s Format pop-up is here too, and Export Shots…'s choices, whose report the same window shows.

import AppKit
@preconcurrency import LivenAppCore
@preconcurrency import LivenKit
import UniformTypeIdentifiers

/// The Format of a movie's export, under its save panel: the three formats, the last one used chosen. Choosing one
/// gives the panel's name that format's extension.
final class MovieFormatView: NSView {
    private let pick = NSPopUpButton(frame: .zero, pullsDown: false)
    private weak var panel: NSSavePanel?

    var format: MovieFormat { MovieFormat.allCases[max(0, pick.indexOfSelectedItem)] }

    static func type(_ format: MovieFormat) -> UTType { format.fileExtension == "mp4" ? .mpeg4Movie : .quickTimeMovie }

    init(_ format: MovieFormat, for panel: NSSavePanel) {
        self.panel = panel
        super.init(frame: .zero)
        pick.addItems(withTitles: MovieFormat.allCases.map(\.title))
        pick.selectItem(at: MovieFormat.allCases.firstIndex(of: format) ?? 0)
        pick.target = self
        pick.action = #selector(changed(_:))
        let row = NSStackView(views: [NSTextField(labelWithString: "Format:"), pick])
        row.spacing = 8
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        NSLayoutConstraint.activate([
            row.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            row.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -12),
            row.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            row.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -20),
        ])
        frame.size = fittingSize
        panel.allowedContentTypes = [Self.type(format)]
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func changed(_ sender: Any?) { panel?.allowedContentTypes = [Self.type(format)] }
}

/// What Export Folder… writes for each scene, under the panel that chooses where: a movie in a format, the frames,
/// or the stills, with Export Frame's Size and Background under the pop-up while it says stills.
final class BatchOptionsView: NSView, NSOpenSavePanelDelegate {
    private let pick = NSPopUpButton(frame: .zero, pullsDown: false)
    private let stills: ExportOptionsView

    var kind: BatchExport.Kind { BatchExport.Kind.allCases[max(0, pick.indexOfSelectedItem)] }
    var options: Exporting.Options { stills.options }

    init(_ kind: BatchExport.Kind, _ options: Exporting.Options) {
        stills = ExportOptionsView(options, width: nil, height: nil, hasGround: true)
        super.init(frame: .zero)
        pick.addItems(withTitles: BatchExport.Kind.allCases.map(\.title))
        pick.selectItem(at: BatchExport.Kind.allCases.firstIndex(of: kind) ?? 0)
        pick.target = self
        pick.action = #selector(changed(_:))
        let row = NSStackView(views: [NSTextField(labelWithString: "Write:"), pick])
        row.spacing = 8
        row.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 0, right: 20)
        let stack = NSStackView(views: [row, stills])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 0
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        // Sized with the stills' rows showing, so the panel has room for them when they are asked for.
        frame.size = fittingSize
        changed(nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func changed(_ sender: Any?) { stills.alphaValue = kind == .stills ? 1 : 0 }

    func panel(_ sender: Any, validate url: URL) throws {
        if kind == .stills { try stills.panel(sender, validate: url) }
    }
}

/// The list a batch ends in: the count, then a line for each file written, passed over and failed.
final class BatchReportWindow: NSWindow {
    private let folder: URL

    convenience init(_ result: FolderExport.Result, out: URL) {
        self.init(title: "Export Folder", heading: BatchExport.summary(result), lines: BatchExport.report(result), out: out)
    }

    /// A report under `heading`, a line for each of `lines`, for what was written into `out`.
    init(title text: String, heading summary: String, lines: [String], out: URL) {
        folder = out
        super.init(contentRect: NSRect(x: 0, y: 0, width: 520, height: 340), styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
        title = text
        isReleasedWhenClosed = false
        let heading = NSTextField(labelWithString: summary)
        heading.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        let into = NSTextField(labelWithString: out.path)
        into.font = .systemFont(ofSize: Pane.captionSize)
        into.textColor = .secondaryLabelColor
        into.lineBreakMode = .byTruncatingMiddle

        let text = NSTextView()
        text.isEditable = false
        text.isSelectable = true
        text.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        text.textContainerInset = NSSize(width: 6, height: 6)
        text.string = lines.joined(separator: "\n")
        text.autoresizingMask = [.width]
        text.isVerticallyResizable = true
        text.setAccessibilityLabel("What the export wrote")
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder
        scroll.documentView = text

        let show = NSButton(title: "Show in Finder", target: self, action: #selector(showFolder(_:)))
        let done = NSButton(title: "Done", target: self, action: #selector(finish(_:)))
        done.keyEquivalent = "\r"

        let content = NSView()
        for v in [heading, into, scroll, show, done] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            content.addSubview(v)
        }
        NSLayoutConstraint.activate([
            heading.topAnchor.constraint(equalTo: content.topAnchor, constant: 18),
            heading.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            heading.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            into.topAnchor.constraint(equalTo: heading.bottomAnchor, constant: 3),
            into.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            into.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: into.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: heading.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: done.topAnchor, constant: -14),
            done.trailingAnchor.constraint(equalTo: heading.trailingAnchor),
            done.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -16),
            show.trailingAnchor.constraint(equalTo: done.leadingAnchor, constant: -8),
            show.centerYAnchor.constraint(equalTo: done.centerYAnchor),
        ])
        contentView = content
        minSize = NSSize(width: 380, height: 220)
    }

    @objc private func showFolder(_ sender: Any?) { NSWorkspace.shared.activateFileViewerSelecting([folder]) }
    @objc private func finish(_ sender: Any?) { close() }
}

/// What Export Shots… writes, under the panel that names its folder: the shots' movies with their format, the shot
/// list and the animatic, each a checkbox, as the last export left them. The format is for the movies alone, and
/// Export stays off while nothing is chosen.
final class ShotsOptionsView: NSView, NSOpenSavePanelDelegate {
    private let movies = NSButton(checkboxWithTitle: "The shots' videos, a video for each shot Liven draws", target: nil, action: nil)
    private let list = NSButton(checkboxWithTitle: "The shot list, as shots.md and shots.json", target: nil, action: nil)
    private let animatic = NSButton(checkboxWithTitle: "The animatic, with the camera's cards and a slate before every shot", target: nil, action: nil)
    private let pick = NSPopUpButton(frame: .zero, pullsDown: false)

    var choices: ShotsExport.Choices {
        ShotsExport.Choices(movies: movies.state == .on, list: list.state == .on, animatic: animatic.state == .on,
                            format: MovieFormat.allCases[max(0, pick.indexOfSelectedItem)])
    }

    init(_ choices: ShotsExport.Choices) {
        super.init(frame: .zero)
        for (box, on) in [(movies, choices.movies), (list, choices.list), (animatic, choices.animatic)] {
            box.state = on ? .on : .off
            box.target = self
            box.action = #selector(changed(_:))
        }
        pick.addItems(withTitles: MovieFormat.allCases.map(\.title))
        pick.selectItem(at: MovieFormat.allCases.firstIndex(of: choices.format) ?? 0)
        let format = NSStackView(views: [NSTextField(labelWithString: "Format:"), pick])
        format.spacing = 8
        format.edgeInsets = NSEdgeInsets(top: 0, left: 20, bottom: 0, right: 0)
        let stack = NSStackView(views: [movies, format, list, animatic])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 20, bottom: 12, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        frame.size = fittingSize
        changed(nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    @objc private func changed(_ sender: Any?) { pick.isEnabled = movies.state == .on }

    func panel(_ sender: Any, validate url: URL) throws {
        if choices.isEmpty {
            throw NSError(domain: NSCocoaErrorDomain, code: NSFileWriteUnknownError, userInfo: [NSLocalizedDescriptionKey: "Choose the shots' videos, the shot list or the animatic to export."])
        }
    }
}

extension AppDelegate {
    /// The batch under way, or the report it ended in: one at a time.
    private static var batch: NSWindow?

    @objc func exportFolder(_ sender: Any?) {
        // One batch at a time: while one runs, the command brings its window forward.
        if let window = Self.batch, window.isVisible, window is ExportSheet {
            window.makeKeyAndOrderFront(nil)
            return
        }
        let settings = Settings()
        let from = NSOpenPanel()
        from.title = "Export Folder"
        from.message = "Choose the folder of movies. Every movie directly in it is exported."
        from.prompt = "Choose"
        from.canChooseFiles = false
        from.canChooseDirectories = true
        from.directoryURL = NSDocumentController.shared.currentDocument?.fileURL?.deletingLastPathComponent()
        guard from.runModal() == .OK, let folder = from.url else { return }

        let to = NSOpenPanel()
        to.title = "Export Folder"
        to.message = "Choose the folder to write into, and what to write for each movie of “\(folder.lastPathComponent)”."
        to.prompt = "Export"
        to.canChooseFiles = false
        to.canChooseDirectories = true
        to.canCreateDirectories = true
        to.directoryURL = folder
        let choices = BatchOptionsView(settings.batchKind, settings.exportOptions)
        to.accessoryView = choices
        to.isAccessoryViewDisclosed = true
        to.delegate = choices
        guard to.runModal() == .OK, let out = to.url else { return }
        let kind = choices.kind, options = choices.options
        settings.batchKind = kind
        if kind == .stills { settings.exportOptions = options }

        Self.batch?.close()
        let sheet = ExportSheet(heading: "Reading the movies of \(folder.lastPathComponent)", counting: kind.noun)
        sheet.title = "Export Folder"
        sheet.isReleasedWhenClosed = false
        sheet.center()
        sheet.makeKeyAndOrderFront(nil)
        Self.batch = sheet
        let flag = sheet.flag
        let queue = DispatchQueue(label: "liven.export-folder", qos: .userInitiated)

        func ended() {
            sheet.close()
            if Self.batch === sheet { Self.batch = nil }
        }
        func run(_ export: FolderExport) {
            queue.async {
                let result = export.run { progress in
                    DispatchQueue.main.async { sheet.progress(done: progress.done, total: progress.total, heading: BatchExport.heading(progress)) }
                    return !flag.stopped
                }
                DispatchQueue.main.async {
                    ended()
                    let report = BatchReportWindow(result, out: out)
                    report.center()
                    report.makeKeyAndOrderFront(nil)
                    Self.batch = report
                }
            }
        }
        // Reading every scene can take a moment too, so it is done off the main thread, under the sheet.
        queue.async {
            let made = Result { try BatchExport.walk(folder, out: out, kind: kind, options: options, settings: settings) }
            DispatchQueue.main.async {
                switch made {
                case .failure(let error):
                    ended()
                    Asking.say("The folder was not exported.", "\(error is LivenError ? "\(error)" : error.localizedDescription)")
                case .success(let export):
                    if flag.stopped { return ended() }
                    sheet.note = Hiding.exportNote(hidden: export.jobs.map(\.hidden))
                    if let question = BatchExport.question(export) {
                        let alert = NSAlert()
                        alert.messageText = question.message
                        alert.informativeText = question.detail
                        alert.addButton(withTitle: "Replace")
                        alert.addButton(withTitle: "Cancel")
                        guard alert.runModal() == .alertFirstButtonReturn else { return ended() }
                    }
                    run(export)
                }
            }
        }
    }
}
