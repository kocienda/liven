import Foundation

/// The moves Liven carries, each a whole move file as a library's `moves/<name>.toml` would hold it, read by the same
/// reader (`Move(name:text:at:)`). They are text rather than Swift so that a move is data wherever it comes from.
enum BuiltInMoves {
    /// The four edges a `side` choice names, as a fraction of the frame to start or end beyond.
    static let sides = """
        [choices.side.left]
        dx = -1
        dy = 0
        [choices.side.right]
        dx = 1
        dy = 0
        [choices.side.top]
        dx = 0
        dy = -1
        [choices.side.bottom]
        dx = 0
        dy = 1
        """

    static let fadeIn = """
        role = "enter"
        summary = "Fades in where it stands: the quietest arrival, for text and supporting things."
        dur = 0.4
        ease = "out-quad"

        [acts]
        appear = { at = "$at", dur = "$dur", scale = 1, ease = "$ease" }
        """

    static let moveIn = """
        role = "enter"
        summary = "Slides in from beyond an edge and settles: a thing arriving from elsewhere."
        dur = 0.6
        ease = "out-cubic"

        [params]
        side = "left"

        \(sides)

        [acts]
        fly = { land = "$end", flight = "$dur", from = ["= $dx * $frame_w", "= $dy * $frame_h"], ease = "$ease" }
        """

    static let pop = """
        role = "enter"
        summary = "Grows from half its size past full and settles: a cheerful arrival for something worth noticing."
        dur = 0.45
        ease = "back"

        [params]
        from = 0.5

        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", ease = "$ease" }
        """

    static let scaleUp = """
        role = "enter"
        summary = "Grows smoothly from small to full: a calm reveal from the center of a thing."
        dur = 0.5
        ease = "out-quart"

        [params]
        from = 0.2

        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", ease = "$ease" }
        """

    static let drop = """
        role = "enter"
        summary = "Falls in from above and bounces to rest: playful, with weight."
        dur = 0.7
        ease = "bounce"

        [params]
        height = 400

        [acts]
        fly = { land = "$end", flight = "$dur", from = [0, "= -$height"], ease = "$ease" }
        """

    static let rise = """
        role = "enter"
        summary = "Drifts up a little as it fades in: a gentle entrance for captions and lists."
        dur = 0.6
        ease = "out-quart"

        [params]
        distance = 120

        [acts]
        fly = { land = "$end", flight = "$dur", from = [0, "$distance"], fade = "= $dur * 0.6", ease = "$ease" }
        """

    static let spinIn = """
        role = "enter"
        summary = "Turns into place as it grows: energetic, for a badge or an icon."
        dur = 0.6
        ease = "back"

        [params]
        turn = -180
        from = 0.3

        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", spin = "$turn", ease = "$ease" }
        """

    static let drawOn = """
        role = "enter"
        summary = "Draws its stroke on from start to end, as a pen would: for a line, an arrow or an outline."
        dur = 0.8
        ease = "in-out-cubic"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 0, to = 1, ease = "$ease" }
        """

    static let writeOn = """
        role = "enter"
        summary = "Writes its letters on one after another, each drawn as a pen would and filled as it is finished: for a text."
        dur = 1.2
        ease = "linear"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 0, to = 1, ease = "$ease" }
        """

    static let handwrite = """
        role = "enter"
        summary = "Writes its letters by hand, each stroke along the middle of the letter in the order a pen takes: for a text."
        dur = 1.6
        ease = "linear"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 0, to = 1, ease = "$ease", pen = "hand" }
        """

    static let fadeOut = """
        role = "leave"
        summary = "Fades away where it stands: the quietest exit."
        dur = 0.4
        ease = "in-quad"

        [acts]
        exit = { at = "$at", dur = "$dur", ease = "$ease" }
        """

    static let moveOut = """
        role = "leave"
        summary = "Accelerates off past an edge: leaving for somewhere else."
        dur = 0.5
        ease = "in-cubic"

        [params]
        side = "right"

        \(sides)

        [acts]
        exit = { at = "$at", dur = "$dur", by = ["= $dx * $frame_w", "= $dy * $frame_h"], fade = false, ease = "$ease" }
        """

    static let scaleDown = """
        role = "leave"
        summary = "Shrinks toward its center and fades: a tidy exit, the reverse of scale-up."
        dur = 0.4
        ease = "in-cubic"

        [params]
        to = 0.2

        [acts]
        exit = { at = "$at", dur = "$dur", scale = "$to", ease = "$ease" }
        """

    static let popOut = """
        role = "leave"
        summary = "Swells a little and vanishes: a burst, for something done or dismissed."
        dur = 0.35
        ease = "in-quad"

        [params]
        to = 1.25

        [acts]
        exit = { at = "$at", dur = "$dur", scale = "$to", ease = "$ease" }
        """

    static let fall = """
        role = "leave"
        summary = "Drops off the bottom with a slight turn: something let go of."
        dur = 0.7
        ease = "in-quad"

        [params]
        turn = 25

        [acts]
        exit = { at = "$at", dur = "$dur", by = [0, "$frame_h"], spin = "$turn", fade = false, ease = "$ease" }
        """

    static let drawOff = """
        role = "leave"
        summary = "Takes its stroke back from end to start: the reverse of draw-on."
        dur = 0.6
        ease = "in-out-cubic"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 1, to = 0, ease = "$ease" }
        """

    static let pulse = """
        role = "accent"
        summary = "Swells once and comes back: draws the eye without moving it."
        dur = 0.5
        ease = "linear"

        [params]
        amount = 1.12

        [acts]
        accent = { at = "$at", dur = "$dur", scale = "$amount" }
        """

    static let shake = """
        role = "accent"
        summary = "Shakes side to side and stills: no, wrong, or locked."
        dur = 0.5
        ease = "linear"

        [params]
        amount = 16
        count = 4

        [acts]
        accent = { at = "$at", dur = "$dur", by = ["$amount", 0], wave = "swing", count = "$count", decay = true }
        """

    static let wiggle = """
        role = "accent"
        summary = "Rocks about its center: playful attention, a nudge."
        dur = 0.6
        ease = "linear"

        [params]
        amount = 8
        count = 3

        [acts]
        accent = { at = "$at", dur = "$dur", tilt = "$amount", wave = "swing", count = "$count", decay = true }
        """

    static let bounce = """
        role = "accent"
        summary = "Hops in place and settles: excitement, or \\"over here\\"."
        dur = 0.8
        ease = "linear"

        [params]
        height = 40
        count = 2

        [acts]
        accent = { at = "$at", dur = "$dur", by = [0, "= -$height"], count = "$count", decay = true }
        """

    static let flash = """
        role = "accent"
        summary = "Dims away and back: a soft blink to call attention."
        dur = 0.6
        ease = "linear"

        [params]
        count = 2

        [acts]
        accent = { at = "$at", dur = "$dur", fade = 1, count = "$count" }
        """

    /// Every built-in by name, enter moves first, then leave, then accent.
    static let texts: [(name: String, text: String)] = [
        ("fade-in", fadeIn), ("move-in", moveIn), ("pop", pop), ("scale-up", scaleUp), ("drop", drop), ("rise", rise), ("spin-in", spinIn), ("draw-on", drawOn), ("write-on", writeOn), ("handwrite", handwrite),
        ("fade-out", fadeOut), ("move-out", moveOut), ("scale-down", scaleDown), ("pop-out", popOut), ("fall", fall), ("draw-off", drawOff),
        ("pulse", pulse), ("shake", shake), ("wiggle", wiggle), ("bounce", bounce), ("flash", flash),
    ]
}
