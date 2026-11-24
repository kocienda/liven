// Underling's recognizer: the words of a take, each with the time it was spoken, heard by the Mac's own on-device speech
// recognition (the Speech framework's SpeechAnalyzer, macOS 26 and later).
//
// Ported from Phraso's `Transcriber`, with its workarounds and the comments that explain them. Every word it gives is
// marked `heard`, since nothing has confirmed it yet. The package runs on macOS 13, so the recognizer sits behind an
// availability check and says so on an earlier system.
import AVFoundation
import Foundation
import Speech

public enum RecognitionError: Error, CustomStringConvertible, Equatable {
    case needsMacOS26
    case unavailable
    case noAudio(String)

    public var description: String {
        switch self {
        case .needsMacOS26: return "recognizing speech needs macOS 26 or later (SpeechAnalyzer)"
        case .unavailable: return "speech recognition is not available on this Mac"
        case .noAudio(let file): return "\(file) has no audio to recognize"
        }
    }
}

public enum Recognizer {
    /// Whether this Mac can recognize speech at all: macOS 26 and a speech transcriber the system offers.
    public static var isAvailable: Bool {
        guard #available(macOS 26, *) else { return false }
        return SpeechTranscriber.isAvailable
    }

    /// Whether the speech model for a locale is already on this Mac, so recognizing needs no download.
    public static func hasModel(for localeID: String) async -> Bool {
        guard #available(macOS 26, *), SpeechTranscriber.isAvailable else { return false }
        let wanted = Locale(identifier: localeID).identifier(.bcp47)
        return await SpeechTranscriber.installedLocales.contains { $0.identifier(.bcp47) == wanted }
    }

    /// The words of an audio or movie file with their times. A recognizer run that holds several words shares its time
    /// span between them in proportion to their lengths. The locale's model is downloaded when it is missing, and
    /// `status` hears what is happening meanwhile.
    public static func recognize(_ url: URL, locale localeID: String = "en-US",
                                 status: ((String) -> Void)? = nil) async throws -> Narration {
        guard #available(macOS 26, *) else { throw RecognitionError.needsMacOS26 }
        guard SpeechTranscriber.isAvailable else { throw RecognitionError.unavailable }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let words = try await words(url: url, localeID: localeID, status: status)
        return Narration(source: url.path, duration: duration, locale: localeID, words: words)
    }

