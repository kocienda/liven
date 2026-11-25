import Foundation

/// The behaviors Liven carries, each a whole behavior file as a library's `behaviors/<name>.toml` would hold it, read by
/// the same reader (`Behavior(name:text:at:)`). They are text rather than Swift so that a behavior is data wherever it
/// comes from, and a user can read, copy and change one.
enum BuiltInBehaviors {
    /// A moon about a planet, a satellite about a logo: a circle about a fixed point or about a thing as it moves.
    static let orbit = """
        summary = "Circles a point or a thing, once every `period` seconds."

        [params]
        around = { kind = "place" }
        radius = 120
        period = 4
        phase = 0

        [frame]
        at = "= $around + polar($radius, turn(t / $period) + $phase)"
        """

    /// A tail, a shadow, a second voice: the leader's path, a little late.
    static let follow = """
        summary = "Goes where a thing was a moment ago."

        [params]
        of = { kind = "thing" }
        lag = 0.2
        offset = [0, 0]

        [frame]
        at = "= ago($lag, at($of)) + $offset"
        """

    /// An eye, an arrow, a camera: a tilt that keeps pointing at something.
    static let lookAt = """
        summary = "Turns to face a point or a thing."

        [params]
        target = { kind = "place" }
        offset = 0

        [frame]
        tilt = "= angle($target - place) + $offset"
        """

    /// A nervous thing, an insect, a jittery label: small, quick, never repeating.
    static let wiggle = """
        summary = "Wanders a little about where it stands, quickly."

        [params]
        amount = 12
        speed = 1.5
        seed = 0

        [frame]
        at = "= pose + $amount * [noise(t * $speed, $seed), noise(t * $speed, $seed + 17)]"
        """

    /// A leaf on water, a cloud, a thing floating: large, slow, turning a little.
    static let drift = """
        summary = "Wanders slowly about where it stands, turning a little."

        [params]
        distance = 60
        turn = 8
        speed = 0.25
        seed = 0

        [frame]
        at = "= pose + $distance * [noise(t * $speed, $seed + 3), noise(t * $speed, $seed + 29)]"
        tilt = "= pose + $turn * noise(t * $speed, $seed + 41)"
        """

    /// A buoy, a hovering icon, a breathing thing: up and down on a steady loop.
    static let bob = """
        summary = "Rises and falls on a loop."

        [params]
        height = 20
        period = 1
        phase = 0

        [frame]
        at = "= pose + [0, $height * sin(turn(t / $period) + $phase)]"
        """

    /// Things a landing disturbs: each bobs once as the wave from it arrives, nearer ones first.
    static let ripple = """
        summary = "Bobs once as a wave from a thing passes it, the wave leaving when the thing lands."
        bingo = "fn wave(s) = if s < 0 then 0 else exp(-s * $decay) * sin(turn(s / $period))"

        [params]
        of = { kind = "thing" }
        height = 24
        speed = 600
        period = 0.5
        decay = 4

        [frame]
        at = "= pose - [0, $height * wave(t - land($of) - dist(at($of), place) / $speed)]"
        """

    /// A train on a track, a planet on its orbit, a bead on a wire: a thing riding another's outline. A closed outline
    /// is ridden round for good, and an open one is ridden to its end and held there.
    static let ride = """
        summary = "Rides a thing's outline, at a speed in px a second or in turns a second, facing along it if asked."
        bingo = "let share = $start + t * (if $speed != 0 then $speed / length($thing) else $turns)"

        [params]
        thing = { kind = "thing" }
        speed = 0
        turns = 0.25
        start = 0
        face = "no"

        [choices.face]
        yes = { facing = 1 }
        no = { facing = 0 }

        [frame]
        at = "= along($thing, share)"
        tilt = "= if $facing > 0 then heading($thing, share) else pose"
        """

    /// A dropped thing: its acts hold it until `from`, and then it falls.
    static let fall = """
        summary = "Drops under gravity from a moment on."

        [params]
        from = { kind = "time", default = 0 }
        gravity = [0, 1500]

        [physics]
        from = "$from"
        gravity = "$gravity"
        """

    /// A ball: it falls, and bounces off the walls, the floor and the things it meets.
    static let bounce = """
        summary = "Drops under gravity and bounces off what it meets."

        [params]
        from = { kind = "time", default = 0 }
        gravity = [0, 1500]
        bounce = 0.7
        friction = 0.1

        [physics]
        from = "$from"
        gravity = "$gravity"
        collide = { bounce = "$bounce", friction = "$friction" }
        """

    /// A weight on an elastic: pulled to a point or a thing, overshooting and settling.
    static let springTo = """
        summary = "Is pulled to a point or a thing by a spring."

        [params]
        to = { kind = "place" }
        from = { kind = "time", default = 0 }
        stiffness = 50
        damping = 5
        length = 0

        [physics]
        from = "$from"
        spring = { to = "$to", stiffness = "$stiffness", damping = "$damping", length = "$length" }
        """

    /// Birds, fish, a crowd: copies made by `each` that keep apart, fly as their neighbors fly and stay together.
    static let flock = """
        summary = "Moves with its fellow copies: apart, aligned and together."

        [params]
        from = { kind = "time", default = 0 }
        radius = 120
        separation = 1
        alignment = 1
        cohesion = 1
        speed = 200

        [physics]
        from = "$from"
        flock = { radius = "$radius", separation = "$separation", alignment = "$alignment", cohesion = "$cohesion", speed = "$speed" }
        """

    static let texts: [(name: String, text: String)] = [
        ("orbit", orbit), ("follow", follow), ("look-at", lookAt), ("wiggle", wiggle), ("drift", drift), ("bob", bob),
        ("ripple", ripple), ("ride", ride), ("fall", fall), ("bounce", bounce), ("spring-to", springTo), ("flock", flock),
    ]
}
