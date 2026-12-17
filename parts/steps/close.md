# Step 9: Close

**The question:** what did this teach?

**Start, and after every compaction:** `just parts next <part>`. **Take the model file first:** `just parts hold <part>`.

**You read:** this page, the baton whole, `parts/tools.md`.

**You write:** tests, the standing gate, the documents, the lesson, section 9.

**First line of your reply:** "Close, `<part>`. I stop when the tests pass and the lesson is placed, for your look."

## Do this, in order

1. **Clean the work:** take out of the model what the passes left and nothing uses. Draw the judge sheet again: it is the picture that was approved.
2. **Hold it by the gate:** a measure file under `reels/measure/` with its bounds in `Scripts/check-skin.sh`, at rest and with each mover at full; tests for anything added to the engine; a look where it should be held by how it looks.
3. **The documents:** `docs/liven.md`, `CLAUDE.md`'s layout, the part's row in `docs/creatures.md`.
4. **Place one lesson, as a command where it can be one.** What this part taught that the next would learn again goes first into `Tools/parts` as something that fails, with its test; only what cannot be checked by a command goes into a step's page, in a sentence, with an older line merged or removed to make room.
5. **The folio:** settled, with a dated note; its stills drawn from the model, and `notebooks/<part>/maquette/` deleted.
6. **The photographs:** where no creature waits, delete `scratch/<part>/photos/`, `pairs/`, `ends/`, `creatures/` and `contours/`; keep the manifests.
7. **Section 9:** the tests and the gate; the lesson and where it was placed; what this part assumes of work not yet done; the creatures that wait.

## The gate

`just parts state <part> pass`: section 9 one screen with no blank and every file it names there and not empty, naming the test or measure file the part's standing gate is in, under `Tests/`, `Tools/` or `reels/measure/`; a pass kept on the model; and the model file held; then the gate runs `./check-tests`, `./check-looks` and `just skin` itself. A red is fixed, or its test changed or deleted with the reason said, and the gate run again. It frees the model file and sets the state to `Close, for the user`.

## Stop, for the user

Say the lesson and where it was placed, and which files under `Tools/parts` and of the hook and gate scripts changed. Their answer is `/part <part> approved`, which the audit at their word checks, listing what changed in the tool and its scripts since Close began, before it moves the state to `done`; or `/part <part> faults: …`.
