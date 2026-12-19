# Step 4: Visualize

**The question:** what exactly are we aiming to make?

**Start, and after every compaction:** `just parts next <part>`. It reads the disk and says the one next thing. Do that thing, then ask again. Do not work from memory of this page.

**You read:** this page; of `parts/<part>.md` its head, sections 2 and 3 and "Sent back"; section 3's contour files; `parts/tools.md`, "The maquette" and "The commands"; `docs/folios.md` when you reach the folio.

**You write:** the maquette in `notebooks/<part>/maquette/`, the aim folio, section 4 of the baton.

**First line of your reply:** "Visualize, `<part>`. I stop twice for you: at the first raw stills, and at the folio."

## What is made

A sketch, not the model: one rough form in depth that gives the later steps something true to aim at. It is **one cage, generated from Measure's contours**. You write two small spec files and a few formulas; two commands write the lists and the cage. You do not type a list or a cage point, and you do not write a surface as a formula of your own.

**Where the part has a target** (a mesh with named places, `parts/tools.md`, "The maquette"), the method is `target` and the maquette is the target itself, drawn: `target.spec`, then `just parts cage <part>`, and rungs 1 and 2 below are that one command. The check is the exam, and the looks judge whether the target is the right aim. `just parts next <part>` names each rung either way.

## The ladder

1. **`contours.spec`:** every curve of every contour file is read into a list, or set aside with `unused <view> <curve> <why>`. `just parts lists <part>`.
2. **`cage.spec`:** rows of points, each coordinate a formula that reads those lists, and the faces left out for openings. A coordinate that is a bare number is a guess: keep them few, and say each one at the raw look. `just parts cage <part>`.
3. **The views:** one small movie a view the spec declares, and `views.spec`, which says where each contour's origin and unit fall on its still and which curves the model shows there as an edge. `just parts sheet <part>` draws the stills, each view's traced overlay and the judge sheet.
4. **Stop: the raw look.** As soon as the first stills exist, before the check must pass: give the user what `next` lists, each still and its overlay by path, the curves set aside, the coordinates typed by eye and what the check cannot hold, say plainly what you see wrong, and stop. They answer `/part <part> raw: <their words>`, which their prompt's hook records; `next` prints those words until the step ends. Nothing is asked of another agent before this.
5. **`just parts check <part>`** until it passes, steered by what the user said: no curve unread, no list unused, every edge within its bound of its trace. A failing reading is mended in the spec or the formulas, never by loosening `views.spec` to fit the model.
6. **The list**, `notebooks/<part>/maquette/list.txt`: eight yes-or-no statements at most, from section 2's large forms, a line each. **The judge sheet**, `scratch/<part>/out/aim/judge.png`, drawn by `just parts sheet <part>`: a row a view, the still beside its photograph.
7. **The cold look:** `just parts look <part> cold` draws the judge sheet afresh, starts a fresh agent, gives it the words whole with that sheet and records its answers. A no is mended and looked at again. The command refuses a third mend of one construction: change the cage's grid or its openings, which returns you to rung 4, or send the baton back.
8. **The settings:** each end of the range, each mover at full and each creature is a `with` of the same member, drawn and read against section 3's rows.
9. **The folio** (`README.md`, "The aim folio"; `docs/folios.md`), drawn from the stills, with no `folio:` warning.
10. **Section 4:** the paths, the proportions read, the list with the last look's answers as given, and six lines on what the aim commits us to.

## The gate

`just parts state <part> pass`. It refuses unless the check stands on the maquette as it is, the user saw this construction raw, the last cold look is of the maquette as it is and says yes to every statement, the judge sheet reads as a picture, and section 4 has no blank and names no file that is missing or empty. It sets the state to `Visualize, for the user`.

## Stop, for the user

Give the judge sheet and the folio's picture by path, and one sentence. Their answer is `/part <part> approved` or `/part <part> faults: …`.

## Cannot do it

`just parts state <part> back <step> "<why>"`: to Measure where a view has no contour or a contour is wrong, to Look where a photograph is.
