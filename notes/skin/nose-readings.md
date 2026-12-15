# The nose's skin: the quest's readings

Step B3 of `notes/skin-run.md`, run as the quest `nose-rules` (`docs/quests.md`) from 2026-12-14. Rounds and scratch files are under the ignored `scratch/nose-rules/`. The rule sheet is `notes/skin/nose.md`; the frame under the skin is B3a's, `notes/skin/nose-frame-readings.md`.

## What failed first, so it is not repeated

On 2026-12-14 a session tried B3 as one sheet laid over the whole nose by one `cast`, at one depth, in four rounds. The pictures are in `scratch/nose/out/c0` to `c3`; the plainest is `scratch/nose/out/c3/rake.png`. Every round was rejected: a plate over the middle of the face with a lump on it, ragged tone edges, no wings and no nostrils. Its causes:

- **A cast is an envelope of what is under it.** It has no shape of its own, so it can only be as good a nose as the things under it are a nose's outside, and they are not: they are a frame.
- **The frame is separate thin plates**, so their envelope is faceted, and each plate's edge prints.
- **One depth was used** where the looked-up depths run from 2 mm at the bones' end to 13.5 mm under the nose.
- **Rays thrown from one center cannot make an undercut**, so there was no crease behind the wing and no nostril.
- **The border ended on bare bone**, with no cheek and no lip to meet.

The parts that passed are not made that way. The eye's and the brow's skins are written surfaces whose shape is designed and then checked against what is under them, and `brow-skin` has no `cast` at all.

Left by that session and taken out at this quest's start: a one-condition change in `Sources/LivenKit/Wraps.swift` that let a sheet be cast onto a mesh of rings in space, with no test, no document and no user. `reels/props/skull.toml` was already back as B3a left it.

## The rule that governs this quest

No whole-nose surface, no single mat of skin and no single `cast`. The nose is made of parts, each part's skin follows a stated rule, and a rule is proved on paper before it is modeled.

The quest has four stages, and one stop before modeling:

1. **Study**, with no modeling: how skin lies on a human nose, the range across people, and the same for dog, cat, cow, horse and mouse. Kept in `scratch/nose-rules/study/` as it is gathered and written into `notes/skin/nose.md`.
2. **Rules and measures**: the study turned into rules, written into `notes/skin/nose.md` in place of section 9's "The skin".
3. **The flat proof**: the rules drawn as folios in `notebooks/nose/`, sections of bone and cartilage as B3a built them with the skin's line laid over by the rules, beside photographs. **Then the stop for the user's word.**
4. **The build**, only on the user's word, one part at a time behind `nose_skin`.

The goal and the judge sheet for stage 4 are proposed at the stop that ends stage 3, as `docs/quests.md` asks, and written here when agreed.

## Before anything else (2026-12-14)

- `Scripts/check-skin.sh`: green, 19 of 19, on the tree with the `Wraps.swift` change taken out.
- **A reading added to the engine's command, since the flat proof needs it: `liven measure --section`.** The eye's readings already wanted it ("no section can be cut through a mesh of rings in space"). `liven measure <member> --section <x>,<y>,<z>,<nx>,<ny>,<nz>`, given once or more, prints each plane's cut of the member's surfaces as they are drawn, a line a run, in the plane's own two axes, in mm with `--mm`; `--surface` names the surfaces wanted and plain `--with` gives the setting. It is `SurfaceSection` (`Sources/LivenKit/SurfaceSection.swift`) over `Scene.surfaceReading`, and `runSection` in `Sources/liven/Measure.swift`. It paints nothing and changes no picture. Its test and its paragraph in `docs/liven.md` are owed at the quest's end. One load of the skull with the frame is about 16 s, and every plane wanted is cut in that one load.

## The flat proof's tools (2026-12-14, scratch)

All under `scratch/nose-rules/`, written while the study was being looked up.

- `cut.sh <name> [param=value]…` cuts nine planes through the skull at one setting in one load, with the frame, the existing outer nose, the eyes, the brow's skin and the muscles drawn, into `out/cut/<name>.txt`, in mm. The planes on the plain person: 0 the middle plane (x 0.3); 1 beside it through a nostril's middle (x 7.4); 2 to 5 square to the nose's back (normal [0, -0.916, 0.402]) at the root [0, -2, 100], the bones' end [0, -10.9, 99], above the tip [0, -27, 108] and through the tip [0, -34.6, 111.9]; 6 the upright plane through the nostrils' middles (z 100.4); 7 level with the base and 3 mm inside it, seen from below; 8 a level cut at the nostrils (y -44.2).
- `rawview` draws one cut as plain lines, a color a family, for looking. The first sheet of all nine is `scratch/nose-rules/out/raw-sheet.png` and `out/raw0.png`. Seen in it: the frame's pieces cut cleanly; the existing outer nose is a narrow slab with a ball either side for a wing, which is why it was never a target for the side wall.
- `Flat.swift` is the kernel the rules are drawn with: sets of cells on a 0.1 mm grid in a section's plane, an exact distance transform, and the few operations the rules are written in (grow by a depth, close by a radius, a wall along a line, carve, join inside a zone), with outlines read back as smooth lines.
- Landmarks read off the middle cut, mm, [y, z]: the brow's border [0.4, 100.0]; the bones' end [-10.9, 99.0]; the middle wall's front corner [-28.6, 106.7]; the pad between the bends [-34.6, 111.9]; the existing form's tip [-34.9, 115.5]; a middle leg's cut [-39.7, 107.8]; the spine's tip [-39.1, 93.9]; the existing form's base at the lip [-48.1, 91.5].

