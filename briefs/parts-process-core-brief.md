<!-- tug-brief: c36f2b48 -->
# A general process core for look-judged work

**Purpose:** The parts chain's commands hold its bookkeeping and leave every judgment that decides whether a picture looks real to be typed in by the session being judged, and its tool has one part's method (a mirrored cage from traced contours) written into the process. The process must serve every part of every creature, and other work judged by looking, and its rules must be held by commands that observe the thing itself.

---

## Purpose {#purpose}

The user asked for an independent review of the parts chain as reworked in `45dd72810a`, and then for the review's remedies to be vetted against one standard, in their words: "I'm looking for a process, not just a means to build a proper nose. We need a general process."

The chain has failed the same way several times: rules written as paragraphs, read once by a session, lost at a compaction or not followed, checked by the one who broke them, with nothing shown to the user until the result was bad. The rework's thesis is that a rule that matters is a command that fails. The review found the thesis right and half-applied, and found that it needs one amendment: **a command holds a rule only if the command observes the thing itself, never the session's account of it.**

---

## Evidence {#evidence}

**[F01] A part reaches `done` with no work done.** In a sandbox checkout, a made-up part `knob` whose baton held one word a section went from Gather to `done` through every gate: an empty `pairs/front.jpg`, a contour file of one curve name and no points, an empty member, an empty `judge.png`, a `views.spec` of one `ground` line, a raw look and a cold look both typed by the session, and `state approved` run by the session at all four user stops. No model file was touched and no agent ran. **(verified, by running `Tools/parts/.build/release/parts` in `scratch/parts-review/root`)**

**[F02] Most gates are one generic text check.** `Baton.faults` (`Tools/parts/Sources/PartsKit/Baton.swift`) checks three things in a step's section: no `<…>` blank outside backticks, no table row whose every cell is empty, and that each backticked path under a known root exists. Design, Block, Refine, Vary and Close have nothing else but the lock (`Gate.faults` in `Looks.swift`). The untouched template's section 9 passes Close's gate: `Close -> done`. **(verified, read and run)**

**[F03] The looks are self-reported.** `parts look <part> cold 1=yes …` records answers the session types; nothing shows an agent ran or what picture it saw. `parts look <part> raw "<words>"` and `parts state <part> approved` are run by the session and accepted. The hook allows all three. The paired and captionless looks of Block, Refine and Vary are in no ledger at all. **(verified)**

**[F04] The user's raw look is not first.** `Gate.visualize` returns "`just parts check`, and mend the maquette until it passes" before the raw-look stop, so private rounds are still allowed, now aimed at the check. The nose's own raw look is recorded at digest `4a6fbfd3d4e9`, whose check record reads `fail`: the look happened against the command's order. `next` never prints the user's recorded words back. **(verified)**

**[F05] The contour check is weaker than its page says.** `ContourCheck.fit` scales x and y separately, each within a fifth: the nose's front view fitted at unit 565 by 458 against a written 573 by 573, and its below view sits on the 0.80 clamp. A `views.spec` with no `edge` line prints `check: pass`. `unused <view> <curve> <why>` clears any coverage failure; 11 of the nose's 21 failing lines go that way. `list.txt` and the view movies are outside `PartFiles.digest()`. `check` reads stills without comparing their dates to the member's. **(verified)**

**[F06] The check holds only silhouette edges and holes.** For a part set in a larger surface most traced contours are neither: the nose's three-quarter view checks nothing and its front view checks only the nostrils. Of the nose's 312 cage coordinates, 189 read no contour, and 78 of its 104 depths carry a typed constant. `check` already writes `check-<view>.png`, the still with the traced points marked, which shows trace against model for any contour, edge or not. **(verified, counted from `notebooks/nose/maquette/cage.spec`)**

**[F07] One part's method is written into the process.** `Step` is a fixed enum of nine steps. `Gate.visualize` requires `contours.spec`, `cage.spec`, `views.spec` and one member, and `PartFiles.construction()` is a digest of the cage grid. `CageGrid` makes only one open sheet, every row the same count, column 0 on the middle line, mirrored across x. An ear (no mirror plane), a hand, a wing or a tree (closed rings, branches, more than one sheet) cannot pass Visualize without changing the tool. The ledger is wired to `scratch/<part>/out/aim/`. **(verified, read)**

**[F08] The region level has no working mover.** `parts state` cannot parse a map's states (`Map, for the user`, `skeleton look, for the user`), and the hook denies the hand edit of a map's state line that `parts/steps/map.md` asks for. **(verified, by feeding the hook a crafted Edit of `parts/arm.map.md`)**

