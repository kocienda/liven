import Foundation

/// Where each marker's tag stands in the markers' band under the ruler's time: in time order, a tag that would cover
/// a tag already placed drops to the next lane down, and one that fits in none of the lanes is shrunk to its line
/// and a dot. One rule for the beats, the stills, the gos and the end; a breakdown's shot markers stand in their own
/// band and are not given to it.
public enum MarkerLanes {
    /// The most lanes the band grows to.
    public static let most = 3
    /// The room kept between two tags in one lane, in points.
    public static let gap = 2.0

    /// A marker's tag: where its line stands, which is where its tag starts, and how wide the tag is.
    public struct Tag: Equatable {
        public var x: Double
        public var width: Double
        public init(x: Double, width: Double) {
            self.x = x
            self.width = width
        }
    }

    /// Where one tag stands: in a lane, counted from 0 at the top, or shrunk to its line and a dot.
    public enum Place: Equatable {
        case lane(Int)
        case shrunk
    }

    /// Each tag's place, in the order the tags were given, and the lanes in use: at least one, at most `most`.
    public struct Placement: Equatable {
        public var places: [Place]
        public var lanes: Int
    }

    /// Places the tags. They are taken in time order, the earlier of two at one x first by the order given, so the
    /// same tags at the same scale are always placed the same.
    public static func place(_ tags: [Tag], lanes most: Int = most) -> Placement {
        let order = tags.indices.sorted { tags[$0].x != tags[$1].x ? tags[$0].x < tags[$1].x : $0 < $1 }
        var places = [Place](repeating: .shrunk, count: tags.count)
        // The right end of the last tag placed in each lane; tags arrive left to right, so it is the lane's end.
        var ends = [Double?](repeating: nil, count: max(most, 0))
        var used = 1
        for i in order {
            let tag = tags[i]
            guard let lane = ends.indices.first(where: { ends[$0].map { tag.x >= $0 + gap } ?? true }) else { continue }
            ends[lane] = tag.x + tag.width
            places[i] = .lane(lane)
            used = max(used, lane + 1)
        }
        return Placement(places: places, lanes: used)
    }
}
