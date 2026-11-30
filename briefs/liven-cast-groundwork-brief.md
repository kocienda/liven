<!-- tug-brief: e0a17b0e -->
# Cast groundwork: a true list, the cast's own names, and batches side by side

**Purpose:** The list of the built-in cast says things that are no longer so, the emoji milestone's 897 names are the source's words, and adding a member means editing files every batch shares. All three are put right before any emoji member is drawn.

---

## Purpose {#purpose}

Scoping the emoji milestone (m2 of `notes/complete-cast-milestones.md`) turned up four things, and the user answered each:

- "m1 is finished, but the list does not say so." *say so!*
- "The cast and the registry have already drifted." *fix it up*
- "The m2 names are the source's words." *we need to regularize and canonicalize here*
- "Batches cannot run side by side today." *what can we do to loosen up the work so we can run batches concurrently?*

The sixteen emoji briefs in `briefs/` (`liven-emoji-*-brief.md`) each say they stand on this groundwork: their member lists are the registry's names at CCM 0.4 and give way to what this work writes.

---

## Evidence {#evidence}

**[F01] m1 is complete and its list is stale.** All 160 names of `notes/ccm/m1.tsv` have a file in `Sources/LivenKit/Styles/default/props/`, `tooled/props/` and `neomod/props/`. The file's `status` column marks 120 `landed` and 40 `pending:` under six arc names (`liven-cast-flowers`, `-media`, `-numbers`, `-people`, `-places`, `-trees`). `notes/complete-cast-milestones.md` says 120 have landed. **(verified)**

**[F02] The cast holds 164, and four are out of step with the registry.** `liven-home-cast` (`74dba6e`) added `bed`, `lamp`, `sofa` and `fireplace`. In `notes/ccm/registry.tsv`, `bed` is defined in m2, `lamp` in m3, `fireplace` in m4, and `sofa` has no row: the registry has `couch` (m3) and a separate `couch-and-lamp` (m2). `bed` is the only m2 name that is also a cast file. **(verified)**

**[F03] The registry has no way to say a member landed.** Its columns are `cast member`, `defined in`, `category`, the three sources, `variants` and `compositions`. Only `m1.tsv` carries a status, by hand, and it is the one that went stale. **(verified)**

**[F04] m2's 897 names run long and carry the source's phrasing.** By hyphenated words: 491 of one, 312 of two, 71 of three, 21 of four, one of five and one of seven (`hand-with-index-finger-and-thumb-crossed`). 59 hold a joining word (`-with-`, `-and-`, `-of-`, `-in-`, `-on-`) or a possessive (`womans-`, `mans-`). **(verified)**

**[F05] 38 pairs in m2 are a name and the same name with more after it.** Some are one thing twice (`sunrise` and `sunrise-over-mountains`, `tram` and `tram-car`, `cityscape` and `cityscape-at-dusk`, `fork-and-knife` and `fork-and-knife-with-plate`); most are different things (`ice` and `ice-cream`, `baby` and `baby-bottle`, `fountain` and `fountain-pen`). The count is of prefix pairs only; a merge of two unlike names (as `couch` and `sofa`) is found only by reading. **(verified, as a count of prefix pairs)**

**[F06] The source's word survives a rename.** `notes/ccm/xref-m2-emoji.tsv` has a row an emoji name, 1,923 of them, each with its disposition and the cast member it lands on. `rules-m2-emoji.tsv` holds the hand-written judgments the xref was reduced from. The reduction was done with scratch `awk` outside the repo and the scripts were not kept. **(verified)**

**[F07] Adding four members edited 14 shared files.** Read from `git show --stat 74dba6e`, less the twelve prop files:

