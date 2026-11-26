# Neomod's cast: the nine rigged, and the things it lacks

**Purpose:** Neomod ships a cast of nine members, none of them rigged, and has only five of the built-in cast's names, so most of what a Neomod scene uses is drawn in another style. Its cast should be rigged as the other two are and hold every name the contract has.

Its sibling is `briefs/liven-figures-brief.md`, which draws the people and animals. This brief covers everything in Neomod's cast that is not a person or an animal, and needs no study before it starts.

---

## Purpose {#purpose}

The user, after the cast arc landed: "I guess the brief didn't mention `neomod` so we didn't rig cast members for it in arc 8, eh? Can we go back and do so?" And of the member `person`: "rename this cast member one to `dude`".

---

## Evidence {#evidence}

**[F01] None of Neomod's nine is rigged.** `chat`, `clock`, `document`, `folder`, `gear`, `lock`, `person`, `robot` and `rocket` in `Sources/LivenKit/Styles/neomod/props/` hold no `[group.<name>]`, `[pose.<name>]`, `[gesture.<name>]` or `[slot.<name>]` table. **(verified by `grep`, 0 in each)**

**[F02] The cast arc was told to leave Neomod alone.** `briefs/liven-rigged-cast-brief.md`, Non-goals: a third style's cast is out, with Neomod's small cast "drawn under the neomod brief, not this one". The neomod arc landed before the rig did (`adcbe56` before `298e351`), so its nine were drawn flat. **(verified)**

**[F03] Neomod has five of the 21 names.** `clock`, `document`, `folder`, `lock` and `robot`. It lacks sixteen: the eight people and animals, and `arrow`, `check`, `cross`, `heart`, `face`, `chip`, `code` and `laptop`. Each of those is drawn from the fallback chain, Default's first (`StyleCast`). **(verified by listing the three `props/` folders)**

**[F04] Four of Neomod's members are outside the 21.** `chat`, `gear`, `rocket` and `person`. **(verified)**

**[F05] The contract is tested in two styles.** `Tests/LivenKitTests/CastRigTests.swift` holds each member's parts, slots, poses and gestures by kind for `["tooled", "default"]`, and `docs/liven.md`, "The built-in cast's rigs", lists them. **(verified)**

**[F06] `person` is named in six files.** Its prop file, Neomod's `manner.md`, `docs/neomod.md`, `docs/liven.md`, `Tests/LivenAppTests/BuiltInCastTests.swift` and `Tests/LivenKitTests/NeomodStyleTests.swift`. No example scene uses it. **(verified by `grep`)**

**[F07] `Examples/neomod.liven` uses three of the nine.** The lock, the clock and the robot at three sizes, and a pilot lamp that comes on (`CLAUDE.md`). Rigging them must leave the example drawing as it does, or the example is changed on purpose. Read from `CLAUDE.md`; the scene was not opened.

---

## Decisions {#decisions}

**[B01] Neomod's five shared members are rigged to the contract.** `clock`, `document`, `folder`, `lock` and `robot` take the same parts, slots, poses and gestures those names have in Tooled and Default ([F05]), so a scene written for one style's `folder` works in Neomod's. The user asked for the rig.

**[B02] The eight things Neomod lacks are drawn, rigged from the start.** `arrow`, `check`, `cross`, `heart`, `face`, `chip`, `code` and `laptop`, in the Neomod manner, each under its contract ([F03]). With `briefs/liven-figures-brief.md`'s eight, that leaves no name for which a Neomod scene falls back to another style.

**[B03] `person` is renamed `dude`.** The file, its `label` and the places of [F06]. The user's decision. Its face and its rig as a person are `briefs/liven-figures-brief.md`'s, which also draws `dude` in the other two styles; here it only changes its name.

**[B04] `chat`, `gear` and `rocket` stay Neomod's own, and are rigged by their kind.** They are outside the 21 ([F04]) and bind no other style, but each gets the parts its kind has: a bubble's slot, a gear's wheel that turns, a rocket's flame. A scene that names one in another style still fails as it does today.

**[B05] `neomod` joins the contract's test.** `CastRigTests.styles` gains `neomod` as each member lands, so the name contract is held by a test in three styles and not by care.

**[B06] Each member keeps the drawing it has.** Rigging the nine separates their moving parts and gives them joints; it is not a redrawing, and each is looked at alone at rest, at its three forms, beside its picture from before. Where a part must be redrawn to turn at a joint, the change is the least that does it.

**[B07] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- `face`, the emoji, is drawn in Neomod here ([B02]); it is a thing and not a person, and the rule against a drawn face is being reversed in `briefs/liven-figures-brief.md` in any case.
- `chat`, `gear` and `rocket` are not added to Tooled and Default ([B04]); say if the contract should grow to hold them, which is three members drawn twice more.
- The rename lands in this arc and not the figures' ([B03]), so that arc starts from a cast already named right.

---

## Open Questions {#open-questions}

- **Whether a lit part is a pose.** Neomod lights one part of each thing, and its example turns a lamp on ([F07]). Whether "on" is a pose every Neomod member has beyond the contract, or stays a scene's own act, is seen once the first two members are rigged; it changes nothing in the other styles either way.

---

## Non-goals {#non-goals}

- **People and animals.** `briefs/liven-figures-brief.md`.
- **Redrawing the nine** ([B06]).
- **Changing Tooled's or Default's cast.**
- **Members beyond the 21 and Neomod's own four.** The 100 new subjects are still `briefs/liven-rigged-cast-brief.md`'s.

---

## Exit {#exit}

**An arc.** Its raw material, in order: the rename of [B03]; the five shared members rigged and put under the test ([B01], [B05]); `chat`, `gear` and `rocket` rigged ([B04]); the eight missing things drawn in two batches, signs (`arrow`, `check`, `cross`, `heart`, `face`) then tech (`chip`, `code`, `laptop`), each shown alone at its three forms before the next; `docs/neomod.md`, its `manner.md`, `docs/liven.md` and `CLAUDE.md` brought up to date; `./check-frames` printing `1149 frames, 0 differ`. It can run while the figures' study is being drawn, and lands before the figures' Neomod arc.
