<!-- tug-brief: 47b2b3e8 -->
# Toned surfaces: more tones, a step per surface, cast shade and no line

**Purpose:** A toned mesh has too few tones and too few ways to choose among them, so a face drawn from several meshes needs a strong edge line or hand-laid fakes to keep its forms apart. Lift the four engine limits round 9 of the spike `spikes/turning-views` ran into, so the head can be tried again without them.

---

## Purpose {#purpose}

The user, after round 9: "I honestly think we're hampering ourselves with so few tones. Makes it difficult to draw these faces without obvious and undesirable artifacts. Feels like we should address these engine limits and try again."

Round 9 asked whether the head's surfaces can be told apart by tone, so a jaw reads over a neck and a nose over a cheek with no strong edge line. It found four limits in the engine and worked round each by hand:

- a mesh takes at most 5 tones;
- no key puts one mesh a tone step apart from another;
- a toned mesh takes no cast shade from another mesh;
- a member cannot turn its edge line off by a param.

This work lifts all four. The spike's next round, which is not part of this work, then redraws Lincoln and King on the new engine.

---

## Evidence {#evidence}

**[F01] The cap is one constant, and four places follow it.** `SurfacePaint.mostTones = 5` in `Sources/LivenEngine/SurfaceMesh.swift` (line 427). Following it: the shader row's `float4 deeper[3]` and `float4 pattern[5]` in `Sources/LivenEngine/Shaders.swift` (lines 304 and 306) with `setDeeper` and `setPattern`, which pad to 3 and 5; the range check on `tones` in `MeshShape.painting` in `Sources/LivenKit/Meshes.swift` (lines 511 and 592); the ramp's length for a mesh with `hollow`, which is `mostTones` (line 596); and the two readers of a ramp's length, `Sources/LivenEngine/PaintPicture.swift` (line 544) and `Sources/LivenEngine/SurfaceTone.swift` (line 33), the CPU form of the tone step that `liven measure` reads and `SurfaceToneTests` holds equal to the shader. **(verified)**

**[F02] A toned sample's step is chosen by facing and hollow alone.** In `surface_color` (`Shaders.swift`, from line 1202) the step is 0 past `row.threshold`, and below it `1 + floor((threshold - d) / span)` with `span = (threshold + 1) / last`, plus `floor(sunk)` for a hollow, held to the ramp's last tone. Nothing of the mesh itself offsets it. **(verified)**

**[F03] More tones did not part the jaw from the neck.** Round 9 drew Lincoln and King with no line at 2, 3 and 5 tones (`spikes/turning-views/folio-05-lincoln-tone-count.liven`, `folio-07-king-tone-count.liven`). At the profile the jaw and the neck were one shape at every count; at 45° King showed a hairline of shade and Lincoln nothing. Two surfaces that face the light the same way take the same step, whatever the count. **(verified)**

**[F04] One mesh a step down did part them.** The neck with `lit = 0`, which puts the whole mesh in its first shade, held the jaw at all eight views on both people (`folio-09-lincoln-ring-shade.liven`, `folio-10-king-ring-shade.liven`). It also flattened the neck to one tone, since `lit = 0` is the only way to move a whole mesh down and it leaves no modeling. **(verified)**

**[F05] Only a lit mesh reads the light's picture.** `surface_reached` in `Shaders.swift` (line 1153) returns 1 unless the row's lit flag (`row.flags & 32`) is set, and the light's depth picture is drawn only where the picture holds a lit surface (`LightShade`). The toned branch of `surface_color` takes `reached` and never reads it. The head fakes two cast shades by hand: a triangle beside the nose (round 5) and the shell `jaw-shade` on the neck (round 9). **(verified)**

**[F06] The lit read fades toward the terminator so a surface does not stripe itself.** `surface_reached` fades by `smoothstep(0, lightFade, d)` and offsets each tap along the normal and toward the light. A toned mesh reading the same picture with a hard step has the same hazard. Whether a hard step stays clean over the skull's reliefs is not known. **(inferred, not drawn)**

**[F07] `edge_line` refuses width 0.** `MeshShape.readEdgeLine` in `Sources/LivenKit/EdgeLineKeys.swift` throws unless `width > 0`. A member's key cannot be left out by a param, so round 9 drew "no line" at 0.001 px. **(verified)**

