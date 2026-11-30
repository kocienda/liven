<!-- tug-brief: fb64998f -->
# Emoji cast: work, tools and science

**Purpose:** The emoji milestone names 87 things of a desk, a workshop, a lab and a clinic that the built-in cast lacks. They are the things an explainer reaches for most after tech, and nothing about them needs a new convention.

---

## Purpose {#purpose}

The second of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the objects of work: tools, the office, writing, paper, mail, money, science, medicine, and a few old machines.

---

## Evidence {#evidence}

**[F01] The topic is 92 members in twelve emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: tool 21, office 11, writing 8, book-paper 8, mail 5, money 4, science 7, medical 7, computer 6, phone 3, time 3, other-object 9. **(verified)** At CCM 0.5, after the naming pass, the topic is 87 members.

**[F02] The cast already holds 34 emoji of these subgroups**, which is why the counts are small: `hammer`, `wrench`, `gear`, `link`, `shield`, `folder`, `clipboard`, `calendar`, `pin`, `trash`, `bar-chart`, `line-chart`, `book`, `notebook`, `document`, `envelope`, `crate`, `coin`, `card`, `key`, `lock`, `magnifier`, `hourglass`, `stopwatch`, `watch`, `phone`, `handset` and the computer's parts. They are in the categories `things` and `tech`. **(verified in `notes/ccm/xref-m2-emoji.tsv`, the `same` rows)**

**[F03] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses. **(verified)**

**[F04] The cast's kinds already cover the topic.** A Sign has `board`, `mark` and `stand`; a Container has `back`, `tab`, `flap` and the slot `inside`; a Device has `base`, `keys`, `lid`, `case`, `back` and the slot `screen` (`Tests/LivenKitTests/CastRigTests.swift`, `kinds`). **(verified)**

**[F05] Variants and compositions that land in this topic.** On new members: `mailbox` open or closed with its flag up or down (3), `banknote` as a euro, a pound, a yen, or with wings (4). On members already in the cast: `book` open and in three colors, `folder` open, `lock` unlocked, `key` ornate, `document` with a curled corner, `calendar` spiral and tear-off, `notebook` spiral and decorated, `hourglass` running, `line-chart` falling and with a currency sign, `envelope` arriving, with an arrow and marked as e-mail, `magnifier` tilted right. Compositions: "hammer and pick", "hammer and wrench", "locked with key", "locked with pen". **(verified in the `xref` file)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B04] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets; the batches below assume about twenty.

**[B03] Each member takes the kind its row in `registry.tsv` names, and joins `things` or `tech`.** Most are Signs. A thing that opens or holds is a Container with its `inside`: `briefcase`, `toolbox`, `file-cabinet`, `file-box`, `treasure-chest`, `inbox`, `outbox`, `mailbox`, `postbox`. A machine with a face that shows something is a Device: `pager`, `fax`, `telephone`. If the groundwork's categories split `things`, the members follow it.

**[B04] Five batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-tools` (20) | `net`, `axe`, `pick`, `dagger`, `sword`, `bomb`, `boomerang`, `bow`, `saw`, `screwdriver`, `hex-bolt`, `clamp`, `balance-scale`, `white-cane`, `chain`, `hook`, `toolbox`, `magnet`, `ladder`, `shovel` |
| `liven-emoji-office` (20) | `briefcase`, `index-dividers`, `card-index`, `pushpin`, `paperclip`, `linked-paperclips`, `ruler`, `set-square`, `scissors`, `file-box`, `file-cabinet`, `outbox`, `inbox`, `mailbox`, `postbox`, `ballot-box`, `money-bag`, `treasure-chest`, `banknote`, `receipt` |
| `liven-emoji-paper` (17) | `pencil`, `nib`, `fountain-pen`, `pen`, `paintbrush`, `crayon`, `memo`, `eraser`, `ledger`, `scroll`, `newspaper`, `bookmark-tabs`, `bookmark`, `tag`, `alarm-clock`, `timer`, `mantel-clock` |
| `liven-emoji-lab` (18) | `alembic`, `test-tube`, `petri-dish`, `dna`, `microscope`, `telescope`, `satellite-dish`, `syringe`, `pill`, `bandage`, `crutch`, `stethoscope`, `x-ray`, `trackball`, `minidisc`, `floppy`, `disc`, `abacus` |
| `liven-emoji-oddments` (12) | `telephone`, `pager`, `fax`, `cigarette`, `coffin`, `headstone`, `urn`, `nazar`, `hamsa`, `moai`, `placard`, `id-card` |

The batches run one at a time within this brief.

**[B05] A variant that is a state is a pose, and lands in the batch that draws or already holds its member.** `mailbox` gets `open` and `flag-down`; `book` and `folder` get `open`, `lock` gets `unlocked`, `hourglass` its `running`. A color is the member's `paint`. A variant that is another drawing of the thing (the spiral `calendar`, the ornate `key`, the curled `document`) is a pose only where the parts allow it, and is otherwise left as a recorded variant with nothing drawn. The variants on members already in the cast are drawn in `liven-emoji-paper` and `liven-emoji-office`.

**[B06] The four compositions wait for the convention `briefs/liven-emoji-symbols-brief.md` settles.** "Hammer and pick" and "locked with key" are two members together; that brief says how two members are put together, and nothing is drawn for them here.

**[B07] A tool shows the end that does the work, and a dial reads 10:10.** These are `briefs/liven-rigged-cast-brief.md` [B18]'s rules carried on: a `screwdriver` shows its tip, a `syringe` its needle and plunger, a `microscope` its eyepiece and stage, an `alarm-clock` its bells and 10:10.

**[B08] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether the weapons are wanted.** `dagger`, `sword`, `bomb` and, in the games brief, `water-pistol`. The list pass may cut them; if it keeps them they are drawn as the rest are. This is the user's call, not a matter of drawing.
- **Whether `liven-emoji-oddments` survives the list pass.** Its funeral things and amulets are the likeliest cuts in the topic; what is left of it folds into another batch.

---

## Non-goals {#non-goals}

- **Redrawing the 34 already in the cast.** A variant may add a pose to one; its drawing stays.
- **Lucide's and SF Symbols' tools and charts**, which are m3 and m4.
- **Text on a `receipt`, a `memo` or an `id-card`.** Lines stand for writing, as `document` has them; text in a member is `briefs/liven-emoji-values-brief.md`.

---

## Exit {#exit}

**Five arcs, the first `liven-emoji-tools`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes: naming features, contract rows shown, full forms a style at a time on a `liven sheet`, the batch three across, small forms, contracts and categories.
