<!-- tug-brief: 960302b2 -->
# The cast seen whole: a sheet command, a missing style that still opens, and two forms a member

**Purpose:** Nobody can look at the whole built-in cast at once, so each batch was judged alone and its faults were found afterward by the user. A scene that names a style Liven no longer carries does not open at all. And every member is drawn at three sizes in each style, though a test shows about half need only one.

This is the first of three briefs written from the assessment of the cast on 2026-11-28, with `briefs/liven-neomod-jaunt-brief.md` and `briefs/liven-default-one-manner-brief.md`. It comes first: both of those judge their drawings on the sheet this one makes.

---

## Purpose {#purpose}

The user, on 2026-11-28, with all 160 members landed: "I want to be sure now that we have a process that is good and can scale up to making many, many, many more cast members." And: "I want to ensure that each of these styles remains designed and implemented in such a way that we can remove styles, whole hog, and that the app still run and it's all good, and that in the future, we may also decide to add a 4th style or a 5th style."

On sizes: "the different sizes *really do* need different drawings.... don't they? The cast member could be one drawing. I just don't really understand how we then make cast members appear at smaller sizes and still be legible."

On the sheet command and the fallback: "yep!" On the rule of two forms: "GO!"

---

## Evidence {#evidence}

**[F01] The cast is 160 members in each of three styles, 112,564 lines of prop files.** `default/props/` is 34,254 lines, `tooled/props/` 37,384 and `neomod/props/` 40,926, about 700 lines a member across the three. **(verified by `wc -l`, 2026-11-28)**

**[F02] It took 16 arcs to draw and about 15 more to correct.** The twelve batches, two animal arcs and two plant arcs added members; `liven-cast-rig-fixes`, `liven-tech-round`, `liven-tech-fixups`, `liven-pointing-hand-fit`, `liven-people-animals-round`, `liven-battery-green`, `liven-wrench-combination`, `cast-redraw`, `liven-brain-folds`, `liven-bulb-brain`, `liven-calendar-day`, `liven-cast-coffee`, `liven-cast-hands` twice and `liven-cast-flora` redrew them. **(verified from `git log aa3a202^..HEAD` and the log before it)**

**[F03] No command draws the cast together.** `liven still` on a prop file draws one member alone; a sheet of many is a scene written by hand. The sheets this brief's findings rest on were made by a shell loop that wrote twelve scenes under `/tmp/castaudit/`, and the built `liven` they were first drawn with was stale and lacked nine members. **(verified: `Sources/liven/main.swift` has no such command)**

**[F04] The faults the user found were all faults of one member beside others.** `briefs/liven-rigged-cast-brief.md`, [B18], is a list of them: siblings alike, one idea drawn three ways across the styles, two animals on one body, a member not fitting its chip. Each is seen on a sheet and none on a member drawn alone. **(verified by reading [B18])**

**[F05] Seen together, the cast shows faults no batch reported.** The label is drawn over the `link` and the `key` and far below the `crowd`; Default's labels are low in contrast on its ground, darkened to `#66524E` in `9fb3f8d`; Tooled's `heart`, `arrow`, `folder` and `laptop` are small beside their neighbors. **(verified on the sheets `/tmp/castaudit/tooled-1.png`, `tooled-2.png`, `default-2.png`)**

**[F06] Liven draws correctly with any one carried style folder deleted.** With `neomod/`, `tooled/` or `default/` removed from a copy of `liven_LivenKit.bundle`, `liven check` and `liven still` on a sheet of forty members in each of the two remaining styles passed and drew, Default's people in the yellow skin included with `tooled/` gone. **(verified on the command; the app and the test suite were not run so)**

**[F07] A scene that names a style no longer carried does not open.** `liven check` answers `no style \`neomod\` (no styles folder given)`, thrown by `Style.load` (`Sources/LivenKit/Style.swift:518`). **(verified)**

