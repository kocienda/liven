import Foundation

/// The behaviors Liven carries, each a whole behavior file as a library's `behaviors/<name>.toml` would hold it, read by
/// the same reader (`Behavior(name:text:at:)`). They are text rather than Swift so that a behavior is data wherever it
/// comes from, and a user can read, copy and change one.
enum BuiltInBehaviors {
    // MARK: Carriage: how a thing answers its own motion, however it was moved. Each reads the thing it is on, needs
    // no param to work and multiplies by the thing's `jaunt`, so with no `jaunt` written anywhere it does nothing.

    /// A cart that leans into its start and back out of its stop: its top tips toward its change of speed.
    static let lean = """
        summary = "Tips toward its change of speed, forward as it pulls away and back as it stops, more for a heavier thing: anything that goes and stops. Anticipation and timing; deforms nothing."
        family = "carriage"

        [params]
        amount = 0.25

        [frame]
        tilt = "= pose + clamp($amount * jaunt() * 3 * x(accel()) / 1000 * pow(material('weight'), 0.25), -15, 15)"
        """

    /// A rubber ball, a jelly, a running dog: longer along its way the faster it goes, flatter where it lands, its
    /// area kept.
    static let stretch = """
        summary = "Lengthens along its way as it speeds and flattens where it lands, by its material's give, keeping its area: anything soft that moves fast or lands. Squash and stretch; nothing to metal."
        family = "carriage"
        bingo = '''
        let s = $amount * jaunt() * stretch()
        let q = clamp($amount * jaunt() * squash(), -0.5, 0.5)
        # The 2 by 2 matrix that draws a thing k times as long along d and 1/k as wide across, its area kept, as its
        # two rows; and the product of two such, row by row, each being its own transpose.
        fn lengthened(d, k) = [[1 / k + (k - 1 / k) * x(d) * x(d), (k - 1 / k) * x(d) * y(d)], [(k - 1 / k) * x(d) * y(d), 1 / k + (k - 1 / k) * y(d) * y(d)]]
        fn times(a, b) = [[dot(a[0], b[0]), dot(a[0], b[1])], [dot(a[1], b[0]), dot(a[1], b[1])]]
        let m = times(lengthened(impact()[2], 1 / (1 + q)), lengthened(unit(vel()), 1 + s))
        '''

        [params]
        amount = 0.5

        # The matrix is drawn as a skew after a scale, which it is exactly: its diagonal the scale, its off-diagonal
        # over the diagonal the skews' tangents.
        [frame]
        scale = "= [x(pose) * x(m[0]), y(pose) * y(m[1])]"
        skew = "= pose + [angle([1, y(m[0]) / y(m[1])]), angle([1, x(m[1]) / x(m[0])])]"
        """

    /// A jelly that stops and wobbles on: its top carries on past the stop and comes back, crossing true a few times.
    static let settle = """
        summary = "Carries on past a stop and sways back true, by its material's give and ring: anything soft that stops. Follow through; nothing to metal."
        family = "carriage"

        [params]
        amount = 0.5

        # A point one height above its pivot carries on by `carry` of its height.
        [frame]
        skew = "= pose + [-angle([1, $amount * jaunt() * x(carry())]), 0]"
        """

    /// Hair, a tail, arms, ears: each part turns about its joint so its body goes the way it carries on, a little
    /// later the further it is along the rig.
    static let trail = """
        summary = "Turns each part of a sprite about its joint the way it carries on past the sprite's motion, each further part a little later: a sprite with soft parts, hair, a tail, arms or ears. Overlapping action and follow through; nothing to a metal part."
        family = "carriage"
        parts = true
        bingo = '''
        let l = hang()
        let c = carry()
        '''

        [params]
        amount = 0.5

        # The turn is the cross of the part's lever, from its joint to its middle, and its carry: a part hung below
        # its joint swings its end back, and one standing above it, a head, tips its top back.
        [frame]
        tilt = "= pose + clamp($amount * jaunt() * 680 * (x(l) * y(c) - y(l) * x(c)) / max(len(l), 1), -30, 30)"
        """

    /// A wheel, a ball, a log: it turns as far as it rolls.
    static let roll = """
        summary = "Turns as far as it rolls across the frame, clockwise going right: a wheel, a ball, a log. Arcs; deforms nothing."
        family = "carriage"

        [params]
        amount = 1

        [frame]
        tilt = "= pose + $amount * min(jaunt(), 1) * rolled()"
        """

    /// A bird, a plane, an arrow: its nose up as it climbs and down as it dives, never flipped, back to its own tilt as
    /// it slows.
    static let face = """
        summary = "Tips its nose up as it climbs and down as it dives, never past upright and never flipped, easing back as it slows: a bird, a plane, a fish, an arrow. Arcs; deforms nothing."
        family = "carriage"
        bingo = "let v = vel()"

        [params]
        amount = 0.5

        [frame]
        tilt = "= pose + $amount * min(jaunt(), 1) * smooth(0, 60, len(v)) * sign(x(v)) * angle([abs(x(v)), y(v)])"
        """

    // MARK: Relation and force: a thing moved by what it stands to, another thing, a place or a force.

