<!-- tug-brief: 64e70084 -->
# An opening's wall drawn whole, and a pointed relief's tone edge drawn smooth

**Purpose:** The wall an open relief's `rim` gives its hole is drawn along only part of the hole's edge, and the tone edge across a pointed taper relief narrower than twice its lip is drawn as a polygon. Both show on the relief-edges fixture egg alone, and both spoil the fold over an eye.

---

## Purpose {#purpose}

The eye's skin, step B1 of `notes/skin-run.md`, waits on a trial of the hooded lid (`notes/skin/eye.md`, sections 9 and 10). The trial's third round built the skin as a wrapped host with the eye's opening cut by an open relief and the fold's fullness as a raised taper relief over the opening's upper edge, its ends running out to points past both corners, as section 10's four rules ask. The fold's under side, which is the opening's `rim` wall under the raised skin, came out in pieces with gaps between them, and the fold's outer tail was drawn in stair steps. The user, looking at the pictures: "What I'm seeing are these gaps where basically the skeleton is showing through and that the skin is not completely covering the surface around the eye."

One of the gaps the user saw, a wedge of bone at the inner corner, was the scratch model's and is mended there. The two below are the engine's: each is reproduced on `Tests/LivenKitTests/Fixtures/relief-edges/props/rag-egg.toml` with no wrap, no `meld`, no `into` and no toned art.

---

## Evidence {#evidence}

Every reading is from a scratch copy of the fixture egg in `/tmp/hood3/iso`, drawn nowhere in the tree. The movie is 1200 by 800, orthographic, `[style] name = "neomod"`, the light `sky = "#d9cdb4"`, `from = [-0.3, 0.85, 0.55]`, one use of `rag-egg` at `size = 3000`, the build `.build/incremental`. The only change to the fixture for [F01] is the opening's `rim`, 1.5 as written, made a param and given 4.

**[F01] An open relief's wall stops partway along the hole's edge.** `with = { roll = 0, srim = 4 }` (the opening as the fixture writes it, `rise` -2, `lip` 3, `edge` round), the use turned `[-35, 0, 0]` so the camera looks up under the opening's upper edge: the wall is drawn from the left corner to a little right of the middle of the upper edge and there ends on a straight cut; the rest of the upper edge to the right corner has no wall, and the eyeball is seen up to the surface's edge. A thin line in the surface's light tone runs down the wall at the middle, at flat x = 0, the relief's own `around`. `sround = 0` (a `taper` lip) draws the same picture, and so does a lip of a hair's rise (`srise = 0.02, slip = 1`). The host is 68,996 triangles and 73,991 vertices, far under the cap. **(verified by drawing; whether the missing stretch is not made or is made and faces the wrong way was not determined)**

**[F02] With a raised relief over the edge the wall breaks at the same places, and so does the raised skin's back.** Adding a taper relief over the upper edge (`d = "M -34 2 C -12 4 10 4 34 -1 C 12 -24 -12 -24 -34 2 Z"`, `rise` 3, `lip` 7, at the opening's address) and drawing as in [F01]: the wall and the band of `inside` color above it both end right of the middle, with a stray piece of each near the right corner. From the front the wall under the fold is seen as a band in two tones with a hard break between them, and a small lump stands at each corner where the wall ends. **(verified by drawing)**

**[F03] On the skull this is the fold's under side in pieces.** The trial's host (`eye-skin-r` in `/tmp/hood3/props/skull.toml`, a wrap, 102,000 vertices at step 8) with the opening's `rim` at 4 mm under a fold of 3 mm: from the front, slabs of the wall at both ends of the fold with a gap in the middle; from 35 degrees below, the wall present over about half the upper edge in three pieces of different tones. **(verified by drawing)**

**[F04] A pointed taper relief narrower than twice its lip has a polygonal tone edge.** On the egg with the opening and crescent hidden, one relief `d = "M -30 0 C -10 -8 10 -8 30 0 C 10 8 -10 8 -30 0 Z"`, `rise` 3, `lip` 7, at `[0.55, 0]`, the use turned `[0, 40, 0]`: the darker tone over the relief is bounded by straight runs meeting at six or so visible corners, 2 to 3 px off a smooth curve at true size, where `ReliefEdgeTests` holds the crescent's edge within 1 px. From the front no tone edge crosses it. **(verified by drawing; the 2 to 3 px is read off an enlargement, not measured by the test's reader)**

**[F05] On the wrapped host the same shape's tail is drawn in stair steps.** The trial's fold tapers to a point 0.3 of the eye's length past the outer corner. With the opening hidden, the tone patch at that tail has a stair-stepped right edge, five or six steps each a few px deep. With the tail cut to 0.05 the steps are nearly gone. A wrap's rings are worked from rays and its grid here is 398 by 245. **(verified by drawing; whether a wrap adds anything to [F04] or only shows it larger was not determined)**

---

## Decisions {#decisions}

**[B01] The wall is the engine's to draw whole, and the model does not work round it.** `docs/liven.md` says a hole given `rim` has a wall that deep all round it. The trial's first term, that the fold shows an under side from below, rests on that wall, so no arrangement of the skull's own shapes stands in for it. The skin run's rule holds: an engine gap is briefed and the step waits.

**[B02] Both are held on the relief-edges fixture, in `ReliefEdgeTests`' manner.** The wall: with a deep `rim`, read from the picture from below and from above, present along the whole of the upper and the lower edge, with no break and no line through it. The pointed relief: its tone edge at 40 degrees within 1 px of a smooth curve, as the crescent's is held. The fixture gains what it needs for these (a `rim` param, the pointed relief) and its existing looks do not change.

**[B03] One arc carries both.** Both are in how `Loft` lays and opens a relieved grid (`Loft.opened`, `Loft.creased`, `Loft.Laid`), both are met by the same fold, and the trial cannot run again until both are mended.

---

## Open Questions {#open-questions}

- Why the wall stops. The cut at flat x = 0 and the stop a little past it suggest the rim is walked as runs that are not joined across the relief's own `around`, or a run whose winding turns over there. Reading `Loft.opened` and where `mesh()` lays the rim's walls would settle it.
- Whether [F05] is [F04] seen on a coarser surface or a second cause in a wrap's grid. Drawing the pointed relief on a wrap of the fixture egg after [F04] is mended would settle it; if steps remain there, that is a finding for a brief of its own.

---

## Non-goals {#non-goals}

- **The skull, the skin or the trial.** Nothing in `reels/props/skull.toml` changes here. The trial is run again after this lands.
- **The inner corner's wedge of bone.** It was the scratch model's: the opening ran past where the lid caps end. It is mended in the scratch copy by ending the opening there.
- **Toned art and `meld` or `into`.** The trial's host is a wrap, which takes neither, and carries no art. Nothing here touches them.

---

## Exit {#exit}

**An arc**, `skin-relief-wall`. It starts by reproducing [F01] and [F04] on the fixture as failing tests, finds why the wall stops, mends the wall so it runs the whole rim with and without a second relief over the edge, then mends the pointed relief's tone edge, and ends with `./check-looks` unchanged and the vertex counts of the fixture's existing movies no higher than they are.