- `Tests/LivenKitTests/CastRigTests.swift`: a `Row` a member in the one `static let rows` table (lines 26 to 383).
- The cast's names written out in full, in four tests: `Tests/LivenKitTests/StyleFolderTests.swift`, `NeomodStyleTests.swift`, `BuiltInPropsTests.swift` and `Tests/LivenAppTests/MannerInstructionsTests.swift`.
- The count, 160 to 164: `CLAUDE.md`, `docs/liven.md`, `docs/default.md`, `docs/neomod.md`, and `Sources/LivenKit/Styles/default/manner.md` and `neomod/manner.md`, which tests hold equal to the docs.
- `docs/liven.md`: a row a member in its rig table, and the member named in a prose list.
- `Tests/LivenAppTests/CastTests.swift`, `BuiltInCastTests.swift` and `Tests/LivenKitTests/LivenKitTests.swift`: 66 lines, because the tests' made-up user prop was called `lamp` and the cast gained a lamp; it became `lantern`. **(verified)**

**[F08] `lantern` will collide too.** It is an ordinary noun, and m2 to m4 name about 1,400 more ordinary nouns. Whether `lantern` is among them was not checked; the point is that any plain word a test picks can be taken. **(inference; `grep -w lantern notes/ccm/registry.tsv` confirms or clears this one name)**

**[F09] The rig tests draw every member in every style.** `testEveryMembersBoxesHoldWhatItDraws`, `testEveryPoseDrawsAlone` and `testEveryGesturePlaysAndEveryPoseIsGoneTo` loop over all rows and all styles. Their time grows with the cast, and at 1,000 members a batch would wait on 900 it did not touch. The time today was not measured. **(the loops verified; the cost at 1,000 is inference)**

**[F10] Most of m2 is plain Signs.** The emoji briefs draw about 790 of the 897 as a Sign with `mark`, `pulse` and `shake` and at most a param (`briefs/liven-emoji-food-brief.md` [B03]). A Sign's `Row` today repeats those words on every line. **(verified in the table; the 790 is the scoping session's count)**

---

## Decisions {#decisions}

### The list

**[B01] Landed is worked out, never written.** A member has landed when it has a file in all three styles' `props/`. No file says so by hand: `notes/ccm/m1.tsv` loses its `status` column, and the registry gains none. A status written by hand is what went stale [F01], and one that is computed cannot.

**[B02] A test holds the registry and the cast equal.** A new `CastRegistryTests` in `Tests/LivenKitTests/` reads `notes/ccm/registry.tsv` and the three `props/` folders and holds that every cast file is a registry row. It reports the count landed in each milestone. The next member added without the registry is then a red test, where `sofa` was a silent drift [F02]. The test reads `notes/`, so the registry becomes a file the build's tests depend on; that is the price of the guard and is accepted.

**[B03] The cast's name wins over the registry's.** `couch` becomes `sofa` in the registry and in every xref row that lands on it, since the files have landed under that name. `couch-and-lamp` becomes a composition of `sofa` and `lamp` and stops being a member.

**[B04] A member may land ahead of its milestone and keeps it.** `bed` stays m2, `lamp` m3, `fireplace` m4; each counts as landed by [B01]. `notes/complete-cast-milestones.md` says so, and says m1 is complete at 160 of 160. m2 then has 895 left to draw: 897, less `bed`, less `couch-and-lamp`, before the naming pass merges and cuts.

### The names

**[B05] One naming rule governs every member, in this order.**

1. The plain noun for the thing, singular, American spelling, lowercase and hyphenated.
2. One word where one will do and two at most; a third word needs its reason written in its row.
3. No joining word and no possessive. A thing with a thing is a composition or a variant, never a name.
4. The thing, not the emoji's meaning.
5. A qualifier only to part two members that would share a word.
6. Two names merge when one drawing with one param draws both; the lesser becomes a variant of the greater.
7. No name starts with `my-`, which is kept for the tests' made-up props [B13].

The rule is written into `notes/complete-cast-milestones.md`. Illustrations, none of them settled until the user sees the table of [B08]: `fork-and-knife-with-plate` as `place-setting`, `womans-clothes` as `blouse`, `bottle-with-popping-cork` as `champagne`, `japanese-symbol-for-beginner` as `beginner-mark`, `cricket-game` as `cricket-bat`, `sunrise-over-mountains` as `sunrise` with a param, `tram-car` as `tram`.

