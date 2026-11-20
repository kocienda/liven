// The transport under the canvas: play and pause, a scrubber the length of the scene, the time and frame number,
// and a loop toggle. It holds no state of its own: the window controller tells it what to show and hears what is
// pressed. None of its controls takes the keyboard, so Space and the arrows always reach the Playback menu.

import AppKit
import LivenAppCore

final class TransportView: NSView {
    static let height: CGFloat = 40

    var onPlay: () -> Void = {}
    var onLoop: () -> Void = {}
    /// The scrubber moved to a frame.
    var onScrub: (Int) -> Void = { _ in }

    private let play = NSButton()
    private let scrubber = NSSlider()
    private let readout = NSTextField(labelWithString: "")
    private let loop = NSButton()

    override init(frame: NSRect) {
        super.init(frame: frame)
        play.bezelStyle = .texturedRounded
        play.isBordered = false
        play.imagePosition = .imageOnly
        play.target = self
        play.action = #selector(pressPlay)
        play.refusesFirstResponder = true

        scrubber.minValue = 0
        scrubber.maxValue = 1
        scrubber.isContinuous = true
        scrubber.target = self
        scrubber.action = #selector(scrub)
        scrubber.refusesFirstResponder = true

        readout.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        readout.textColor = .secondaryLabelColor
        readout.alignment = .right

        loop.setButtonType(.pushOnPushOff)
        loop.bezelStyle = .texturedRounded
        loop.isBordered = false
        loop.imagePosition = .imageOnly
        loop.image = NSImage(systemSymbolName: "repeat", accessibilityDescription: "Loop")
        loop.toolTip = "Loop"
        loop.target = self
        loop.action = #selector(pressLoop)
        loop.refusesFirstResponder = true

        for v in [play, scrubber, readout, loop] as [NSView] {
            v.translatesAutoresizingMaskIntoConstraints = false
            addSubview(v)
        }
        readout.setContentCompressionResistancePriority(.required, for: .horizontal)
        readout.setContentHuggingPriority(.required, for: .horizontal)
        NSLayoutConstraint.activate([
            play.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 12),
            play.centerYAnchor.constraint(equalTo: centerYAnchor),
            play.widthAnchor.constraint(equalToConstant: 28),
            scrubber.leadingAnchor.constraint(equalTo: play.trailingAnchor, constant: 8),
            scrubber.centerYAnchor.constraint(equalTo: centerYAnchor),
            readout.leadingAnchor.constraint(equalTo: scrubber.trailingAnchor, constant: 12),
            readout.centerYAnchor.constraint(equalTo: centerYAnchor),
            loop.leadingAnchor.constraint(equalTo: readout.trailingAnchor, constant: 8),
            loop.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -12),
            loop.centerYAnchor.constraint(equalTo: centerYAnchor),
            loop.widthAnchor.constraint(equalToConstant: 28),
        ])
        update(frame: 0, timeline: Timeline(fps: 30, frames: 1), playing: false, looping: false, enabled: false)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    /// Shows the playhead at `frame` on `timeline`.
    func update(frame f: Int, timeline: Timeline, playing: Bool, looping: Bool, enabled: Bool) {
        play.image = NSImage(systemSymbolName: playing ? "pause.fill" : "play.fill", accessibilityDescription: playing ? "Pause" : "Play")
        play.toolTip = playing ? "Pause" : "Play"
        scrubber.maxValue = Double(max(timeline.last, 1))
        scrubber.integerValue = f
        loop.state = looping ? .on : .off
        readout.stringValue = Self.readout(frame: f, timeline: timeline)
        for c in [play, scrubber, loop] as [NSControl] { c.isEnabled = enabled }
    }

    /// The time and the frame: `1.23 s   frame 37 / 207`, the last frame's number after the slash.
    static func readout(frame f: Int, timeline: Timeline) -> String {
        String(format: "%.2f s   frame %d / %d", timeline.time(of: f), f, timeline.last)
    }

    @objc private func pressPlay(_ sender: Any?) { onPlay() }
    @objc private func pressLoop(_ sender: Any?) { onLoop() }
    @objc private func scrub(_ sender: Any?) { onScrub(Int(scrubber.doubleValue.rounded())) }
}
