<!-- tug-brief: 4e1ff223 -->
# Default is one manner: the flat illustration it has become

**Purpose:** Default's first members are bold geometric tiles and everything drawn since is a detailed flat illustration, so the cast has two manners in it and its written rules describe the one that was left behind. The user wants one, the later one.

This is the third of three briefs written from the assessment of the cast on 2026-11-28, after `briefs/liven-cast-sheet-brief.md`, whose sheet command this one's drawings are judged on.

---

## Purpose {#purpose}

The user, on 2026-11-28: "Default needs *one* manner as well." And: "Default should be much like it is. I think we should move away from the bold clock and folder designs."

---

## Evidence {#evidence}

**[F01] Default has two manners in it.** The `clock` is four quarter tiles whose gaps are its hands; the `folder`, `lock`, `document` and `face` are a few large pieces on a grid. Beside them the `stopwatch`, `cart`, `coin`, `camera`, `house` and every person, animal and plant are true silhouettes with small features. The five read as another set. **(verified by eye on sheets of all 160, `/tmp/castaudit/default-0.png` to `default-3.png`)**

**[F02] The written manner is the old one.** `docs/default.md`, rule 1: "A thing is a few flat pieces. Each piece is a square or rounded tile, a round, a half or quarter round, a pill, or a tile with a corner cut on the diagonal. At 240 px a piece measures 54, 114, 174 or 234 px across: whole cells of the 60 px grid less the gap." Almost no member drawn since the first cast is built so. **(verified in the text and on the sheets)**

**[F03] The review rounds already reversed part of it.** Rule 2 now reads "The gap is the only line, and it parts things, never one body", written after the user's review of the tech members; the sections "Devices", "The interface" and "People and animals" were added then, and say a figure "is cut shapes of what it wears and what it is, never pills". So the text holds both manners at once. **(verified in `docs/default.md`)**

**[F04] The later manner is consistent across 150 members.** No line, no shadow, no gradient; a true silhouette; a body's parts touching and told apart by tone; neutral bodies in `paper`, `steel` and `graphite` with one signal color, `blue` most often; living things in their own colors. **(verified by eye on the sheets; `DefaultStyleTests` holds the absence of `stroke` and `edge`)**

**[F05] Default's labels are hard to read.** The label is painted in `letter`, a dark gray, and the ground was darkened to `#66524E` in `9fb3f8d`, so the names under the members are low in contrast. **(verified on the sheets; the role read from `default/style.toml`, `[label]`)**

**[F06] Default's skin is gray on a ground now close to it in value.** A person's default skin is `skin-gray`, steel, and with the darker ground the people are the dullest part of the sheet. The user chose gray as Default's default on 2026-11-26, before the ground changed. Whether it still serves is a matter of the user's eye, and is not a finding of fault.

**[F07] Half of Default's outlines are also Neomod's.** 480 of its 957 distinct path outlines are in Neomod's files to the character. `briefs/liven-neomod-jaunt-brief.md` moves Neomod away, so Default need not move for the two to differ. **(verified by comparing `d` values)**

**[F08] Other members may be of the old manner in part.** The `check`, `cross`, `plus` and `question` stand on graphite discs and the `arrow` is two pieces; they are bold but not out of place. The `file-stack` and `photo` sit between. Only the five of [F01] were plainly of the other set to my eye; the user's may find more.

---

## Decisions {#decisions}

**[B01] Default is the flat illustration.** The user's decision: "much like it is". The manner of the 150 is the manner ([F04]), and the tile-and-grid manner is retired.

**[B02] The rules are rewritten to say what Default is.** `docs/default.md` is made one text for one manner:

- No line, no shadow, no gradient.
- A true silhouette at the thing's real proportions. The rule of pieces measured on a 60 px grid goes.
- One whole body, its parts touching and told apart by tone. The gap parts separate things only.
- Neutral bodies with one signal color; living things in their own colors.
- Features few and plain: the one that names the thing, drawn simply.

The sections on devices, the interface, people, animals and plants stay, brought into line where they still speak of tiles. The palette, the ground and the label are as they are but for [B05].

**[B03] The five old-manner members are redrawn.** The `clock`, `folder`, `lock`, `document` and `face`, as the user asked: "move away from the bold clock and folder designs". Each keeps its contract row in `CastRigTests`, its params, parts, slots, poses and gestures, and is drawn as its neighbors are: the clock a round dial with ticks and two hands at 10:10, as the `stopwatch` and `watch` are.

**[B04] They are judged on a sheet among twenty neighbors.** Drawn by `liven sheet` (`briefs/liven-cast-sheet-brief.md`, [B01]) beside the things they stand nearest to in the Cast panel, the `stopwatch`, `calendar`, `file-stack`, `notebook`, `archive`, `clipboard`, `trash` and the rest of `things`. They pass when the user cannot pick the five out.

**[B05] Default's label is readable on its ground.** Its color is changed to one that holds against `#66524E`, checked on the second ground too ([F05]).

**[B06] The user is shown the sheet and asked what else is of the old manner.** Before the rules are written the whole of Default is put in front of the user once, with the five redrawn, to name any other member that still reads as the old set ([F08]). Those are redrawn in the tuning round, not here.

**[B07] This is a spike that lands.** Unlike Neomod's, the question here is small and the answer already chosen, so the five are redrawn in the cast itself, in `default/props/`, and the rules land in `docs/default.md` and its carried copy. `Examples/default.liven` and any test that reads a redrawn member's shapes are brought along.

**[B08] The other styles' five are not touched.** Tooled's are as the user approved them, and Neomod's `clock`, `folder`, `document` and `lock` are among the members the user loves (`briefs/liven-neomod-jaunt-brief.md`, [B02]).

**[B09] The smaller forms follow the rule of two.** A redrawn member's small form is drawn only where its full form fails shrunk to 48 px, by `briefs/liven-cast-sheet-brief.md`, [B07]; the forms it has are otherwise left as they are until that brief's spike has been answered.

**[B10] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether gray is still Default's skin.** With the darker ground the gray people are dull ([F06]). The user chose gray; the sheet of [B06] is where they see it again and say whether it stands.
- **How bold a sign stays.** The discs under `check` and `plus` are of the older manner in spirit and read well ([F08]). Whether a sign keeps its disc is the user's to say on the same sheet.

---

## Non-goals {#non-goals}

- **Bringing back the tile manner**, or keeping it for some members. Rejected by the user.
- **Redrawing the 150.** They are the manner.
- **Making Default unlike Neomod by changing Default** ([F07]).
- **A new palette or ground.** The ground was moved by the user in `9fb3f8d` and stays.

---

## Exit {#exit}

**An arc, `liven-default-one-manner`**, opened after `liven-cast-sheet` has landed. It redraws the five of [B03] in `default/props/`, shows them on a sheet among their neighbors and then the whole of Default ([B04], [B06]), and stops for the user's eye; fixes the label ([B05]); rewrites `docs/default.md` and its carried copy as one manner ([B02]); and records what else the user named for the tuning round. It ends with the cast's tests green and `./check-frames` printing `1149 frames, 0 differ`. It can run beside `liven-neomod-jaunt`, which draws only under `spikes/` and in `docs/neomod.md`.
