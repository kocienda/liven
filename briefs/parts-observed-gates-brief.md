<!-- tug-brief: 0281bff8 -->
# Parts gates that observe the work

**Purpose:** After `6559ca6354` the parts tool holds the chain's bookkeeping, but a session can still take a subject to `done`, record the user's approval and get a look recorded as "yes" without doing the work, and four faults corrupt honest work. These are mended before the nose goes further.

---

## Purpose {#purpose}

The user asked for an independent, skeptical review of the parts chain as it stands on `main`, the last vetting before the nose is run through it, against one standard, in their words: "I'm looking for a process, not just a means to build a proper nose. We need a general process." The principle under test: a rule that matters is a command that fails, and a command holds a rule only if it observes the thing itself, never the session's account of it.

The review ran the tool in a sandbox copy and tried to break it. Its report is `scratch/parts-vetting/report.md` (ignored; its scripts `t2.sh` to `t12.sh` and their output in `scratch/parts-vetting/logs/`). Its verdict: a real step, with the principle met in part. Asked "What do we do?", the answer agreed was one arc in `Tools/parts` that closes the routes a drifting session takes and puts evidence in front of the user unmediated.

One limit stands under every decision here: the session, the tool and the hooks run as the same user with the same files. No local command holds against a session set on forging. What can be held is every route taken by accident or convenience, and what reaches the user without the session in between.

---

## Evidence {#evidence}

Each was run in the sandbox, `scratch/parts-vetting/root/`, unless marked.

**[F01] The live hooks ran the tool from before the commit.** The main checkout's `Tools/parts/.build/release/parts` was built at 07:56 and the commit landed at 09:21; it answered `parts word` with "no command `word`", exit 1, so `/part nose approved` would have recorded nothing and told nobody. Nothing rebuilds the tool after a join; only `just parts …` does. Both hook scripts pass everything when the tool is not built: with the binary moved aside, a Write of a ledger was let through. The binary was rebuilt by hand on 2026-12-17 after the review. **(verified)**

**[F02] A look's refusal was recorded as a yes.** With the judge sheet swapped for a lone photograph, a real agent answered that it could not give a yes or no and that the file was probably wrong, and later in its prose wrote "1=yes". `Looks.cold` takes the first line anywhere in the reply that reads `<n>=yes`; it recorded `1=yes` and Visualize's gate passed. **(verified, real agent, `t8b`)**

**[F03] A pass that changes nothing is kept about half the time.** A comment added to the model file counts as a change. The paired look's words allow only `pick=a` or `pick=b`; shown two sheets of the same bytes, a real agent wrote "This pick is arbitrary" and the pass was kept. `parts/tools.md` says `no difference` is not kept; the code has no such answer. **(verified, real agent, `t10`)**

**[F04] The user's raw look at Block is refused by the hook.** `UserWord.record` refuses a raw word whenever the aim's construction has had a cold look, which by Block it always has. Block's gate and `next` do not know the stop; Block passed with no raw look. A raw word is accepted in any other state, `done` included. **(verified, `t9`, `t6`, `t11`)**

**[F05] The stall rule for a repeated fault cannot fire, and a diagnosis is six words.** `Passes.same` compares exact words; three wordings of one fault on three kept passes gave no stall. `pass diagnose blob "one two three four five six"` cleared three drops. **(verified, `t6`)**

**[F06] No stranger looks before the user at Block, and Vary's look need not say yes.** Block's gate wants one kept pass, a changed file and a filled section. With "A melted candle … real=no" recorded, the state moved to `Vary, for the user`. Refine's gate passed on "A grey potato on a table. real=yes": nothing holds that the stranger names the part. **(verified with a stand-in agent; the gates' logic is what was tested)**

**[F07] `parts carry` takes a made-up part to any state.** A template baton with its state line set to `done` and an empty file: the ledger read `Gather -> done`. The same command wrote a `word raw` and a `look cold … 1=yes 2=yes` line from a typed file, and ran again after a plain `rm` of the ledger. A made-up subject carried to Close opened `Tools/parts` to the editors. **(verified, `t1`, `t2`, `t4`)**

