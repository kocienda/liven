<!-- tug-brief: 5a706039 -->
# A fold of skin that overhangs a lid

**Purpose:** A heavy upper lid hides its own platform under a fold that hangs over it, and nothing a skin's host can be given today overhangs: a relief is a height along the surface's normal, and a mesh laid over the lid cannot be shaded into a skin that carries its lids.

---

## Purpose {#purpose}

The eye's rule sheet, `notes/skin/eye.md`, step R1 of `notes/skin-run.md`, has a measure `lid_hood`, how far the fold above the crease comes down over the lid, up to past the lashes. The sheet's first round left one question standing: whether a fold made as a relief reads as a hood from below and in profile. The user's word was "Let's plug all of the engine gaps. We need to do more detailed trials." The trials answer the question: a relief gives a full lid and never a hooded one, a lofted roll laid along the fold gives the hood, and the engine refuses the one key that would make the roll part of the skin.

---

## Evidence {#evidence}

Every reading is from one scratch member in `/tmp`, drawn nowhere in the tree: an egg lofted from rings with an open relief for the eye's opening, two regions for the lids each carried by a part, a crease and a fold as reliefs, drawn front, from 35 degrees below, at three-quarters and in profile.

**[F01] A fold made as a relief cannot overhang.** A relief's rise is added along the ringed surface's normal (`Loft.position(at:)`), so its lower edge is a slope or a wall and never a lip with space under it. Drawn with a rise of 7.5 px on a 48 px ball: from the front the lid's platform still shows between the fold and the lashes, from below the fold shows nothing at all under a light from above, and only the profile reads, as a bump. **(verified by drawing)**

**[F02] A lofted roll along the fold gives the hood.** A short mesh lofted on a straight axis across the upper lid, 7 by 9 px at its middle and closed at both ends, standing a little proud of the skin: from the front it covers the lid's upper edge and hides the platform, from below its under side shows as a tucked edge over the eye, and in profile it overhangs the lid. Its two ends meet the skin in a hard line, since it is not shaded into it. **(verified by drawing)**

**[F03] The engine refuses the roll's `into`.** `Sources/LivenKit/Meshes.swift:869`: "a mesh is not shaded into one that carries regions yet". The skin of an eye always carries regions, its lids. **(verified: the message was printed)**

**[F04] `into` names a mesh of the roll's own part.** `Sources/LivenKit/Meshes.swift:860` and `:866`: the host is looked for among meshes whose parent is the roll's. A roll put in a part of its own, so that it could lift as the lid opens, is refused before [F03] is reached. **(verified: the message was printed)**

**[F05] A roll that stays still through a blink sits over a shut lid.** With the roll in the head's own part and the lid shut, the roll stays where it was and reads as a ridge above the shut eye, front and profile. On a real lid the fold flattens and is drawn down as the lid shuts. **(verified by drawing)**

**[F06] A mesh's rings have no `frame` key.** The frame keys of `FrameKeys.swift` set `press` on a mesh and nothing of its rings, so a roll cannot thin by formula; a part's `frame.turn` and a group's `scale` are what can move it. **(read in `docs/liven.md` and the frame key table)**

---

## Decisions {#decisions}

**[B01] The hood is a lofted roll shaded into the skin, and `lid_hood` past about a half is its size.** Below that the fold stays the relief the rule sheet has. The rule sheet's section on means is written so in the same round as this brief.

**[B02] A mesh may be shaded `into` a host that carries regions.** The join is worked against the host as it stands written, at rest, as it is for any other host; the refusal at `Meshes.swift:869` goes. Where the roll crosses a carried region the blend of normals is the rest pose's.

**[B03] A mesh may be shaded `into` a host in a part above its own.** The join is worked at rest, with the roll's part placed by the rest skeleton with every turn none, as a wrap's sources are placed. This is what lets the roll ride a part that follows the lid by a share of its turn, so that it lifts and tucks with the blink ([F05]).

**[B04] Nothing drawn changes.** Every mesh that names `into` today draws what it drew; `./check-looks` passes with no look accepted again.

---

## Open Questions {#open-questions}

- How a join worked at rest looks once the roll has moved off rest by a part's turn of 5 to 10 degrees. If the shading tears at the roll's ends, the join's normals need carrying with the part, which is more work than [B03] states. A fixture drawn at rest and shut settles it by eye.
- Whether the roll should thin as it tucks. [F06] says it cannot by formula. A part's `scale` across the roll may do, and the arc tries it before any new frame key is proposed.

---

## Non-goals {#non-goals}

- **A relief that overhangs.** It would turn a height on a surface into a second surface, and the roll does the work with what a mesh already is.
- **A shell for the hood.** A shell stands off its host along the normal as a relief does and overhangs no more than one.
- **The inner fold over the eye's inner corner.** The rule sheet makes it from the opening's own outline and a ridge of relief; it needs no overhang at the sizes a face is drawn.

---

## Exit {#exit}

An arc. It starts with a fixture under `Tests/LivenKitTests/Fixtures/`: the trial's egg with its opening and two carried lids, and a roll in a part of its own that turns by a share of the upper lid's turn, drawn at rest, half shut and shut from the front, from below and in profile. Then the two refusals of [F03] and [F04] are lifted, the join worked at rest per [B02] and [B03], the first open question answered by looking at the fixture, and `./check-looks` run.
