# Naturalistic surfaces: one runtime form, many generators, a lit painter

**Purpose:** The creatures work has been slow, and its pictures are judged "does it look real?" through a painter that draws flat tones. This brief holds what was decided, after looking at how others get naturalistic 3D quickly, about how Liven's surfaces are made, held and painted from here on. It is the common ground of seven briefs and carries no arc of its own.

---

## Purpose {#purpose}

The user, on seeing four posts of agent-made 3D (a Gaussian-splat capture pipeline, a Blender-and-Python medical animation, a rigged synthetic head): "I kind of wonder whether we've just sort of taken a wrong path here or whether there's something to learn from these examples... What are we missing? What should we do?" And later: "I've been frustrated at the slow speed of our progress over the last several days, and I would really like to see if we can make some decisions now, and retrench it a little bit in a way that will require us to move more quickly."

And the bounds the user set: "I don't want to drive Blender, and I don't want Python. I want the Liven engine to be its own thing... the goal of Liven is more toward what I want. A flexible tool."

---

## Evidence {#evidence}

**[F01] The three posts read borrow both shape and realism.** — The splat pipeline takes its shape from a phone video; the cerebellum takes its look from Blender's renderer (smooth shading, soft light, a skin-like material) and shows no rig; the head takes its appearance from a generated image carried as splats, with expression sliders on what looks like a standard parametric head. None sculpts a form from first principles. **(read from screenshots of the posts; the videos and the text behind "Show more" were not seen, and the fourth post was not supplied)**

**[F02] Liven paints a surface in at most five flat tones by one light.** — `Sources/LivenEngine/Shaders.swift`, `surface_color`: the normal's dot with `row.light` chooses a tone of `row.color`, `row.shade` and `row.deeper[3]`, stepped, or blended between neighbors under the `smooth` flag (bit 3), with a stepped `shine` cap. The fragment has no view direction and no world position (`SurfaceRaster` carries a position, a normal, an address, `sunk`, `past` and `turned`), the tones are sRGB-encoded and premultiplied, and nothing reads another surface's shade. **(verified, read)**

**[F03] The only shadows a surface casts fall on a floor.** — `Sources/LivenKit/FormShadows.swift` casts a member's forms and meshes onto its use's `floor`. Nothing lets one surface shade another, and nothing darkens a crease. **(read from `CLAUDE.md`'s account and the file's size; the file itself was not read this session)**

**[F04] The painter's mesh is already general.** — `Sources/LivenEngine/SurfaceMesh.swift`: `SurfaceMesh` is indexed triangles over vertices with a normal each, an address, an optional `sunk` and optional `carried` shares, made by a plain initializer. `Sources/LivenEngine/Extrusion.swift` (about line 130) makes one for a slab with no loft behind it. **(verified, read)**

**[F05] Skinning exists under another name.** — `surface_carried_vertex` in `Shaders.swift` blends each vertex's place and normal across up to four carriers by per-vertex shares (`CarriedShare`, 20 bytes), from `SurfaceBones.carriers`, at most 64. Today the shares are worked from a loft's regions; the initializer takes any. **(verified, read)**

**[F06] Each facial form has needed a new runtime feature.** — The loft's address is `(along, around)` on a tube. What escapes a tube has each been its own mechanism: relief, open relief, shell, lock, wrap, a mesh of rings in space, landing, sheet cast, carried region, seam, soften. **(the list is verified from `CLAUDE.md`; that this is the main cause of the slow pace is a judgment, not a measurement)**

**[F07] Points can already be set down on inner structure.** — `Sources/LivenEngine/Landing.swift`, `Landing.landed(_ points:on sources:)` takes plain points and sources and returns each at its source's depth off the cover. **(verified, read: the signature; the body was not read)**

**[F08] A moving surface is rebuilt on the CPU today.** — A relief whose `frame.rise` moves has its host stood again for the frame by `Loft.risen`, a new `SurfaceMesh` each frame. **(read from `CLAUDE.md`, not from the code)**