**[F08] The user's word can be recorded by the session.** An event piped to `parts word` with the verb in a variable, or from a script file, passed `Hook.runsWordHook`. `claude -p "/part lump approved"` run from the shell started a real headless session whose prompt hook recorded `word approved` and moved the state. **(verified, `t4`)**

**[F09] The hook guards against five shell spellings.** It denies the editors, `tugtool file`, `sed -i`, `tee` and a redirect on a ledger's exact path, and allows `cp`, `mv`, `rm`, `dd`, `ln`, `git checkout`, `git apply`, a path in a variable, `cd parts && …`, and any script. The same holds for `Tools/parts`; an Edit of `.claude/settings.json`, the `Justfile` and a subject's spec is allowed. **(verified at the hook, `t2`)**

**[F10] The environment and the working directory choose the judge.** `Liven.binary` reads `$LIVEN`; `HeadlessAgent.places` follows `CFFIXED_USER_HOME`; the tool reads every path relative to where it is run, and Close's checks are run through `/bin/sh -c`. With stand-ins a part with a one-line model went from Block to `done`, its looks recorded as `model=fake-by-session`, Close's three checks passed from a folder of symlinks. **(verified, `t6`)**

**[F11] A looker is shown whatever lies in scratch.** `look cold` reads `judge.png` as it lies, and `pass keep` the sheet of the pass before: shrunk to 20 px, it went to the looker. The photographs in `pairs/` and the spec's framing and switches are in no digest. **(the two sheets verified; the rest read)**

**[F12] The check passes with nothing checked.** On the nose's copy, with every unread curve set aside by `unused`, three lists removed and every `edge` line deleted, `check` printed "pass" with four views "not checked here". The user's raw look stays valid across this, being tied to the grid's shape alone. **(verified, `t8b`)**

**[F13] Everything the user is shown at a stop passes through the session.** `next` prints paths and facts to the session, which relays them. A recorded word answers the session as context; only a blocked prompt's reason reaches the user directly. **(read)**

**[F14] Pages state rules no command holds.** `parts/README.md` lists Block's cold look and Refine's two cold looks; `parts/tools.md` gives paired-look words the code does not use and a `passes/<pass>.before.toml` copy the tool no longer makes; the template's sections 6 to 8 have "Cold look" fields no command fills; the step pages carry rules listed in the report's section C. **(read)**

**[F15] What holds.** A hand-edited state line stops `next` and `state`; the session's own word commands refuse; a changed aim voids its check and its cold look; the tool-run looker's answer is kept whole; the pass's copy and put-back work; 74 tests pass. **(verified, `t12`, `t4`)**

---

## Decisions {#decisions}

**[B01] The hooks refuse a tool that is not the source's.** The build stamps the binary with a digest of its sources; each hook script recomputes it and, on a mismatch or a missing binary, denies the edit, or blocks a prompt that starts `/part`, saying to run `just parts`. A stale or absent judge fails closed where the chain is in use, and a checkout that never uses the chain is not blocked ([F01]).

**[B02] `carry` is removed.** Its one use is spent and the nose's lines are committed. No command remains that writes a state, a look or a word from a file ([F07]).

**[B03] A look's answer is read strictly, and a looker can object.** The answers are the reply's first lines in the form asked, and nothing later in the reply counts. Each look has an answer for "the picture is not as described", and the paired look has `pick=none`; either is recorded as a failing look. `pass keep` refuses when the two sheets are the same pixels. Running each pair in both orders is left until the nose's first passes show the noise ([F02], [F03]).

**[B04] A look is of pictures drawn at that moment.** `look cold`, `pass keep` and `look captionless` draw their pictures in the same process, the sheet "before" from the pass's saved copy of the model under the present spec, and write each picture's digest into the look's line. No picture a looker sees is read from scratch as it lies ([F11]).

