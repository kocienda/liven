// The narration lane under the ruler's band, shown while the timeline's rows are and the scene has a narration: in the
// names' column its name, and on the ruler's scale the take's waveform with each word at its time over it, a heard word
// in the caution tone, and each cued beat tied by a line in the beats' tint from the ruler's edge to its word, a cued
// shot by one in the cut's gray. The words stand at the video's times and the waveform is read at the take's, blank
// where a shot adds time the take does not have. A beat is
// dragged on the ruler, and the words are where it lands. A press on a word selects it, Shift reaching from the first
// word selected and a drag across the words reaching as it goes; the words selected are outlined in the accent.
import AppKit
import AVFoundation
import LivenAppCore
import Underling

final class TimelineNarrationView: NSView {
    var lane: NarrationLane? {
        didSet {
            guard lane != oldValue else { return }
            if lane?.take != oldValue?.take { readPeaks() }
            needsDisplay = true
        }
    }
    var scale: TimelineScale? { didSet { needsDisplay = true } }
    /// The take's time for each of the video's: the waveform is the take's, and the lane is the video's.
    var map = TakeMap(nil) { didSet { if map != oldValue { needsDisplay = true } } }
    var offset = 0.0 { didSet { if offset != oldValue { needsDisplay = true } } }
    var playhead = 0.0 { didSet { if playhead != oldValue { needsDisplay = true } } }
    /// Where the words begin, past the names' column.
    var left: CGFloat = 0 { didSet { needsDisplay = true } }
    /// The word a beat's drag is over, drawn lit; nil for none.
    var target: Int? { didSet { if target != oldValue { needsDisplay = true } } }
    var grayed = false { didSet { if grayed != oldValue { needsDisplay = true } } }
    /// The words selected, outlined.
    var selected: ClosedRange<Int>? { didSet { if selected != oldValue { needsDisplay = true } } }
    /// A press on the lane, on a word by its place or on none, with or without Shift; and a drag reaching a word.
    var onPress: ((Int?, Bool) -> Void)?
    var onDrag: ((Int) -> Void)?

    /// The take's peaks, a hundred a second, and the seconds they cover.
    private var peaks: [Float] = []
    private var peaksLength = 0.0

    override var isFlipped: Bool { true }

    private func readPeaks() {
        peaks = []
        peaksLength = 0
        guard let url = lane?.take, let file = try? AVAudioFileLength.seconds(url) else { return }
        peaksLength = file
        peaks = (try? UnderlingWaveform.peaks(of: url, count: max(1, Int(file * 100)))) ?? []
    }

    private func x(_ t: Double) -> CGFloat {
        left + CGFloat((scale?.x(of: t) ?? 0) - offset)
    }

    static let wordFont = NSFont.systemFont(ofSize: Pane.captionSize)

