<!-- tug-brief: 383adf8d -->
# Jaunt 5: Neomod moves jauntily

**Purpose:** After four arcs the engine can move a thing jauntily and nothing does: Neomod's dial is still at 0, the assistant has not been told the laws, and the app has no field for any of it. This arc turns it on. It sets Neomod's `jaunt` and what its things carry by default, brings the cast's shared gestures up to the laws, tells both connections how to animate by them, and puts the dial in the app.

---

## Purpose {#purpose}

This is the last of five arcs of `briefs/liven-jaunt-brief.md`. It is the one where pictures change on purpose. The user, of tuning: "We need to be able to tune how much exaggeration and jauntiness any object has, and perhaps a default for any given scene/movie." Of the worry that defaults change looks: "Nothing worries me here." And of the whole: "document everything here wonderfully so the engine can make proper use of all this richness."

---

## Evidence {#evidence}

The direction brief's [F05], [F09] and [F10] are this arc's ground. Its own:

**[F01] Neomod's `style.toml` writes no `[motion]`.** The table exists in the style and holds five times and turns (`Sources/LivenKit/Style.swift`, line 545). **(verified)**

**[F02] The cast's gestures are few and shared.** Counted over `neomod/props/`: `shake` on 77 members, `nod` on 36, `blink` on 35, `wave` on 17, `walk` on about 25 in a dozen gaits, `pulse` on 8, `flap` on 6, `take` on 5, and a handful of others. A gesture is accents on parts, each "what an accent takes". The gaits were "judged as a strip of frames rather than as a file". **(counts verified; no gesture was judged against the laws)**

**[F03] Both connections are told how to write a movie from one place.** The instructions end with `docs/liven.md` from "The three layers" to "The app", the manner's `manner.md` before "Known gaps in the engine", and what `liven shapes`, `curves` and `moves` print. `ClaudeCode.pacing` is the one paragraph about timing. **(from `CLAUDE.md`; `pacing` verified)**

**[F04] Looks are stills.** `Looks/looks.toml` draws each example at a time. A look taken while a thing is mid-move changes when its move does; one taken at rest does not. **(from `CLAUDE.md`; which looks are mid-move was not counted)**

**[F05] Spikes are how a look is settled.** `spikes/README.md` holds the rules: one question, rounds, an index sheet a round. **(from `CLAUDE.md`)**

---

## Decisions {#decisions}

### Neomod's settings

**[B01] Neomod's `jaunt` is set by a spike.** `spikes/jaunt-neomod/` asks one question: at what `jaunt` does Neomod's hardware read as lively and its living things as alive, without either reading as rubber? Each round draws the same six of the cast (a lock, a cart, a phone, a person, a dog, a tree) through the same six moves at several settings, a strip each. The user chooses. The arc starts at 1.

**[B02] A style says what its things carry.** `[motion] carriage` is a list of carriage behaviors every thing in that style takes while a named move moves it, with nothing written on the thing. Neomod's is `lean` and `settle`. A thing's own `carriage = […]` stands in for it, and `carriage = []` takes it off. It applies only while a move of the catalog runs, so a thing moved by hand-written acts is untouched, and nothing at rest stirs.

**[B03] The spike may move a material's `give` and `ring`.** Materials set the thirteen by reasoning and looked at them bouncing. Here they are looked at moving. A number the spike changes is changed in the style and said in the report.

**[B04] `tug` and every other style stay at 0,** and write no `carriage`.

### The cast

**[B05] The shared gestures are rebuilt to the laws:** `shake`, `nod`, `blink`, `wave`, `pulse` and `take`. Each keeps its name, its parts and its contract, and gains what it lacks of wind, overlap along its parts and settle, scaled by `jaunt`, so at 0 it is the gesture it was. One definition serves every member that has it, where the members' rigs allow.

**[B06] The gaits and the rest are audited and changed only where one fails a test.** Each of `walk`, `flap`, `sway`, `grow`, `land`, `flicker`, `ring`, `wag` and `type` is drawn as a strip and held to intent, weight and settle. The arc reports which pass as they are. A gait that passes is not touched: they were settled by eye once already [F02].