    /// A moon about a planet, a satellite about a logo: a circle about a fixed point or about a thing as it moves.
    static let orbit = """
        summary = "Circles a point or a thing, once every `period` seconds: a moon, a satellite, a fly about a lamp. Arcs."
        family = "relation"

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
        summary = "Goes where a thing was a moment ago: a tail, a shadow, a second voice, a duckling. Secondary action."
        family = "relation"

        [params]
        of = { kind = "thing" }
        lag = 0.2
        offset = [0, 0]

        [frame]
        at = "= ago($lag, at($of)) + $offset"
        """

    /// An eye, an arrow, a camera: a tilt that keeps pointing at something.
    static let lookAt = """
        summary = "Turns to face a point or a thing: an eye, an arrow, a camera, a sunflower."
        family = "relation"

        [params]
        target = { kind = "place" }
        offset = 0

        [frame]
        tilt = "= angle($target - place) + $offset"
        """

    // MARK: Life: a standing thing kept from reading as a still. Each stirs its thing from `from` until `until`, the
    // window `during` names, and holds it where its life left it outside that window.

    /// A sleeping animal, a cushion: it swells and eases on a slow breath, by its material's give.
    static let breathe = """
        summary = "Swells and eases on a slow breath, by its material's give: a sleeping animal, a cushion, anything soft at rest. Nothing to metal; stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        amount = 1
        period = 3.5
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        scale = "= pose * (1 + $amount * 0.5 * material('give') * sin(turn((t - $from) / $period)))"
        """

    /// A plant, a tall thing in a breeze: it turns a little each way about its pivot.
    static let sway = """
        summary = "Turns a little each way about its pivot, as in a breeze: a plant, a tall thing standing outdoors. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        angle = 4
        period = 3
        phase = 0
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        tilt = "= pose + $angle * sin(turn((t - $from) / $period) + $phase)"
        """

    /// A balloon, a drone: it rises and falls, tipping once each two bobs.
    static let hover = """
        summary = "Rises and falls in the air, tipping a little as it goes: a balloon, a drone, a thing held aloft. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        height = 10
        tip = 3
        period = 2
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        at = "= pose + [0, $height * sin(turn((t - $from) / $period))]"
        tilt = "= pose + $tip * sin(turn((t - $from) / (2 * $period)))"
        """

    /// A fan, a gear, a record: it turns steadily, `turns` times a second.
    static let spin = """
        summary = "Turns steadily, so many turns a second: a fan, a gear, a record. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        turns = 0.5
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        tilt = "= pose + 360 * $turns * (t - $from)"
        """

    /// A clock's hand, a dial: it steps once each `every` seconds, each step eased and, by its jaunt, passed a little.
    static let tick = """
        summary = "Steps round once each beat, each step eased in and out and, by its jaunt, passed a little and brought back: a clock's hand, a counter, a dial. Slow in and slow out, and exaggeration."
        family = "life"
        during = ["$from", "$until"]
        bingo = '''
        let u = (t - $from) / $every
        let f = clamp(fract(u) * $every / $move, 0, 1)
        # Where it is in the step: exactly none at its start, then eased and, by its jaunt, passed a little.
        let went = if f > 0 then mix(ease('in-out-cubic', f), ease('back', f), clamp(jaunt(), 0, 1)) else 0
        '''

        [params]
        step = 6
        every = 1
        move = 0.15
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        tilt = "= pose + $step * (floor(u) + went)"
        """

    /// A flame, a failing lamp: its opacity falls and recovers, quickly and never the same.
    static let flicker = """
        summary = "Dims and recovers quickly, never the same way twice: a flame, a candle, a failing lamp. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        amount = 0.4
        speed = 8
        seed = 0
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        opacity = "= pose * (1 - $amount * clamp((t - $from) * $speed, 0, 1) * (0.5 + 0.5 * noise((t - $from) * $speed, $seed)))"
        """

    /// A nervous thing, an insect, a jittery label: small, quick, never repeating.
    static let jitter = """
        summary = "Wanders a little about where it stands, quickly and never the same way twice: a nervous thing, an insect, a jittery label. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        amount = 12
        speed = 1.5
        seed = 0
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        at = "= pose + $amount * [noise(t * $speed, $seed), noise(t * $speed, $seed + 17)]"
        """

    /// A leaf on water, a cloud, a thing floating: large, slow, turning a little.
    static let drift = """
        summary = "Wanders slowly about where it stands, turning a little: a leaf on water, a cloud, a thing adrift. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        distance = 60
        turn = 8
        speed = 0.25
        seed = 0
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        at = "= pose + $distance * [noise(t * $speed, $seed + 3), noise(t * $speed, $seed + 29)]"
        tilt = "= pose + $turn * noise(t * $speed, $seed + 41)"
        """

    /// A buoy, a hovering icon, a breathing thing: up and down on a steady loop.
    static let bob = """
        summary = "Rises and falls on a steady loop: a buoy, a hovering icon, a thing at rest that should not look still. Stirs while it lives."
        family = "life"
        during = ["$from", "$until"]

        [params]
        height = 20
        period = 1
        phase = 0
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        at = "= pose + [0, $height * sin(turn(t / $period) + $phase)]"
        """

