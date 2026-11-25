# Tooled: one look, on a darker ground

**Purpose:** Tooled ships as two looks, `tooled` and `tooled-night`. It should be one look, with no night variant at all, and that one look wants a better ground for general use, with the cast's colors rebalanced to be bold and bright against it.

This is inserted ahead of `briefs/liven-prop-rig-brief.md` and `briefs/liven-rigged-cast-brief.md`: the styles are refined before the rig and the cast are built on them. Its sibling is `briefs/liven-neomod-manner-brief.md`.

---

## Purpose {#purpose}

The user asked, before committing to the rigging and the build-out:

- "The `tooled` style needs to have *one* variant, not two. No *night* variant at all. We must remove this."
- "I want to run a short spike on the `tooled` style to see if we can arrive at a *better background* for general purpose use: Let's go with hsb(34,45,35) as a start, and then rebalance the cast colors to be *bold and bright* against that, and maybe make the cast member *shadows* a little less bright."

---

## Evidence {#evidence}

**[F01] The two looks differ in three values.** `Sources/LivenKit/Styles/tooled/style.toml` and `style-night.toml` are the same palette, `[drawing]` table and `[label]` rule. Only the ground (plain `#d39a55` by day; `#1c1c1e` dotted in `#3a3a3c` at 40 px by night), `letter` (`#55300f`; `#f6efe0`) and `edge` (`#f7dcaa`; `#9a7448`) differ, and each names the other as its `twin`. **(verified)**

**[F02] A second look is a style folder's ability, not Tooled's.** `StyleFolder` (`Sources/LivenKit/StyleFolder.swift`) reads `style-night.toml` as the look `<folder>-night` for any folder that has the file, and a folder without it has one look. `briefs/liven-default-manner-brief.md`, [B01], gives `default` a twin by this means. **(verified)**

**[F03] Tooled's two palettes are what every other style borrows from.** `Style.borrowed` and `Style.underlay(night:)` in `Sources/LivenKit/Style.swift` lay the fallback cast's palette under every style, the night look's on a ground darker than 0.5 lightness and the day look's on a lighter one. That is where a scene in `default`, whose ground is `#1c1c1e`, gets the cream `letter` and the dim `edge` a built-in member is drawn with. **(verified)**

**[F04] The names load by a table.** `Style.formerNames` maps `carved` to `tooled`, `carved-night` to `tooled-night` and `liven` to `default`. **(verified)**

**[F05] The night look is named in about thirty files.** The engine (`Style.swift`, `StyleFolder.swift`), the app's logic (`Styling.swift`, which offers `tooled-night` as a built-in look and makes the Day and Night switch from `twin`; `Library.swift`), `docs/liven.md` (12 mentions), `docs/tooled.md` and its carried copy `manner.md`, `CLAUDE.md`, `Examples/wobble.liven` (a comment), and fourteen test files, `TooledStyleTests` (12), `StylingTests` (10) and `MannerInstructionsTests` (5) the heaviest. Counted by `grep`. **(verified)**

**[F06] The app draws a member alone on two grounds.** `Manner.day` and `Manner.night` are the style folder's lightest and darkest looks (`StyleFolder.swift`), which a prop's window offers as Light and the assistant's instructions use when they say to draw a member "alone on both grounds". With one look in the folder both names are that look. Read from `StyleFolder.swift` and the description in `CLAUDE.md`; the app's behavior with one look was not run.

**[F07] The proposed ground is `#594831`, and four of Tooled's colors sink into it.** hsb(34, 45, 35) is rgb(89, 72, 49). Contrast against it, worked out from the hex values and not yet drawn:

| Color | Value | Contrast with `#594831` |
|---|---|---|
| `line` | `#55300f` | 1.3 : 1 |
| `cobalt` | `#2a55c4` | 1.3 : 1 |
| `walnut` | `#8a5630` | 1.4 : 1 |
| `coal` | `#33291f` | 1.6 : 1 |
| `barn` | `#cf3b2b` | 1.8 : 1 |
| `leaf` | `#2e9457` | 2.3 : 1 |
| `hide` | `#d39a55` | 3.6 : 1 |