### The assistant

**[B07] Both connections are told how to animate, in the same words.** A new instruction, `moving`, says: the three tests; how to choose a move, by what the thing is doing and how that kind of thing moves; that a thing's material and the dial do the rest and are not to be imitated by hand; when to reach for a behavior; and the laws that are the author's own to keep, staging and which of pose to pose or straight ahead to use. It names `docs/motion.md` as the whole of it. `pacing` keeps its paragraph [F03].

**[B08] `liven check` notes crowded staging.** Where three or more things land within 0.1 s of one another, a note names them and the moment. It fails nothing.

### The app

**[B09] The dial is in the Property Inspector at all three places.** A Jaunt field on a sprite and a shape in the Arrange pane beside Material, a movie's in the Document pane, and a style's in the Style section, each one edit, each showing the value it would take from above when it writes none.

### The examples and looks

**[B10] The examples in Neomod change, and their looks are accepted once.** Each look that changes is shown to the user as a sheet from `liven looks --sheets`, reference beside now, before it is accepted [F04]. An example whose point is something else and which reads worse is given `jaunt = 0`, and the report says which.

**[B11] `Examples/jaunt.liven` is the worked example:** a short movie that uses a move of each way, a carriage behavior, a go along a rig and the dial on one thing, with comments that say which law each serves.

### The reel

**[B12] The reel is `reels/jaunt.liven`, the same twenty-second movie twice.** A small scene of the built-in cast: a cart rolls in, a person hops in and waves, a document is tossed onto a table, a lock's shackle lifts, a lamp comes on, and all leave. First at `jaunt` 0, then at Neomod's. Then three short passages: the hardware alone, the living things alone, and one thing with the dial turned from 0 to 2.

One frame of the second run is the look `reel-jaunt`.

---

## Open Questions {#open-questions}

- **Is `lean` and `settle` the right default carriage?** [B02]. `stretch` is left off because a person who stretches on every hop may read as rubber. The spike's rounds try it.
- **Can one gesture's definition serve 77 members?** [B05]. `shake` is written in each file. If a gesture cannot be shared, the arc changes the files by a rule and a test holds them to it.
- **Do any tests measure a Neomod movie mid-move?** The skeleton and mesh fixtures draw in Neomod. If a measured number moves, the fixture's movie writes `jaunt = 0`; a fixture marked never to be edited is not one of them, and if one is, the arc stops and says so.

---

## Non-goals {#non-goals}

- **Tooled, and any style but Neomod.**
- **New moves, behaviors or laws.** What four arcs landed is what is tuned.
- **Posted Shorts.** They draw in `tug` at 0 and are not touched.
- **A motion editor.** The app gets three fields and the grid in Add Act, which arc 4 gave it.

---

## Exit {#exit}

**An arc, `liven-jaunt-manner`,** opened after `liven-jaunt-moves` has landed. Its work in the order it would land:

1. `[motion] carriage` and a thing's own [B02], with nothing changed while Neomod writes neither.
2. The spike, its rounds shown to the user, and Neomod's `jaunt`, `carriage` and any material it moved [B01], [B03].
3. The shared gestures and the audit of the rest [B05], [B06].
4. The `moving` instruction in both connections and `check`'s note [B07], [B08].
5. The inspector's three fields [B09].
6. The examples, the changed looks shown and accepted, and `Examples/jaunt.liven` [B10], [B11].
7. The reel and its look [B12].
8. The documents: `docs/motion.md` finished, with nothing in it marked as not yet landed; `docs/neomod.md`'s "Rigging and motion" on its `jaunt`, its carriage and how its hardware and its living things each move; `manner.md` held equal; `docs/liven.md`; and `CLAUDE.md`'s layout.

It ends by rendering the reel with `just reel jaunt` and reporting `reels/out/jaunt.mp4` and `reels/out/jaunt.png`, with one sentence a passage on what to look at, the numbers Neomod settled at, which gestures changed and which passed as they were, which examples were set to 0, and how each open question settled.
