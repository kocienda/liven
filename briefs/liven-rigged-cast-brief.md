# The cast: the 21 redrawn rigged, then 100 more, in both styles

**Purpose:** The cast is 21 flat members in one style. Liven needs a fuller inventory, more tech above all, drawn in both `tooled` and `default` and rigged to move.

This is the last of four briefs from one sketch. It stands on all three before it: `briefs/liven-style-folders-brief.md` (a cast belongs to its style), `briefs/liven-prop-rig-brief.md` (a member carries a rig) and `briefs/liven-default-manner-brief.md` (the second style to draw in).

---

## Purpose {#purpose}

The user asked: "We need a more complete inventory of cast members that we can add to the `tooled` and `default` styles: more complete *tech* assets, like file, folders; chat bubbles; general computing devices; gadgets, hardware, and software for the Mac ecosystem; survey SF symbols and lucide icons.... what would be great to have? give me a top 100 that we can redraw in *our styles*, looking for ideas about what to draw, not how to draw it."

And on order: "we can list the inventory now, but we should wait for the rigging, and then go completely over the cast members we have now to update and rig them, and then add the remainder of the inventory as rigged from the drop."

---

## Evidence {#evidence}

**[F01] The cast today is 21 members.** `document`, `folder`, `clock`, `lock`, `neighbor`, `baker`, `uncle`, `kid`, `flamingo`, `rooster`, `dog`, `cat`, `laptop`, `code`, `robot`, `chip`, `arrow`, `check`, `cross`, `heart`, `face`, in `Sources/LivenKit/BuiltInProps.swift`, each with full, small and mark forms. **(verified)**

**[F02] Its tech is four members.** `laptop`, `code`, `robot` and `chip`, with `document` and `folder` beside them. There is no phone, no window, no chat bubble, no cursor and no server. **(verified)**

**[F03] None is rigged.** Each is a flat list of shapes (`briefs/liven-prop-rig-brief.md`, [F01]). **(verified)**

**[F04] The 100 are subjects, not sources.** The list below was drawn up from what SF Symbols and Lucide cover most heavily, from memory of the two sets; neither set was opened and counted. It is a list of ideas, as asked.

---

## Decisions {#decisions}

**[B01] The 21 are redrawn first, rigged, in both styles.** Each is gone over completely, as the user said: its moving parts separated, its parts and poses named by its class's standard list, and drawn again in `default`. This is also the proof of the rig and of the name contract before 100 more depend on them.

**[B02] The 100 are added rigged from the start.** None is drawn flat first.

**[B03] Every member is drawn in both styles under one name.** With the same params, parts and poses in each (`briefs/liven-style-folders-brief.md`, [B05]). A member is not done until both exist.

**[B04] Several asks are poses, not members.** A folder open, a lock unlocked, a bubble typing, a laptop closed and a battery low are poses of one member, which is why the list below has no "open folder".

**[B05] Hardware is a generic likeness.** A phone, a watch and earbuds are drawn as kinds of thing, with no maker's mark. The Mac ecosystem is served by the kinds of thing in it.

**[B06] The two icon sets give subjects only.** Nothing is traced or redrawn from a symbol; each member is drawn in the style's own manner from the thing itself. The user asked for this, and `docs/tooled.md` already rules out "SF Symbols standing in for a drawing".

**[B07] The 100 subjects.** The existing 21 are not repeated.

| Group | Members |
|---|---|
| Files and data (10) | file stack, archive box, trash can, clipboard, notebook, book, photo, table, database, cloud |
| Conversation (9) | speech bubble, thought bubble, thread of two bubbles, envelope, bell, megaphone, microphone, handset, paper plane |
| Devices (11) | phone, tablet, desktop computer, display, keyboard, mouse, watch, earbuds, headphones, speaker, server |
| Hardware (9) | camera, webcam, printer, router, plug and cable, memory stick, battery, game controller, goggles |
| Interface (12) | window, browser, terminal, app tile, menu, cursor, pointing hand, text field with caret, button, switch, progress bar, notification |
| Making software (9) | braces, branch, bug, wrench, hammer, gear, crate, key, puzzle piece |
| Ideas and AI (8) | light bulb, sparkle, brain, wand, eye, target, magnifying glass, rocket |
| Signs (8) | plus, question mark, warning triangle, star, flag, map pin, link, shield |
| Time, money, numbers (8) | calendar, hourglass, stopwatch, coin, card, cart, bar chart, line chart |
| Places (3) | globe, house, building |
| Hands and people (5) | waving hand, thumbs up, bust, crowd, person at a desk |
| Media and everyday (8) | play button, music note, clapperboard, sun, moon, lightning bolt, flame, coffee cup |

**[B08] The 100 land in batches by group.** Conversation, devices, interface and files come first, since tech is what the user asked for most. Each batch is drawn, looked at alone on both grounds of both styles, and approved before the next.

**[B09] The large form is approved first.** As `docs/tooled.md`, "Sizes", says for Tooled: the full form must be excellent and the small and mark forms serve it. The same holds in `default`.

---

## Calls you have not seen {#unseen-calls}

- The 100 themselves, their groups and the order of the batches are my proposal; strike, add or reorder any.
- The member names a scene writes (`speech-bubble`, `phone`) are left to each batch's arc, in the lowercase hyphenated form the 21 use.
- "Person at a desk" and "crowd" are members built from the standing people; they could instead be left to scenes.

---

## Open Questions {#open-questions}

- **Which poses each member has.** It depends on the standard lists of `briefs/liven-prop-rig-brief.md`, [B05], which the rig's spike writes. It is settled per class there and per member here.
- **Whether a slot member carries content.** A window, a browser, a terminal and a speech bubble are mostly a slot. Whether each ships with a stand-in for its content, as `code` has struck bars, or empty, waits on how slots land.

---

## Non-goals {#non-goals}

- **Drawing any member before the rig exists.** The user ruled it out.
- **Logos, trademarks and named products** ([B05]).
- **A third style's cast.** A style that lacks a member falls back to `default`'s. The one exception is `neomod`, which gets a small cast of its own before it is offered (`briefs/liven-neomod-manner-brief.md`, [B08], the user's decision on 2026-11-25); that cast is drawn under the neomod brief, not this one.
- **Likenesses of public figures.** Tooled's portraits stay a manner's own matter.

---

## Exit {#exit}

**Arcs, one a batch.** The first redraws the 21 rigged in `tooled` and draws them in `default` ([B01]). Each after it is one group of [B07] in both styles, in the order of [B08]. Every batch ends with each member drawn alone at its three forms on both grounds of both styles and looked at, the cast's tests extended to the new names, and `./check-frames` printing `1149 frames, 0 differ`.
