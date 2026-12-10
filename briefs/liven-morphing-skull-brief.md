<!-- tug-brief: 64e700f4 -->
# A skull that morphs: one architecture, set by measures

**Purpose:** The bone drawn for the Face reel's head is a person's skull and can be nothing else, and it falls short in six ways. It is to be rebuilt as one skull architecture whose parts stand on landmarks that measures place, so the same member is a human, a horse, a cow or a mouse by its numbers alone.

---

## Purpose {#purpose}

The Face reel's head is being rebuilt from the inside out: bone, muscle and flesh, skin, features. Checkpoint (a), the bone with its teeth, is drawn in `reels/props/head.toml`, and the user judged it not ready: "the proportions, a flat-cut base, weak arches, a short upper jaw, shading that hides form, and no castings tested."

More than that, the user wants the skull fully rigged: "I want to be able to essentially morph the shape of this skull and its constituent parts as if it were clay or putty. I should be able to take this human skull and by tuning parameters, morph it into a skull for a horse, or a cow, or a mouse, or any vertebrate that has a skull with the same general architecture as humans. As we do so, this will highlight and give control over the different parameters that determine the shape of the skull and the various relationships between the constituent parts." Invertebrates are off the table, and so is the rest of the skeleton, for now.

The agreed shape is sketch `a0a3e432`. The work is done in one session on main, with no arc and no commits.

---

## Evidence {#evidence}

**[F01] The checkpoint's face cannot leave the braincase.** The `cranium` of `reels/props/head.toml` is one loft on a vertical axis from the upper gum line to the crown; its rings are the flat rig's front outline at each height (`kS`, `kwat`, `krg`), and its lowest five rings are the upper jaw. A face that is the lower rings of the braincase's loft can only hang straight under the brain. **(verified, read in the file)**

**[F02] The six shortfalls, as drawn.** The proportions are the flat rig's cartoon head, young and round; the loft is cut flat at the gum line with no underside, no mastoid and no opening for the spine; each arch is a thin bar lying on the skull; the upper jaw is five rings 2 px tall; the form reads only under a high light with five tones; and no casting but the default was drawn. **(verified, on `reels/out/head-bone-front.png` and `head-bone-profile.png`)**

**[F03] What carries over.** The checkpoint's teeth (one loft a tooth, placed along an arch by its length), the jaw's horseshoe bar (`jtp`, `jbt`, `jcx`, `jrg`), its branches, joint heads and coronoids, the orbit and nasal reliefs with a dark laid in each, and the `jaw` part hinged at the joint and turned by `gape` all work and draw three heads in about 2.5 s. **(verified)**

**[F04] A loft's ring is one closed curve a ray from its axis crosses once.** So no loft has a hole through it: an orbit open to the temple, the gap under an arch and the nasal passage are each a separate bar with space behind it or a dark laid in a sunk relief. **(verified, `docs/liven.md`, "Meshes")**

**[F05] Two lofts meet at a crease; a lock with `meld` shades its foot into its host.** `meld` blends a lock's normals toward its host's within a reach of its first ring. Whether a face whose root is as wide as the braincase's front can be a lock is not known. **(read in `docs/liven.md`; untested for this case)**

**[F06] A member's formulas read a list param only through `count`, `item` and `column`, and a row's fields are numbers, points or words written in place.** `item` refuses a list of words, so a formula cannot read a tooth's crown as a word, and a list handed in by `with` cannot hold formulas, so a movie cannot mix two dentitions itself. `each` over a list makes one copy a row, never several. **(verified, `docs/liven.md`, "Data: each over rows")**

**[F07] A member holds a member and hands its params down as formulas of its own.** A held use is `in` a part and its `with` is worked out in the holder's scope. **(read in `docs/liven.md`, "A member that holds a member")**

---