**[F08] Three things name a style in code.** `StyleCast.fallbacks = ["default", "tooled"]` and `StyleCast.underlayOrder = ["tooled", "default"]` (`Sources/LivenKit/StyleFolder.swift:169` and `:174`), each already skipping a folder it does not find; and `CastRigTests.styles = ["tooled", "default", "neomod"]`. About 240 lines of the tests name `tooled` or `neomod`. New writes `default` (`CanvasSizes`). **(verified by `grep`)**

**[F09] A fourth folder in `Styles/` is found and offered with no code.** `StyleFolder.carried` lists whatever folders stand there and `Style.builtIn` offers their looks, less those `withheld`; a style with no `props/` draws from the fallback chain. Read from the code; not tried.

**[F10] A member has three forms, chosen by the height it is drawn at.** The full form, a `[form.small]` with `under = 80` drawn for 48 px, and a `[form.mark]` under 32 px drawn for 24 (`docs/liven.md`, "Forms"; `default/props/horse.toml:404`). `BuiltInPropsTests` unwraps both smaller forms of every member, so both are required today. A shape may carry `shed_below`, which 58 of Tooled's members, 19 of Neomod's and none of Default's use. **(verified)**

**[F11] The smaller forms are 30% of the cast's text.** By style, lines in the full form, the small and the mark: Default 22,874, 6,835 and 4,545; Tooled 27,939, 5,580 and 3,886; Neomod 27,470, 7,853 and 5,603. **(verified by counting)**

**[F12] At 48 px about half of sixteen members need no second drawing.** Sixteen members had their smaller forms cut away and were drawn at 48 and 24 px beside the forms they have. In Default and Neomod the `horse`, `tree`, `sunflower`, `owl`, `camera` and `calendar` shrunk are all but the same as their small forms. The `browser`, `menu`, `keyboard`, `server`, `cart`, `chip`, `dude` and `crowd` shrunk are noise, and their small forms are plainly better. In Tooled more of them fail shrunk, since its lines crowd, and some small forms are worse drawings than the full: the small `horse` is a toy horse. **(verified by eye on `/tmp/castaudit/forms/default-3x.png`, `tooled-3x.png` and `neomod-3x.png`; sixteen members, not the cast)**

**[F13] At 24 px a full form shrunk is unreadable in every style.** The same sheets. Whether a small form shrunk to 24 holds, in the mark's place, was not drawn.

**[F14] The cast is about to grow tenfold.** `notes/complete-cast-milestones.md` lists 1,439 more members in milestones m2 to m4, about 144 arcs at the pace of [F02]. **(verified by reading it)**

---

## Decisions {#decisions}

**[B01] There is a `liven sheet` command.** It draws members of the built-in cast as one labeled picture, a grid on the style's ground, and is the way a batch, a review round and the assistant look at the cast. It takes a style, and which members: all of them, a category, or names. It writes one picture a style, or one with the styles side by side, a member a row, which is how one idea a member across the styles is held (`briefs/liven-rigged-cast-brief.md`, [B18]).

**[B02] The sheet has a sizes view.** For each member: its full form shrunk to 48 px beside its small form at 48, and its small form shrunk to 24 beside its mark at 24, each enlarged so a person can read it. This is the test of [F12] as a command, over all 160.

**[B03] The sheet draws from the tree it is run in.** It reads the style folders of the checkout it is built from, so a sheet is never of a stale cast ([F03]).

**[B04] A scene that names a style Liven does not have still opens.** It is drawn in the fallback look, with one note that says which style was not found and which was used, in `liven check`'s summary and in the app. The scene's file is not rewritten, so the style comes back when the folder does. This is what makes a style removable ([F06], [F07]).

**[B05] No list in the engine names a style that must exist.** The fallback chain and the underlay order become what the carried folders say of themselves, or stay as lists that skip what is missing, whichever the code reads cleaner; what is fixed is the outcome, tested: with any one carried folder gone, every scene in a remaining style draws, and the app's New still makes a scene that opens ([F08]).

  *Settled in the work:* the chain and the underlay stay lists that skip what is missing, as they already read. The fallback look is the first folder of the fallback chain still carried that holds a cast, `default` and then `tooled`, else `tug` (`Style.fallbackLook`); a scene whose style is found nowhere is drawn in it, and New writes it by name, so with `default/` gone New writes `tooled`. A test points `liven` at a copy of the carried styles with each folder taken out in turn through `LIVEN_CARRIED_STYLES`.

