<!-- tug-brief: 2628cb93 -->
# Neomod as the default style

**Purpose:** Drop the `default` style and its Default manner entirely, and make `neomod` the style Liven picks when nothing else is chosen, keeping its own name.

---

## Purpose {#purpose}

The user: "Let's drop the default style entirely. Let's promote neomod to be the default style, while keeping its name. It simply becomes the default by virtue of it being the style that is selected automatically when you create a new document. Update everything in the app. Delete the default resources. Update the `notes/ccm/`."

Liven carries three drawing manners, Default, Tooled and Neomod. Today Default is the fallback: File ▸ New writes `default`, a missing style is drawn in it, its cast heads the fallback chain, and its manner is what the assistant is told for a style with none of its own. After this work only Neomod and Tooled remain, and Neomod takes every one of those places.

---

## Evidence {#evidence}

**[F01] One list decides the fallback.** `StyleCast.fallbacks = ["default", "tooled"]` in `Sources/LivenKit/StyleFolder.swift`. `StyleCast.fallbackFolder` is the first of it with a `props/`, `Style.fallbackLook` (`Style.swift`) is that folder's name, and `Manner.fallback` is that folder's manner. What New writes (`CanvasSizes.newSceneStyle`), a missing style's stand-in (`Style.load`), a cast member opened alone (`CastMemberDocument`), and `AnthropicAPI`'s day and night looks all read through these. **(verified)**

**[F02] Neomod is kept out of the chain today.** `CLAUDE.md` and `NeomodStyleTests` record that a scene in `neomod` draws its own cast before the chain's and that the folder itself is never in the chain (`neomod.folders == ["neomod", "default", "tooled"]`). Neomod's `props/` holds all 166 built-in names, the same count as `default/props/` and `tooled/props/`. **(verified)**

**[F03] The underlay names Default separately.** `StyleCast.underlayOrder = ["tooled", "default"]` lays Tooled's whole palette under every style, then Default's own roles `paper`, `steel`, `graphite` and `signal`. Neomod already has `steel`. Nothing in `Styles/tooled`, `Styles/neomod`, `Styles/liven` or `Presets/` paints with `paper`, `graphite` or `signal`. The `"paper"` hits in `Examples/` are the `tug` preset's style name or Default's `rocket.toml`, not uses of the role. **(verified)**

**[F04] Default's files.** `Sources/LivenKit/Styles/default/` (`style.toml`, `manner.md`, `manner.toml`, `starter.toml`, `props/` of 166 members), `docs/default.md` (the source of `manner.md`, held equal by a test), `Tests/LivenKitTests/DefaultStyleTests.swift`, `Examples/default.liven` with `Examples/props/rocket.toml` and `gear.toml` (Default cast members used by no other example; `neomod.liven` only mentions them in a comment), and `spikes/drawing-manner/default/`, reference sheets nothing reads. **(verified)**

**[F05] Code and tests that name `default` as a style.** `StyleFolder.swift:101` sorts `default` first among the looks offered. `BuiltInCastMembers.swift` names `default/props/` first. The `ClaudeCode` instructions say "The cast falls back to Default". Tests assert `default` as the fallback or loop over three manners in `StyleFolderTests`, `StyleCastTests`, `StyleUnderlayTests`, `NeomodStyleTests`, `MissingStyleTests`, `CastSheetTests`, `BuiltInCastMembersTests`, `CastRegistryTests`, `AnimaticTests`, `ReferTests`, `CarriedStyleRemovedTests`, `CanvasSizesTests`, `StylingTests`, `LibraryTests`, `DroppingTests`, `SharingTests`, `CastListingTests`, `CastMemberDocumentTests`, `BuiltInCastTests` and `ClaudeCodeTests`. The `"default"` hits in `AISettings`, `AnthropicAPI`'s `fallbacks`, `Behaviors` and `CastMemberPanes` are model choices and param defaults, and have nothing to do with the style. **(verified, by grep; the full list of strings is for the arc to finish)**

**[F06] Examples written in `default`.** `animals.liven`, `breakdown.liven`, `flora.liven`, `garden.liven`, `series/show.liven` and `default.liven` set `name = "default"`. **(verified)**

