// A take's waveform: its loudest sample in each of a number of equal stretches, read once with AVFoundation, and the
// view that draws it with a Play button that plays the take from where it was clicked.
import AppKit
import AVFoundation

public enum UnderlingWaveform {
    /// The take's peaks: for each of `count` equal stretches of it, the loudest sample's level from 0 to 1, scaled so
    /// the loudest stretch is 1. Empty where the file has no sound.
    public static func peaks(of url: URL, count: Int) throws -> [Float] {
        guard count > 0 else { return [] }
        let file = try AVAudioFile(forReading: url)
        let total = file.length
        guard total > 0, let format = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: file.processingFormat.sampleRate,
                                                    channels: file.processingFormat.channelCount, interleaved: false) else { return [] }
        var peaks = [Float](repeating: 0, count: count)
        let chunk: AVAudioFrameCount = 65_536
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else { return [] }
        var at: AVAudioFramePosition = 0
        while at < total {
            try file.read(into: buffer, frameCount: chunk)
            let n = Int(buffer.frameLength)
            guard n > 0, let channels = buffer.floatChannelData else { break }
            for c in 0..<Int(format.channelCount) {
                let samples = channels[c]
                for s in 0..<n {
                    let bin = min(count - 1, Int((Int64(s) + at) * Int64(count) / total))
                    let level = abs(samples[s])
                    if level > peaks[bin] { peaks[bin] = level }
                }
            }
            at += AVAudioFramePosition(n)
        }
        let loudest = peaks.max() ?? 0
        return loudest > 0 ? peaks.map { $0 / loudest } : peaks
    }
}

/// A take's waveform as bars, with what has played drawn in the accent.
public final class UnderlingWaveformView: NSView {
    public var peaks: [Float] = [] { didSet { needsDisplay = true } }
    /// How far the take has played, from 0 to 1; nil when it is not playing.
    public var played: Double? { didSet { needsDisplay = true } }
    /// A click on the waveform, as a share of the take's length.
    public var onSeek: ((Double) -> Void)?
    private var tokens: UnderlingTokens

    public init(tokens: UnderlingTokens) {
        self.tokens = tokens
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    public override func draw(_ dirtyRect: NSRect) {
        guard !peaks.isEmpty else { return }
        let step: CGFloat = 3, barWidth: CGFloat = 2
        let bars = max(1, Int(bounds.width / step))
        let mid = bounds.midY
        for b in 0..<bars {
            let from = b * peaks.count / bars, to = max(from + 1, (b + 1) * peaks.count / bars)
            let level = CGFloat(peaks[from..<min(to, peaks.count)].max() ?? 0)
            let h = max(1, level * (bounds.height - 2))
            let x = CGFloat(b) * step
            let done = played.map { Double(x) / Double(bounds.width) < $0 } ?? false
            (done ? tokens.accent : tokens.muted).setFill()
            NSBezierPath(roundedRect: NSRect(x: x, y: mid - h / 2, width: barWidth, height: h), xRadius: 1, yRadius: 1).fill()
        }
    }

    public override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        guard bounds.width > 0 else { return }
        onSeek?(min(1, max(0, Double(p.x / bounds.width))))
    }
}

/// A take as the transcript shows it: Play and its waveform. Play plays the take from the start, or from where the
/// waveform was clicked, and stops at its end.
public final class UnderlingTakeView: NSView {
    public let waveform: UnderlingWaveformView
    public private(set) var play: NSButton!
    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var tokens: UnderlingTokens
    public private(set) var url: URL?

    public init(tokens: UnderlingTokens) {
        self.tokens = tokens
        waveform = UnderlingWaveformView(tokens: tokens)
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        play = NSButton(image: Self.symbol("play.fill"), target: self, action: #selector(toggle))
        play.isBordered = false
        play.contentTintColor = tokens.text
        play.setAccessibilityLabel("Play")
        play.translatesAutoresizingMaskIntoConstraints = false
        addSubview(play)
        addSubview(waveform)
        waveform.onSeek = { [weak self] share in self?.start(at: share) }
        NSLayoutConstraint.activate([
            play.leadingAnchor.constraint(equalTo: leadingAnchor),
            play.centerYAnchor.constraint(equalTo: centerYAnchor),
            play.widthAnchor.constraint(equalToConstant: 20),
            waveform.leadingAnchor.constraint(equalTo: play.trailingAnchor, constant: 6),
            waveform.trailingAnchor.constraint(equalTo: trailingAnchor),
            waveform.topAnchor.constraint(equalTo: topAnchor),
            waveform.bottomAnchor.constraint(equalTo: bottomAnchor),
            heightAnchor.constraint(equalToConstant: 28),
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private static func symbol(_ name: String) -> NSImage {
        NSImage(systemSymbolName: name, accessibilityDescription: nil) ?? NSImage()
    }

    /// The take to show, its waveform read again only where the file is another.
    public func show(_ url: URL?) {
        guard url != self.url else { return }
        stop()
        self.url = url
        waveform.peaks = url.flatMap { try? UnderlingWaveform.peaks(of: $0, count: 400) } ?? []
        play.isEnabled = url != nil
    }

    public var isPlaying: Bool { player?.isPlaying == true }

    @objc public func toggle() {
        if isPlaying { stop() } else { start(at: 0) }
    }

    private func start(at share: Double) {
        guard let url else { return }
        if player?.url != url { player = try? AVAudioPlayer(contentsOf: url) }
        guard let player else { return }
        player.currentTime = share * player.duration
        player.play()
        play.image = Self.symbol("pause.fill")
        play.setAccessibilityLabel("Pause")
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    private func tick() {
        guard let player, player.isPlaying, player.duration > 0 else { return stop() }
        waveform.played = player.currentTime / player.duration
    }

    public func stop() {
        player?.stop()
        timer?.invalidate()
        timer = nil
        waveform.played = nil
        play?.image = Self.symbol("play.fill")
        play?.setAccessibilityLabel("Play")
    }

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window == nil { stop() }
    }
}
