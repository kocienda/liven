import Foundation

/// The constants of `squash`, the one curve of how a thing deforms after it is struck, in one place: the speed that
/// gives a thing its material's whole `give`, the most it may give, how long it takes to ease away and how many times
/// a material of `ring` 1 crosses true as it does, as the Materials reel settled them: eased away over 0.8 s, so a
/// thing that flattens stays down long enough to be seen, and crossing true four times, so jelly's quiver is slower
/// than the frame rate and reads at 30 fps as a quiver rather than a flicker.
enum Squash {
    /// The struck speed, px a second, at which a thing gives its material's whole `give`.
    static let referenceSpeed = 1000.0
    /// The most a thing gives, as a share of its size, however hard it is struck.
    static let cap = 0.5
    /// How long, in seconds, a deformation takes to ease away.
    static let time = 0.8
    /// How many times a thing of `ring` 1 crosses true as its deformation eases away; `ring` 0 crosses none.
    static let crossings = 4.0

    /// The share a thing gives `since` seconds after it was struck at `speed`, made of `give` and `ring`: positive
    /// flattened, negative stretched, 0 once it has eased away. Its size is `give` times the speed over
    /// `referenceSpeed`, held to `cap`; it falls off as the square of the time left, and crosses true about `ring`
    /// times `crossings` times as it does.
    static func share(give: Double, ring: Double, speed: Double, since: Double) -> Double {
        guard give > 0, speed > 0, since >= 0, since < time else { return 0 }
        let size = min(give * speed / referenceSpeed, cap)
        let u = since / time
        let left = (1 - u) * (1 - u)
        return size * left * cos(Double.pi * ring * crossings * u)
    }
}

extension Scene {
    /// `impact` or `squash` of `x` at `t`, read off `impacts`, the bake's record of every strike on every simulated
    /// thing: the latest strike at or before `t`. `impact` gives `[when, speed]`, `when` the movie's end plus one
    /// second before the first, as `hit` gives; `squash` the share its material gives then (`Squash.share`), 0 for a
    /// thing with no material, one whose material does not give and one never struck.
    func strikeValue(_ what: String, _ x: Target, at t: Double, impacts: [[Impact]]?) -> Bingo.Value {
        let rate = Double(physics.rate)
        var latest: Impact?
        if let i = actor(x).simulation, let all = impacts, all.indices.contains(i) {
            latest = all[i].last { Double($0.step) / rate <= t + 1e-9 }
        }
        if what == "impact" {
            guard let latest else { return .list([.number(until + 1), .number(0)]) }
            return .list([.number(Double(latest.step) / rate), .number(latest.speed)])
        }
        guard let latest, let m = material(of: x)?.material else { return .number(0) }
        return .number(Squash.share(give: m.give, ring: m.ring, speed: latest.speed, since: t - Double(latest.step) / rate))
    }
}