## Stage 1: the study

Four lookups were started on 2026-12-14, each writing to a file: `scratch/nose-rules/study/human-skin.md` (layers, where skin slides and where it is stuck, the surface regions, thick and thin skin, the wing, the rim, the creases), `study/human-range.md` (the range across people and with age), `study/creatures.md` (dog, cat, cow, horse, mouse) and reference photographs into the ignored `scratch/nose-rules/photos/` with a manifest of each one's license (first sent to `/tmp`, moved on the user's word; the lookup for them was stopped by the user as too slow and the fetch is now `scratch/nose-rules/photos.sh`, from Wikimedia Commons by category, public domain, CC0, CC BY and CC BY-SA only). What they found is written into `notes/skin/nose.md` when it is read and checked.

Where the study stands: the human skin's lookup and the creatures' are finished and kept, with each source, its license and what is unconfirmed, as `notes/skin/nose-study-human.md` and `notes/skin/nose-study-creatures.md`. The range across people was stopped before it wrote anything and is owed; the photograph fetch was stopped too, so `scratch/nose-rules/photos/` holds 26 human profiles, 6 human bases, 8 dogs and 11 cats, and no cow, horse, mouse, human front or section.

## Stage 2 and 3: the rules, laid flat (2026-12-14)

The rules as they came out are in `notes/skin/nose.md`, section 9. The rounds that found them, each a sheet of nine sections of the real skull cut by `liven measure --section` with the skin's line laid by `scratch/nose-rules/proof` (`main.swift`, on the kernel `Flat.swift`):

- **p0, cover in the plane alone.** Each piece of the frame grown by its looked-up depth inside its own section. *Failed:* a stalk at the bones' end and a line that followed every plate. A depth is a distance through space, so each plane is now cut with 27 neighbors 1 mm apart.
- **p1, cover through space, and a bend limit.** *Kept.* The back, the root and the tip read; the side walls were hollow and there were no wings.
- **p2, span.** The skin closed over any hollow narrower than a radius set by place. *Kept,* and the tether turned out to be the same number made small: one measure, the reach.
- **p3, the wing as a wall round the built nostril.** *Failed:* the built nostrils are shallow ovoids, not a room, so the wall had nothing to go round. The nostril's air is now a shape of its own, a chain of balls from the opening up into the nose.
- **p4, one wall thickness.** *Failed:* 5.4 mm all round made the wings 4 mm too wide a side and the base boxy.
- **p5, the wall solved from the width, thick behind and thin in front.** *Failed first* (knobs behind the wing and no wall at the opening), *diagnosed* with a numeric probe as a loop that never reached the full wall, *then kept.*
- **p6, the fold.** The wall ends at the opening in a round of half its thickness; the rim curls in. *Kept.*
- **The other noses** (narrow, broad, humped, snub), each from its measures: cut the middle plane, read the stations off it, cut the ten planes there, lay. The broad nose's nostrils had to be set from the measures, since the level cut only grazed the built ones.

Numbers, plain person: tip of the nose as built 0.3 mm inside the laid line; wall solved to 5.3 mm; wings 33.5 mm across at the base against 34.2 (32.1 to 32.9 in the other three sections that cut them). Narrow: wall 4.2, wings 27.8 against 28.8, tip 1.1 outside the line. Broad: wall 6.7, wings 44.5 against 45, tip 1.1 inside. Humped and snub: wall 5.3, wings 33.5.

**The folios** are `notebooks/nose/`, drawn by `just notebook nose`: 1 the plain nose, 2 narrow, 3 broad, 4 humped, 5 snub, 6 to 10 the dog, cat, cow, horse and mouse, 0 the index. Each is written whole with its path data by `scratch/nose-rules/folios.sh` and `creatures.sh`, so it draws with nothing beside it; the tools that wrote them are scratch and are not needed to draw them.

**Looked at beside photographs** (`scratch/nose-rules/out/small/ph-base.png`, `ph-dog.png`, contact sheets of the photographs on hand). By eye only, nothing measured:

- The base reads as a nose's base: two slanted openings that converge on the tip, a strip between them, wings that tuck into the face. The openings are blunt ovals where real ones are teardrops pointed in front.
- The profiles read as noses. The lip under the nose stands well forward, as the looked-up 13.5 mm asks.
- Across the bones' end the line is a narrow thumb with hollow flanks. Real side walls slope more gently there. *Doubtful,* and the reach of 14 is the number behind it.
- The broad nose stands off the face very little in profile.

**The creatures failed.** `scratch/nose-rules/creature` laid cover on the muzzle's bone and took the nose as built for the body. On all five the built nose stands 12 to 25 mm over the only bone under it, the palate, from the bone roof's end (45 mm behind the tip on the dog) forward: it is the muzzle's whole roof. Cover has nothing to lie on, the laid line is the built outline, and no rule is proved. Beside photographs the built dog and cat are not close: a real dog has a pad with a furrow and comma nostrils on its front face, and the built one has two small ovals at the tip's sides. The folios are titled and marked as failed. What a creature needs first is a frame, as the person got in B3a.

**What this stage assumes:** the looked-up depths of form 1 are right for the plain person; the frame of B3a is true; the nostril's air and the wall's shares (thick behind and outside, thin in front) are the proof's own, set by eye against the measured width and the photographs.

**Not done:** the range study; photographs of cows, horses, mice and sections; any measure taken on a photograph; `./check-tests` and `./check-looks` since `liven measure --section` was added; a test and a paragraph of `docs/liven.md` for `--section`.
