# Step 9: Close

**The question:** what did this teach?

**You read:** this page and `parts/<part>.md`, whole.

**You write:** tests, the standing gate, the documents, the lesson, and section 9 of the baton. Then you stop. The commit is the user's.

**First line of your reply:** "Close, `<part>`. I stop when the tests pass and the lesson is placed."

**Do not start** unless section 8 carries the user's approval of the finished part.

## Do this, in order

1. **Clean the work.** Take out what the passes left behind and nothing uses: trial params, dead formulas, switches that only a round needed.

2. **Hold it by tests.** Tests for what was added to the engine, if anything. The part added to the standing gate with the numbers it passed on (for the skin, `Scripts/check-skin.sh` and a measure file under `reels/measure/`). A look in `Looks/looks.toml` where the part should be held by how it looks.

3. **Run** `./check-tests` and `./check-looks`. A red is fixed, or its test changed or deleted with the reason; none is left standing.

4. **Bring the documents to the code**: `docs/liven.md` for anything a movie can now write, `CLAUDE.md`'s layout for new files, the part's row in the run.

5. **Place one lesson.** The thing this part taught that the next part's worker would otherwise learn again. Put it in the instruction of the step it belongs to, under `parts/steps/`, in a sentence or two. If that page no longer fits one screen, merge or remove an older line to make room. A lesson about this part only goes in the baton, not in a step.

6. **Delete the photographs** in `scratch/<part>/photos/` and `pairs/`. Keep the manifest of their sources.

7. **Tighten the baton.** Each section still one screen; anything longer moved to an appendix. Fill section 9: the tests and the gate, the lesson and where it was placed, and what this part assumes about work not yet done, for the parts that will sit on it.

## The check

- `./check-tests` and `./check-looks` pass.
- The part is under the standing gate.
- One lesson is in one step's instruction, and that page still fits a screen.
- No photograph remains. The baton is two pages at most.

## Stop

Set the baton's state to `done`, with the date. Say which files changed, for the user to commit.
