# Cast-making as its own job

**Purpose:** Asking one prompt to draw good cast members and animate them at the same time is too much, and Liven has no place where drawing a member is the whole task. This brief decides how a member is made by itself: New Prop, a prop document whose assistant only draws, and a way to make the cast a script needs.

---

## Purpose {#purpose}

The user's opening concern: "it feels like it can be a bit much to ask for a single prompt to generate good cast members *and* animate them all at the same time."

The user's direction, item 3: "Cast-making as its own job: New Prop in the Cast panel, opening a prop document whose assistant is told only to draw, with a loop of write, draw alone, look, fix. And a second door: make the cast for a script."

This is the fourth of five briefs. It depends on `liven-carved-engine-brief.md` (a prop file can be checked and drawn) and `liven-carved-product-brief.md` (the manner, the styles and the built-in members the assistant imitates).

---

## Evidence {#evidence}

**[F01] There is no New Prop.** A prop comes to exist through Arrange ▸ Save Selection as Prop…, an SVG dropped on the Cast or the window, `liven import`, a template's copy, Add to Shared, or the assistant writing `props/<name>.toml`. The member menu (`Sources/LivenApp/LibraryPanel.swift:381-410`) and Insert ▸ Prop (`LibraryActions.swift:45-77`) have no item that makes one. **(verified, read from the code)**

**[F02] A prop document already has the sidebar's assistant, shown and enabled.** Nothing in the prompt path checks `doc.isProp` (`Sources/LivenApp/DocumentWindowController.swift:2166-2240`, `Document.swift:551-617`). **(verified)**

**[F03] In a prop document the assistant is told it is editing a scene.** `ClaudeCode.systemPrompt` has no prop branch (`Sources/LivenAppCore/ClaudeCode.swift:770`): it says "The user is looking at the scene `<…/props/x.toml>`", tells it to run `check`, `still`, `moves`, `behaviors` and `words` on that path, and builds its catalogs from a `moves` folder under `props/`. The API connection's text is scene-only too (`AnthropicAPI.swift:172-200`). **(verified)**

**[F04] The loop cannot run today.** `liven check` and `liven still` refuse a prop file, and the API tools check edits with `SceneLoad.draw`, which refuses it as well. The engine brief's [B09] removes this. **(verified by running the command)**

**[F05] What a prop document sends with a prompt.** The frame of the prop's drawing, the selection and the time are sent; the cast list is Shared alone and the narration is none (`DocumentWindowController.swift:2276-2296`). Member pictures are drawn with no style. **(verified)**

**[F06] The Claude Code allowlist is path-agnostic.** `check *`, `still *` and the rest are allowed for any path, and edits are allowed in the document's own folder (`ClaudeCode.swift:90-105`, 779), so a prop document needs no new permission to draw itself. **(verified)**

**[F07] The casting instruction already says where a new prop goes.** With Claude Code a new prop is written to `props/<name>.toml` beside the scene; with the API it is drawn in the scene (`ClaudeCode.swift:290-295`). **(verified)**

---

## Decisions {#decisions}

**[B01] The Cast panel gains New Prop….** It is offered on This Scene and on Shared, and in the File menu. It asks for a name, writes a starter prop file into that part's `props/`, and opens it as a document. The starter is a short Carved prop: an `about`, the manner's templates, and one small thing drawn every way the manner draws, as the spike's `starter.liven` is.

**[B02] A prop document's assistant is told only to draw.** Both connections get a prop branch of the instructions. It carries `naming`, `drawing`, `lettering`, the manner's rules, the shapes and paint part of the reference, and the built-in members as examples. It carries nothing about acts, beats, narration, moves, behaviors or pacing, and it is told not to animate. A request to animate is answered by saying that a scene is where a member moves.

**[B03] The loop is write, draw alone, look, fix.** After every change the assistant draws the prop standing alone, on both the day and the night ground, looks at the stills, and fixes what fails before it reports. It checks:

- the manner's rules, and its list of what Carved does not do;
- every face by eye, at the size it is used;
- each form at its own size, where the prop has small and mark forms.

**[B04] The full form comes first.** Per the sizes brief's [B01], the assistant draws and settles a member's large form before any small form, and draws small and mark forms only when asked or when the member is meant to be used small.

**[B05] A prop document shows the member as it will be used.** Its canvas has the Day and Night switch of the product brief's [B03], as a way of looking that writes nothing to the prop, and a way to see each of the member's forms at its size.

**[B06] The second door is Make Cast for Script….** From a scene, it reads the scene's script or narration, lists the things the script names, and marks each as already in the cast (This Scene, Shared or Built In) or missing. The user confirms or edits the list. Each missing member is then drawn as a prop beside the scene, one at a time, by the loop of [B03]. The scene's own file is not changed.

**[B07] A scene's assistant hands drawing off.** When a scene prompt needs a member that no part of the cast has, the scene's assistant makes it as a prop by the same loop before it animates, and keeps the two steps apart. With the API connection a new member is written as a prop file too, which ends the split in [F07].

**[B08] A prop's conversation is its own.** A prop document keeps its transcript and its AI settings as a scene does, so a member can be returned to and refined.

---

## Calls you have not seen {#unseen-calls}

- The items are named "New Prop…" and "Make Cast for Script…"; rename them in [B01] and [B06].
- New Prop is also in the File menu, not only the Cast panel ([B01]).
- Make Cast for Script draws members one at a time after one confirmation of the list ([B06]); the other choice is a confirmation per member.
- The API connection writes a new member as a prop file ([B07]), which changes today's behavior of drawing it in the scene.
- A prop document refuses to animate ([B02]); say so if a member should be allowed its own built-in motion, as the spike's rooster crows.

---

## Open Questions {#open-questions}

- Where Make Cast for Script… runs: as a prepared prompt in the scene's own conversation, or as a sheet that opens one prop document per missing member. The first is simpler and keeps one transcript; the second gives each member its own conversation, per [B08]. It needs the user's judgment on how the work should feel.
- What the script is when a scene has no narration. A pasted text or an attached file are both possible; the prompt already takes scripts as attachments.

---

## Non-goals {#non-goals}

- **Drawing the built-in cast.** That is `liven-carved-product-brief.md`.
- **A drawing tool.** A member is made by a sentence and refined by sentences, the canvas and the inspector, as a scene is; no new pen or brush is added.
- **Generating pictures.** A member is a prop of shapes in the manner, never a generated image.
- **A prop that animates itself.** Motion belongs to the scene.

---

## Exit {#exit}

An arc. A likely order:

- The prop branch of the instructions in both connections, tested as text.
- New Prop… and its starter.
- The prop document's Day and Night switch and its view of each form.
- The loop, proven by making three members from a sentence each (an object, a person, an animal) and showing the user the stills.
- Make Cast for Script…, once its open question is answered, proven on one of the example scripts.