    override func draw(_ dirtyRect: NSRect) {
        NSColor.windowBackgroundColor.setFill()
        bounds.fill()
        NSColor.separatorColor.setFill()
        NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1).fill()
        let caption: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: Pane.captionSize), .foregroundColor: NSColor.secondaryLabelColor]
        let title = NSAttributedString(string: "Sound", attributes: caption)
        title.draw(at: NSPoint(x: 8, y: (bounds.height - title.size().height) / 2))
        guard let lane, scale != nil else { return }
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: left, y: 0, width: max(bounds.width - left, 0), height: bounds.height).clip()
        let alpha: CGFloat = grayed ? 0.4 : 1
        // The waveform, under the words.
        if !peaks.isEmpty, peaksLength > 0 {
            NSColor.tertiaryLabelColor.withAlphaComponent(0.5 * alpha).setFill()
            let mid = bounds.height / 2, from = max(left, dirtyRect.minX), to = min(bounds.width, dirtyRect.maxX)
            var px = from
            while px < to {
                let t0 = scale!.time(at: Double(px - left) + offset), t1 = scale!.time(at: Double(px + 2 - left) + offset)
                // Inside time a shot adds, the take has nothing to draw.
                if let take0 = map.take(video: t0), let take1 = map.take(video: t1) {
                    let a = max(0, Int(take0 / peaksLength * Double(peaks.count))), b = min(peaks.count, Int(take1 / peaksLength * Double(peaks.count)) + 1)
                    if a < b {
                        let h = max(1, CGFloat(peaks[a..<b].max() ?? 0) * (bounds.height - 6))
                        NSRect(x: px, y: mid - h / 2, width: 1.5, height: h).fill()
                    }
                }
                px += 2
            }
        }
        // The words, each a box over its time, its text where it fits.
        let tied = Set(lane.ties.filter { !$0.shot }.map(\.word))
        for (i, word) in lane.words.enumerated() {
            let x0 = x(word.start), x1 = max(x(word.end), x0 + 2)
            guard x1 >= dirtyRect.minX, x0 <= dirtyRect.maxX else { continue }
            let box = NSRect(x: x0, y: 6, width: x1 - x0 - 1, height: bounds.height - 12)
            let tint: NSColor = i == target ? .controlAccentColor : word.heard ? .systemOrange : tied.contains(i) ? TimelineRulerView.beatTint : .labelColor
            tint.withAlphaComponent((i == target ? 0.35 : 0.12) * alpha).setFill()
            NSBezierPath(roundedRect: box, xRadius: 3, yRadius: 3).fill()
            if selected?.contains(i) == true {
                NSColor.controlAccentColor.withAlphaComponent(alpha).setStroke()
                let ring = NSBezierPath(roundedRect: box.insetBy(dx: 0.75, dy: 0.75), xRadius: 3, yRadius: 3)
                ring.lineWidth = 1.5
                ring.stroke()
            }
            let text = NSAttributedString(string: word.text, attributes: [.font: Self.wordFont, .foregroundColor: (word.heard ? NSColor.systemOrange : NSColor.labelColor).withAlphaComponent(alpha)])
            let size = text.size()
            if size.width <= box.width - 4 {
                text.draw(at: NSPoint(x: box.minX + 2, y: box.midY - size.height / 2))
            }
        }
        // Each cued beat tied to its word: a line down from the ruler's edge to the word's box.
        for tie in lane.ties {
            guard let t = lane.time(of: tie) else { continue }
            (tie.shot ? NSColor.secondaryLabelColor : TimelineRulerView.beatTint).withAlphaComponent(alpha).setFill()
            let wx = x(t).rounded()
            NSRect(x: wx, y: 0, width: 1.5, height: 6).fill()
            NSBezierPath(ovalIn: NSRect(x: wx - 2.25, y: 4, width: 6, height: 6)).fill()
        }
        // The playhead, as the rows draw it.
        NSColor.controlAccentColor.setFill()
        NSRect(x: x(playhead).rounded() - 0.5, y: 0, width: 1, height: bounds.height).intersection(dirtyRect).fill()
        NSGraphicsContext.restoreGraphicsState()
    }

    /// The word under a point of the window, or nil.
    private func word(atWindow p: NSPoint) -> Int? {
        guard let lane, let scale else { return nil }
        let local = convert(p, from: nil)
        guard local.x >= left else { return nil }
        return lane.word(at: scale.time(at: Double(local.x - left) + offset))
    }

    override func mouseDown(with event: NSEvent) {
        guard lane != nil, !grayed else { return }
        onPress?(word(atWindow: event.locationInWindow), event.modifierFlags.contains(.shift))
    }

    override func mouseDragged(with event: NSEvent) {
        guard !grayed, let i = word(atWindow: event.locationInWindow) else { return }
        onDrag?(i)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// A take's length, read once for the lane's waveform.
enum AVAudioFileLength {
    static func seconds(_ url: URL) throws -> Double {
        let file = try AVAudioFile(forReading: url)
        return Double(file.length) / file.processingFormat.sampleRate
    }
}
