<!-- tug-brief: d1755b4d -->
# Shade one surface casts on another

**Purpose:** A nose casts no shade on a cheek and a brow none on an eye, because a surface's only shadow falls on a floor. Under the scene's light, a surface should shade whatever stands behind it.

---

## Purpose {#purpose}

Part of the renderer piece the user agreed to: "smooth light, soft shadow, occlusion, a skin response". For a face, the cast shade under the nose, the brow and the lip is most of what tells its forms apart. Shared findings and decisions are in `briefs/naturalistic-surfaces-brief.md`. This brief waits on `briefs/lit-surface-brief.md`.

---

## Evidence {#evidence}

**[F01] A surface shades only its use's floor.** — `Sources/LivenKit/FormShadows.swift` casts each form and mesh of a use onto its `floor` through a shadow lens, with a contact patch under it. Nothing reads one surface's place when another is painted. **(read from `CLAUDE.md`; the file was not read this session)**

**[F02] The painter already paints surfaces into depth alone.** — `MetalPainter` has a `.depth` mode among its depth and stencil states, a deep plan draws each group again into depth, and a picture blurred about a focus keeps its depth and reads it back as each pixel's distance in an `r32Float` texture through a pass of its own. **(verified, read: `MetalPainter.swift` about lines 235 to 347 and `PaintPicture.swift`'s `blur` and `reduce`; the passes' bodies were skimmed, not studied)**

**[F03] A surface's place reaches the shader as one matrix in its row.** — `SurfaceRow.place`, with the bones and carriers in buffers of their own and press worked in `surface_raster`. A second view of the same surface is a second row with another `place`. **(verified, read: `Shaders.swift`)**

**[F04] The light is fixed for a movie or a shot.** — `SceneLight` is read before any formula and does not move in time. **(read from `CLAUDE.md`)**

**[F05] This touches the painter's busiest file.** — `PaintPicture.swift` is 1,571 lines: the stream of draws, joins, bands, host stencils, layers and the main pass. **(verified, counted)**

---

## Decisions {#decisions}

**[B01] Shade is cast by a depth picture from the light.** Before the main pass, every surface mesh of the plan is drawn into a depth texture as the light sees it, through an orthographic view fitted to the surfaces' box. A lit fragment then asks whether it is farther from the light than what that picture holds.

**[B02] Every surface casts; only a lit surface receives.** A toned surface is painted as today, so no look changes, but it still shades a lit one beside it.

**[B03] The caster is the surface as it stands in the frame.** Bent, carried and pressed, by the same vertex functions with a row for the light's view [F03]. A shadow that ignored a turned jaw would be worse than none.

**[B04] The edge is soft, by a filtered read, and its softness is one number of the light's.** Hardness is not a goal here; Neomod's hard shadow is another thing and is untouched.

**[B05] The floor's shadows stay as they are.** `FormShadows`, the contact shadow and the contact patch are not replaced [F01]. A floor is flat art, not a surface mesh, and its shadow is already settled on the Ground and Grounding reels.

**[B06] The light's picture is kept while nothing it sees moves.** The light does not move [F04], so in a quiet span it is drawn once and kept by `PaintStore` with the surfaces.

---

## Open Questions {#open-questions}

- **The light picture's size and the bias that stops a surface shading itself in stripes.** Both are settled on a fixture and the reel. A skin 2 px off a bone is the hard case and is the test.
- **A flat plan.** A member in depth drawn alone is seen by an orthographic camera and takes this as any deep plan does; a flat movie that holds a member in depth is seen by an implied bare camera. Whether any path paints lit surfaces with no camera at all should be found by reading the planner before the pass is designed.
- **Supersampling.** The main targets are supersampled; whether the light's picture needs to be is seen, not assumed.

---

## Non-goals {#non-goals}

- **Shade from lamps.** Only the scene's one direction casts.
- **Colored or translucent shade.**
- **Replacing occlusion.** A cast shadow is hard-edged at a distance and absent where the light does reach; occlusion is the soft dark of a recess. They are two briefs because they are two things.

---

## Exit {#exit}

An arc, `surface-shadow`. Its shape: the planner read for where lit surfaces are painted and under what camera; the light's view and its box [B01]; the depth-only draws with their rows [B03]; the read in the lit fragment with its filter and bias [B04]; keeping [B06]; tests by reading the picture (a bar over a lit plane darkens a band under it and nowhere else; the band moves when the bar's part turns; a surface alone is not striped; an unlit movie's picture is unchanged); a passage on the lit reel with the skull's nose and brow, off beside on.