**[B06] Two words at most, a third with a written reason.** The user agreed to this. The 71 three-word names and the 23 longer [F04] are each shortened or given a reason.

**[B07] The source's word is kept as an alias, in the xref.** A rename changes the `cast member` column of `xref-m2-emoji.tsv` and leaves the `source name` alone [F06], so the emoji's word still finds its member. The pass edits `registry.tsv`, `xref-m2-emoji.tsv` and `rules-m2-emoji.tsv` in place; the reduction is not re-run, since its scripts were not kept. The registry's `variants` and `compositions` counts are corrected for each merge.

**[B08] The user sees every rename, merge and cut as one table before the registry is written.** Old name beside new, grouped by the twelve topics of the emoji briefs, with merges and cuts marked. The pass may cut a member no scene has a use for; a cut is recorded in its xref row as `excluded`, as the cut of 0.2 was. Nothing is written to the registry until the user has answered the table.

**[B09] `CastRegistryTests` holds the part of the rule a machine can check.** Every registry name is lowercase letters, digits and hyphens; no name appears twice; no name starts with `my-`; no m2 name holds `-with-`, `-and-`, `-of-`, `-in-`, `-on-` or a possessive; no m2 name has more than three words. The checks of length and joining words are held to m2 here, since m3 and m4 have not had their pass; each later milestone's pass widens them.

**[B10] The whole is CCM 0.5.** The changelog entry in `notes/complete-cast-milestones.md` names every rename, merge and cut, and the corrections of [B03] and [B04].

*As applied:* the answered table of 273 rows is kept whole as `notes/ccm/renames-0.5.md`, and the changelog entry gives its counts and points there, since a changelog line cannot carry 273 names and still be read. Ten new names (`asterisk`, `atom`, `bridge`, `can`, `die`, `helmet`, `hockey-stick`, `park`, `sword`, `wind`) are the names of an m3 or m4 member of the same thing; by "defined once, in the earliest milestone", each later member folds into the m2 one, and its `xref` rows now land there as `same`. The registry's `variants` and `compositions` counts were recounted from the `xref` files for every row, not only the merged ones; before the pass they already agreed with the `xref` files, so the milestones document's note that they were never recounted after the 0.2 cut is removed.

**[B11] The sixteen emoji briefs are corrected to the new names in the same arc.** Each lists its members by the 0.4 names and says the list gives way to the groundwork. A brief left naming `womans-clothes` after the registry says `blouse` is a document that contradicts the list it defers to. Their counts are corrected where a merge or a cut moved them. The id line at the head of each brief stays.

### Batches side by side

**[B12] A member's contract is a file of its own, beside the tests.** `Tests/LivenKitTests/Fixtures/cast/<name>.toml` holds what a `Row` holds: kind, parts, slots, poses, gestures, params, own words, and the strides and own poses the few rows that have them carry. `CastRigTests.rows` reads the folder, and the helpers a row is built from today (`human`, `person`, `bird`, `flight`, `flying`) stay in Swift as what a kind fills in. The user asked for the most robust place: here the contract is written once and all three styles' files are held to it, where a `[contract]` table in each prop file would be three copies that each vouch for themselves and can drift apart. `CastRigTests` also holds that the contract folder and the three `props/` folders have the same names, so a member with no contract, or a contract with no member, is a red test. The comments that sit over rows today move into their contract files.

**[B13] A kind fills in its own words.** A contract that gives only `kind = "Sign"` gets the Sign's parts and gestures; a file states only what the member adds or changes. A plain member's contract is then one or two lines [F10], and a batch of twenty writes twenty small files, never a line of Swift.

**[B14] No test writes the cast's names out.** The four tests of [F07] each keep the thing they guard (the styles agree, the listing is in order, the manner's sentence names the cast, Neomod has the whole cast) and read the names from `props/`. A test that compared a typed list with the folder was guarding against a member dropped by accident; [B02] and [B12] now hold that from two sides.

