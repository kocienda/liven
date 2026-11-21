<!-- brief-skeleton v1 -->

# Liven: the rename, and the work that follows the move

**Purpose:** "Overture" is a poor name for the standalone app: it is the `vids` word for a Short's opening graphic, and the tool draws many things that are not overtures. The engine has just moved out of `vids` into this repo with nothing committed yet, so the name is changed now, and the rest of the app's work continues under it.

---

## Purpose {#purpose}

The user, on 2026-11-20, after the engine's move into this repo was audited and joined in `vids`, and before the first commit here:

> One more thing before I do the commit. It's a bit of churn, but I think *overture* is a poor name for this app as a standalone. We need to change it.

They offered `vita`, `liven`, `livia`, `pep` and `dynam`. After a search for existing products called Liven:

> This will *never* go on the AppStore. *Ever*. It would be open source, and I'd distribute it like Tug.
>
> So, OK. Liven it is. Brief this rename along with the continuation of the work from bringing it over from /u/vids.

So two things are wanted: every place the tool is called Overture says Liven, in this repo and in `vids`; and the plan for the whole app, written in `briefs/overture-app-brief.md` before the move, is carried forward from where stage 1 left it.

---

## Evidence {#evidence}

**[F01] The name is taken by a consumer app and by nothing in this field.** Web searches on 2026-11-20: "Liven: Discover yourself" is an established self-help and habit app on the App Store and Android (theliven.com), and an older, separate Liven was a dining rewards app (liven.love). Searches for a motion graphics or animation product, a command-line tool, a Swift package or a Homebrew formula called Liven found none. **(verified by search; a search finding nothing is not proof there is nothing)**

**[F02] A library target `Liven` cannot sit beside a command target `liven`.** A scratch package with `.target(name: "Liven")` and `.executableTarget(name: "liven")` was built on this machine: `Sources/Liven` and `Sources/liven` are one folder on this file system (`ls Sources` listed one), and `swift build` failed with "unable to resolve module dependency: 'Liven'". **(verified)**

**[F03] `LivenKit` is one letter from LiveKit**, a real-time video framework with a Swift SDK whose module is `LiveKit`. Neither this repo nor `vids` imports it. **(from memory, not searched)**

**[F04] The name's footprint in this repo is 21 files and 187 occurrences.** `grep -rIi overture` outside `.build` and `.git`: 32 are `OvertureKit`, 55 are `OvertureError`, 3 are `OVERTURE_REPO`, and the rest are prose and messages. Four paths carry it: `Sources/OvertureKit/`, `Sources/overture/`, `Tests/OvertureKitTests/`, `docs/overture.md`. `Package.swift` names the package `overture`, the library `OvertureKit` and the executable `overture`. **(verified)**

**[F05] This repo has no commits, one worktree and no arc state.** `git log` reports no commits on `main`; every file is untracked; `git worktree list` shows the checkout alone; there is no `.tug/`. A rename made now leaves no history under the old name. **(verified)**

**[F06] The engine's footprint in `vids` is small and listed.** At `fad989c`, clean: `Package.swift` (the path, `OVERTURE_REPO`, three `.product(name: "OvertureKit", …)` and the header comment); the `./vid` launcher (lines 8 and 12); `import OvertureKit` in `Sources/ComposeKit/Short.swift`, `Sources/vid/Vid.swift`, `Sources/vid/SceneCommand.swift` and `tests/ComposeKitTests/ComposeKitTests.swift`; two lines of `CLAUDE.md` (14 and 18); two of `docs/pipeline.md` (66 and 71); two strings in `Sources/vid/Vid.swift` (169 and 219); one test comment; and the header comments of `videos/short-language/overture.toml` and `videos/short-layout/overture.toml`. **(verified by grep)**

**[F07] In `vids`, "overture" is also a concept, and far more often.** Six scene files are `videos/<slug>/overture.toml`; the styles are `styles/overture/tug.toml` and `paper.toml`; the command is `vid overture`; a Short's recipe key is `"overture"`; and `CLAUDE.md`, `docs/pipeline.md` and `HOWTO.md` use the word for the first 2.5 to 3 s of a Short ("A Short opens with an overture"). `Sources/ComposeKit/Short.swift` uses it 25 times and `ShortRecipes.swift` 17, almost all in that sense. **(verified)**

**[F08] Moving this folder breaks `vids`' build until `vids` is edited.** `vids`' `Package.swift` line 20 and `vid` line 12 default to `/u/src/overture`. With the folder at `/u/src/liven` and `OVERTURE_REPO` unset, the path dependency points at nothing. **(read from the two files; not reproduced)**

