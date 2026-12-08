<!-- tug-brief: c27e3885 -->
# Jaunt 2: a strike from an act, stretch by speed, overlap along the rig

**Purpose:** Squash exists only in physics, and almost no movie uses physics. A thing flown in by an act lands with no record that it struck anything, lengthens by no speed, and its parts start and stop as one. This arc gives an acted thing a strike, any moving thing a stretch, and a rig an order for its parts to follow one another in.

---

## Purpose {#purpose}

This is the second of five arcs of `briefs/liven-jaunt-brief.md`, which holds the laws this arc serves: squash and stretch, follow through, and overlapping action. The user, on whether acted things squash: "yes!" It lands the other three of the six mechanisms: a strike from an act's landing, stretch by speed, and overlap ordered by the rig. It builds on `jaunt` from arc 1.

---

## Evidence {#evidence}

The direction brief's [F06] and [F07] are this arc's ground. Its own:

**[F01] `impact` and `squash` answer for a simulated body alone.** They are in `Bingo.bodyReaders` and `strikeReaders` (`Sources/LivenKit/Bingo.swift`, about line 1096), read from what "the bake keeps, for every simulated body". `vel` is a body reader too. **(verified)**

**[F02] A gentle landing has no speed to strike with.** `fly` lands on `out-cubic` by default, whose speed at its end is 0. A curve that ends at speed is another matter: `linear`, the `in-` powers, and `bounce`, which meets its mark several times at speed. So an act's strikes are exactly the moments its curve's speed breaks. **(reasoned from the curves' functions; no curve was measured)**

**[F03] A thing's speed can be read from its poses.** `Scene.wobble` already reads "how fast its thing moves ... from its pose at earlier moments only". **(from `CLAUDE.md`; the function was not read)**

**[F04] A go moves things in name and file order with one `stagger`, and each thing by one `ease`.** A face alone has an `order`. A member in depth's parts are kept in parent order; a flat rig's parts are groups each standing at its `joint`. **(the go verified in `docs/liven.md`; how a flat part names its parent was not read)**

**[F05] A material's `ring` already shapes how `squash` ends,** "crossing true about `ring` times four times". **(verified)**

---

## Decisions {#decisions}

### A strike from an act

**[B01] An act strikes where its speed breaks.** Wherever an act's curve changes speed at once, at its end or inside it, the thing has been struck by that change of speed, in px a second, along the line it was traveling. It is worked out when the movie is read from the act's curve, distance and time; nothing is sampled. A `fly` on `out-cubic` strikes nothing. A drop on an `in-` curve strikes once, hard, when it lands. A `bounce` curve strikes at each of its landings, each softer.

**[B02] `impact` and `squash` answer for an acted thing.** They read its acts' strikes exactly as they read a simulated body's, by the thing's material, and a thing with both takes the latest. Nothing a movie writes today changes: a thing with no material squashes 0, and no formula that exists reads either of an acted thing, which was refused.

**[B03] `impact` gains the line it was struck along.** Its list becomes `[when, speed, line]`, `line` a point of length 1 in the frame, for an act and a simulated body alike. The first two stay where they were.

### Speed

**[B04] `vel('<name>')` answers for any thing.** For a thing that is not simulated it is its place a short step ago against its place now, in the frame, read from its poses [F03]. A formula that reads it stirs while the thing does and no longer.

**[B05] `stretch('<name>')` is the law of stretch as a curve.** It gives a share of the thing's size: its material's `give` times its speed over 2000 px/s, held to 0.3. Like `squash` it deforms nothing itself and is not multiplied by `jaunt`; what reads it is.

### Overlap along the rig

**[B06] A go to a pose may run along the rig.** `order = "rig"` on a `[[go]]` with `use` starts the parts it moves by how many joints stand between each and the part that leads, `stagger` apart for each joint, in place of file order. `lead` names the leading part; with none it is the rig's root. Parts at the same remove start together.

**[B07] A go may let each part settle as what it is.** `settle = true` gives each part it moves a curve of its own: the go's `ease`, ended by a pass and return sized by that part's material's `give` and `ring` and by `jaunt`. A `metal` part lands and stops; a `leaf` crown passes and comes back. With `jaunt` 0, or a part with no material, the part moves by the go's `ease` as it does today.

**[B08] A go with neither key is the go it was.**

### The reel

**[B09] The reel is `reels/jaunt-strike.liven`, four passages,** Before and After side by side.

1. **A landing.** A `rubber` ball flown in on an `in-` curve. Before: it stops. After: one `frame.scale` over `squash` and it flattens along its fall and recovers. Beside it a `metal` one under the same formula, rigid.
2. **A bounce.** The same two on the `bounce` curve, the rubber one squashing at every landing, less each time.
3. **Stretch.** A `jelly` disc crossing fast, lengthening along its heading by `stretch` and `vel`, keeping its area.
4. **Overlap.** The cast's `tree` and a person going to a pose. Before: every part together. After: `order = "rig"` and `settle = true`, the trunk first, the crown late and swaying, the person's arm following the shoulder.

One frame of passage 4 is the look `reel-jaunt-strike`.

---

## Open Questions {#open-questions}

- **Does a flat rig know its parts' parents?** [F04], [B06]. If a part's parent is not in the expansion, the order is worked from the parts' `joint`s and which part each is `in`, or the arc carries the parent through.
- **What is a break in speed for a bezier or a spring?** [B01]. They end smoothly by design. The arc says which curves strike and holds the list in one place, so a new curve must answer.
- **How short is a short step?** [B04]. A frame at the movie's rate is the plain choice and makes `vel` depend on the rate; a fixed 1/120 s does not.

---

## Non-goals {#non-goals}

- **Anything a movie does not ask for.** These are readers and two keys of a go. No thing squashes, stretches or overlaps until a formula, a behavior or a go says so. Arcs 3 and 4 say so.
- **Parts that drag while a thing travels.** That is the `trail` behavior, arc 3.
- **A strike between two acted things.** An act strikes by its own curve alone; it does not know what it landed on.

---

## Exit {#exit}

**An arc, `liven-jaunt-strike`,** opened after `liven-jaunt-dial` has landed. Its work in the order it would land:

1. An act's strikes, worked from its curve, and `impact` and `squash` reading them [B01] to [B03], tested by numbers: `out-cubic` strikes nothing, `bounce` strikes at each landing, and every existing physics test is untouched.
2. `vel` for any thing and `stretch` [B04], [B05], with what they stir measured.
3. A go's `order`, `lead` and `settle` [B06] to [B08], with the first open question settled.
4. The reel and its look [B09].
5. `docs/liven.md` and `docs/motion.md` on each, and `CLAUDE.md`'s layout.

It ends by rendering the reel with `just reel jaunt-strike` and reporting `reels/out/jaunt-strike.mp4` and `reels/out/jaunt-strike.png`, with one sentence a passage on what to look at, and how each open question settled.
