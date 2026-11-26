# People and animals in Default and Neomod: the study's notes

A study of the four people, `dude` and the four animals, drawn in Default and in Neomod, to be looked at, changed and approved before any built-in member is redrawn (`briefs/liven-figures-brief.md`). These notes say what each sheet tries, give the rules as the drawings now stand as a draft section for each manner's text, say what the drawings suggest for the brief's three open questions and for the calls it made unseen, and list what the engine could not draw. They are the material the rules are approved from, not the rules: `docs/default.md`, `docs/neomod.md`, their carried `manner.md` copies and the shipped props are written after approval.

Nothing here is read by the app or the tests. Each style has a folder of its own, `default/` and `neomod/`, holding its sheets, its `props/` and a copy of its style in `styles/`, so a sheet draws the study's figures and never the shipped cast's.

## The sheets

Each is drawn from its style's folder with the `liven` this checkout builds, into that folder's `out/`, which is untracked as every picture is:

```bash
cd spikes/drawing-manner/figures/default
../../../../.build/debug/liven still people.liven --scale 1 --out out/people.png
../../../../.build/debug/liven still motion.liven --strip 0,9,10 --out out/motion-strip.png
```

| Sheet | Pictures | What it tries |
|---|---|---|
| `default/gray.liven` | `default/out/gray.png` | The one head on a bust in a blue jacket at seven grays from `graphite` to `paper`, `steel` the fourth: which gray reads as skin and never as a flesh color. |
| `default/people.liven` | `default/out/people.png` | The neighbor, baker, uncle, kid and `dude` at 240 px, standing at rest with their labels. |
| `default/animals.liven` | `default/out/animals.png` | The dog, the cat twice (its head turned to us, and in profile), the rooster and the flamingo at 240 px. |
| `default/sizes.liven` | `default/out/sizes.png` | Every figure at 240, 48 and 24 px: its full form, its small form and its mark. |
| `default/motion.liven` | `default/out/motion-strip.png`, `motion-wave.png` (3.2 s), `motion-hips.png` (5.2 s), `motion-walk.png` (7.4 s) | Every figure moving through what the rig's contract asks of it, over nine seconds. |
| `neomod/face.liven` | `neomod/out/face.png` | The person as it ships, with no face, beside the study's head on the same body two ways: A, two eyes alone; B, eyes with lids, brows and a mouth. At 440 px and at 240. |
| `neomod/people.liven` | `neomod/out/people.png` | The person as it ships, for comparison (labeled `person` here; Neomod's cast now ships the same drawing as `dude`), then the neighbor, baker, uncle, kid and `dude` at 240 px. |
| `neomod/animals.liven` | `neomod/out/animals.png` | The dog, the cat twice, the rooster and the flamingo at 240 px. |
| `neomod/sizes.liven` | `neomod/out/sizes.png` | As Default's. |
| `neomod/motion.liven` | `neomod/out/motion-strip.png`, `motion-wave.png`, `motion-hips.png`, `motion-walk.png` | As Default's. |
| `neomod/skin.liven` | `neomod/out/skin.png` | Drawn after the brief was revised: the five people in each skin tone tried for Neomod, the gray and three yellows, at 240 px with the kid and the dude at 48 and 24. Each person takes its tone through a `skin` param, which the study's five people gained for this sheet, its default the style's `skin`. Neomod's `skin` is now the gray, so the other Neomod sheets draw their people in the gray where they were first drawn in the warm tone, and stand otherwise as drawn. |

The props behind them, in each `props/`: `head.toml`, the head every person in that style shares; the eight figures and `dude.toml`; and the tries' helpers, Default's `bust.toml` and Neomod's `body.toml` and `person.toml` (the shipped person, copied unchanged for comparison; Neomod's cast has since renamed it `dude`, its drawing unchanged, so this copy keeps the old name to stand apart from the study's `dude`).

### What the motion sheets prove

Each person blinks at 0.4 s, nods at 1.0, goes to its `wave` pose at 2.2 and waves at 2.8, goes to its `hips` pose at 4.6, comes back to rest at 6.0 and walks at 7.0. Each animal blinks, nods, plays its own gesture at 2.4 (a wag, a flap), goes `alert` at 4.6 and back at 6.0, and the dog and the rooster walk at 7.0. Read as a strip and as stills at the wave, the hands on the hips and mid-stride: no part tears, opens a gap or leaves its joint. Every prop in both styles passes `liven check`, and each carries the parts, poses and gestures the contract names for its kind (`Tests/LivenKitTests/CastRigTests.swift`).

## Default: the rules as drawn

A draft of the section [B11] adds to `docs/default.md` and its `manner.md`, written to stand in that text.

### People and animals

**A figure is cut shapes of what it wears and what it is, never pills.** This replaces the rule that a figure's limbs are pills and its brows and mouth short pills. A person is clothing with a silhouette (a sweater, a dress with an apron, a vest over a shirt, a jacket with its shirt's V and tie, a tee and shorts), a neck, hair as one piece, bare hands and feet or shoes. Each piece is flat, parted from its neighbors by the even gap of ground, as every other thing in Default is. A limb is a straight piece with rounded ends where the arm or leg shows; a sleeve is a piece of the garment that covers the arm's top.