**[F08] Each deeper tone is a fixed step.** `Shade` gives each tone a step deeper in OKLab with its hue kept, and `MeshShape`'s `deeper(_:shade:tones:amount:style:)` builds the ramp from it. Twelve tones at today's step would run a skin to near black. **(read in the code; the look at twelve tones not drawn)**

---

## Decisions {#decisions}

**[B01] A mesh takes up to 12 tones.** `SurfacePaint.mostTones` becomes 12 and everything in [F01] follows it. Twelve is a number and not a principle: each tone is 16 bytes in every surface's row, twice with a pattern, so the cap is not raised far past what a face may use. A mesh that writes 2 to 5 tones paints as it did.

**[B02] A new key, `tone_reach`, names a ramp's deepest tone.** Where a mesh writes it, the tones between its shade and that tone divide evenly. Where it writes none, each tone is today's fixed step deeper, so no existing member or look moves. It takes a color as `shade` does.

**[B03] A new key, `tone`, starts a mesh's tones a whole number of steps down its ramp.** `tone = 1` on a neck puts every sample one step deeper than its facing gives and keeps the neck's own modeling, which `lit = 0` did not ([F04]). It is added to the step in the toned fragment and in `SurfaceTone` alike, held to the ramp's last tone, 0 by default. This is the per-surface choice [F03] shows the count cannot give.

**[B04] A new key, `shaded`, has a toned mesh take cast shade.** Where another surface stands between the sample and the light, the sample drops one step, with a hard edge, as Neomod's cast shade is a hard shape. It is off by default, so every existing toned member paints as it did and the light's picture is drawn for no picture that did not ask. `shaded = 2` for two steps is allowed. The read fades toward the terminator as the lit finish's does ([F06]).

**[B05] `edge_line` with `width = 0` is no line.** It reads as if the key were absent. A negative or non-finite width is still refused.

**[B06] `./check-looks` passes with no reference accepted.** Every new key is opt-in or widens a range, so no look is meant to change. A look that moves is a defect in the change.

**[B07] The work is held by a fixture of its own and the CPU twin.** A small member of two or three toned meshes, one over another, drawn at 5 and 12 tones, with and without `tone`, `tone_reach` and `shaded`, read from the picture; `SurfaceToneTests` extended so the shader's step and `SurfaceTone`'s agree on the new terms; the keys' refusals tested as the other mesh keys' are. `docs/liven.md` gains the four keys where it describes a mesh's tones and its edge line.

---

## Open Questions {#open-questions}

- **Does a hard cast step stay clean on a relieved surface?** [F06]. It is settled by drawing the fixture and the spike's head. If it stripes, the answer is in the read's offsets and fade, not in a soft edge.

---

## Non-goals {#non-goals}

- **Round 10 of the spike.** Redrawing Lincoln and King with these keys, and deleting round 9's scaffolding and the two shade fakes from `spikes/turning-views/props/head.toml`, is the spike's next round and waits on this landing.
- **Mending `same-tone`.** Round 8 found the edge line's `same-tone` breaks one boundary into dashes. It is a separate mend, taken up only if a line is still wanted after round 10.
- **Cast shade on by default.** Rejected: it would change the carried cast's looks.
- **A soft or blended cast shade on a toned mesh.** Rejected: the manner's cast shade is a hard shape, and the lit finish already has the soft one.
- **Any change to the lit finish, to a person's casting or to the built-in cast.**

---

## Exit {#exit}

**An arc**, one, with these steps in this order:

1. Raise the cap: `mostTones`, the row's ramp arrays and their setters, the range check and its message, the hollow's ramp length, `SurfaceTone` ([B01]).
2. `tone_reach`: read, refusals, the ramp built to it ([B02]).
3. `tone`: read, carried on `SurfacePaint` and the row, added in the fragment and in `SurfaceTone` ([B03]).
4. `shaded`: read, the light's picture drawn where a toned surface asks, the hard step in the toned fragment with the terminator fade, `SurfaceTone` and `liven measure` told what they can and cannot read of it ([B04]).
5. `edge_line` width 0 ([B05]).
6. The fixture, the tests and the reference ([B07]); `./check-looks` with nothing accepted ([B06]).