**[F09] The frame reference from the move still stands.** `~/Library/Caches/vids/overture-baseline/` holds `before/` (1,149 frames: the six Shorts' overtures and `vhome`'s `chirp`, drawn by the engine before it moved), `after/` (the same through the package, compared equal on 2026-11-20), `own/` (457 frames of `short-git` and `chirp` drawn by this repo's own command, equal), the `inputs/` and `render.sh`. `docs/overture.md`, "Checking a change to the library", has the recipe. **(verified this session)**

**[F10] A module rename touches every engine file and no drawing code.** The type `OvertureError` is thrown from most files, so the rename edits nearly all of them; none of the edits is to arithmetic, colour or timing. That it leaves the frames alone is an expectation. **(inference; the comparison of [F09] is what confirms it)**

**[F11] Two things in the tool are named for where it came from.** The command's default styles folder is `styles/overture` under the current directory (`Sources/overture/main.swift`), and the look a scene gets with no style file is named `tug` (`Sources/OvertureKit/Style.swift`, line 31). Three of the eleven shape kinds are Tug's (`mark`, `pill`'s glyphs, `crop`; [F09] of the earlier brief). **(verified)**

**[F12] Stage 1 of the earlier brief is done and nothing after it is begun.** `briefs/overture-app-brief.md`, "Status": the engine, its TOML reader, the command, 10 tests, the example and the doc are here; `vids` builds against the package. Groups, props, blink, type-on, anchors, the file machinery and the app do not exist. **(verified)**

---

## Decisions {#decisions}

**[B01] The tool is called Liven.** The user's call. The argument made for it: it is the one candidate that says what the tool does (it livens a stretch of narration with a graphic), it works as a command, a module and an app name, and it frees "overture" to mean one thing.

**[B02] Liven never goes on the App Store; it would be open source and distributed the way Tug is.** The user's words. This is what makes the consumer app of [F01] harmless: there is no store listing to collide with. It also changes the earlier brief's assumption that the tool is for the user alone ([B05] there: "Revisit if Overture is ever distributed to others"), which is taken up under Open Questions.

**[B03] The names, in full.** The repo folder is `/u/src/liven`; the package is `liven`; the engine's module is `LivenKit` and its tests `LivenKitTests`; the command is `liven` (`liven render|still|check|shapes`); the error type is `LivenError`; the reference is `docs/liven.md`; the variable `vids` reads is `LIVEN_REPO`; the app, when it exists, is Liven. The module is `LivenKit` and not `Liven` because the command must be `liven` and the two cannot share a package [F02]; the resemblance to LiveKit [F03] is accepted, since nothing here imports it and the `Kit` suffix is what the user's other modules already wear (`VidsKit`, `ComposeKit`).

**[B04] In `vids`, "overture" stays wherever it means a Short's opening graphic.** `videos/<slug>/overture.toml`, `styles/overture/`, `vid overture`, the recipe key and every rule about how a Short opens are untouched [F07]. Only the lines that name the engine, its repo, its variable or its doc change [F06]. After the rename the two words no longer overlap: Liven draws a scene; an overture is one kind of scene, the kind a Short opens with.

**[B05] In this repo's prose the same line is drawn.** The tool, the engine and the command are Liven everywhere. "Overture" remains only where a Short's opening is what is meant: the account of where the tool came from, and the frame comparison of the Shorts' overtures.

**[B06] The rename is made before the first commit, as direct work.** The user asked for it "before I do the commit", and [F05] is why that is the cheap moment: no history, no worktree and no arc to carry the old name. It is not an arc: an arc is cut from a base commit and this repo has none, and the work spans two checkouts and a folder move.

**[B07] The old spellings are not kept as aliases.** No `OVERTURE_REPO` fallback and no `overture` command beside `liven`. They existed for one day, were typed by one person, and nothing was released under them; a fallback would let a stale setup keep working unnoticed.

**[B08] The folder move and the `vids` edit land together, and the `vids` edit is left uncommitted for the user.** Between the two, `vids` does not build [F08]. Commits in both repos are the user's, as each `CLAUDE.md` says.

**[B09] The frames gate the rename.** After it, the 1,149 frames drawn through `vids` and the 457 drawn by `liven render` compare equal to the reference of [F09]. A difference is a defect in the rename [F10]. This is the earlier brief's [B04], applied to this change.

**[B10] The reference cache keeps its name.** `~/Library/Caches/vids/overture-baseline/` holds the Shorts' overtures' frames in `vids`' cache; by [B04] that name is right, and renaming it would only break the recipe.

**[B11] The earlier brief stands, under its own filename.** `briefs/overture-app-brief.md` is the plan for the app and its decisions [B01] to [B17] hold, read with Liven for Overture and `/u/src/liven` for `/u/src/overture`. It is not rewritten; it gets one line at its head pointing here. Where this brief and that one differ, this one is later and governs.

**[B12] The work continues in the earlier brief's order, one arc per stage, opened from this repo.** Engine additions (groups, props, blink and type-on, anchors); the file machinery; the app as a viewer; editing; document settings, the style editor and stills; the library and batch export. The next is the engine additions, and nothing in the rename changes what any stage is.

**[B13] The engine additions are proven on a copy of `chirp` kept here.** The earlier brief's acceptance test is `videos/vhome/chirp.toml` rewritten on groups, props, blink, type-on and anchors. That file is in `vids`. My call, the user's to overrule: the rewrite is made in this repo's `Examples/`, where an arc opened here can write it and the tests can read it, and it is checked against the 208 frames of the original; replacing the file in `vids` is a separate, small change there.

**[B14] The app's inspector is Keynote's, as Phraso's is.** The user, 2026-11-20: "I want an app that includes a Keynote-style inspector, again, just like Phraso." The inspector of the earlier brief's [B08] is laid out on Keynote's own measurements, which Phraso already holds as `Pane` in `/u/src/phraso/Sources/PhrasoApp/StyleViews.swift` (a 270 px pane, 16 px margins, 24 px control rows 9 apart, 50 px value fields with the unit inside, 65 px for X, Y and Angle). Liven copies those numbers and Phraso's controls built on them. Phraso reads them out of Keynote's nibs with a Python tool; that tool is not brought here (no Python in this repo), and a measurement Phraso does not have is taken with Phraso's tool, there, and written down here.

**[B15] The app is built the way Phraso is.** The user asked for the same build script and an Xcode project. When the app's first arc lands (the viewer), it brings: an app target in `Package.swift` (`LivenApp`, since a target `Liven` cannot sit beside `liven`, [F02]); `Scripts/bundle-app.sh`, after `/u/src/phraso/Scripts/bundle-app.sh` (a SwiftPM build wrapped as `Liven.app`, ad hoc signed, `--debug` and `--out`); `App/Info.plist` and `App/AppIcon.icns`; and `Liven.xcodeproj` sharing that plist and icon. None of it exists before there is an app target.

**[B16] The order of [B12] stands.** A viewer before the file machinery was proposed on 2026-11-20 and declined by the user. Next is the file machinery.

---

## Open Questions {#open-questions}

- **Whether `vhome` waits for the app.** *Closed on 2026-11-20: it waits for the whole app (`briefs/overture-app-brief.md`, [Status](overture-app-brief.md#status)); what follows is the question as it stood.* Carried from the earlier brief, still the user's scheduling call. The engine additions alone may be enough to make the video's inserts quickly with a model writing the scenes. It does not block the next arc, which is the engine additions either way; it decides what comes after.

- **What open source asks of the Tug-shaped parts.** *Answered on 2026-11-21: they become the Tug preset, which the app carries and installs into the library on request, offering `pill`, `mark` and `wave` only while it is installed; the engine keeps drawing every kind, `tug` stays the no-style fallback and `styles/overture` the command's default, and New writes the app's own built-in `liven` look (`briefs/liven-tug-preset-brief.md`, [B01]–[B05]); what follows is the question as it stood.* [B02] triggers the earlier brief's "revisit": the three Tug shapes, the built-in look named `tug` and the `styles/overture` default [F11] are fine in a personal tool and odd in a published one. Options are to leave them, to rename the look and the default folder, or to move the Tug shapes into a pack that `vids` supplies. They must keep drawing the posted Shorts whichever is chosen. Settled by the user, and not needed before the file machinery or the app.

- **What "distributed like Tug" requires.** *Set aside by the user on 2026-11-21, with its meaning given: builds and releases downloadable from the project's GitHub repo, made by commands and recipes, probably driven by `just`. Not to be tackled yet; what follows is the question as it stood.* I have not read how Tug is built, signed, notarized or published, nor what licence it carries, so nothing here says what Liven needs for the same. Settled by reading Tug's release setup when the app first has something to ship.

- **The earlier brief's remaining questions stand as written:** how the app edits a scene file without destroying it (to be answered before the file machinery is begun), which other export formats, where the library lives, and what `pile` becomes. *All four are since answered; the earlier brief marks each, `pile` on 2026-11-21 with the Tug preset.*

---

## Non-goals {#non-goals}

- **The App Store.** Ruled out by the user, permanently [B02].
- **The other names.** `vita` (crowded, and one letter from Vite), `livia` (a person's name that says nothing), `pep` (Python Enhancement Proposal, in a repo with a no-Python rule) and `dynam` (reads as a truncation) were considered and passed over [B01].
- **A module called `Liven`.** It cannot share a package with the `liven` command [F02], [B03].
- **Renaming the overture in `vids`.** The Shorts' opening graphic keeps its word, its files and its command [B04].
- **Aliases for the old spellings.** [B07].
- **Renaming the frame cache.** [B10].
- **Rewriting the earlier brief.** It stays as the record of what was decided before the move [B11].
- **Any engine feature or any part of the app inside the rename.** The rename changes names; [B09] holds it to that.

---

## Exit {#exit}

**Direct work now, then an arc.**

The rename is done in this session before the first commit [B06]: the names of [B03] through this repo's files and folders; the engine lines of [F06] in `vids`; the folder moved to `/u/src/liven` with the `vids` edit beside it [B08]; both suites run; the frames compared [B09]; the pointer line added to the earlier brief [B11] and `CLAUDE.md` here corrected. The user then re-points their session at the new folder and makes the first commit here and the follow-up commit in `vids`.

The arc that follows is the engine additions [B12]. Its shape, as raw material: groups first, since props and anchors are built on them; then anchors; then blink and type-on, which are independent of the rest; then props; then `chirp` rewritten on all of them in `Examples/` and compared with the original's 208 frames [B13]; with the Shorts' frame comparison run at the end, since every one of these touches the engine [B09]. `docs/liven.md` gains each addition as it lands.
