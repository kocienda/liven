# Step 9: Close

**The question:** what did this teach?

**You read:** this page, `parts/<part>.md` whole, and `parts/tools.md`.

**You write:** tests, the standing gate, the documents, the lesson, and section 9 of the baton. Then you stop. The commit is the user's.

**First line of your reply:** "Close, `<part>`. I stop when the tests pass and the lesson is placed."

**Do not start** unless section 8 carries the user's approval of the finished part, with its date.

**Take the model file first:** `parts/tools.md`, "The model", "One building step at a time". If another part holds it, stop.

## Do this, in order

1. **Clean the work.** Take out of the model what the passes left and nothing uses: trial params, dead formulas, switches only a pass needed. Draw the judge sheet again afterwards: it must be the picture that was approved.

2. **Hold it by the gate.** Add the part to the standing gate with the numbers it passed on, at rest and with each mover at full: a measure file under `reels/measure/` and its bounds in `Scripts/check-skin.sh`, for the skin. Add tests for anything added to the engine, and a look in `Looks/looks.toml` where the part should be held by how it looks.

3. **Run** `./check-tests` and `./check-looks`. A red is fixed, or its test changed or deleted with the reason said; none is left standing.

4. **Bring the documents to the code:** `docs/liven.md` for anything a movie can now write, `CLAUDE.md`'s layout for new files, the part's row in the run of `docs/creatures.md`.

5. **Place one lesson.** The thing this part taught that the next part's worker would otherwise learn again. Put it in the page of the step it belongs to, under `parts/steps/`, in a sentence or two, or in `parts/tools.md` if it is a fact about a tool. If that page no longer fits one screen, merge or remove an older line to make room. A lesson about this part alone goes in its baton.

6. **Settle the folio** if it is still open, and add a dated note saying the part was built. Draw its views' stills from the model in the maquette's place, and delete `notebooks/<part>/maquette/`: the maquette was the aim, and the part now stands for itself.

7. **The photographs.** Where no creature in section 8 still waits, delete `scratch/<part>/photos/`, `pairs/`, `ends/` and `creatures/`, and any older scratch folder of photographs the Appendices list for this part. Keep the manifests. Where a creature waits, keep its photographs and say so in section 9.

8. **Tighten the baton.** Each section one screen; anything longer moved to an appendix. Fill section 9: the tests and the gate; the lesson and where it was placed; what this part assumes about work not yet done, for the parts that will sit on it, and with it the pieces and movers it shares with its neighbors (a muscle that also moves the next part, a param the next part must read); and which creatures wait, on what.

## The check

- `./check-tests`, `./check-looks` and the standing gate pass.
- The cleaned model draws the approved sheet.
- One lesson is in one page, and that page still fits a screen.
- Each section of the baton fits one screen.

## Stop

Delete this part's line from `scratch/building.txt`. Set the baton's state to `done`, with the date, or `done, creatures waiting` with their names. Say which files changed, for the user to commit.
