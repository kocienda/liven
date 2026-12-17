# <Part>

**Region:** <`parts/<region>.map.md`, row <n>, or "none"> · **State:** <the step it is at, or "<step>, for the user", or "done"> · **Sits on:** <the batons of the parts beneath it> · **Next asks the user at:** <step>

## The charter

We make high-quality, fully rigged puppets of people and animals, seen from any view and animated. Each component is one model, flexible and parameterized; a person, a creature and a named individual are each a setting of it. Each is built **from the inside out**: bone, then cartilage and muscle, then skin, and whatever moves is moved by a muscle pulling on bone, cartilage or skin. It is a caricature of the anatomy and never a copy of it: an inner piece is there only because it makes a form seen on the surface or drives a motion, the least that moves as the real thing moves. A model is sculpted a step at a time, by math and procedure within what the engine can do, toward a naturalistic result. Every step is measured by one question: **shown cold, with no caption, does the picture look like the real thing?** Large forms come first. A step that improves a number while that answer is still no has not moved the work. Where the engine or an earlier part is in the way, it is changed, not worked round.

## 1. Gather

**The photographs on hand.** One row a view, an end of the range, a motion at its full end, or a creature.

| Row | Folders, a run each | How many chosen | From (domains) |
|---|---|---|---|
| | `scratch/<part>/photos/<row>/<run>/`, each with the tool's `manifest.md` | | |

**The layers,** inside out, six rows at most. Only what makes a form seen on the surface.

| Layer | What is there | The form it makes on the surface | Source |
|---|---|---|---|
| bone | | | |
| cartilage | | | |
| muscle and fat | | | |
| skin | <its depth over each of the above, and where it is tied down> | | |

**The movers,** one row a motion a stranger would notice, six at most.

| Motion | The muscle | Pulls from, to | What the surface does | Source |
|---|---|---|---|---|
| | | <fixed end on bone, to the cartilage, skin or bone it moves> | | |

**Not found:** <what was sought and not found, and the best guess taken>

→ *Next must know:* · *Serves the charter by:*

## 2. Look

**The reference set.** One row a view.

| View | Photograph | What it shows plainly |
|---|---|---|
| | `scratch/<part>/pairs/…`, chosen from Gather's | |

**The large forms,** three to seven, in plain words, largest first: what each is, where it starts and ends, and which row of Gather's layers makes it.

**The motions, seen.** One row each of Gather's movers.

| Motion | Photographs, at rest and at its end | What the surface does, in one plain line |
|---|---|---|
| | | |

**The ends of the range:** the two or three ways real ones differ most, each with a photograph.

**The creatures.** One row each; the same model at other settings.

| Creature | Photograph | What differs from a person, in one plain line |
|---|---|---|
| | | |

→ *Next must know:* · *Serves the charter by:*

## 3. Measure

Ten rows at most: the numbers that say the whole shape.

| Proportion | Ruled between, in which view | Plain | Range | Read on |
|---|---|---|---|---|
| | | | | <how many photographs> |

**The contours.** One row a view: the outlines of its large forms, traced as points.

| View | Photograph | What is traced | Unit and origin | File |
|---|---|---|---|---|
| | | | | `scratch/<part>/contours/<view>.txt` |

**The motions.** One row each: how far it goes.

| Motion | Ruled as | At rest | At its end | Read on |
|---|---|---|---|---|
| | <an angle or a ratio, between what, in which view> | | | |

**The creatures.** One row each: where it sits on the same measures, and any form or motion a person does not have.

| Creature | The measures that take a person to it | A form of its own |
|---|---|---|
| | | |

→ *Next must know:* · *Serves the charter by:*

## 4. Visualize

**The maquette:** `notebooks/<part>/maquette/…` · **The aim folio:** `notebooks/<part>/…` · **The judge sheet:** `scratch/<part>/out/aim/judge.png` · **Proportions read on it:** <each against its range> · **The user:** <approved, with the date, or the faults given>

**The list,** eight statements at most, with the last cold look's answer to each, as given.

**What the aim commits us to,** six lines at most: the layers, the forms, the measures, what moves and what pulls it.

→ *Next must know:* · *Serves the charter by:*

## 5. Design

**Not again.** One line for each earlier attempt at this part: how it was built and why it failed.

**What stands there now:** kept, changed, removed.

**The stack,** inside out. One row a piece: everything the part is made of, and nothing that neither makes a form nor drives a motion.

| # | Layer | Piece | Why it is there: the form it makes, or the motion it drives | Stands now, or to build |
|---|---|---|---|---|
| | | | | |

**The construction,** as numbered lines, in the stack's order, and within a layer the large form first. Each line: which piece and which form of the folio, as what surface, written from what, seated on which piece beneath it.

**The movers.** One row a motion of section 3.

| Motion | The muscle, a piece of the stack | From, to | What it carries: the part that turns or slides, and the skin that goes with it | Param, rest to full |
|---|---|---|---|---|
| | | | | |

**The measures.** Each of section 3: the line it moves, its param, plain value and range.

**The creatures.** One line each: how this construction reaches it by measures alone. A form only a creature has is a line of the one construction, turned off for a person.

**What it leans on.** One row for each engine capability or earlier result.

| Leans on | Shown working on | Or must change |
|---|---|---|
| | `scratch/<part>/small/…`, with its numbers | |

**The user:** <approved, with the date, or the faults given>

→ *Next must know:* · *Serves the charter by:*

## 6. Block

**The passes,** one line each: what it did, the paired look's answer, kept or taken out, and a kept pass's cold look's first fault.

**The sheet:** `scratch/<part>/out/…/judge.png`, the person, a row a view: the model, the folio's drawing, the photograph · **Under the skin:** `…/under.png`, the part with its skin off beside the folio's layers · **Alone:** `…/alone.png`, the model with nothing beside it · **Proportions on the model:** <each against its range> · **The parts that will move:** <each mover's carried part, in place and at rest> · **Cold look:** · **The user:**

→ *Next must know:* · *Serves the charter by:*

## 7. Refine

One row a pass.

| Pass | The fault a stranger would see | The layer it starts in | What was done, and the line of the construction | Paired look | Kept | Cold look of a kept sheet, as given |
|---|---|---|---|---|---|---|

**The end:** two cold looks of the last kept sheet, each as given · **Left standing:** <what they still named, not chased> · **Captionless look:** <the stranger's sentence>

→ *Next must know:* · *Serves the charter by:*

## 8. Vary

**The measures and their limits** · **The range sheet:** · **Cold look:** · **Captionless looks,** the person and each creature: · **The user:**

**The motions.** One row each of section 5's movers, driven by its muscle and by nothing else.

| Motion | Its sheet: rest, half, full, beside the photographs | The numbers at full | Cold look |
|---|---|---|---|
| | | | |

**The creatures.** One row each, set by its measures and never by a special case; one that cannot be reached sends the baton back to Design.

| Creature | Sits on | Its sheet, beside its photograph | Cold look |
|---|---|---|---|
| | <its skull and frame, or "waits on" them> | | |

→ *Serves the charter by:*

## 9. Close

**Tests and the standing gate** · **The lesson, and the page it was placed in** · **What this part assumes about work not yet done** · **Creatures that wait, and on what**

## Sent back

<date: from which step to which, and why, one line each>

## Appendices

<the longer notes, studies, readings and scratch folders, one line each saying what is in it>
