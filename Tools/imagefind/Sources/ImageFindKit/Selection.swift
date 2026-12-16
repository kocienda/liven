import Foundation

/// The rules a fetched image is kept by, apart from the network so they are tested on generated pictures.
public struct Policy: Sendable {
    public var minShortSide: Int
    public var perDomain: Int
    /// Two pictures whose difference hashes differ in this many bits or fewer are one picture.
    public var nearBits: Int

    public init(minShortSide: Int = 600, perDomain: Int = 3, nearBits: Int = 8) {
        self.minShortSide = minShortSide
        self.perDomain = perDomain
        self.nearBits = nearBits
    }
}

public struct Kept: Sendable {
    public var number: Int
    public var candidate: Candidate
    public var info: ImageInfo
    public var site: String
}

public enum Verdict: Sendable, Equatable {
    case keep(Int)
    case notPhoto(String)
    case small(Int, Int)
    case duplicate(of: Int)
    case nearDuplicate(of: Int)
    case domainCap(String)
}

/// Keeps images in the order they are judged, numbering each from 1.
public struct Selector: Sendable {
    public let policy: Policy
    public private(set) var kept: [Kept] = []
    var counts: [String: Int] = [:]

    public init(policy: Policy) { self.policy = policy }

    /// Whether a site has room for one more beside the `pending` already being fetched from it.
    public func room(for site: String, pending: Int = 0) -> Bool {
        counts[site, default: 0] + pending < policy.perDomain
    }

    public mutating func judge(_ candidate: Candidate, _ info: ImageInfo) -> Verdict {
        guard info.isPhotoType else { return .notPhoto(info.type) }
        guard info.shortSide >= policy.minShortSide else { return .small(info.width, info.height) }
        if let same = kept.first(where: { $0.info.sha256 == info.sha256 }) { return .duplicate(of: same.number) }
        if let near = kept.first(where: { ImageInfo.distance($0.info.dhash, info.dhash) <= policy.nearBits }) {
            return .nearDuplicate(of: near.number)
        }
        let site = candidate.site
        guard room(for: site) else { return .domainCap(site) }
        let number = kept.count + 1
        kept.append(Kept(number: number, candidate: candidate, info: info, site: site))
        counts[site, default: 0] += 1
        return .keep(number)
    }
}
