<!-- tug-brief: 75910b97 -->
# Jaunt 1: the laws, the dial, anticipation and timing

**Purpose:** Before any move can be rebuilt, three things have to exist: the laws written where everyone reads them, one number that says how far past true a thing goes, and the two laws that need nothing but a curve and some arithmetic. This arc lands the document, the `jaunt` dial, the curves that go backward first, and a trip's time worked from its distance and its weight.

---

## Purpose {#purpose}

This is the first of five arcs of `briefs/liven-jaunt-brief.md`, the direction brief, which holds the laws, the dial's definition, the sources and the limits. This brief decides only what is its own. Of the six mechanisms the user asked for ("All six!") it lands three: the anticipating curve, a duration from distance and weight, and the `[motion]` table's `jaunt`.

---

## Evidence {#evidence}

The direction brief's [F02], [F03], [F05] and [F12] are this arc's ground. Its own:

**[F01] A curve is a case of one enum with a name and a function of 0 to 1.** `Curve.named` maps a word to a case, `Curve.names` lists them for `liven curves`, and a table form exists for a spring (`Sources/LivenKit/Curve.swift`). A curve's value is not held between 0 and 1: `back` passes 1. **(verified)**

**[F02] A style's `[motion]` refuses any key but its five,** and a movie's top-level keys are a closed list too. **(the style's verified at `Style.swift` line 545; the movie's list not read)**

**[F03] `material('<key>')` is "fixed for the movie" and read once,** so a move's arithmetic can read a thing's weight when the movie is read. **(verified in `docs/liven.md`)**

**[F04] There is no document of motion.** `docs/liven.md` has the acts, the curves and the moves as reference; `docs/neomod.md` has "Rigging and motion". Nothing says how a thing should move. **(verified)**

---

## Decisions {#decisions}

### The document

**[B01] `docs/motion.md` is the laws of motion.** It holds the three tests, the twelve laws as the direction brief's [B01] writes them, the dial, and for each law what in the engine carries it. It is written in our own words throughout and ends with a Sources section, whose two entries and whose opening paragraph are the direction brief's Citations section, copied exactly (and its [B10] to [B12]). Later arcs add to it; this arc writes the whole of the laws and marks what has not yet landed.

**[B02] The About panel's credits gain one line** naming Frank Thomas and Ollie Johnston and their book, through `AboutCredits`, in the words the direction brief's Citations section gives.

**[B03] A test keeps studio names out.** One test reads every move's, behavior's, curve's, material's and built-in cast member's name and every example's and reel's text, and fails on a short list of studio and character names kept in the test.

### The dial

**[B04] `jaunt` is read as the direction brief's [B03] says:** a key of a shape, a group and a use, a movie's top-level `jaunt`, and a style's `[motion] jaunt`, each a number from 0 to 2, refused outside it. A thing with none above it and a style with none has 0.

**[B05] `jaunt()` reads it in a formula,** for the thing the formula is on, and `jaunt('<name>')` for a thing named. It is fixed for the movie, as `material` is, and a move's or a behavior's arithmetic may read it.

**[B06] `liven check` prints a movie's `jaunt:` line** where any thing's is above 0: the movie's, and how many things set their own.

### Anticipation

**[B07] Two curves go backward first.** `anticipate` goes back by a share of the trip over the first quarter of its time, then out and eases to rest. `anticipate-back` does the same and passes its mark at the end as `back` does. Each has a table form that gives the share, `ease = { anticipate = 0.08 }`, as a spring has. The named ones wind by 0.08.

**[B08] A move's wind follows the dial.** A formula may give the share, so a move file writes its wind as the law's `0.08 × jaunt()`, and at `jaunt` 0 the curve is the plain ease it winds from.

### Timing

**[B09] `trip_time(dur, distance)` is the law of timing as a function.** It gives `dur` times the square root of `distance` over 600 px, times the fourth root of the thing's material's `weight`, held between a half and twice `dur`, then laid between `dur` and that by `jaunt` held to 1. At `jaunt` 0, and for a thing with no material at 600 px, it is `dur`. It is worked out once when the movie is read.

### The reel

**[B10] The reel is `reels/jaunt-dial.liven`, four passages.** No built-in move changes in this arc, so its movies write their acts by hand.

1. **The curves.** A disc crossing the frame on `in-out-cubic`, `anticipate` and `anticipate-back`, one above another, each leaving an `echo`.
2. **The dial.** One crossing at `jaunt` 0, 0.5, 1 and 2, side by side.
3. **Weight.** A `metal` cart, a `plastic` phone and a `leaf` making the same trip by `trip_time`, then the same three with the dial at 0, arriving together.
4. **Distance.** One thing making a short trip and a long one by `trip_time`, and by a fixed `dur`.

One frame of passage 2 is the look `reel-jaunt-dial`.

---

## Open Questions {#open-questions}

- **Can a curve's table take a formula?** [B08]. A move's `ease` is a `$` param filled as a word. If a table with an `=` value is not read there, the share becomes a param of the move, worked out before the curve is.
- **Does `anticipate` read on a size and a turn?** It is designed on a place. On `appear`'s `scale` it shrinks before it grows, and on a `spin` it turns back first; both are tried in passage 1's strip before the curve is settled.
- **Where is a movie's `jaunt` written?** [B04] says top level, as `shutter` is. If the movie's `[style]` overrides already reach `[motion]`, that may serve and one key is saved.

---

## Non-goals {#non-goals}

- **Any change to a built-in move or behavior.** Arcs 3 and 4.
- **Neomod's own `jaunt`.** Its style writes none until arc 5, so no look changes here.
- **The instructions.** The assistant is told the laws in arc 5, once there are moves that follow them.

---

## Exit {#exit}

**An arc, `liven-jaunt-dial`.** Its work in the order it would land:

1. `docs/motion.md` with its Sources, the About line and the names test [B01] to [B03].
2. `jaunt` on a thing, a movie and a style, its reader and its `check` line [B04] to [B06].
3. The two curves, their table form and `liven curves` [B07], [B08], with the open questions on them settled.
4. `trip_time` [B09], tested by numbers.
5. The reel and its look [B10].
6. `docs/liven.md` on the dial, the curves and `trip_time`, and `CLAUDE.md`'s layout.

It ends by rendering the reel with `just reel jaunt-dial` and reporting `reels/out/jaunt-dial.mp4` and `reels/out/jaunt-dial.png`, with one sentence a passage on what to look at, the numbers the wind and the timing settled at, and how each open question settled.