**[F09] The nose has no skin built under the parts chain.** — `parts/nose.md` reads "State: Visualize"; it sits on the skull, the eye, the brow, the nose's frame of bone and cartilage and its nostril ring. `reels/props/skull.toml` is 7,989 lines with 139 meshes. **(verified, read and counted)**

---

## Decisions {#decisions}

**[B01] Liven stays its own engine.** No Blender, no Python, nothing fetched to build, and no imported mesh format as the path a creature comes in by. The posts' results are borrowed from tools and data; Liven's worth is a flexible tool in which many things in one scene are coordinated. Revisit only if the user asks for an export to check a model elsewhere, which this form would make a small job.

**[B02] Generators and the runtime form are two things.** A surface is *held* as one general form: a mesh, per-vertex shares of the parts that carry it, shapes it blends toward, and displacement. It is *made* by generators, of which there may be many. Today the loft family is both at once [F06]; from here a generator bakes to the form, and only the form and the painter run in each frame.

**[B03] The loft family is frozen.** Everything it does today keeps working and keeps its looks. No new runtime primitive is added to it. A form it cannot make is made by the cage.

**[B04] Inside-out stays, as the generator.** Bone, then cartilage and muscle, then skin. Skin points are set down on the inner structure [F07]; a skin point's shares come from the part under it; a shape a muscle makes is the difference between the skin generated at rest and with the muscle's param moved. Nothing is painted or sculpted by hand that the structure can give.

**[B05] Anatomy is not required to derive the last millimeter.** A measured correction, a displacement fitted to photograph measurements and itself a setting, is allowed over the generated skin. It is named here so that nobody treats its absence as a rule; no brief of this cycle builds it.

**[B06] The painter gains a lit finish beside its tones, and it comes first.** Every judgment of a creature is made through the painter [F02], so the finish lands before any more modeling. It is chosen per surface; a surface that does not choose it is painted exactly as today, so Neomod, the cast, the examples and the posted Shorts do not change.

**[B07] The nose is the bar.** The new way is proven by making a workable nose with it. The skull's bone, the eyeball, the nose's frame and its nostril ring stay as built and are what the nose's skin is set down on. Skin moves to the cage as each piece is reached (lids, lips, ears), and the eye's and brow's skin is reopened only when it blocks a later part.

**[B08] The nose proof is parts-chain work, not an arc.** It is judged by looking, so it runs through `/part nose` from its Design step. That step waits on `lit-surface`, `cage-mesh` and `cage-join` having landed.

**[B09] Morph on the GPU is a brief of this cycle, started on the user's word.** For the proof a moved cage is rebuilt on the CPU. `gpu-morph` waits on `cage-mesh`; whether to start it once that lands is the user's call.

**[B10] Art on a cage is promised, not briefed.** The nose needs none; lips, brows and lashes will. It waits on one design question: how a text file names a place on a mesh that has no `(along, around)`.

---

## Non-goals {#non-goals}

- **Driving Blender or any outside tool.** Rejected by the user [B01].
- **Gaussian splats or any captured appearance.** They do not relight, restyle or coordinate with drawn things in one scene.
- **A scan-fitted head model.** It covers humans inside its scans and nothing else, and its license would need checking against the project's MIT-only rule.
- **Rebuilding the skull or the eye.** [B07].
- **Retiring the toned painter or Neomod's look.** [B06].

---

## Exit {#exit}

The briefs written from it, in the order their arcs are meant to run:

1. `briefs/lit-surface-brief.md`
2. `briefs/surface-occlusion-brief.md`, after 1
3. `briefs/surface-shadow-brief.md`, after 1
4. `briefs/cage-surface-brief.md`
5. `briefs/cage-mesh-brief.md`, after 4
6. `briefs/gpu-morph-brief.md`, after 5
7. `briefs/cage-join-brief.md`, after 5

Promised and not briefed: art laid on a cage [B10].