    @available(macOS 26, *)
    static func words(url: URL, localeID: String, status: ((String) -> Void)?) async throws -> [Narration.Word] {
        let transcriber = SpeechTranscriber(
            locale: Locale(identifier: localeID),
            transcriptionOptions: [],
            reportingOptions: [],
            attributeOptions: [.audioTimeRange])
        if let request = try await AssetInventory.assetInstallationRequest(supporting: [transcriber]) {
            status?("downloading the speech model for \(localeID)")
            try await request.downloadAndInstall()
        }
        let analyzer = SpeechAnalyzer(modules: [transcriber])
        let collector = Task { () -> [Narration.Word] in
            var words: [Narration.Word] = []
            for try await result in transcriber.results where result.isFinal {
                for run in result.text.runs {
                    guard let range = run.audioTimeRange else { continue }
                    let text = String(result.text[run.range].characters)
                    let parts = text.split(whereSeparator: { $0.isWhitespace }).map(String.init)
                    if parts.isEmpty { continue }
                    let start = range.start.seconds, end = range.end.seconds
                    let total = Double(parts.reduce(0) { $0 + $1.count })
                    var t = start
                    for part in parts {
                        let share = total > 0 ? (end - start) * Double(part.count) / total : 0
                        words.append(Narration.Word(part, t, t + share, heard: true))
                        t += share
                    }
                }
            }
            return words
        }
        // The analyzer refuses some files as they are (a ProRes .mov's 24-bit stereo fails with a bare nilError), so
        // the audio is always converted to the format the analyzer asks for, into a temporary file.
        let source = try await audioFile(for: url, status: status)
        let best = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [transcriber])
            ?? AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
        let file = try convert(source, to: best)
        if let last = try await analyzer.analyzeSequence(from: file) {
            try await analyzer.finalizeAndFinish(through: last)
        } else {
            await analyzer.cancelAndFinishNow()
        }
        return try await collector.value
    }

    /// AVAudioFile reads .wav, .m4a, .mp3 and .caf. It also opens a QuickTime movie, but the first read from one throws
    /// a bare nilError, so anything with a video track is decoded through AVAssetReader to a temporary PCM .caf first.
    static func audioFile(for url: URL, status: ((String) -> Void)?) async throws -> AVAudioFile {
        let asset = AVURLAsset(url: url)
        let hasVideo = try await !asset.loadTracks(withMediaType: .video).isEmpty
        if !hasVideo, let file = try? AVAudioFile(forReading: url) { return file }
        guard let track = try await asset.loadTracks(withMediaType: .audio).first else {
            throw RecognitionError.noAudio(url.lastPathComponent)
        }
        status?("extracting the audio")
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("underling-\(UUID().uuidString).caf")
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: [
            AVFormatIDKey: kAudioFormatLinearPCM, AVLinearPCMBitDepthKey: 32, AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsNonInterleaved: false, AVLinearPCMIsBigEndianKey: false,
        ])
        reader.add(output)
        guard reader.startReading() else { throw reader.error ?? RecognitionError.noAudio(url.lastPathComponent) }
        var file: AVAudioFile?
        while let sample = output.copyNextSampleBuffer() {
            guard let description = CMSampleBufferGetFormatDescription(sample),
                  let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(description),
                  let format = AVAudioFormat(streamDescription: asbd) else { continue }
            if file == nil {
                file = try AVAudioFile(forWriting: tmp, settings: format.settings, commonFormat: .pcmFormatFloat32,
                                       interleaved: true)
            }
            let frames = AVAudioFrameCount(CMSampleBufferGetNumSamples(sample))
            guard frames > 0, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { continue }
            buffer.frameLength = frames
            CMSampleBufferCopyPCMDataIntoAudioBufferList(sample, at: 0, frameCount: Int32(frames),
                                                         into: buffer.mutableAudioBufferList)
            try file?.write(from: buffer)
        }
        if let error = reader.error { throw error }
        file = nil  // closes it
        return try AVAudioFile(forReading: tmp)
    }

    /// `source` resampled and mixed to `format`, as a temporary .caf opened for reading.
    static func convert(_ source: AVAudioFile, to format: AVAudioFormat) throws -> AVAudioFile {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("underling-\(UUID().uuidString).caf")
        guard let converter = AVAudioConverter(from: source.processingFormat, to: format) else {
            throw RecognitionError.noAudio(source.url.lastPathComponent)
        }
        var out: AVAudioFile? = try AVAudioFile(forWriting: tmp, settings: format.settings,
                                                commonFormat: format.commonFormat, interleaved: format.isInterleaved)
        let chunk: AVAudioFrameCount = 32768
        guard let input = AVAudioPCMBuffer(pcmFormat: source.processingFormat, frameCapacity: chunk) else {
            throw RecognitionError.noAudio(source.url.lastPathComponent)
        }
        // Each chunk is read outside the converter's input block and handed over once; after the last chunk the
        // converter is drained with endOfStream. The read asks for exactly the frames left: on macOS 26 a read that runs
        // past the end of the file throws a bare nilError instead of returning the short tail.
        var ended = false
        while true {
            if !ended {
                let left = AVAudioFrameCount(max(0, source.length - source.framePosition))
                if left == 0 {
                    ended = true
                    input.frameLength = 0
                } else {
                    try source.read(into: input, frameCount: min(chunk, left))
                }
            }
            var handed = false
            var flushed = false
            repeat {
                guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: chunk) else { break }
                var conversionError: NSError?
                let status = converter.convert(to: output, error: &conversionError) { _, inputStatus in
                    if ended {
                        inputStatus.pointee = .endOfStream
                        return nil
                    }
                    if handed {
                        inputStatus.pointee = .noDataNow
                        return nil
                    }
                    handed = true
                    inputStatus.pointee = .haveData
                    return input
                }
                if let error = conversionError { throw error }
                if output.frameLength > 0 { try out?.write(from: output) }
                if status == .error { throw RecognitionError.noAudio(source.url.lastPathComponent) }
                flushed = status == .endOfStream || status == .inputRanDry
            } while !flushed
            if ended { break }
        }
        out = nil  // closes the file so its header is final before it is read
        return try AVAudioFile(forReading: tmp)
    }
}
