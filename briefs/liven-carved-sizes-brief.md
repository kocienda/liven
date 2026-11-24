# Carved: sizes, an animal's face, and a durable home for the manner

**Purpose:** Carved, Liven's drawing manner, was settled only at large sizes and lives in a spike that may be retired. This brief settles what a Carved thing is at each size, fixes what an animal's face is, and moves the rules to a place the product can rely on.

---

## Purpose {#purpose}

The manner's rules are in `spikes/drawing-manner/carved/manner.md`. Everything there was drawn at about 240 px and up with a 6 px line. The user asked for the small size to be worked out "in the manner's own style", said that "shrinking the large drawing is not the answer", and asked to see drawings before the built-in cast is drawn.

After seeing the first study the user said two things that this brief records as direction:

- "The small size is good, but also bear in mind that most of these motion graphics will be large and illustrative. Boldish images that show a few graphics at a time."
- "The cat needs a better face. Eyes and whiskers isn't enough."

The spike "may be retired later, so nothing the product needs should depend on it staying there".

This is the first of five briefs on the cast work. The others are `liven-carved-engine-brief.md`, `liven-carved-product-brief.md`, `liven-cast-making-brief.md` and `liven-wobble-brief.md`.

---

## Evidence {#evidence}

**[F01] A first size study exists.** `spikes/drawing-manner/carved/tries/small.liven` draws a lock, the neighbor, the cat and a laptop at their large size and again at 96, 48 and 24 px, on both grounds (`out/carved-small.png`, `out/carved-small-night.png`). Each small form is drawn in its own pixels, not scaled. **(verified, by drawing and looking)**

**[F02] What read well at each size.** **(verified by eye; the user called the small size "good")**

| | Large | 96 px | 48 px | 24 px |
|---|---|---|---|---|
| Line | 6 px | 4 px | 3 px | 2 px |
| Light edge | 4 px at `[3, 3.5]` | 2.5 px at `[2, 2.5]` | 2 px at `[1.5, 2]` | 1.5 px at `[1, 1.5]` |
| Marks | rows | one short row | none | none |
| Stitches and scratches | yes | none | none | none |
| Paints | two or three | two | one or two | one, plus one bare part |
| A person's face | lids, brows, nose, smirk | dot eyes, brows, smirk | dot eyes, a mouth | dot eyes on a bust |
| Name | 19 px | 10 px, reads | 7 px, marginal | none |

**[F03] The 96 px form is the large drawing with less on it; the 48 and 24 px forms are new drawings.** At 96 the silhouette and parts are the large form's. At 48 the person's head is a third of the height and the arms and torso are one silhouette; the cat has no collar. At 24 the laptop's bare case is gone and the painted screen is the outline. **(verified)**

**[F04] A full figure at 24 px is a blob; a bust is not.** Both are on the sheet side by side. The bust keeps the eyes and the hair. **(verified by eye)**

**[F05] The light edge matters more as a thing shrinks.** By night it is what separates the coal cat from the dark ground at 24 px. **(verified by eye)**

**[F06] The 48 px neighbor's mouth reads as a small smile.** The turned end of a 5 px mouth cannot say "smirk". **(verified by eye; not yet fixed)**

**[F07] The cat was redrawn with its head turned to us.** `tries/props/cat.toml` now has a body side-on and a frontal head: two ears with painted insides, two eyes each with a slit and a lid, a nose, a level mouth, and whiskers three a side. A muzzle added to the old profile head was tried first and read as a second, tiny face. The small forms in `small.liven` still use the old profile head. **(verified by eye; not yet seen by the user)**

**[F08] The other animals have less face than the cat had.** The dog, the rooster and the flamingo have a dot eye and no mouth or nose line. Whether each needs more is not yet looked at. **(read from the props; not judged)**

**[F09] Known weak spots from the spike.** The robot reads grumpy, the algorithm's plain branches vanish by night, the flamingo's head joint is awkward, and Lincoln's hat is a little narrow. **(verified by eye in earlier rounds)**

---

## Decisions {#decisions}

**[B01] Large is the manner's first register.** Most Liven graphics are large and illustrative: bold images, a few on screen at a time. A member's large form is the one that must be excellent, and it is drawn and approved first. Small forms serve it and never set its limits.

**[B02] A member has up to three forms: full, small and mark.** Full is the large drawing, and it sheds its marks, stitches and scratches as it is used smaller, down to about 96 px. Small is a separate drawing for about 32 to 72 px. Mark is a separate drawing for about 24 px. This follows [F03]: one drawing cannot shed its way to 48 px, because the proportions change.

**[B03] The line and the edge by size are the table in [F02].** 6, 4, 3 and 2 px for the line; the edge a little over half the line, offset by about half the line.

**[B04] What a small form keeps.** The silhouette, one bare part, and one or two paints. It drops marks and stitches first, then inner detail, then the face. The rule that a thing is never all paint holds at every size.

**[B05] A person's head grows as the figure shrinks, and at mark size a person is a bust.** Per [F03] and [F04].

**[B06] A small face never smiles.** At 96 px a face has dot eyes, brow strokes and the smirk. At 48 px it has dot eyes and a flat mouth, or no mouth; the turned end is dropped, per [F06]. At 24 px it has dot eyes only.

**[B07] A name is drawn at 96 px and above, never below.** At 96 px it is 10 px tall. Per [F02], 7 px is not reliably readable.

**[B08] An animal is emotionless, not faceless.** Its face has at least eyes, a nose and a mouth, with ears where the animal has them, all level and deadpan. A body in profile may carry a head turned to us, as the cat's now does, when the profile leaves no room for a face.

**[B09] The manner's rules move to `docs/carved.md`.** The spike stays as reference and nothing in the product reads from it. The moved document gains two sections: sizes ([B01] to [B07]) and an animal's face ([B08]).

---

## Calls you have not seen {#unseen-calls}

- The three forms are named `full`, `small` and `mark`; rename them in [B02] and the engine brief follows.
- The ranges are about 96 px and up for full, 32 to 72 px for small, and 24 px for mark; they came from one study of four things and can move.
- The rules' new home is `docs/carved.md`; name another path in [B09] to change it.
- The cat's head is turned to face us while its body stays side-on ([F07]); say so if a profile head with more features is wanted instead.

---

## Open Questions {#open-questions}

- Do the dog, the rooster and the flamingo need more face ([F08])? It needs the user's eye on a redrawn sheet.

---

## Non-goals {#non-goals}

- **No engine or app change.** Forms, scaling lines and the light edge as engine keys are `liven-carved-engine-brief.md`.
- **No built-in cast.** That is `liven-carved-product-brief.md`.
- **Shrinking the large drawing.** Rejected by the user and by [F03].
- **A small form for everything in the spike.** The study covers a handful; the cast's own forms are drawn in the product brief.

---

## Exit {#exit}

An arc, mostly drawing, with the user looking at stills before it lands.

- Fix the 48 px face ([B06]) and redraw the small cat forms with the turned head.
- Look at the dog, the rooster and the flamingo for [B08], and at the weak spots in [F09]; redraw what fails.
- Draw both grounds and show the user.
- Write the sizes and the animal's face into the manner, and move it to `docs/carved.md` with its tables and its "does not do" list intact.