    /// Things a landing disturbs: each bobs once as the wave from it arrives, nearer ones first.
    static let ripple = """
        summary = "Bobs once as a wave from a thing passes it, the wave leaving when the thing lands: boats when a rock falls, a crowd when a star arrives. Secondary action."
        family = "relation"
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
        summary = "Rides a thing's outline, at a speed in px a second or in turns a second, facing along it if asked: a train on a track, a bead on a wire, a planet on its orbit. Arcs."
        family = "relation"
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
        summary = "Drops under gravity from a moment on: a dropped thing, a falling sign, an anvil. Timing."
        family = "relation"

        [params]
        from = { kind = "time", default = 0 }
        gravity = [0, 1500]

        [physics]
        from = "$from"
        gravity = "$gravity"
        """

    /// A ball: it falls, and bounces off the walls, the floor and the things it meets.
    static let bounce = """
        summary = "Drops under gravity and bounces off what it meets, as what it is made of: a ball, a dropped toy, a bouncing letter. A thing with no material bounces at 0.7 and grips at 0.1."
        family = "relation"

        [params]
        from = { kind = "time", default = 0 }
        gravity = [0, 1500]
        bounce = { kind = "number", default = 0.7, material = "bounce" }
        friction = { kind = "number", default = 0.1, material = "friction" }

        [physics]
        from = "$from"
        gravity = "$gravity"
        collide = { bounce = "$bounce", friction = "$friction" }
        """

    /// A weight on an elastic: pulled to a point or a thing, overshooting and settling.
    static let springTo = """
        summary = "Is pulled to a point or a thing by a spring, overshooting and settling: a weight on an elastic, a yo-yo, a thing snapping home. Follow through."
        family = "relation"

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
        summary = "Moves with its fellow copies, apart, aligned and together: birds, fish, a crowd, copies made by `each`."
        family = "relation"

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

    /// A coin flipped, a ball thrown up, a hat in the air: launched at a written speed, then gravity has it.
    static let toss = """
        summary = "Launched at a written speed from a moment on, then gravity has it: a coin flipped, a ball thrown up, a hat in the air. Arcs."
        family = "relation"

        [params]
        from = { kind = "time", default = 0 }
        velocity = [300, -900]
        gravity = [0, 1500]

        [physics]
        from = "$from"
        gravity = "$gravity"
        state = { launched = 0 }
        step = { velocity = "= if launched < 1 then $velocity else pose", launched = "= 1" }
        """

    /// A hanging sign, a lamp on a cord: let go at an angle from a pivot, it swings and dies away.
    static let swing = """
        summary = "Hangs from a pivot and, let go at an angle, swings and dies away, its period by its length unless given: a hanging sign, a lamp on a cord, a pendulum. Slow in and slow out, and arcs."
        family = "relation"
        bingo = '''
        # How far it stands turned from where it hangs, at a distance l from the pivot.
        fn swung(l) = if t < $from then $angle else $angle * exp(-(t - $from) / $decay) * cos(360 * (t - $from) / (if $period > 0 then $period else 2 * pi * sqrt(l / 1500)))
        '''

        [params]
        pivot = { kind = "place" }
        angle = 30
        period = 0
        decay = 3
        from = { kind = "time", default = 0 }

        [frame]
        at = "= $pivot + polar(dist(pose, $pivot), angle(pose - $pivot) + swung(dist(pose, $pivot)))"
        tilt = "= pose + swung(dist(place, $pivot))"
        """

    /// A leaf, a feather, a sheet of paper: eased into its fall by the air, rocking side to side as it comes down.
    static let float = """
        summary = "Comes down slowly, eased into its fall by the air and rocking side to side, the lighter the slower: a leaf, a feather, a sheet of paper. Timing, by its weight."
        family = "relation"
        during = ["$from", "$until"]
        bingo = '''
        let u = t - $from
        let fall = $speed * sqrt(material('weight') / 0.2)
        '''

        [params]
        speed = 120
        sway = 40
        rock = 18
        period = 1.6
        from = { kind = "time", default = 0 }
        until = { kind = "time", default = "never" }

        [frame]
        at = "= pose + [$sway * sin(turn(u / $period)), fall * (u - 0.4 * (1 - exp(-u / 0.4)))]"
        tilt = "= pose + $rock * cos(turn(u / $period))"
        """

    static let texts: [(name: String, text: String)] = [
        ("lean", lean), ("stretch", stretch), ("settle", settle), ("trail", trail), ("roll", roll), ("face", face),
        ("breathe", breathe), ("sway", sway), ("bob", bob), ("hover", hover), ("drift", drift), ("jitter", jitter),
        ("spin", spin), ("tick", tick), ("flicker", flicker),
        ("follow", follow), ("look-at", lookAt), ("orbit", orbit), ("ride", ride), ("ripple", ripple),
        ("fall", fall), ("bounce", bounce), ("toss", toss), ("swing", swing), ("spring-to", springTo), ("float", float), ("flock", flock),
    ]
}