**[B06] The cast's contract is held in every carried style that has a cast.** `CastRigTests.styles` is read from the folders, so a fourth style's cast is held the day it is added and a removed one is no longer asked for ([F08], [F09]). A test that is about one manner's own rules stays that manner's and is skipped where its folder is gone.

**[B07] A member has two forms, and the second only where it needs one.** The user's decision. The full form is always drawn, shedding its fussiest shapes as it shrinks by `shed_below`. A small form is drawn only for a member whose full form fails shrunk to 48 px on the sizes sheet, and serves every height below the full form's. The mark is no longer required of a member ([F11], [F12]).

**[B08] The sizes spike is this command's first use, and settles what [B07] leaves.** Over all 160 in each style it answers: which members keep a small form; whether one small form holds at 24 px, so the mark can go ([F13]); at what height the full form hands over. The user reads the sheets and decides. The answers are written into the three manners' "Sizes" sections, `docs/liven.md` and `briefs/liven-rigged-cast-brief.md`, and the tests that require three forms are changed to require what was decided.

  *Settled by the user on the sheets (2026-11-28, `/tmp/castsheet/sizes/`): two forms, the mark goes. The full form is the one form a member must have; a small form is drawn only where the full form fails shrunk to 48 px and serves every height under 80, 24 px included; a mark is no longer required or drawn for a new member. The marks in the files stay ([B09]). `BuiltInPropsTests` requires the full form of every member and, where a file has them, a small form `under = 80` and a mark `under = 32`, and no other form. Read off the sheets: every person needs a small form, a bust; in Tooled the full form of most animals holds at 48 and the small horse is a toy; the members whose full form is noise at 48 (the browser, menu, keyboard, server, cart, chip, desktop, crowd and bar chart) are named in each manner's "Sizes". Which members keep a small form is settled member by member in the tuning round.*

**[B09] No form is deleted by this work.** The marks and small forms the cast has stay in its files. Which of them are removed, if any, is the user's to say after the spike.

**[B10] The faults of [F05] are fixed in the tuning round, not here.** They are recorded here so they are not lost.

**[B11] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- ~~**Whether one small form holds at 24 px.**~~ Drawn by the sizes view's `small at 24` column for all 160 in each style: it holds, as well as the mark and often better. The user decided the mark goes ([B08]).
- ~~**What the fallback look is when `default/` itself is gone.**~~ Settled under [B05]: the first carried folder of the chain that holds a cast, so `tooled`, which New then writes by name.

---

## Non-goals {#non-goals}

- **One master drawing with a treatment a style.** Considered on 2026-11-28 and set aside: the user wants the styles more unlike, not less, so each style's member stays a drawing of its own. Sharing an outline between styles where it is honest is not forbidden.
- **A contact sheet in the app.** The Cast panel is the app's; this is the command.
- **A fourth style.** This makes one possible; it does not draw one.
- **Redrawing any member.** The tuning round's.
- **Deleting forms** ([B09]).

---

## Exit {#exit}

**An arc, `liven-cast-sheet`.** First the command, since the rest is judged on it: `liven sheet` with its style, category and names, the styles side by side, and the sizes view ([B01] to [B03]), listed in `CLAUDE.md` and `docs/liven.md` and allowed to the assistant beside `liven still`. Then the missing style: the fallback and its note, and the tests with each carried folder gone ([B04] to [B06]). Then the sizes spike: the sizes sheets of all 160 in each style, shown to the user, whose answers are written into the manners and the tests ([B07], [B08]). It ends with the tests green and `./check-frames` printing `1149 frames, 0 differ`.