**[B15] No prose counts the cast.** `CLAUDE.md`, `docs/liven.md`, `docs/default.md`, `docs/neomod.md` and the `manner.md` copies say "the built-in cast" with no number, and stop listing members by name where the list is the whole cast. A count in six files is six edits a batch and says nothing `ls` does not.

**[B16] The reference lists kinds, not members.** The row a member in `docs/liven.md`'s rig table goes, and with it [B14] of `briefs/liven-rigged-cast-brief.md`, which required it: that decision is reversed here, in the open, because a table of 1,000 rows edited by every batch is neither readable nor mergeable. The table of kinds stays. A member's rig is what `liven check` on its prop prints as its `rig:` line, and its contract file. The rows' descriptions of what each part draws are not lost: each prop file's `about` and comments carry them.

**[B17] The tests' made-up props are named with `my-`.** `lantern`, and any other plain noun a test uses for a user's prop or a prop that is not there, becomes `my-lamp`, `my-badge` and the like, and rule 7 of [B05] keeps the cast from ever taking such a name [F08]. No batch renames a fixture again.

*As applied:* the names renamed are those a test's assertion reads against the cast: a user's prop listed or looked up beside the built-in cast (`lantern` to `my-lamp`, `badge` to `my-badge`) and a name that must be no member (`unicorn` to `my-unicorn`). A prop a test's scene writes beside itself and uses there (`dot`, `tile`, `board` and the like) keeps its name, since the scene's own prop of a name is drawn in place of the cast's, so no member a batch adds can change what such a test draws; and the instruction goldens' `/fixed/project/props/lamp.toml` stays, being a path the goldens hold and no lookup.

**[B18] A batch tests its own members; the join tests the cast.** `CastRigTests` reads a list of names from an environment variable and runs its drawing loops [F09] over those alone; with the variable unset it runs the whole cast, which is what `just test` and `just ci` do. The checks that cost nothing (the folders agree, every contract parses, every part is its kind's) always run over all.

**[B19] After this, a batch writes four files a member and no other.** Three prop files and one contract. Two batches in two worktrees then meet nowhere, and their joins onto `main` merge files with distinct names. What still happens one at a time is the user's review of a batch's sheet and the join itself.

---

## Non-goals {#non-goals}

- **Drawing any m2 member**, the pilot batch included.
- **The rest of sketch `fce767f1`.** Writing `notes/ccm/m2.tsv` with its categories and rig kinds, sorting the 899 variants by what they wait on, the three engine additions, the Cast panel and the assistant's cast list at 1,000, and the batch procedure for review are separate work. The naming pass here renames, merges and cuts; it assigns no category, rig kind or batch.
- **The naming pass for m3 and m4.** The rule of [B05] governs them; their passes come with their milestones. Only the rows [B03] touches change there.
- **A `[contract]` table in each prop file.** Rejected in [B12]: three copies, each checking itself.
- **A status column in the registry.** Rejected in [B01]: a written status is the thing that went stale.
- **A Swift tool that regenerates the registry from the sources.** The milestones document lists it as wanted; this pass edits the files in place [B07] and does not wait on it.
- **Showing aliases in the Cast panel's search or to the assistant.** [B07] keeps the data that would allow it; the app work is with `fce767f1`'s finding 9.

---

## Exit {#exit}

**An arc.** Its work falls in three parts, in this order:

1. **Batches side by side** ([B12] to [B19]): the contract folder written from the present table with every test still green on the same 164 members, then the name lists, the counts, the rig table and the `my-` fixtures. It comes first so the rest lands on the new shape. The posted Shorts' frames are not touched by any of it, and `./check-frames` says so.
2. **The list made true** ([B01] to [B04]): `CastRegistryTests`, `m1.tsv`, the `sofa` rows, and the milestones document.
3. **The naming pass** ([B05] to [B11]): the rule written down, the table of [B08] shown to the user and answered, then the registry, the xref, the rules file, the changelog as 0.5 and the sixteen briefs.

The arc stops once, at the table of [B08].
