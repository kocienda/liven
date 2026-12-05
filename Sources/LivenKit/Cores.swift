import Foundation

/// The machine's cores, as work split across them counts them.
public enum Cores {
    /// The performance cores: `hw.perflevel0.logicalcpu`, else every active core; at least 1. Work split across
    /// more workers than this runs some of them on the efficiency cores, which finish last and hold the rest up.
    public static let performance: Int = {
        let all = max(1, ProcessInfo.processInfo.activeProcessorCount)
        var count: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname("hw.perflevel0.logicalcpu", &count, &size, nil, 0) == 0, count > 0 else { return all }
        return min(all, Int(count))
    }()
}