**Skin is `steel`, on every person.** No person in Default has a flesh color. `steel` is lighter than `graphite`, so the head is no longer a dark round, and darker than the ground, so the face never melts into it.

**Every person shares one head and one face.** Hair as one piece over a face of skin, parted by the gap; two `graphite` eyes under heavy `steel` lids; one brow raised; a mouth turned up at one end. It is Tooled's deadpan said in flat pieces: emotionless, never missing. Brows, lids and mouth are each one path, so a pose morphs them.

**People differ by clothes, hair and stance, not by face.** A person carries one signal color, its clothes', and the rest is the neutrals: `graphite` trousers and shoes, `paper` shirts, aprons and sneakers. A person stands with some attitude: hands on the hips, one hand on the hip and one on a cane, the head tilted, the feet apart. A child is the same head at full size on a body two thirds as tall.

**An animal is a true silhouette in profile**, one body color and one small accent: a red collar on a `steel` dog, a `red` comb on a `paper` rooster, `amber` eyes on a `graphite` cat, a `pink` flamingo with a `paper` beak. Its face is plain but present: an eye, a brow, a nose or a beak. Where the profile leaves no room for a face, the head turns to us, as the cat's does.

**Every figure is drawn ready to rig.** Each part of the contract is its own group with its joint where it turns: the head at the neck, the eyes inside the head, each arm at the shoulder, each forearm at the elbow inside it, each hand at the wrist, each leg at the hip. Limbs overlap at a round joint so a turn opens no gap. Parts behind the body are drawn first.

**The smaller forms keep the read and drop the detail.** At 48 px a person is the head, the body in its signal color and the legs, parted by the gap; an animal its body, its head and its one accent. At 24 px a person is the head over the body; an animal its body and head.

## Neomod: the rules as drawn

A draft of the section [B11] adds to `docs/neomod.md` and its `manner.md`. It reverses the rule that a person's face is left plain ([B03]): "no drawn face" leaves "Two figures" and the list of what the manner does not do, and this section takes its place.

### People and animals

**A person is the console operator's build.** Enamel clothing cut with a silhouette, the body's garment cut on a slight tilt as every Neomod body is: a jacket wide at the shoulder, a sweater with a yoke, a dress with an apron, a vest over a shirt, a tee. A neck, hair as one piece, hands as discs, shoes as small slabs. Every solid part casts the one hard shadow straight down; a face's features cast none.

**Skin is `skin`, `#d99a6c`, one tone on every person**, as the shipped person has it.

**A person has a drawn face**, the same on every person: two black eyes under lids of skin, a brow raised, a mouth turned up at one end, Tooled's deadpan in enamel (face B on `face.liven`). Brows, lids and mouth are each one path, so a pose morphs them; the eyes are a part of their own, so `blink` closes them.

**Every figure has one lit part, on something dark of its own.** A badge on a hood-colored plate at a jacket's breast, a green lamp on a sweater's navy yoke, an amber lamp on a plate on an apron's bib, a pocket watch, a toy badge on a tee. On an animal the lit part may be its eyes: the cat's two green lamps with black slits, the rooster's and the flamingo's amber eye in a black ring, the dog's amber tag on its black collar. A lamp is a radial gradient with a small halo behind it.

**People differ by clothes, hair and stance, not by face**, as in Default, each in one main enamel color with caps of others: the dude's `maroon` jacket, the neighbor's `plate` sweater, the baker's `navy` dress, the uncle's `brass` vest, the kid's `blue` tee.

**An animal is a silhouette in profile**, cut enamel parts in one body color with caps of color, its parts told apart by their shadows rather than by a gap: the wing over the belly, the near legs over the far legs in a darker tone. Its face is plain but present.

**Every figure is drawn ready to rig**, with the same parts and joints as Default's.

**The smaller forms drop the shadow and the halo and enlarge the lamp**, so the lit part still reads at 48 and 24 px: a person's small form is legs, body, the lit plate, the face and the hair; its mark the body with its lamp and the head.

