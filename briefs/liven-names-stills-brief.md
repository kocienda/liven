<!-- brief-skeleton v1 -->

# Names a person can read, and an AI that can look at its own frames

**Purpose:** The AI names the things it makes `a` and `b`, which nobody can follow on the timeline, and the app offers no way to rename them. And when the AI tries to draw a frame to check its own work, the app blocks it.

---

## Purpose {#purpose}

From the user's notes of 2026-11-21, after using the app with all the planned work landed:

> The names we give to *cast members* is terrible. No human is *ever* going to be able to make heads or tails of variable names like `a` and `b`. The model needs to return *descriptive names* for these elements, and of course, I need to be able to change them.

> "Rendering stills is blocked". WHY?

with a screenshot of the AI's closing message: "The scene passes `liven check`, but I couldn't draw test frames here (rendering stills was blocked), so I haven't seen it play. The thing to watch for is the spin direction". The command it had tried was `liven still <scene> --out /tmp/dice-b.png --at 3`.

Both proposals made in reply were approved ("I approve your proposal"; "apply the fix"). This is the first of three briefs from those notes, and the one to land first: it is small and makes every prompt after it better. The other two are `liven-clay-brief.md` and `liven-clay-blocks-brief.md`.

---

## Evidence {#evidence}

**[F01] The app allows the AI exactly one command.** `ClaudeCode.arguments` gives Claude Code the tools `Read`, `Edit`, `Write` and, with the checker, `Bash`, and allows `Bash(<liven> check *)` alone, under `--permission-mode acceptEdits --permission-prompts none`, so anything else that would ask is denied (`Sources/LivenAppCore/ClaudeCode.swift:46–66`). `liven still` is therefore refused. The block is the app's own allowlist, set by `briefs/liven-prompt-brief.md`. **(verified)**

**[F02] The app already has a folder for a session's pictures, and reading in it is allowed.** `ClaudeCode.pictures(session:)` is `<tmp>/Liven/<session id>/`, where the frame sent with a prompt is written; `Read(/<that folder>/**)` is on the allowlist; the folder is removed when the app quits (`ClaudeCode.swift:49,82–91`). **(verified)**

**[F03] The API connection has two tools and neither draws.** `AnthropicAPI.tools` are `replace_in_scene` and `write_scene` (`Sources/LivenAppCore/AnthropicAPI.swift:41,55`). A frame of the canvas goes with a prompt (`PromptContext`), but the model cannot ask for another. **(verified)**

**[F04] Nothing tells the AI how to name things.** `ClaudeCode.systemPrompt` says what Liven is, which file is the scene, to keep comments, to read the reference, to run the checker and to finish in a sentence or two (`ClaudeCode.swift:70–79`); the API's system text is built from the reference. Neither mentions `id`. **(verified)**

**[F05] An `id` is the name, and it is referred to in three places.** A timeline row is named by its `id`, else its kind (`TimelineRow.name`). "A group's name and a shape's `id` are one set of names, and none has a dot" (`docs/liven.md`); the engine refuses a duplicate and a dot (`Scene.swift:251,327–329`). A name is used by a shape's or group's `in`, by `on = "<id>.<part>"`, and as the key of a group's own table, `[group.<name>]`. A prop's use is named by its `id`, else `<prop>#1`. **(verified)**

**[F06] The app cannot rename an `id`.** No edit in `LivenAppCore` renames one; `SceneFile.rename` renames a key in place and is what a param's rename uses (`ParamRename`). **(verified, grep)**

**[F07] `liven check` lists every thing by name.** Its summary prints each group and shape with its notes, `hide` and `lock` among them (`Scene.swift:820–825`). **(verified)**

---

## Decisions {#decisions}

**[B01] The AI may draw stills into its session's pictures folder, and is told to look.** The Claude Code allowlist gains `Bash(<liven> still *)`, and the instructions say: draw a frame with `<liven> still <scene> --at <t> --out <pictures folder>/<name>.png`, read it, and do so before finishing whenever the change is something to be seen (a pose, a direction, a colour). The folder is the one of [F02], named in the instructions, so its frames are never beside the scene and go when the app quits. `still` is allowed with any arguments, as `check` is: Claude Code's allow rule cannot hold the `--out` path to a folder, the command writes only a PNG, and the instructions name where. This is the fix to [F01].

**[B02] The API connection gets the same ability as a tool.** A third tool, `draw_frame`, takes a time (seconds or a beat's name) and returns the frame as an image block, drawn by the engine from the scene as the tool loop holds it. Its instructions match [B01]'s.

**[B03] The AI is told to name everything it makes.** Both connections' instructions gain: every shape and group gets an `id` that says what the thing is in the scene (`ivory-die`, `crimson-die`, `total`), lowercase words joined by hyphens, never a letter or a number alone; and a thing it finds unnamed or badly named in a scene it is editing may be left as it is unless the user asks.

**[B04] `liven check` notes a name that says nothing.** A shape with no `id` that has an act or is referred to, and any `id` or group name of one or two characters, is listed in a note at the end of the check's output, which does not fail the check. The AI already runs the check and fixes what it reports [F04], so the note is what turns [B03] from a request into a habit. A posted Short's scenes are not changed by a note.

**[B05] The `id` stays the one name; there is no separate display name.** Considered and rejected: two names per thing drift apart, the file's references use the `id`, and the model would have to keep both straight.

**[B06] Anything can be renamed, and the rename carries through the file as one undo step.** A Name field heads the inspector's pane for a selected thing, and a double-click on a timeline row's name edits it in place. Renaming rewrites the `id` (or gives one to a shape that had none), every `in` and every `on = "<id>.<part>"` that names it, and for a group its `[group.<name>]` table's key and every dotted key under it, through `SceneFile` so nothing else in the file moves [F05], [F06]. A name already taken, an empty one or one with a dot is refused, saying why. A prop's use is renamed the same way. Things inside a prop are the prop file's and are renamed in the prop's own window.

---

## Non-goals {#non-goals}

- **A display name beside the `id`.** Rejected [B05].
- **Renaming across files.** An `id` is a scene's own; nothing outside the scene refers to it.
- **Letting the AI run anything else.** The allowlist grows by `still` only [B01].
- **The transcript showing the frames the AI drew.** That is `liven-clay-blocks-brief.md`'s image block.
- **Failing `liven check` on a poor name.** It is a note [B04]; a scene with `a` and `b` still draws.

---

## Exit {#exit}

**An arc** in this repo, first of the three. Its shape, as raw material: `still` on the Claude Code allowlist with the instructions' words, and `draw_frame` in the API's tools and tool loop [B01], [B02]; the naming instructions and the check's note [B03], [B04]; then the rename edit in `LivenAppCore` with its tests (a shape, a group with children, an `on` with a part, a prop's use, each refusal), the Name field and the row's double-click [B06]. `docs/liven.md` says how things are named and renamed, and the reference the AI reads says the same; `CLAUDE.md` names any new file. The proof is `swift test`, `./check-frames` printing `1149 frames, 0 differ`, and the built app: one prompt through Claude Code that makes two things, seen to draw a still and read it, with names a person can read on the timeline; and a group renamed from the inspector with its children still in it, undone to the original bytes.
