<!-- tug-brief: 969c38c1 -->
# A lit finish for surfaces

**Purpose:** A surface in depth is painted in flat stepped tones, which is right for Neomod and wrong for judging whether a modeled face looks real. A surface should be able to choose a smooth, lit finish with a highlight and a skin-like falloff, beside today's tones.

---

## Purpose {#purpose}

The user: "I do want to improve the render." The creatures' charter asks of every step "shown cold, with no caption, does the picture look like the real thing?", and that question is being asked through a painter that draws at most five flat tones. Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md`; this brief is its [B06].

---

## Evidence {#evidence}

**[F01] All surface shading is one fragment function.** — `Sources/LivenEngine/Shaders.swift`, `surface_color` (about lines 498 to 541): pattern by address, then `d = dot(normalize(in.normal), row.light.xyz)`, then a tone chosen from `row.color`, `row.shade`, `row.deeper[3]` by `row.threshold` and an even span, stepped, or under flag bit 3 (`smooth`) blended a span wide. A `shine` cap is stepped at `row.shineEdge`. `sunk` steps a hollow into deeper tones. **(verified, read)**

**[F02] The fragment cannot work a highlight.** — `SurfaceRaster` carries the clip position, the world normal, the address, `sunk`, `past` and `turned`. It carries no world position, and `Frame` (`PaintFrame`: `world`, `size`, `by`, `focal`, `deep`) carries no eye. **(verified, read)**

**[F03] Tones arrive encoded.** — `SurfaceRow.color` and its fellows are "premultiplied, sRGB-encoded", and the main target is `rgba8Unorm` (`MetalPainter.swift`, about line 206). Light math on encoded values is wrong in the mid-tones. **(verified, read)**

**[F04] The row is a fixed 432 bytes with free flag bits.** — `PaintSurfaceRow` in `Shaders.swift` (about line 822); flags 1, 2, 4, 8 and 16 are taken. **(verified, read)**

**[F05] The tone step has a CPU twin.** — `Sources/LivenEngine/SurfaceTone.swift` (71 lines) is the fragment's tone step on the CPU, held equal by `SurfaceToneTests`, and `liven measure` reads tones and tone edges through it. **(read from `CLAUDE.md`; the file was not read)**

**[F06] The scene's light already gives what a lit finish needs.** — `SceneLight` has a direction `from`, an `amount`, a `sky` color and a `shine`. **(read from `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] A mesh chooses the finish with one key, and the default is today's.** A mesh that does not write it is painted byte for byte as now, so every look holds. Art `over` a lit mesh with `toned = true` takes the lit finish too, since it is painted by its host's rule today.

**[B02] The lit finish is worked in linear light.** The fragment decodes the surface's color, lights it and encodes the result. The toned branch is not touched.

**[B03] It is four terms and no more:** a diffuse term that wraps a little past the terminator; an ambient term from the light's `sky` and `amount`; a highlight from the view direction, its size and strength from numbers on the mesh, falling back to the material; and a skin response, the terminator's falloff tinted and widened by a scatter color and amount, 0 by default so a vase is not skin. True subsurface scattering is not attempted.

**[B04] The raster gains the world position and the frame gains the eye.** That is what [F02] lacks. All three vertex functions go through `surface_raster`, so it is one change. A flat plan with no camera uses the flat lens's eye.

**[B05] The surface's color under a lit finish is its one `color`.** Its `shade` and `deeper` tones are not read; a pattern's first color stands in for the color where the pattern lies. `hollow` does nothing under it, since occlusion (its own brief) is what darkens a recess.

**[B06] `liven measure` says a lit surface has no tones.** Its tone map and tone edges are for stepped surfaces [F05]. Folds, crossings, clearance and sight are unchanged.

**[B07] It is shown on a reel.** The existing skull and skin, the mesh egg and a vase, each toned beside lit, turning, so the user judges the finish before any modeling is done under it.

---

## Open Questions {#open-questions}

- **The response's numbers.** How far the diffuse wraps, the highlight's default size, the scatter's width. They are settled by eye on the reel, as the Grounding and Materials reels settled theirs, and written into this brief's successor documents then.
- **Banding.** A smooth ramp on an 8-bit target may band on a large, dim surface. Whether a small ordered dither is needed is seen on the reel, not guessed.

---

## Non-goals {#non-goals}

- **Shade between surfaces and in creases.** `briefs/surface-shadow-brief.md` and `briefs/surface-occlusion-brief.md`.
- **Textures, normal maps or image-based light.** Nothing in a movie's text asks for them yet.
- **Changing Neomod or any existing cast member to the lit finish.**

---

## Exit {#exit}

An arc, `lit-surface`. Its shape: the key read on a mesh and carried to `SurfacePaint` and the row; the world position and eye [B04]; the lit branch in `surface_color` [B02] [B03]; art over a lit host; `liven measure`'s answer [B06]; tests that an unlit surface's picture is unchanged and that a lit sphere's brightest point faces the light and its highlight moves with the camera; the reel [B07]; `docs/liven.md` and `CLAUDE.md`.