## The open questions

**How much of a face Neomod's people wear.** `neomod/face.liven` draws both. Two eyes alone (A) reads as a mask on a head that large: the face is a plain round of skin with two dots, and the figure loses the attitude the stance gives it. Eyes with lids, brows and a mouth (B) carries the same deadpan Tooled's people have and holds up at 240 px. The sheets draw B on every person; A stays on `face.liven` to be pointed at.

**Whether the gray for skin is a role of its own.** `default/gray.liven` draws seven grays. The two darkest read as a dark head again; the two lightest go to the ground and lose the face's edge. `steel`, `#9ca5b1`, sits in the middle: plainly a head, plainly not a flesh color, and apart from the ground (`#dde1e6`) and from `paper` shirts and aprons. **An existing role holds it: `steel`**, which Default already lays under every style (`Style.borrowed`), so no new role is needed and a Default person loads in any look.

**Whether an animal's head turns to us.** Both styles draw the cat twice. In profile, Default's cat has room for one eye, a brow and a nose, and Neomod's for one lit eye with its slit, a brow, a nose and a mouth; both read as a cat. Turned to us, the cat gets two eyes, which in Neomod are its lit part, two green lamps, and reads more as the cast's other faces do. The drawings suggest the head turns to us for a cat, as Tooled's does, and stays in profile for the dog, rooster and flamingo, whose profile leaves room for an eye, a brow and a beak or muzzle. Both cats stay on the sheets to be chosen between.

## Neomod's skin tones, as chosen

The revised brief gives every person a skin of gray or an emoji's yellow and never a flesh color, each style's own value of the two, and leaves how far Neomod's may move from the user's gray to be settled by eye. `neomod/skin.liven` settles it.

**The gray is `#9ca5b1`, Default's `steel` unchanged.** On the slate ground (`#5f7b86`) it sits lighter than the ground and darker than the putty and cream clothes, so the face holds its edge against both, and the black eyes, brows and mouth read on it as well as they did on the warm tone. It reads plainly as a head and never as a flesh color. No nearby gray was tried because this one did not fail. Neomod's own `steel` role is a different gray, `#8d8e88`, bare metal, so `skin-gray` is written as the hex and not as the role.

**The yellow is `#ffcc4d`.** Three flat yellows were tried beside an emoji's face, which is a gradient and has no one value: `#ffcc4d`, the emoji's middle; `#ffd23c`, Tooled's `sun`, brighter and warmer; and `#f2c14e`, a little down toward the enamels. `#ffcc4d` reads most as the emoji and stays apart from the kid's brass hair and the uncle's brass vest. `#ffd23c` glares beside the cream shirts and aprons, and `#f2c14e` muddies toward the brass, so the kid's hair and face begin to run together.

Both hold at the small forms: at 48 and 24 px the head is still a lighter piece over the body in either tone. Neomod's palette now carries `skin-gray`, `skin-yellow` and `skin`, the last equal to the gray.

## The calls the brief made unseen

- **Neomod's people keep the warm `skin` tone.** On `neomod/people.liven` it is the tone that makes the shipped person read well, and the enamel palette has no neutral that sits as a face on the slate ground. The drawings keep it.
- **`dude` is the same character in both styles**: the console operator in a jacket, a shirt's V, a tie and slacks, drawn by each manner's rules. Default's is red, Neomod's maroon, and both read as the same man.
- **The study's folder is `spikes/drawing-manner/figures/`.**

The other two are not borne on by these drawings: dropping `person` as a name, which Neomod's cast has since done, and drawing Tooled's `dude` with no study.

## Points to judge

- Default's kid's paper sneakers meet into one shape mid-stride (`default/out/motion-walk.png`), with the stride already halved in both styles so the legs no longer cross.
- The flamingo's raised wing shows ground between wing and belly mid-flap (`motion-strip.png`); it reads as a wing opening.
- In Neomod, the neighbor's sweater reads as a block, the uncle's cane handle is hidden under his hand, and the kid's arms on its hips look tangled at 240.
- The Neomod flamingo is `pink`, which the palette offers as a light color rather than an enamel.

## What the engine could not draw

Nothing the figures needed. Two limits of a scene, not of a drawing, shaped how the sheets are written: a prop's use cannot take a `like`, so each person's `play` list is written out in full on `motion.liven`; and a `[[go]]`'s `use` names one use, so each figure has its own `go` for each pose. A use drawn in a smaller form rests, as the engine says (`Scene.rigNotes`), so the motion sheets draw every figure at 200 px in its full form.