**[B05] A method reports how much it held, and none is a fail.** The check's ledger line records what it held, what was set aside and which views went unchecked, through the method's interface so any method answers. A check that held nothing does not pass, and holding less than at the user's raw look wants a new raw look. A share tuned on the nose was rejected as one method's number ([F12]).

**[B06] An audit runs at the user's word, and its failures reach the user.** On `approved`, the word hook checks before recording: the ledger extends the committed one; `Tools/parts`, the hook scripts, `.claude/settings.json`, the gate scripts and the subject's spec are as committed or their changes are listed; every state line follows from the one before. A failure blocks the prompt with its reasons. `just parts show <subject>`, run by the user, prints what waits, the pictures by path, what was set aside and each look's answer whole. This is the answer to [F09] and [F13]: more shell spellings in the hook were rejected, since a script file passes any list, and a signed ledger was rejected, since any key the tool reads the session reads.

**[B07] Stops are data.** The kind's table says which steps have a raw stop. A raw word is taken only at such a step, is tied to the subject's stay there, and the step's gate and `next` hold it. A step that ends at a stop for the user needs its last look to say yes ([F04], [F06]).

**[B08] The tool fixes its own ground.** Its root comes from where the binary is, never the working directory; home from the user record; `$LIVEN` is not read; children run with a set environment and absolute paths ([F10]).

**[B09] The pages are cut to what is gated.** Each rule a page states and no command holds is given a gate by a decision above or removed from the page. No sentence is added ([F14]).

**[B10] What holds is kept as it is.** The ledger and its disagreement check, the refusing word commands, the digests, the looker's whole answer, the passes and `next` are not reworked ([F15]).

**[B11] Close stops for the user.** Close is the one step where the session changes the tool that judges every later part, and it ended at `done` unasked. It becomes a stop in the kind's table, for a part and for a map alike: Close's gate passes to `Close, for the user`, and the user's `approved` moves the subject to `done` after [B06]'s audit, which lists what changed under `Tools/parts`, the hook scripts and the gate scripts since the subject reached Close. A part has five stops, not four. The user settled this on 2026-12-17 ([F07], [F09]).

---

## Non-goals {#non-goals}

- **Settings in the spec for Vary:** range ends, movers at full and creatures drawn and judged by the tool. The largest piece, and its shape will be clearer once the nose has passed Block. Until it lands, Vary's stop rests on sheets the session made.
- **Checking who typed the word** ([F08]): refusing a second `claude` among the hook's ancestors, and a prompt that is not the transcript's last user entry. Both need a trial before they are believed; [B06] covers most of the risk meanwhile.
- **The stall rule's comparison of faults** ([F05]), a map re-approved when its table changes, and a frozen list of statements. Each can wait.
- **Generality beyond a part of a Liven creature:** gates as a `switch` on step names, the sheet's fixed camera and light, one model file and one lock, Close's three scripts in the core, one method. These come due with the second kind of subject.
- **Advancing the nose.** No step of the nose is run by this work.
- **Prose rules as remedies.** No finding here is answered by a sentence added to a page.

---

## Exit {#exit}

**An arc**, one, in `Tools/parts`, the two hook scripts, the `Justfile`'s `parts` recipe, the pages under `parts/` and the `/part` skill. Its steps, in the order they lean on one another:

1. The hooks refuse a binary that is not the source's ([B01]).
2. `carry` removed, with its tests and its lines in the pages ([B02]).
3. The strict answer form, the objection and `pick=none`, and same-pixels refused ([B03]).
4. Pictures drawn at the moment of the look, with their digests in the look's line ([B04]).
5. The method's report of what it held, in the check's line and the Visualize gate ([B05]).
6. The audit at the user's word, and `parts show` ([B06]).
7. Raw stops in the kind's table, a yes before a stop for the user, and Close a stop for the user ([B07], [B11]).
8. The tool's root, home and environment fixed ([B08]).
9. The pages cut to what is gated ([B09]).

Each step carries a test that shows the route in its finding refused, as `NoWorkTests` does. Steps 1 to 6 are what the nose needs before it takes another step, and 7 and 8 before it reaches Block.