**[F07] Docs and notes.** `docs/liven.md` names Default about 23 times, `CLAUDE.md` 4, `docs/neomod.md` 3 and `docs/tooled.md` 2. Under `notes/`, only `notes/complete-cast-milestones.md` names the manners: line 30 (the m1 count "in `tooled`, `default` and `neomod`"), 169 ("the three manners") and 282 ("The three manners differ by paint…"). None of the tables in `notes/ccm/` has a column for a manner. **(verified)**

**[F08] A scene naming a style that is gone has a path already.** `Style.load` draws a name a scene writes and that is found nowhere in `fallbackLook`, leaves the file untouched, and puts `Style.missingNote` in `liven check`'s summary and the app's bar. `Style.formerNames` maps a renamed look (`carved` → `tooled`) and suppresses that note. **(verified)**

---

## Decisions {#decisions}

**[B01] Neomod heads the fallback chain: `StyleCast.fallbacks = ["neomod", "tooled"]`.** This one change makes `Style.fallbackLook`, `Manner.fallback`, New's style, the missing-style stand-in, a lone cast member's ground and the assistant's fallback manner all answer `neomod` ([F01]). Neomod's folder joins the chain it was kept out of ([F02]); since it holds every built-in name, Tooled is reached only for a name Neomod lacks. This reverses the decision that made Default the fallback, and the docs and tests that record that decision say so.

**[B02] `StyleCast.underlayOrder = ["tooled", "neomod"]`.** Neomod takes Default's place as the second palette laid under every style, so a member drawn in Neomod's roles loads in any look. Default's `paper`, `graphite` and `signal` leave the underlay; nothing carried paints with them ([F03]). `./check-frames` must still print `1149 frames, 0 differ`.

**[B03] A scene naming `default` takes the missing-style path, with no former-name alias.** It is drawn in `neomod`, its file is untouched, and `liven check` and the app's bar show the note ([F08]). Default was dropped, not renamed into Neomod, and the two look nothing alike, so a silent alias would hide a real change. A stored New-style setting of `default` (as `liven` already does) reads as the fallback.

**[B04] Delete Default's resources whole.** Delete everything [F04] lists: `Styles/default/`, `docs/default.md`, `DefaultStyleTests.swift`, `Examples/default.liven` with `props/rocket.toml` and `props/gear.toml`, and `spikes/drawing-manner/default/`.

**[B05] The app offers `neomod` and `tooled`, Neomod first.** `StyleFolder`'s ordering puts `neomod` first, and every caption, instruction and tool description that names Default says Neomod or "the fallback" instead: `ClaudeCode`, `AnthropicAPI`'s `write_member` and `draw_cast_member`, `CastMemberDocument`, `CanvasSizes` and `BuiltInCastMembers`.

**[B06] Examples move to `neomod`.** `animals`, `breakdown`, `flora`, `garden` and `series/show` change `default` to `neomod`. `neomod.liven`'s comment about the Default rocket and gear goes.

**[B07] Tests follow the decision.** Every loop over three manners becomes two, and every assertion that the fallback is `default` asserts `neomod`, with the chain `["neomod", "tooled"]` and a `neomod` scene's folders `["neomod", "tooled"]`. These tests change because [B01] is reversing an earlier decision, and the commit says so.

**[B08] Docs and notes become two manners.** `CLAUDE.md`, `docs/liven.md`, `docs/neomod.md` with its `Styles/neomod/manner.md` copy (held equal by a test) and `docs/tooled.md` drop Default and name Neomod the fallback. `notes/complete-cast-milestones.md` goes from three manners to two at the lines [F07] names. The `notes/ccm/` tables do not change, since none of them names a manner.

---

## Non-goals {#non-goals}

- **Renaming `neomod` to `default`.** The user wants Neomod to keep its name; it is the default only because it is chosen when nothing else is.
- **A `default` → `neomod` former name.** Rejected in [B03].
- **Touching `liven/`.** The old dark look, loaded by name and never offered, stays as it is.
- **Editing old briefs.** The briefs that built Default are the record of that work and stay as written.

---

## Exit {#exit}

An arc. A likely order: change the engine's lists ([B01], [B02]) and its tests; delete Default's files ([B04]); then the app's wording and its tests ([B05], [B07]); the examples ([B06]); and the docs and notes ([B08]). It ends with `swift test` green and `./check-frames` at `1149 frames, 0 differ`.