**[F09] The hook matches substrings.** It allows an Edit whose `old_string` starts just after the marker, `tugedit`, a `sub` with no marker, `sed -i` and `tugtool file cp` over a baton, and a Write of a forged `check.txt` or `looks.txt`. It denied a harmless shell command that only contained the words `**State:**`, `parts/` and `file edit`. **(verified, fourteen crafted calls, `scratch/parts-review/hook-cases.txt`)**

**[F10] Outside Visualize, `next` knows nothing of the work in flight.** For every other step it says "carry out the page" and lists the section's faults. In Block and Refine the pass in flight, the last kept sheet, and which of `a.png` and `b.png` is which are in scratch files and the session's memory. **(verified, read)**

**[F11] Views are inferred from file names.** Measure's gate takes its views from the names in `scratch/<part>/pairs/`. The nose's `below-35.jpg` makes that gate refuse the nose today for want of `contours/below-35.txt`. **(verified, by running the gate on a copy of the nose's baton)**

**[F12] Pages state limits no command holds.** "One screen a section": the nose's Gather section is 83 lines and about 9,000 characters. Visualize's rungs 8 and 9 (the settings, the motions, the creatures and the folio) are in no gate. Each part writes its own sheet-tiling tool in scratch. **(verified)**

**[F13] A headless agent can be run by a command.** `claude` 2.1.335 is installed at `~/.local/bin/claude` with `-p`, `--allowedTools` and `--output-format`. Whether it reads a picture by path and answers in the form asked, at the cost a pass can bear, has not been tried. **(the install verified; the use is inference)**

**[F14] Whether a UserPromptSubmit hook sees a slash command's text is not known.** The remedy for the user's word depends on it. **(not verified)**

**[F15] The session can change the tool that judges it.** `Tools/parts` is editable in any step, and Close tells the session to add to it. **(verified, read)**

**[F16] Measure's contours conflict with a standing rule.** `docs/creatures.md`, "Photographs", item 3: "Nothing is traced from a single photograph." Measure traces each view's contours from one chosen photograph, and `parts lists` writes their points into the tracked `notebooks/<part>/maquette/<part>.toml`. **(verified, read)**

---

## Decisions {#decisions}

**[B01] A command observes the thing itself.** A gate runs its check; it never reads a claim that the check ran. A look is run and recorded by the tool; the user's word is recorded from the user. This is the amendment to "a rule that matters is a command that fails", and every decision below applies it. It rules out any remedy that is a sentence in a page.

**[B02] The tool is a core and methods.** The core knows a subject, its steps, its gates, its ledger, its looks, its passes and the user's word, and nothing of contours, cages, bones or noses. A method is how one kind of subject makes its aim: the files it wants, what it can check, the rungs it has. `cage-grid`, the nose's, is the first method and is carried over as it stands. A method must say what it can check and what it cannot, and the core prints the second list at the user's raw look. This replaces extending `cage.spec` case by case ([F07]).

**[B03] Steps and views are declared as data.** A kind of subject declares its list of steps, which of them ask the user, and which build. A part of a creature is one kind, with today's nine steps; a region's map is another, with its own; other look-judged work (a manner, a material, a cast member) can be a third without a copy of the machinery. A subject's views are declared once in a spec that every command reads, never inferred from file names ([F08], [F11]).

**[B04] One tracked ledger a subject.** State moves, looks, passes and the user's words are lines of one tracked file beside the baton. `next` and `state` refuse when the baton's state disagrees with the ledger's last move, which holds against every route of hand edit; the hook denies Edit and Write on that one path, an exact match. This replaces the substring hook's rule for state lines and the two files in ignored scratch ([F09]).

**[B05] The session cannot change its judge outside Close.** A hook refuses edits under `Tools/parts` unless the subject's state is Close. The user's commit is the second guard ([F15]).

**[B06] The user's word is recorded from the user.** `approved`, `faults` and a raw look reach the ledger from the user's own prompt, by a UserPromptSubmit hook, and the session's commands for them refuse without that record. If the hook does not see a slash command's text ([F14]), the fallback is decided now: the answer is a `tugrun` offer the user presses, and the PreToolUse hook denies the session those commands. Which of the two is built is settled by a small trial at the start of the work, not by a question to the user.

**[B07] The tool draws every sheet.** From the declared views and switches, the tool draws the stills and tiles the judge sheet, the paired sheets and the picture of the model alone. The session does not compose what a looker sees, and no part writes a tiling tool ([F12]).

**[B08] The tool runs every look and records it.** Cold, paired (the tool chooses the order and keeps it) and captionless, for the aim and for every pass of every building step. It starts the fresh agent itself, gives it the words whole, and writes the answer to the ledger. A typed answer is refused. Gates read the ledger ([F03], [F13]).

**[B09] The user's look comes before any mending loop.** In every step that generates a first form, the stop for the user's raw look comes as soon as the first pictures exist, before any check must pass. At that stop the tool shows, for every view, the overlay of the traced contours on the still ([F06]), the curves set aside, the count of coordinates typed by eye, and what the method cannot check. `next` prints the user's last recorded words until the step ends ([F04]).

**[B10] A pass is a command.** `begin`, `keep` and `drop` for every building step on any model file: `begin` takes the lock and copies the file, the tool draws and runs the paired look, `keep` or `drop` follows from its answer and `drop` puts the file back. The ledger records each pass, so `next` names the pass in flight after a compaction. The stall rules (three passes dropped in a row, the same fault first for three kept passes) are counted by the command, which then says "diagnose" and refuses another pass until a diagnosis line is recorded ([F10]).

**[B11] Every rung has a gate or is not on the page.** A step's page lists only what its gate holds or what a method declares. The gates of the building steps require the recorded looks, a taken lock and a changed model file. Close's gate runs `./check-tests`, `./check-looks` and `just skin` itself. The last user stop shows the picture of the model alone first, with the captionless look's sentence. A section's length is capped by the gate ([F02], [F12]).

**[B12] A part doing no work fails every gate, as a standing test.** The sandbox run of [F01] becomes a test of the tool: for each step, a subject with filled words and empty work is refused. Every gate added carries such a test.

**[B13] The nose is carried, not restarted.** Its baton, maquette and ledger lines are migrated to the new shape, its recorded raw look kept. It is the first subject through the core, at the step where it stands.

---

## Open Questions {#open-questions}

- **Traced contours and the photograph rule ([F16]).** Either the rule in `docs/creatures.md` is amended to allow a contour traced from one photograph as points in a share of a named length, or the traced points stay out of tracked files (the lists generated into ignored scratch at draw time). This is a rule of the project and a license judgment, so it is the user's. It changes where one method writes its lists and nothing in the core.
- **What a headless look costs ([F13]).** Two agent runs a pass and twenty passes in a long step is forty runs. If the first runs show that is too slow or too dear, the choice is between one look a pass and a cheaper model for the paired look. To be settled by measuring the first passes, not before.

---

## Non-goals {#non-goals}

- **Extending `cage.spec`** with `mirror off`, closed rows or named points. Rejected: it grows one part's generator a case at a time. A non-sheet part gets a method of its own under [B02] when it is mapped.
- **Tightening the contour check's fit and edge rules.** Deferred until a second part uses `cage-grid`. Only its honesty faults are in scope, as part of carrying it over: the movies and `list.txt` in its digest, and stale stills refused.
- **A second method.** None is written here. The core is proved on the one that exists.
- **Advancing the nose.** No step of the nose is run by this work.
- **Making the lookers stricter.** The tool-run looks stop a faked verdict; they do not make a strict judge, since the session still writes the statements. The user's four looks stay the real gate, which is why [B06] is in scope and a harsher prompt is not.
- **Prose rules as remedies.** No finding here is answered by a sentence added to a page.

---

## Exit {#exit}

**An arc**, one, in `Tools/parts`, `.claude/settings.json`, `Scripts/parts-hook.sh`, the pages under `parts/` and the `/part` skill. Its steps, in the order they lean on one another:

1. The trial of the UserPromptSubmit hook on a slash command, which settles which form of [B06] is built.
2. The core split from the method: subject, steps and views as data; `cage-grid` moved behind the method's edge with its digest and stale-still faults mended ([B02], [B03]).
3. The tracked ledger, the disagreement check, and the hooks for the ledger and for `Tools/parts` ([B04], [B05]).
4. The user's word, in the form step 1 chose ([B06]).
5. The tool drawing and tiling every sheet ([B07]).
6. The tool running and recording every look, with the cost of the first runs measured ([B08]).
7. The raw-look stop moved first, with the overlay and the method's cannot-check list ([B09]).
8. `pass begin | keep | drop` with its stall rules ([B10]).
9. The gates: recorded looks, lock and changed model for building steps; Close running its checks; the section cap; pages cut to what is gated ([B11]).
10. The no-work test for every step ([B12]).
11. The map as a subject with its own steps ([B03], [F08]).
12. The nose migrated, and `parts/README.md`, `parts/tools.md`, the step pages, the skill and `CLAUDE.md` brought to the commands ([B13]).