**[F08] The second pass plugged the holes the first pass found in the engine (2026-12-09).** [F04] and [F05] no longer hold as written. A relief with `open = true` leaves its host out where it has come to its full rise, so an orbit and a nasal opening are true holes with sunk rims, and a mesh's `inside` paints what is seen through one. A mesh's `into` with `meld` shades it into a mesh of its part it crosses, so the face and the braincase meet in one tone. A mesh's `front` says where its degrees round are counted from, Bingo has `tan`, and a referred file gives its `[light]` and `[camera]`. The skull takes a `holes` param, true by default. **(drawn: `reels/out/skull-species.png`, `reels/out/skull-morph.png`; held by `OpenReliefTests` and `MeshHolesTests`)** Still as found: a label is drawn in front of every mesh, a `with` takes no formula inside a list, `each` and `item` take no words, and `refer` does not give `end`.

**[F09] The third pass gave the face a cheek and a crest, and found where a sheet's 12 s went (2026-12-09).** The face was one smooth tube, so an orbit turned to the side wrapped round it and read small. The skull now takes `cheek`, `cheek_l` and `cheek_wall`, a block about the orbit that widens the face there and squares its side, and `face_crest` with `face_crest_l`, a ridge running forward from under the orbit; the horse, the cow and the mouse use them, with larger orbits and nasal openings. **(drawn: `reels/out/skull-animals.png`)** The 12 s was all processor work on one thread: each tooth worked the same arc-length solve out dozens of times, and 215 surfaces were made one after another. A file's `fn` called with numbers alone is now kept by its arguments, a frame's surfaces are made across the cores, a surface two threads ask for is made once, and a loft's grid is worked across the cores. The species sheet draws in 1.8 s and a warm frame of it in 15 ms. Still as found: a relief's fine grid covers whole rows and columns of its host, so a skull is 3.9 million triangles at the sheet's size.

**[F10] The fourth pass gave the engine an open end, a rim and a local grid, and the skull a snout, a waist and orbit rims (2026-12-09).** A mesh's `cut` and `cut_at` cut it by a plane, so the animals' snouts end open on a slant between the nose's bones and the tip (`snout_open`), and their nasal openings read from the front. A hole's and a cut's `rim` gives it a wall, so an orbit shows bone's thickness. A mesh with relief is drawn close only in the cells its reliefs touch. The skull also takes `orbit_rim`, `waist`, `under` and `widest`. **(drawn: `reels/out/skull-animals.png`, `reels/out/skull-species.png`; held by `OpenReliefTests`)** Still as found: nothing darkens a hollow, the sheets have no perspective, the mouse's front view is a tangle of arch and jaw, and the species sheet is still 2.2 million triangles, most of them teeth.

**[F11] The fifth pass measured the triangles, cut a quarter of them, and took the five weaknesses in turn (2026-12-09).** `liven timing --surfaces` lists a picture's surfaces. The species sheet was 2,309,748 triangles, and not mostly teeth: the face 41%, the jaw 19%, the teeth 17%, the braincase 16%, the rest 7%, and art none. Two cuts hold every fidelity test as written: a loft is laid between two rings by that stretch's own bend (2,309,748 to 1,909,404), and a close cell is drawn by the lines of the reliefs that touch it (to 1,715,934); with the skull's later changes the sheet stands at 1,747,050. A warm frame did not move, 11 to 16 ms before and after, because it is not bound by triangles: about 3 ms is encoding, 3 ms the readback and 4 ms the GPU. What is left is honest sampling at a quarter px. The face's ring is now set by widths at four heights, the roof (`roof_w`, `roof_w_tip`), the cheek (the face's own width, at `widest`), the tooth row (the arch's own, and `row_w` behind the palate) and the palate (`vault`), joined round by `flat`; `roof` and `under`, the two exponents of the old rounded box, are gone, folded into those, and `widest`, `cheek`, `cheek_l` and `cheek_wall` work as they did. A mesh's `hollow` tones what is sunk in it a step deeper for each `hollow` px, and the skull, now drawn in three tones so two are left for hollows, uses it on the orbits' and the nose's walls. A mesh's `cut_and` is a second plane, so the snout's opening is a notch over a floor (`snout_notch`) and the horse's premaxilla ends blunt. The mouse has no socket (`orbit_open = 0`): its orbit is a toned hollow in the face's side inside a thin arch that stands clear of the jaw from the front. The fronts are a sheet of their own, `reels/skull-fronts.liven`, through a perspective lens, each skull turned to face the camera. **(drawn: `reels/out/skull-animals.png`, `skull-species.png`, `skull-morph.png`, `skull-fronts.png`; held by `OpenReliefTests`, `LoftTests`, `SurfacePainterTests` and the looks, 0 differing)** Still as found: a hollow in the braincase's side behind the orbit speckles where the face's root lies just under it, so the horse's and the cow's hollow behind the cheek arch is still the orbit's dark backing showing and not a toned surface; the palate's `vault` is held to what a ring about one middle can say; and the horse's front view is a muzzle and little else, since the face behind it is hidden.

