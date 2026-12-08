<!-- tug-brief: f180426e -->
# Jaunt 3: the 27 behaviors

**Purpose:** A behavior is what a thing does by itself, for as long as it is put on. Today's twelve place and push a thing; none makes it answer its own motion, and few give it life while it stands. This arc lands the complete set: six that answer a thing's motion however it was moved, nine that keep it alive at rest, and twelve of relation and force.

---

## Purpose {#purpose}

This is the third of five arcs of `briefs/liven-jaunt-brief.md`, which decides the set (its [B07]) and the laws each behavior serves. The user: "I *love* the 40 moves and 26 behaviors. Let's do *all* of this." The behaviors are 27 by count. They come before the moves because a move brings carriage with it.

---

## Evidence {#evidence}

The direction brief's [F08] and [F09] are this arc's ground. Its own:

**[F01] A behavior is a file of formulas a thing puts on with `behave`.** It holds a summary, params, choices, `frame` formulas, `physics`, `echo` and a `bingo` block. Several on one thing chain per key, "each link's `pose` the one before it gave and the thing's own formula last". The twelve built-ins are files as text in `Sources/LivenKit/BuiltInBehaviors.swift`. **(from `CLAUDE.md` and `liven behaviors`; the chain's code was not read)**

**[F02] Arcs 1 and 2 give a behavior what it needs to read:** `jaunt()`, `material('<key>')`, `squash`, `stretch`, `impact` with its line, and `vel` for any thing. **(decided in those briefs; not yet landed)**

**[F03] A formula that reads the time stirs its thing for the whole movie,** and a movie's quiet spans are what let a picture be drawn once (`ChangeSpans`). **(from `CLAUDE.md`)**

**[F04] The cast already does some of these as gestures:** `sway` and `grow` on plants, `flicker` on two members, `ring` on two. **(verified by a count of the cast's `[gesture.<name>]` tables)**

---

## Decisions {#decisions}

### Carriage

How a thing answers its own motion, however it was moved: by an act, a go, a formula or the simulation. Each multiplies by `jaunt`, and each stirs only while the thing moves and for its settle after.

| Behavior | What it does | Law |
|---|---|---|
| `lean` | tips into its own change of speed, a few degrees for each 1000 px/s² by its weight, and rocks back as it stops | anticipation, weight |
| `stretch` | lengthens along its heading by `stretch` and flattens along its strike's line by `squash`, keeping its area | squash and stretch |
| `settle` | after a strike or a stop, passes true and returns by its `give` and `ring` | follow through |
| `trail` | each part further along the rig turns back against the motion by its own `give`, a beat behind the last | overlapping action |
| `roll` | turns by the distance it has covered over its own radius | arcs |
| `face` | turns to the way it is going | arcs |

**[B01] `lean`, `face` and `roll` deform nothing,** so they are for hardware as much as for anything. `stretch`, `settle` and `trail` scale by `give` and do nothing to `metal`.

**[B02] Carriage reads the thing it is on and needs no param to work.** Each has one param, `amount`, 1 by default, over the law's number.

### Life

What a thing does standing. Each stirs its thing for the whole movie [F03], says so in its summary, and is never a default of anything.

| Behavior | What it does |
|---|---|
| `breathe` | swells and eases slowly, by its `give` |
| `sway` | turns a little about its foot |
| `bob` | rises and falls (kept) |
| `hover` | bobs and tips, as a thing held in the air |
| `drift` | wanders slowly (kept) |
| `jitter` | wanders quickly (today's `wiggle`) |
| `spin` | turns at a steady rate |
| `tick` | turns in steps, each step eased and passed a little by `jaunt` |
| `flicker` | brightens and dims unevenly |

**[B03] A life behavior takes `from` and `until`,** so a movie can bound when it stirs.

### Relation and force

**[B04] Nine are kept as they are:** `follow`, `look-at`, `orbit`, `ride`, `ripple`, `fall`, `bounce`, `spring-to`, `flock`. `bounce`'s `bounce` and `friction` params lose their defaults, so a thing with a material bounces as what it is; a thing with none gets the 0.7 and 0.1 it had.

**[B05] Three are new.** `toss` launches a thing with a written speed and lets gravity have it. `swing` hangs it from a pivot and lets it swing and die away. `float` is for a light thing coming down: slowed by the air, rocking side to side as it falls.

### All of them

**[B06] `wiggle` is read as `jitter`** through the direction brief's [B08]. No other behavior's name or default motion changes: a movie that uses one of the twelve draws what it drew.

**[B07] Each behavior's file says what it is for.** Its summary names the kind of thing it suits and the law it serves, and `liven behaviors` prints them under the three families.

### The reel

**[B08] The reel is `reels/jaunt-behaviors.liven`, three passages, one a family.**

1. **Carriage.** A cart and a person each crossing the frame by a plain `move`, twice: bare, then with carriage. The cart leans and rolls its wheels; the person leans, stretches a little and settles, her hair trailing.
2. **Life.** Nine of the cast standing, one behavior each, labeled.
3. **Relation and force.** The twelve, the three new ones first: a tossed coin, a swinging sign, a floating leaf.

One frame of passage 1 is the look `reel-jaunt-behaviors`.

---

## Open Questions {#open-questions}

- **Can a behavior reach a thing's parts?** `trail` moves the parts of a rig, not the thing whole. If a behavior put on a use cannot write a part's turn, `trail` is expanded per part when the movie is read, or is a key of the use.
- **How does `lean` read a change of speed?** `vel` at two moments, by `ago`. Whether that is smooth enough at 30 frames a second is seen on the reel.
- **Do two carriage behaviors chain cleanly?** `stretch` and `settle` both write `scale` [F01].

---

## Non-goals {#non-goals}

- **Carriage as a default.** No thing takes a behavior it did not write, in this arc. Arc 5 decides what a manner turns on.
- **The cast's gestures.** They stay [F04]; arc 5 looks at them.
- **A flock in depth,** and any behavior that needs a body in depth beyond what Motion landed.

---

## Exit {#exit}

**An arc, `liven-jaunt-behaviors`,** opened after `liven-jaunt-strike` has landed. Its work in the order it would land:

1. Carriage, the six, with the open questions settled.
2. Life, the nine, with `from` and `until` [B03].
3. The three new of force and `bounce` by material [B04], [B05].
4. The rename and the listing by family [B06], [B07], with a test that each of the twelve at its old params draws what it drew.
5. The reel and its look [B08].
6. `docs/liven.md`'s table of behaviors, `docs/motion.md` on which behavior serves which law, `Examples/behaviors.liven` and `behaviors-physics.liven` brought up to the set, and `CLAUDE.md`'s layout.

It ends by rendering the reel with `just reel jaunt-behaviors` and reporting `reels/out/jaunt-behaviors.mp4` and `reels/out/jaunt-behaviors.png`, with one sentence a passage on what to look at, and how each open question settled.
