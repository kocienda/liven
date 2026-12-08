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

    /// How a soft thing ends a move in place: an accent from `at` that wobbles it wider and taller about true, its
    /// area kept, by `share` of its size times its jaunt and its material's give, crossing true about four times
    /// its material's ring before it stills. Nothing at `jaunt` 0, and nothing to a thing with no give.
    static func settle(at: String, share: Double) -> String {
        "{ at = \"\(at)\", dur = \"= 0.3 + 0.5 * material('ring')\", scale = [\"= 1 + \(share) * jaunt() * material('give')\", \"= 1 / (1 + \(share) * jaunt() * material('give'))\"], wave = \"swing\", count = \"= max(1, round(2 * material('ring')))\", decay = true }"
    }

    static let fadeIn = """
        role = "enter"
        summary = "Fades in where it stands: the quietest arrival, for text, captions and supporting things."
        way = "in-place"
        laws = ["slow-in-and-slow-out"]
        dur = 0.4
        ease = "out-quad"

        [acts]
        appear = { at = "$at", dur = "$dur", scale = 1, ease = "$ease" }
        """

    /// How long a trip across the frame toward a `side` takes a thing, by the law of timing: `dur` at `jaunt` 0.
    static let crossing = "trip_time($dur, abs($dx) * $frame_w + abs($dy) * $frame_h)"

    /// How high a thing that moves itself rises at the middle of a trip of `distance` px, by the law of arcs.
    static func arc(_ distance: String, share: Double = 0.15) -> String { "= \(share) * jaunt() * (\(distance))" }

    /// The trip across the frame toward a `side`, px.
    static let across = "abs($dx) * $frame_w + abs($dy) * $frame_h"

    /// The curve a hop lands on: eased away from where it stood and, by its jaunt, still coming down as it lands, at
    /// half its trip's mean speed at `jaunt` 1, so it is struck softly there. At `jaunt` 0 it eases to rest.
    static let landing = "[0.3, 0, 0.7, \"= 1 - 0.15 * jaunt()\"]"

    /// How a soft thing gathers before it leaves the ground: an accent from `at` over `dur` that makes it wider and
    /// shorter and lets it go, its area kept, by its jaunt and its material's give. Nothing at `jaunt` 0, and
    /// nothing to a thing with no give.
    static func crouch(at: String, dur: String) -> String {
        "{ at = \"\(at)\", dur = \"\(dur)\", scale = [\"= 1 + 1.2 * jaunt() * material('give')\", \"= 1 / (1 + 1.2 * jaunt() * material('give'))\"], ease = \"in-out-quad\" }"
    }

    /// The curve a thrown thing lands on: at speed from its first frame, since something else threw it, and by its
    /// jaunt still at speed as it lands, at its trip's mean speed at `jaunt` 1, so it is struck hard there. At
    /// `jaunt` 0 it eases to rest.
    static let thrown = "[0.3, 0.3, 0.7, \"= 1 - 0.3 * jaunt()\"]"

    /// The curve a thing thrown or pushed off leaves on: at speed all the way, and by its jaunt from its first
    /// frame, with no wind. At `jaunt` 0 it gathers speed from rest.
    static let thrownOff = "[0.3, \"= 0.3 * jaunt()\", 0.7, 0.7]"

    /// The curve a pushed thing rolls on: by its jaunt at speed from its first frame, slowing to a stop as the
    /// ground takes its speed. At `jaunt` 0 it eases out of rest as well.
    static let pushed = "[0.3, \"= 0.3 * jaunt()\", 0.5, 1]"

    /// How a thrown thing ends a trip of `distance` px: an accent from `at` that hops it where it landed, lower
    /// each time, as high and as often as its material gives speed back. Nothing at `jaunt` 0, and nothing to a
    /// thing that does not bounce.
    static func bounces(at: String, distance: String) -> String {
        "{ at = \"\(at)\", dur = \"= 0.25 + 0.5 * material('bounce')\", by = [0, \"= -material('bounce') * material('bounce') * 0.15 * jaunt() * (\(distance))\"], count = \"= max(1, round(3 * material('bounce')))\", decay = true }"
    }

    static let tossIn = """
        role = "enter"
        summary = "Tossed in from beyond an edge, turning on an arc, and lands hard and bounces by what it is made of: a ball, a coin, a document onto a table."
        way = "thrown-or-dropped"
        laws = ["squash-and-stretch", "follow-through", "arcs", "timing"]
        dur = 0.6
        ease = \(thrown)
        carriage = [{ use = "stretch", amount = 0.5 }, "settle"]

        [params]
        side = "left"
        turn = 180

        \(sides)

        # Something else threw it, so it has no wind: it is at speed as it comes and as it lands, clockwise going
        # right.
        [acts]
        fly = { land = "= $at + \(crossing)", flight = "= \(crossing)", from = ["= $dx * $frame_w", "= $dy * $frame_h"], spin = "= ($dx + $dy) * $turn", arc = "\(arc(across))", ease = "$ease" }
        accent = \(bounces(at: "= $at + \(crossing)", distance: across))
        """

    static let rollIn = """
        role = "enter"
        summary = "Rolls in from beyond an edge, turning as far as it travels, and slows to a stop: a wheel, a ball, a coin on its edge."
        way = "thrown-or-dropped"
        laws = ["follow-through", "slow-in-and-slow-out", "arcs", "timing"]
        dur = 0.7
        ease = \(pushed)
        carriage = ["roll", "settle"]

        [params]
        side = "left"

        \(sides)

        # On the ground all the way, so it has no arc and nothing to strike.
        [acts]
        fly = { land = "= $at + \(crossing)", flight = "= \(crossing)", from = ["= $dx * $frame_w", "= $dy * $frame_h"], ease = "$ease" }
        """

    static let hopIn = """
        role = "enter"
        summary = "Hops in from beyond an edge on an arc and lands on its feet, giving as it lands: a creature, a character, a thing with a will of its own."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "overlapping-action", "arcs", "timing"]
        dur = 0.6
        ease = \(landing)
        carriage = [{ use = "stretch", amount = 0.5 }, "settle", "trail"]

        [params]
        side = "left"

        \(sides)

        # It starts when it is asked, takes the time the trip takes it and is still coming down as it lands.
        [acts]
        fly = { land = "= $at + \(crossing)", flight = "= \(crossing)", from = ["= $dx * $frame_w", "= $dy * $frame_h"], arc = "\(arc(across))", ease = "$ease" }
        """

    static let dartIn = """
        role = "enter"
        summary = "Darts in from beyond an edge, passes its mark and comes back to it: a quick thing, a bird, a fish, a pointer with somewhere to be."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "overlapping-action", "arcs", "timing"]
        dur = 0.35
        ease = "back"
        carriage = ["stretch", "settle", "trail"]

        [params]
        side = "left"

        \(sides)

        # Its wind would be beyond the edge, where nothing sees it, so it has none.
        [acts]
        fly = { land = "= $at + \(crossing)", flight = "= \(crossing)", from = ["= $dx * $frame_w", "= $dy * $frame_h"], arc = "\(arc(across, share: 0.05))", ease = "$ease" }
        """

    static let slideIn = """
        role = "enter"
        summary = "Slides in from beyond an edge and stops true, as a thing on a track does: a panel, a card, a drawer."
        way = "on-a-track"
        laws = ["anticipation", "slow-in-and-slow-out", "timing"]
        dur = 0.6
        ease = { anticipate = "= 0.02 * jaunt()" }

        [params]
        side = "left"

        \(sides)

        # It starts when it is asked and takes the time the trip takes it.
        [acts]
        fly = { land = "= $at + \(crossing)", flight = "= \(crossing)", from = ["= $dx * $frame_w", "= $dy * $frame_h"], ease = "$ease" }
        """

    static let swingIn = """
        role = "enter"
        summary = "Swings into place about a hinge at one of its corners or edges, and stops true: a sign, a door, a flap."
        way = "on-a-track"
        laws = ["anticipation", "slow-in-and-slow-out", "arcs"]
        dur = 0.6
        ease = { anticipate = "= 0.04 * jaunt()" }

        [params]
        hinge = "top-left"
        turn = -90

        [acts]
        appear = { at = "$at", dur = "$dur", scale = 1, spin = "$turn", hinge = "$hinge", ease = "$ease" }
        """

    static let pop = """
        role = "enter"
        summary = "Grows from half its size past full and settles: a cheerful arrival for something worth noticing, a badge, a number, an icon."
        way = "in-place"
        laws = ["follow-through", "anticipation"]
        dur = 0.45
        ease = { anticipate-back = "= 0.08 * jaunt()" }

        [params]
        from = 0.5

        # It gathers itself smaller before it grows, and a soft thing wobbles as it lands. An appear is full size
        # 1.2 of its time after it starts.
        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", ease = "$ease" }
        accent = \(settle(at: "= $at + 1.2 * $dur", share: 0.6))
        """

    static let grow = """
        role = "enter"
        summary = "Grows smoothly from small to full, about its center: a calm reveal for a picture, a chart, a panel."
        way = "in-place"
        laws = ["follow-through", "anticipation", "slow-in-and-slow-out"]
        dur = 0.5
        ease = { anticipate = "= 0.08 * jaunt()", then = "out-quart" }

        [params]
        from = 0.2

        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", ease = "$ease" }
        accent = \(settle(at: "= $at + 1.2 * $dur", share: 0.4))
        """

    static let drop = """
        role = "enter"
        summary = "Falls in from above and bounces to rest, playful and with weight: a ball, a block, a title that lands."
        way = "thrown-or-dropped"
        laws = ["squash-and-stretch", "follow-through", "timing"]
        dur = 0.7
        ease = "bounce"
        carriage = [{ use = "stretch", amount = 0.5 }]

        [params]
        height = 400

        # It takes the time its fall takes it, is struck at each landing, and a soft thing wobbles as it stills.
        [acts]
        fly = { land = "= $at + trip_time($dur, $height)", flight = "= trip_time($dur, $height)", from = [0, "= -$height"], ease = "$ease" }
        accent = \(settle(at: "= $at + trip_time($dur, $height)", share: 0.4))
        """

    static let rise = """
        role = "enter"
        summary = "Drifts up a little as it fades in: a gentle entrance for captions, labels and the rows of a list."
        way = "own-power"
        laws = ["follow-through", "anticipation", "slow-in-and-slow-out", "timing"]
        dur = 0.6
        ease = { anticipate = "= 0.08 * jaunt()", then = "out-quart" }

        [params]
        distance = 120

        # It sinks a little before it rises, takes the time its short trip takes it, and a soft thing wobbles as
        # it stops. Straight up, so it has no arc.
        [acts]
        fly = { land = "= $at + trip_time($dur, $distance)", flight = "= trip_time($dur, $distance)", from = [0, "$distance"], fade = "= trip_time($dur, $distance) * 0.6", ease = "$ease" }
        accent = \(settle(at: "= $at + trip_time($dur, $distance)", share: 0.3))
        """

    static let spinIn = """
        role = "enter"
        summary = "Turns into place as it grows: energetic, for a badge or an icon."
        way = "in-place"
        laws = []
        dur = 0.6
        ease = "back"

        [params]
        turn = -180
        from = 0.3

        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", spin = "$turn", ease = "$ease" }
        """

    static let build = """
        role = "enter"
        summary = "Puts a sprite together part by part from its root outward, each part growing from its joint a beat after the one it is in: a figure, a plant, a machine assembling. A thing with no parts grows in whole."
        way = "built-or-drawn"
        laws = ["follow-through", "overlapping-action", "slow-in-and-slow-out"]
        dur = 0.35

        [params]
        from = 0.6
        beat = 0.12

        # Built, so it has no wind, no arc and no strike: each part lands as what it is made of, a soft one past its
        # size and back.
        [acts]
        appear = { at = "$at", dur = "$dur", scale = "$from", parts = "$beat", ease = "$ease" }
        """

    static let drawOn = """
        role = "enter"
        summary = "Draws its stroke on from start to end, as a pen would: for a line, an arrow or an outline."
        way = "built-or-drawn"
        laws = ["slow-in-and-slow-out"]
        dur = 0.8
        ease = "in-out-cubic"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 0, to = 1, ease = "$ease" }
        """

    static let writeOn = """
        role = "enter"
        summary = "Writes its letters on one after another, each drawn as a pen would and filled as it is finished: for a text."
        way = "built-or-drawn"
        laws = []
        dur = 1.2
        ease = "linear"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 0, to = 1, ease = "$ease" }
        """

    static let handwrite = """
        role = "enter"
        summary = "Writes its letters by hand, each stroke along the middle of the letter in the order a pen takes: for a text."
        way = "built-or-drawn"
        laws = []
        dur = 1.6
        ease = "linear"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 0, to = 1, ease = "$ease", pen = "hand" }
        """

    static let fadeOut = """
        role = "leave"
        summary = "Fades away where it stands: the quietest exit, for text, captions and supporting things."
        way = "in-place"
        laws = ["slow-in-and-slow-out"]
        dur = 0.4
        ease = "in-quad"

        [acts]
        exit = { at = "$at", dur = "$dur", ease = "$ease" }
        """

    static let slideOut = """
        role = "leave"
        summary = "Backs up a little and accelerates off past an edge, as a thing on a track does: a panel, a card, a drawer leaving for somewhere else."
        way = "on-a-track"
        laws = ["anticipation", "slow-in-and-slow-out", "timing"]
        dur = 0.5
        ease = { anticipate = "= 0.02 * jaunt()", then = "in-cubic" }

        [params]
        side = "right"

        \(sides)

        [acts]
        exit = { at = "$at", dur = "= \(crossing)", by = ["= $dx * $frame_w", "= $dy * $frame_h"], fade = false, ease = "$ease" }
        """

    static let swingOut = """
        role = "leave"
        summary = "Swings away about a hinge at one of its corners or edges and is gone: a sign, a door, a flap, the reverse of swing-in."
        way = "on-a-track"
        laws = ["anticipation", "slow-in-and-slow-out", "arcs"]
        dur = 0.5
        ease = { anticipate = "= 0.04 * jaunt()", then = "in-cubic" }

        [params]
        hinge = "top-left"
        turn = 90

        [acts]
        exit = { at = "$at", dur = "$dur", spin = "$turn", hinge = "$hinge", ease = "$ease" }
        """

    static let hopOut = """
        role = "leave"
        summary = "Gathers itself, hops off on an arc and is gone past an edge: a creature leaving under its own power."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "anticipation", "overlapping-action", "arcs", "timing"]
        dur = 0.5
        ease = { anticipate = "= 0.04 * jaunt()", then = [0.3, 0, 0.75, 0.75] }
        carriage = [{ use = "stretch", amount = 0.5 }, "trail"]

        [params]
        side = "right"

        \(sides)

        # Its wind is half the law's, since it digs in as it backs up and a soft thing crouches besides.
        [acts]
        exit = { at = "$at", dur = "= \(crossing)", by = ["= $dx * $frame_w", "= $dy * $frame_h"], arc = "\(arc(across))", fade = false, ease = "$ease" }
        accent = \(crouch(at: "$at", dur: "= 0.3 * \(crossing)"))
        """

    static let dartOut = """
        role = "leave"
        summary = "Winds back far and is gone past an edge in a moment: a quick thing leaving, a bird off a wire, a pointer called away."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "anticipation", "overlapping-action", "arcs", "timing"]
        dur = 0.35
        ease = { anticipate = "= 0.12 * jaunt()", then = "in-cubic" }
        carriage = ["stretch", "trail"]

        [params]
        side = "right"

        \(sides)

        [acts]
        exit = { at = "$at", dur = "= \(crossing)", by = ["= $dx * $frame_w", "= $dy * $frame_h"], arc = "\(arc(across, share: 0.05))", fade = false, ease = "$ease" }
        """

    static let sink = """
        role = "leave"
        summary = "Lifts a little, then drifts down as it fades: a gentle exit for captions, labels and the rows of a list, the reverse of rise."
        way = "own-power"
        laws = ["anticipation", "slow-in-and-slow-out", "timing"]
        dur = 0.5
        ease = { anticipate = "= 0.08 * jaunt()", then = "in-quart" }

        [params]
        distance = 120

        [acts]
        exit = { at = "$at", dur = "= trip_time($dur, $distance)", by = [0, "$distance"], ease = "$ease" }
        """

    static let tossOut = """
        role = "leave"
        summary = "Thrown off past an edge, turning on an arc, at speed from its first frame: a thing discarded, flicked away, passed to someone out of sight."
        way = "thrown-or-dropped"
        laws = ["squash-and-stretch", "arcs", "timing"]
        dur = 0.5
        ease = \(thrownOff)
        carriage = [{ use = "stretch", amount = 0.5 }]

        [params]
        side = "right"
        turn = 180

        \(sides)

        [acts]
        exit = { at = "$at", dur = "= \(crossing)", by = ["= $dx * $frame_w", "= $dy * $frame_h"], spin = "= ($dx + $dy) * $turn", arc = "\(arc(across))", fade = false, ease = "$ease" }
        """

    static let rollOut = """
        role = "leave"
        summary = "Rolls off past an edge, turning as far as it travels: a wheel, a ball, a thing given a push."
        way = "thrown-or-dropped"
        laws = ["arcs", "timing"]
        dur = 0.6
        ease = \(thrownOff)
        carriage = ["roll"]

        [params]
        side = "right"

        \(sides)

        [acts]
        exit = { at = "$at", dur = "= \(crossing)", by = ["= $dx * $frame_w", "= $dy * $frame_h"], fade = false, ease = "$ease" }
        """

    static let toss = """
        role = "travel"
        summary = "Tossed to another place, turning once on an arc, and lands hard and bounces by what it is made of: a ball to a hand, a card onto a pile, a coin."
        way = "thrown-or-dropped"
        laws = ["squash-and-stretch", "follow-through", "arcs", "timing"]
        dur = 0.5
        ease = \(thrown)
        carriage = [{ use = "stretch", amount = 0.5 }, "settle"]

        [params]
        turns = 1

        # Whole turns, so it lands as it stood, clockwise going right. Longer and higher for a farther place.
        [acts]
        move = { at = "$at", dur = "= trip_time($dur, $distance)", to = "$to", arc = "\(arc("$distance"))", spin = "= 360 * round($turns) * sign(x($to) - x($start) + 0.5)", ease = "$ease" }
        accent = \(bounces(at: "= $at + trip_time($dur, $distance)", distance: "$distance"))
        """

    static let roll = """
        role = "travel"
        summary = "Rolls to another place, turning as far as it travels, and slows to a stop: a wheel, a ball, a thing given a push."
        way = "thrown-or-dropped"
        laws = ["follow-through", "slow-in-and-slow-out", "arcs", "timing"]
        dur = 0.7
        ease = \(pushed)
        carriage = ["roll", "settle"]

        [acts]
        move = { at = "$at", dur = "= trip_time($dur, $distance)", to = "$to", ease = "$ease" }
        """

    static let hop = """
        role = "travel"
        summary = "Gathers itself, hops to another place on an arc and lands on its feet, giving as it lands: a creature, a character, a piece moved by its own will."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "anticipation", "overlapping-action", "arcs", "timing"]
        dur = 0.5
        ease = { anticipate = "= 0.04 * jaunt()", then = \(landing) }
        carriage = [{ use = "stretch", amount = 0.5 }, "settle", "trail"]

        # Longer for a farther place and a heavier thing, and higher for a farther place.
        [acts]
        move = { at = "$at", dur = "= trip_time($dur, $distance)", to = "$to", arc = "\(arc("$distance"))", ease = "$ease" }
        accent = \(crouch(at: "$at", dur: "= 0.3 * trip_time($dur, $distance)"))
        """

    static let dart = """
        role = "travel"
        summary = "Winds back far, goes fast on a low arc, passes its mark and comes back to it: a quick thing with somewhere to be, a bird, a fish, a pointer."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "anticipation", "overlapping-action", "arcs", "timing"]
        dur = 0.35
        ease = { anticipate-back = "= 0.12 * jaunt()" }
        carriage = ["stretch", "settle", "trail"]

        [acts]
        move = { at = "$at", dur = "= trip_time($dur, $distance)", to = "$to", arc = "\(arc("$distance", share: 0.05))", ease = "$ease" }
        """

    static let stepAside = """
        role = "travel"
        summary = "A short step to a place nearby, lifted a little, that eases to a stop: making room for another, getting out of the way."
        way = "own-power"
        laws = ["follow-through", "anticipation", "overlapping-action", "slow-in-and-slow-out", "arcs", "timing"]
        dur = 0.4
        ease = { anticipate = "= 0.06 * jaunt()", then = "in-out-cubic" }
        carriage = ["settle", "trail"]

        [acts]
        move = { at = "$at", dur = "= trip_time($dur, $distance)", to = "$to", arc = "\(arc("$distance", share: 0.08))", ease = "$ease" }
        """

    static let glide = """
        role = "travel"
        summary = "A straight eased trip to another place that stops true, as a thing on a track does: a slider, a cursor, a card to its slot."
        way = "on-a-track"
        laws = ["anticipation", "slow-in-and-slow-out", "timing"]
        dur = 0.6
        ease = { anticipate = "= 0.03 * jaunt()", then = "in-out-cubic" }

        # It takes the time the trip takes it: longer for a farther place and a heavier thing.
        [acts]
        move = { at = "$at", dur = "= trip_time($dur, $distance)", to = "$to", ease = "$ease" }
        """

    static let shrink = """
        role = "leave"
        summary = "Shrinks toward its center and fades: a tidy exit for a picture, a chart, a panel, the reverse of grow."
        way = "in-place"
        laws = ["anticipation", "slow-in-and-slow-out"]
        dur = 0.4
        ease = { anticipate = "= 0.08 * jaunt()", then = "in-cubic" }

        [params]
        to = 0.2

        [acts]
        exit = { at = "$at", dur = "$dur", scale = "$to", ease = "$ease" }
        """

    static let burst = """
        role = "leave"
        summary = "Swells a little and vanishes: a burst, for something done or dismissed, a bubble, a badge, a notice."
        way = "in-place"
        laws = ["anticipation", "slow-in-and-slow-out"]
        dur = 0.35
        ease = { anticipate = "= 0.08 * jaunt()", then = "in-quad" }

        [params]
        to = 1.25

        [acts]
        exit = { at = "$at", dur = "$dur", scale = "$to", ease = "$ease" }
        """

    static let fall = """
        role = "leave"
        summary = "Drops off the bottom with a slight turn, gathering speed as it falls: something let go of, a card, a leaf, a thing dismissed."
        way = "thrown-or-dropped"
        laws = ["squash-and-stretch", "follow-through", "overlapping-action", "timing"]
        dur = 0.7
        ease = "in-quad"
        carriage = ["stretch", "trail"]

        [params]
        turn = 25

        # Let go of, so it has no wind: it gathers speed as a falling thing does and takes the time the fall takes it.
        [acts]
        exit = { at = "$at", dur = "= trip_time($dur, $frame_h)", by = [0, "$frame_h"], spin = "$turn", fade = false, ease = "$ease" }
        """

    static let takeApart = """
        role = "leave"
        summary = "Takes a sprite apart from its tips back to its root, each part shrinking into its joint a beat before the one it is in: the reverse of build. A thing with no parts shrinks away whole."
        way = "built-or-drawn"
        laws = ["overlapping-action", "slow-in-and-slow-out"]
        dur = 0.3

        [params]
        to = 0.6
        beat = 0.12

        [acts]
        exit = { at = "$at", dur = "$dur", scale = "$to", parts = "$beat", ease = "$ease" }
        """

    static let drawOff = """
        role = "leave"
        summary = "Takes its stroke back from end to start: for a line, an arrow or an outline, the reverse of draw-on."
        way = "built-or-drawn"
        laws = ["slow-in-and-slow-out"]
        dur = 0.6
        ease = "in-out-cubic"

        [acts]
        draw = { at = "$at", dur = "$dur", from = 1, to = 0, ease = "$ease" }
        """

    static let pulse = """
        role = "accent"
        summary = "Swells once and comes back: draws the eye to a thing without moving it, a button, a number, a mark on a chart."
        way = "in-place"
        laws = ["follow-through", "anticipation"]
        dur = 0.5
        ease = { anticipate = "= 0.08 * jaunt()", then = "linear" }

        [params]
        amount = 1.12

        # Its wind takes the swell the other way first: it dips, then swells.
        [acts]
        accent = [
          { at = "$at", dur = "$dur", scale = "$amount", ease = "$ease" },
          \(settle(at: "$end", share: 0.4)),
        ]
        """

    static let press = """
        role = "accent"
        summary = "Dips quickly and eases back, as a button pressed: a control, a key, a card that is chosen."
        way = "in-place"
        laws = ["follow-through", "anticipation", "slow-in-and-slow-out"]
        dur = 0.35
        ease = { anticipate = "= 0.08 * jaunt()", then = "out-cubic" }

        [params]
        amount = 0.92

        [acts]
        accent = [
          { at = "$at", dur = "$dur", scale = "$amount", ease = "$ease" },
          \(settle(at: "$end", share: 0.4)),
        ]
        """

    static let jiggle = """
        role = "accent"
        summary = "Wobbles wider and taller about true and stills, as a thing rings after a touch, more and longer the softer it is: a jelly, a cushion, a cheek."
        way = "in-place"
        laws = ["squash-and-stretch", "follow-through"]
        dur = 0.6
        ease = "linear"

        [params]
        amount = 0.04
        count = 3

        # Its area is kept, and it starts at speed, as a thing that was touched does.
        [acts]
        accent = { at = "$at", dur = "= $dur * (1 + 0.5 * material('ring'))", scale = ["= 1 + $amount * (1 + 8 * jaunt() * material('give'))", "= 1 / (1 + $amount * (1 + 8 * jaunt() * material('give')))"], wave = "swing", count = "= max(1, round($count * (0.5 + material('ring'))))", decay = true }
        """

    static let shake = """
        role = "accent"
        summary = "Shakes side to side and stills, stopping true: no, wrong, or locked, for a field, a lock, a control."
        way = "on-a-track"
        laws = []
        dur = 0.5
        ease = "linear"

        [params]
        amount = 16
        count = 4

        [acts]
        accent = { at = "$at", dur = "$dur", by = ["$amount", 0], wave = "swing", count = "$count", decay = true }
        """

    static let nudge = """
        role = "accent"
        summary = "A short shove to one side and back, quick out and slow home: making room, a tap from a neighbor, a control that will not go further."
        way = "on-a-track"
        laws = ["anticipation", "slow-in-and-slow-out"]
        dur = 0.5
        ease = { anticipate = "= 0.04 * jaunt()", then = "out-cubic" }

        [params]
        amount = 24
        toward = "right"

        \(sides.replacingOccurrences(of: "choices.side.", with: "choices.toward."))

        [acts]
        accent = { at = "$at", dur = "$dur", by = ["= $dx * $amount", "= $dy * $amount"], ease = "$ease" }
        """

    static let wiggle = """
        role = "accent"
        summary = "Rocks about its center and stills: playful attention, for a character, an icon, a thing pleased with itself."
        way = "own-power"
        laws = ["follow-through"]
        dur = 0.6
        ease = "linear"

        [params]
        amount = 8
        count = 3

        # Its rocking is the whole of it; a soft thing wobbles as it stills.
        [acts]
        accent = [
          { at = "$at", dur = "$dur", tilt = "$amount", wave = "swing", count = "$count", decay = true },
          \(settle(at: "$end", share: 0.3)),
        ]
        """

    static let jump = """
        role = "accent"
        summary = "Hops in place and settles: excitement, or \\"over here\\", for a character or an icon that wants to be seen."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "anticipation"]
        dur = 0.8
        ease = { anticipate = "= 0.08 * jaunt()", then = "linear" }

        [params]
        height = 40
        count = 2

        # Its wind takes the hop the other way first: it dips, and a soft thing crouches, then wobbles as it lands.
        [acts]
        accent = [
          { at = "$at", dur = "$dur", by = [0, "= -$height"], count = "$count", decay = true, ease = "$ease" },
          \(crouch(at: "$at", dur: "= 0.3 * $dur")),
          \(settle(at: "$end", share: 0.5)),
        ]
        """

    static let nod = """
        role = "accent"
        summary = "Dips with a small tip forward and comes back, quick down and slow up: yes, agreed, a greeting, a thing acknowledging another."
        way = "own-power"
        laws = ["follow-through", "anticipation", "slow-in-and-slow-out"]
        dur = 0.5
        ease = { anticipate = "= 0.08 * jaunt()", then = "out-cubic" }

        [params]
        amount = 14
        tip = 5

        # Its wind lifts it before it dips.
        [acts]
        accent = [
          { at = "$at", dur = "$dur", by = [0, "$amount"], tilt = "$tip", ease = "$ease" },
          \(settle(at: "$end", share: 0.3)),
        ]
        """

    static let lean = """
        role = "accent"
        summary = "Tips toward one side, holds there and comes back: interest, a look at a neighbor, listening."
        way = "own-power"
        laws = ["follow-through", "anticipation", "slow-in-and-slow-out"]
        dur = 1.2
        ease = { anticipate = "= 0.08 * jaunt()", then = [0.1, 0.5, 0.9, 0.5] }

        [params]
        amount = 8
        shift = 6
        toward = "right"

        [choices.toward.left]
        dx = -1
        [choices.toward.right]
        dx = 1

        # Its curve is quick at both ends and slow in the middle, which is the hold; its wind tips it away first.
        [acts]
        accent = [
          { at = "$at", dur = "$dur", tilt = "= $dx * $amount", by = ["= $dx * $shift", 0], ease = "$ease" },
          \(settle(at: "$end", share: 0.3)),
        ]
        """

    static let take = """
        role = "accent"
        summary = "Recoils, then stretches up tall and eases back: surprise, a double take, a thing that has just noticed."
        way = "own-power"
        laws = ["squash-and-stretch", "follow-through", "anticipation", "slow-in-and-slow-out"]
        dur = 0.7
        ease = { anticipate = "= 0.15 + 0.05 * jaunt()", then = "out-cubic" }

        [params]
        height = 18
        amount = 1.5

        # The recoil is its wind, and is there at no jaunt: it ducks, snaps up and comes down slowly. A soft thing
        # flattens as it ducks and lengthens as it rises, its area kept.
        [acts]
        accent = [
          { at = "$at", dur = "$dur", by = [0, "= -$height"], ease = "$ease" },
          { at = "$at", dur = "$dur", scale = ["= 1 / (1 + $amount * jaunt() * material('give'))", "= 1 + $amount * jaunt() * material('give')"], ease = "$ease" },
          \(settle(at: "$end", share: 0.4)),
        ]
        """

    static let flash = """
        role = "accent"
        summary = "Dims away and back: a soft blink to call attention, for a lamp, a cursor, a label."
        way = "in-place"
        laws = []
        dur = 0.6
        ease = "linear"

        [params]
        count = 2

        [acts]
        accent = { at = "$at", dur = "$dur", fade = 1, count = "$count" }
        """

    /// Every built-in by name, enter moves first, then leave, then travel, then accent. `spin-in` is among them and loads, and
    /// is offered nowhere (`MotionCatalog.withheld`).
    static let texts: [(name: String, text: String)] = [
        ("fade-in", fadeIn), ("slide-in", slideIn), ("swing-in", swingIn), ("pop", pop), ("grow", grow), ("hop-in", hopIn), ("dart-in", dartIn), ("drop", drop), ("toss-in", tossIn), ("roll-in", rollIn), ("rise", rise), ("spin-in", spinIn), ("build", build), ("draw-on", drawOn), ("write-on", writeOn), ("handwrite", handwrite),
        ("fade-out", fadeOut), ("slide-out", slideOut), ("swing-out", swingOut), ("shrink", shrink), ("burst", burst), ("hop-out", hopOut), ("dart-out", dartOut), ("sink", sink), ("fall", fall), ("toss-out", tossOut), ("roll-out", rollOut), ("take-apart", takeApart), ("draw-off", drawOff),
        ("glide", glide), ("hop", hop), ("dart", dart), ("step-aside", stepAside), ("toss", toss), ("roll", roll),
        ("pulse", pulse), ("shake", shake), ("nudge", nudge), ("wiggle", wiggle), ("jump", jump), ("nod", nod), ("lean", lean), ("take", take), ("flash", flash), ("press", press), ("jiggle", jiggle),
    ]
}