**[F12] The architecture, as built (2026-12-10).** The picture is `reels/out/skull-schematic.png`, drawn from `reels/skull-schematic.liven`; this is the same in words. The skull is one member, `reels/props/skull.toml`, in three tiers. **Landmarks** are eleven named points of the middle plane, written `[z, y]` with the nose's root at the origin: N the nose's root, T the muzzle's tip, M the palate's back at the last tooth, the braincase's back, front and crown, the spine's opening, J the jaw's joint, G its angle, C the chin and Tl the lower front teeth's tip. Every part is built between landmarks, and `marks = 1` draws them as labeled dots on a sheet that stands on the near side of a profile. **Measures** are the member's params, 83 of them with the drawing's own: each a share of the skull's length, an angle or a shape number, grouped by module, with `skull` the one length in px. **Castings** are tables of measures and a dentition (`reels/skull-castings.liven`: `human`, `adult`, `horse`, `cow`, `mouse`); a species redraws nothing. There are four modules. The **braincase** is one closed loft, an ovoid on its own axis, with the spine's opening, the mastoid, the two crests and the waist as reliefs and the horn cores as lofts grown from it. The **face** is one loft from N to T whose ring is set by widths at four heights (roof, cheek, tooth row, palate); the orbits and the nose's opening are open reliefs, true holes with walls, the brow, the nasal bones and the face's crest are reliefs, the snout's end is cut by two planes, and the bar behind the orbit and the cheekbone's arch are lofts of their own that belong to it. The **jaw** is a part hinged at J, turned by `gape`: a body, and a side a branch, a joint and a coronoid point. The **teeth** are a dentition, a list param of eight rows (upper and lower incisors, canines, premolars and molars), each a count a side, a size, a crown and a gap, set along the two arches by their widths, with a second list and `teeth_mix` to blend two. In space x is to our right as the skull faces us, y up and z toward the face. Each module's bone may be painted apart by `bone_brain`, `bone_face` and `bone_jaw`, each `bone` while empty (a param's default cannot read another param, so the three are empty words resolved in the Bingo block); the teeth take `tooth`. **(drawn: `reels/out/skull-schematic.png`; the species sheet draws byte for byte as before the three params)**

