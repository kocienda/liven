import AVFoundation

/// A movie's sound: 16-bit samples at `rate` in `channels` channels, interleaved, which `writeMovie` writes beside
/// the picture as AAC. A take is read into one whole (`read`), and pieces of it laid at other times on silence
/// (`laid`), as an animatic lays its take around its slates.
public struct MovieSound: Equatable, Sendable {
    public static let rate = 48_000
    public static let channels = 2

    /// Interleaved, `channels` to a frame.
    public var samples: [Int16]

    public init(samples: [Int16]) {
        self.samples = samples
    }

    /// Frames of sound, each one sample a channel.
    public var frames: Int { samples.count / Self.channels }

    /// `length` seconds of a take from `take`, laid at `at`.
    public struct Piece: Equatable, Sendable {
        public var at: Double
        public var take: Double
        public var length: Double

        public init(at: Double, take: Double, length: Double) {
            self.at = at
            self.take = take
            self.length = length
        }
    }

    /// The whole of the take at `url`, in any format AVFoundation reads, made the rate and channels a movie's sound
    /// is: a mono take is the same in both channels.
    public static func read(_ url: URL) throws -> MovieSound {
        let file: AVAudioFile
        do { file = try AVAudioFile(forReading: url) } catch { throw LivenError("cannot read the take \(url.path): \(error.localizedDescription)") }
        let source = file.processingFormat
        let count = AVAudioFrameCount(file.length)
        guard count > 0 else { return MovieSound(samples: []) }
        guard let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: count) else { throw LivenError("cannot hold the take \(url.path)") }
        try file.read(into: input)
        var buffer = input
        if source.sampleRate != Double(rate) {
            guard let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: Double(rate), channels: source.channelCount, interleaved: false),
                  let converter = AVAudioConverter(from: source, to: target),
                  let out = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: AVAudioFrameCount(Double(count) * Double(rate) / source.sampleRate) + 4096) else {
                throw LivenError("cannot convert the take \(url.path) to \(rate) Hz")
            }
            var given = false
            var error: NSError?
            let status = converter.convert(to: out, error: &error) { _, state in
                if given { state.pointee = .endOfStream; return nil }
                given = true
                state.pointee = .haveData
                return input
            }
            if status == .error { throw LivenError("cannot convert the take \(url.path): \(error?.localizedDescription ?? "unknown")") }
            buffer = out
        }
        guard let data = buffer.floatChannelData else { throw LivenError("the take \(url.path) has no samples to read") }
        let n = Int(buffer.frameLength), have = Int(buffer.format.channelCount)
        var samples = [Int16](repeating: 0, count: n * channels)
        for c in 0..<channels {
            let from = data[min(c, have - 1)]
            for i in 0..<n {
                samples[i * channels + c] = Int16((max(-1, min(1, from[i])) * Float(Int16.max)).rounded())
            }
        }
        return MovieSound(samples: samples)
    }

    /// `pieces` of `take` laid on silence `seconds` long, each cut where the take or the silence ends.
    public static func laid(_ take: MovieSound, pieces: [Piece], seconds: Double) -> MovieSound {
        let total = max(0, Int((seconds * Double(rate)).rounded()))
        var out = [Int16](repeating: 0, count: total * channels)
        for piece in pieces {
            let to = Int((piece.at * Double(rate)).rounded()), from = Int((piece.take * Double(rate)).rounded())
            let n = min(Int((piece.length * Double(rate)).rounded()), total - to, take.frames - from)
            guard to >= 0, from >= 0, n > 0 else { continue }
            out.replaceSubrange(to * channels..<(to + n) * channels, with: take.samples[from * channels..<(from + n) * channels])
        }
        return MovieSound(samples: out)
    }

    /// Frames `start` to `start + count` as a buffer a writer's audio input takes, stamped at their time.
    func sampleBuffer(from start: Int, count: Int) throws -> CMSampleBuffer {
        var description = AudioStreamBasicDescription(
            mSampleRate: Double(Self.rate), mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
            mBytesPerPacket: UInt32(2 * Self.channels), mFramesPerPacket: 1, mBytesPerFrame: UInt32(2 * Self.channels),
            mChannelsPerFrame: UInt32(Self.channels), mBitsPerChannel: 16, mReserved: 0)
        var format: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(allocator: kCFAllocatorDefault, asbd: &description, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                             magicCookie: nil, extensions: nil, formatDescriptionOut: &format) == noErr, let format else {
            throw LivenError("cannot describe the movie's sound")
        }
        let bytes = count * Self.channels * 2
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: bytes, blockAllocator: kCFAllocatorDefault,
                                                 customBlockSource: nil, offsetToData: 0, dataLength: bytes, flags: 0, blockBufferOut: &block) == noErr,
              let block else {
            throw LivenError("cannot hold the movie's sound")
        }
        let copied = samples.withUnsafeBytes { raw in
            CMBlockBufferReplaceDataBytes(with: raw.baseAddress! + start * Self.channels * 2, blockBuffer: block, offsetIntoDestination: 0, dataLength: bytes)
        }
        guard copied == noErr else { throw LivenError("cannot hold the movie's sound") }
        var buffer: CMSampleBuffer?
        guard CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format, sampleCount: count,
                                                                   presentationTimeStamp: CMTime(value: CMTimeValue(start), timescale: CMTimeScale(Self.rate)),
                                                                   packetDescriptions: nil, sampleBufferOut: &buffer) == noErr, let buffer else {
            throw LivenError("cannot stamp the movie's sound")
        }
        return buffer
    }
}
