// Hearing a stretch again with hints: cut the seconds from `start` to `end` out of a take, recognize them through
// SpeechAnalyzer, plain and with the words given as contextual strings, and print what each run heard with its times.
// A spike: nothing in the tree reads it.
//
//   swift spikes/hearing-again/hear.swift <take> <start> <end> [--module speech|dictation] [hint ...]
//
// Each run prints one line: the module, the hints it was given, and the words heard, each with its start in the take's
// time. The take is read and never written; the cut and its conversion go to temporary files.

import AVFoundation
import Foundation
import Speech

let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count >= 3, let start = Double(arguments[1]), let end = Double(arguments[2]), end > start else {
    print("usage: hear.swift <take> <start> <end> [--module speech|dictation] [hint ...]")
    exit(2)
}
let take = URL(fileURLWithPath: arguments[0])
var rest = Array(arguments.dropFirst(3))
var modules = ["speech", "dictation"]
if let at = rest.firstIndex(of: "--module"), at + 1 < rest.count {
    modules = [rest[at + 1]]
    rest.removeSubrange(at...(at + 1))
}
let hints = rest

/// The stretch from `start` to `end`, cut from the take into a temporary .caf in the take's own format.
func cut(_ url: URL, from start: Double, to end: Double) throws -> URL {
    let source = try AVAudioFile(forReading: url)
    let rate = source.processingFormat.sampleRate
    let first = AVAudioFramePosition(start * rate)
    let count = AVAudioFrameCount(min(Double(source.length - first), (end - start) * rate))
    source.framePosition = first
    guard let buffer = AVAudioPCMBuffer(pcmFormat: source.processingFormat, frameCapacity: count) else { exit(1) }
    try source.read(into: buffer, frameCount: count)
    let out = FileManager.default.temporaryDirectory.appendingPathComponent("hear-\(UUID().uuidString).caf")
    let file = try AVAudioFile(forWriting: out, settings: source.processingFormat.settings,
                               commonFormat: source.processingFormat.commonFormat,
                               interleaved: source.processingFormat.isInterleaved)
    try file.write(from: buffer)
    return out
}

/// `source` resampled to `format` into a temporary .caf, read to its end in one pass.
func convert(_ url: URL, to format: AVAudioFormat) throws -> AVAudioFile {
    let source = try AVAudioFile(forReading: url)
    let out = FileManager.default.temporaryDirectory.appendingPathComponent("hear-\(UUID().uuidString).caf")
    guard let converter = AVAudioConverter(from: source.processingFormat, to: format),
          let input = AVAudioPCMBuffer(pcmFormat: source.processingFormat, frameCapacity: AVAudioFrameCount(source.length)) else { exit(1) }
    try source.read(into: input, frameCount: AVAudioFrameCount(source.length))
    var file: AVAudioFile? = try AVAudioFile(forWriting: out, settings: format.settings, commonFormat: format.commonFormat,
                                              interleaved: format.isInterleaved)
    var handed = false
    while true {
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 32768) else { break }
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if handed { inputStatus.pointee = .endOfStream; return nil }
            handed = true
            inputStatus.pointee = .haveData
            return input
        }
        if let error { throw error }
        if output.frameLength > 0 { try file?.write(from: output) }
        if status != .haveData { break }
    }
    file = nil
    return try AVAudioFile(forReading: out)
}

/// The words a module hears in the cut, each with its start in the take's time.
@available(macOS 26, *)
func hear(_ cut: URL, module: String, hints: [String]) async throws -> [(Double, String)] {
    let locale = Locale(identifier: "en-US")
    var heard: [(Double, String)] = []
    func collect(_ text: AttributedString) {
        for run in text.runs {
            let words = String(text[run.range].characters).split(whereSeparator: \.isWhitespace)
            guard !words.isEmpty else { continue }
            let at = (run.audioTimeRange?.start.seconds ?? 0) + start
            for word in words { heard.append((at, String(word))) }
        }
    }
    let analyzer: SpeechAnalyzer
    let collector: Task<Void, Error>
    let wanted: any SpeechModule
    if module == "dictation" {
        let transcriber = DictationTranscriber(locale: locale, contentHints: [], transcriptionOptions: [],
                                               reportingOptions: [], attributeOptions: [.audioTimeRange])
        wanted = transcriber
        analyzer = SpeechAnalyzer(modules: [transcriber])
        collector = Task { for try await result in transcriber.results where result.isFinal { collect(result.text) } }
    } else {
        let transcriber = SpeechTranscriber(locale: locale, transcriptionOptions: [], reportingOptions: [],
                                            attributeOptions: [.audioTimeRange])
        wanted = transcriber
        analyzer = SpeechAnalyzer(modules: [transcriber])
        collector = Task { for try await result in transcriber.results where result.isFinal { collect(result.text) } }
    }
    if let request = try await AssetInventory.assetInstallationRequest(supporting: [wanted]) {
        try await request.downloadAndInstall()
    }
    if !hints.isEmpty {
        let context = AnalysisContext()
        context.contextualStrings[.general] = hints
        try await analyzer.setContext(context)
    }
    let format = await SpeechAnalyzer.bestAvailableAudioFormat(compatibleWith: [wanted])
        ?? AVAudioFormat(commonFormat: .pcmFormatInt16, sampleRate: 16000, channels: 1, interleaved: true)!
    let file = try convert(cut, to: format)
    if let last = try await analyzer.analyzeSequence(from: file) {
        try await analyzer.finalizeAndFinish(through: last)
    } else {
        await analyzer.cancelAndFinishNow()
    }
    try await collector.value
    return heard
}

guard #available(macOS 26, *) else {
    print("needs macOS 26")
    exit(1)
}
let stretch = try cut(take, from: start, to: end)
for module in modules {
    for given in hints.isEmpty ? [[]] : [[], hints] {
        let heard = try await hear(stretch, module: module, hints: given)
        let said = heard.map { String(format: "%.2f %@", $0.0, $0.1) }.joined(separator: " | ")
        print("\(module) hints=\(given) :: \(said)")
    }
}