A bare cut line on the ground (a tube's stroke, a name in `line`) all but vanishes, and a cobalt, walnut or coal part is held off the ground by its light edge alone. This is the case for the rebalance, in numbers.

**[F08] The ground is a dark one.** Its lightness is about 0.27, so by [F03] it takes what is now the night underlay, and Tooled on it reads as `tooled-night` does today, "pieces of hide lying on it", rather than as things "tooled into" a ground the color of `hide` (`docs/tooled.md`, "Two grounds, one drawing"). **(verified by arithmetic)**

**[F09] Tooled has no shadow.** `[shadow] alpha = 0.0` in both looks, and rule 1 of `docs/tooled.md` rules shadows out. The one thing drawn offset behind a member is the light edge, `edge`, at the style's `edge_offset` and `edge_tone`. **(verified)**

**[F10] No posted Short is drawn in Tooled.** The Shorts' looks are `tug` and `paper` (`Presets/tug/`). Inferred from the layout; `./check-frames` confirms it.

---

## Decisions {#decisions}

**[B01] Tooled has one look.** `tooled-night` goes: `style-night.toml` is deleted, `style.toml` names no `twin`, the app offers one Tooled look, and no text says "day" and "night" of Tooled. The user settled this.

**[B02] Only Tooled's night look is removed.** A style folder may still hold `style-night.toml`, a style may still name a `twin`, and the app's Day and Night switch stays for a style that has one ([F02]). The user named Tooled's variant, and `default` is briefed to have two.

**[B03] The one look's ground is a darker hide, starting at hsb(34, 45, 35).** `#594831` ([F07]) is where the spike starts, not where it must end. The user gave it "as a start".

**[B04] The paints are rebalanced to be bold and bright against that ground.** Every paint is looked at on it and moved until it holds its weight; [F07] says `line`, `cobalt`, `walnut` and `coal` need it most. The palette is still one palette, the same role names, so no member's file changes.

**[B05] The light edge is drawn a little less bright.** "Shadows" is read as the light edge ([F09]): its color, its `edge_tone`, or both, come down until it lifts a thing off the ground without glaring.

**[B06] A spike settles the values before anything shipped changes.** It lives in `spikes/drawing-manner/tooled-ground/`, with its own copy of the style and the shipped cast drawn through it, and is settled by eye as Tooled was: the cast's full forms, the size study at 96, 48 and 24 px, the people, and a motion strip for wobble, each beside today's `tooled` for comparison. Prose and contrast ratios cannot settle a look.

**[B07] One arc ships the removal and the new values together, after the spike is approved.** Removing the night look alone would leave every dark-ground style borrowing the day look's `letter`, `#55300f` on `#1c1c1e` ([F03]), and would turn every `tooled-night` scene light for the length of time between two arcs. Landing both at once means a scene changes once.

**[B08] `tooled-night` and `carved-night` stay names that load.** They join `Style.formerNames` as `tooled` ([F04]), so a scene that names either opens and draws in the one look. It is not the picture it was; that is the removal, said openly.

**[B09] One palette is laid under every style.** With one Tooled look there is one underlay, so `Style.underlay` no longer chooses by the ground's lightness ([F03]). What a light-ground style then gets for `letter` and `edge` is an open question below.

**[B10] The tests that hold the night look are changed in the open.** They assert a decision this brief reverses: those about `tooled-night` as a look, a twin and a built-in offer are deleted or rewritten to hold one look, and the arc's record says so. Tests of the twin mechanism itself move to a fixture style folder with two looks, since the guarantee stands ([B02]).

**[B11] The reference and the manner say one ground.** `docs/tooled.md`, "Two grounds, one drawing", its palette table and its opening paragraph, the carried `manner.md`, `docs/liven.md`, `CLAUDE.md`, the comment in `Examples/wobble.liven`, the prop instructions' "on both grounds", and `briefs/liven-rigged-cast-brief.md`'s "both grounds of both styles" are brought to one Tooled ground.

**[B12] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ` ([F10]). Tooled's own pictures change on purpose.

---

## Calls you have not seen {#unseen-calls}

- "Shadows" is read as the light edge ([B05]); if a real cast shadow was meant, say so, since Tooled has none today and adding one changes rule 1.
- The spike runs before the removal, and one arc ships both ([B07]); the request listed the removal first. To remove the night look at once, say so, and the arc gives `tooled` a stand-in `letter` for dark grounds until the spike lands.
- A scene naming `tooled-night` loads `tooled` rather than being refused ([B08]).
- The spike's folder is `spikes/drawing-manner/tooled-ground/`; `spikes/drawing-manner/tooled/` is taken by an earlier study.
- The spike keeps today's plain ground pattern, no dots; say if the dotted ground should be tried on the new color.

---

## Open Questions {#open-questions}

- **Whether `hide` moves.** On the new ground `hide` is no longer the ground's color ([F08]), so rule 3's "bare hide" becomes a light tan piece on a dark one. The spike shows whether `hide` stays `#d39a55`, brightens, or whether a second role is wanted for the ground. The user decides by eye.
- **What a light-ground style borrows.** A style with a light ground and no `letter` of its own would draw a member's name in Tooled's one `letter`, which is light ([B09]). Either such a style must say its own `letter` and `edge`, and `liven check` names the lack, or the engine works a readable one out from the ground. Reading which carried and preset styles are light and lack `letter` settles how much it matters; the arc does that first.
- **Whether `line` lightens or names stop using it.** A name in `line` cannot be read on the new ground ([F07]). `letter` already exists for names; whether the cut itself also changes color is the spike's to show.

---

## Non-goals {#non-goals}

- **Removing day and night from Liven.** Only Tooled loses its second look ([B02]).
- **Changing Tooled's rules or redrawing its cast.** The members' files stay as they are; only the style's values move. Redrawing is `briefs/liven-rigged-cast-brief.md`.
- **Keeping the old day look under another name.** One variant was asked for; a `tooled-day` kept for old scenes is a second variant.

---

## Exit {#exit}

**A design spike, then an arc.** The spike is `spikes/drawing-manner/tooled-ground/`: the candidate style, the sheets of [B06] drawn from the shipped cast, and short notes giving the values tried and the ones approved. The arc is opened on this brief revised with those values, and lands, in this order: the approved ground, palette and edge in `Sources/LivenKit/Styles/tooled/style.toml`; `style-night.toml` and `twin` removed, with the former names of [B08]; the single underlay of [B09] and its answer for light grounds; the app's built-in offer and a prop window's ground; the tests of [B10]; then the texts of [B11]. It ends with the cast drawn alone at its three forms and looked at, and `./check-frames` printing `1149 frames, 0 differ`.