**[F13] The head holds the skull, and six flat castings cast six skulls (2026-12-10).** `reels/props/head.toml` holds `skull` in a part of its own, `bone`, whose joint is the head's nose's root; the skull's `root = 1` puts its origin there. The checkpoint's bone, drawn inside the head, is gone, and its bone landmarks stay (`kK`, `kZ`, `kJ`, `kC`, each the flat rig's landmark with no fullness and no age, less what lies on the bone there). The skull is handed 29 measures, each a `sk_` formula of those landmarks and the profile's depths; the unit is the braincase's length, from the occiput's bone to the brow's. The braincase is set by the crown, the nape's height, the temples and the brow; the face by the nose's root and the upper teeth's gum line, which stands behind the lip; the orbit by the eye's size, height, depth and spacing; the arches and the joint by the cheekbone; the jaw by the joint, the bone's corner and the chin's foot; the nose's bones by the flat nose. `full` and `age` move no bone. What the skull has that no flat measure sets keeps its default: the braincase's roundness and peak, the palate's length and angle, the branch's breadth, the coronoid, the mastoid and the dentition. What the flat rig has that the skull has no measure for: the chin's width and its point. **(drawn: `reels/out/skull-people.png`, from `reels/skull-people.liven` and `reels/people-castings.liven`, with `--styles reels/styles`; the four skull sheets draw byte for byte as before)**

Where the skin shares the bone's surface, as found by drawing the round 2 skin opaque over the bone: the bone stays inside everywhere but along the upper rim of the orbit on three of the six, where round 2's skin sinks its socket deeper than a rim of bone allows. So the skin lies on the bone at the crown, the forehead, the brow, the orbit's rim, the nose's root, the cheekbone and the chin's foot, each with the thin cover the head's block names (`tS` and its neighbors), and stands off it at the cheek, the lips and under the jaw. Nothing is shared in a file yet: the head's block computes both. Still as found: an orbit set deep under a heavy ridge (Jobs, Lincoln) shows bone inside its socket from the front; a cartoon head's eyes stand halfway up the braincase, so every skull here reads young; and the sheet's load is 3.8 s, nearly all of it the head's own block and none of it the skull's.

## Decisions {#decisions}

**[B01] The skull is its own member, `reels/props/skull.toml`, drawn and cast alone.** The head will hold it and hand its measures down as formulas of the head's params ([F07]). It rules out growing the skull further inside `reels/props/head.toml`, whose 2,700 lines already hold the flat rig. What the skin later needs of the bone's surface goes in a shared Bingo file both read; that is not built here.

**[B02] Three tiers: landmarks, measures, castings.** Landmarks are named points, about a dozen in the skull's middle plane (the nose's root, the muzzle's tip, the palate's back, the braincase's two poles and crown, the spine's opening, the jaw's joint and angle, the chin) and the paired ones beside it (orbit, cheekbone, joint, angle, last tooth). Every part is drawn between landmarks and reads nothing else. A measure is a param that moves landmarks. A casting is a table of measures and a dentition, written as a template.

**[B03] The braincase and the face are two lofts on their own axes, meeting at the nose's root.** The braincase is a closed ovoid on a level axis from its back pole to its front. The face is a loft on the line from the nose's root to the muzzle's tip: its length (`muzzle`) and the angle it leaves the braincase's axis at (`muzzle_drop`) are the two measures that make the skull morph. A person's face is short and turned nearly straight down under a large braincase; a horse's is long and runs forward from a small one. This answers [F01].

**[B04] The palate is a line of its own, from the muzzle's tip back to the last tooth.** Its length (`palate_l`) and its angle (`palate_drop`) are measures, so the face in profile is the triangle of the nose's root, the tip and the palate's back. On a person the palate lies square to the face's line and is the loft's end; on a horse it lies along the loft's underside. One ring recipe serves both: widest at the palate, with a roof over it.

**[B05] Every length is a share of the skull's length and every direction an angle.** `skull` is the one length in px. So a casting is a shape and not a size, two castings mix measure by measure, and every mix is a skull.

**[B06] The measures, by module.**
- Whole: `skull`.
- Braincase: `brain_l`, `brain_w`, `brain_h`, `brain_round` (how square its outline), `brain_peak` (where along it it is fullest), `brain_fwd` and `brain_up` (where it stands from the nose's root), `brain_tilt` (how far its front is sheared down over the face, in degrees), `nape` (the spine's opening from under, 0, to behind, 1), `mastoid`, `crest`, `nuchal`, and the horn cores' `horn`, `horn_at`, `horn_out` and `horn_curl`.
- Face: `muzzle`, `muzzle_drop`, `face_w` (its width at the root), `tip_w`, `taper`, `roof` (how peaked its top), `tip_d` (its depth at the tip), `nasal` (the nasal bones' length), `nose_h` (how far they stand off the face's line), `nose_open` (the opening's size), `brow`.
- Orbit: `orbit` (size), `orbit_at` (along the face), `orbit_turn` (facing, from forward to sideways), `orbit_deep`, `orbit_bar` (the bar behind it, from full to none).
- Arch: `arch_flare`, `arch_drop`, `arch_t`, `arch_back`.
- Palate: `palate_l`, `palate_drop`, `palate_w`, `arch_u` (from a round U, 0, to two straight rows, 1).
- Jaw: `joint_back`, `joint_drop`, `joint_w` (where the joint stands), `ramus` (the branch's height), `ramus_w`, `jaw_lean`, `coronoid`, `jaw_d` (the body's depth), `jaw_w` (the angles' width), `chin`, `chin_slope`.
- Teeth: `dentition`, below.
- Drawing: `bone`, `tooth`, `tones`, `lit`, `soft`, `gape`, `marks` (the landmark overlay).

**[B07] The dentition is a list param, a row a tooth class.** Eight rows in a fixed order, upper then lower, each incisors, canines, premolars, molars: its name as a word, `n` its count a side, `w` its width along the arch, `h` its height, `thick`, `crown` (0 an edge, 1 a point, 2 a block: a number, since [F06]) and `gap`, the space after it. Widths and gaps are parts of the arch and are scaled so the row fills it from the tip to the palate's back, so no dentition can overflow its jaw. A class may have `n = 0`. Because `each` makes one copy a row ([F06]), the teeth are drawn from a fixed list of slots, four a class a side, and a slot past its class's count is left out at load.

**[B08] Two dentitions mix by size, inside the member.** `dentition_to` and `teeth_mix` mix a second dentition in: a tooth one has and the other lacks shrinks to nothing between them. A count is a whole number and a movie cannot mix lists ([F06]), so this is the only way a morph's teeth can change.

**[B09] The flat rig's head params keep their names, defaults and meanings.** `head`, `head_w`, `forehead`, `temple`, `cheek`, `cheek_y`, `jaw_w`, `jaw_y`, `chin`, `chin_l` and the feature sizes stay the head's, and the head hands the skull formulas of them, so a flat casting still casts the head. The skull's own default is a person whose measures are worked from the flat rig's default head.

**[B10] The six shortfalls, each by a part of this.** Proportions become measures, the default the flat rig's and an `adult` casting with a smaller braincase and a longer face proving the range. The base is the closed ovoid's own underside, with the mastoid and the spine's opening placed by `nape`. Each arch is a bar between two landmarks standing clear of the skull by `arch_flare`. The upper jaw is the face's loft, with a length and a depth. The bone is lit from high with five tones, and the orbits and the nasal opening keep a dark laid in them. The castings are the proof sheets.

**[B11] The proof is two sheets now and two later.** Now: a species sheet (human, horse, cow, mouse, each front, three-quarter and profile) and a morph sheet (human to horse in six steps, every measure mixed by one number). Later, after the user has seen those: the eight people's skulls, then a dog cast last, the one animal the architecture was not tuned on, to see what the measures cannot reach.

**[B12] Animal proportions are round numbers checked by eye.** No published table or figure is copied, and no photograph is used.

**[B13] The face is tried as a lock on the braincase with `meld` first** ([F05]), and what is found is said; if it does not serve, the two are plain lofts that cross and the crease stands.

**[B14] Engine work found on the way is not done here.** Each gap is written up as a finding for a brief and an arc of its own. Nothing under `Sources/` changes, so no posted Short can change its look.

**[B15] The order, and the stop.** Landmarks and measures with a landmark overlay; the braincase; the face; the jaw and teeth; the castings and the two sheets. Then stop and show the user and wait. Muscle, and the Face reel's remaining work, wait until the bone is settled.

**[B16] A sheet of several skulls draws in seconds.** A slow draw is measured with `liven timing` before anything is built on it.

---

## Open Questions {#open-questions}

- Whether the face can be a lock on the braincase ([B13]). Settled by trying it at the face's step.
- How the head holds the skull: answered in [F13]. What is left of it is `#skin`'s: one surface built on the bone, in place of round 2's skin beside it.

---

## Non-goals {#non-goals}

- **Invertebrates, and the skeleton below the skull.** The user left them off the table.
- **A true hole through bone.** [F04]: it is a bar with space behind it or a dark in a sunk relief.
- **A morph of tooth counts.** [B08]: sizes mix, counts do not.
- **Engine changes.** [B14].
- **Muscle, skin, features, and the Face reel itself.** They wait for the bone.
- **A skull grown inside `reels/props/head.toml`.** Rejected in [B01].
- **Copied proportions.** [B12].

---

## Exit {#exit}

No arc: the user asked for this work in one session on main with no commits. Its steps are [B15]'s, ending at the stop with the two sheets of [B11] and a report of the files changed, the measures and what each moves, the castings' numbers, what the engine could not do, and how far the architecture reaches.
