<!-- tug-brief: d622e007 -->
# Diagrams and charts

**Purpose:** Liven cannot draw a diagram or an informational graphic without every box, line and label being placed by hand. The user wants that core ability in Liven, for explanatory shots and for the Storyboard, modeled on what Tug's charts and diagrams do and owing nothing to Tug's code.

---

## Purpose {#purpose}

The user began by asking whether Tug's diagram and chart drawing and Liven's drawing and animation could be made one thing: "Feels like I would like the diagramming in Liven for the storyboard feature. What can we do here... and should we?"

A first proposal had Liven link Tug's compiler. The user ruled it out: "A person who checks out the Liven project would *also need to check out Tug?* That's a showstopper." And said what is wanted instead: "I really want the core ability to draw diagrams and informational graphics in Liven. I don't expect Tug to pick up any Liven features. So: do we just look at what Tug does, take it as inspiration, and implement a similar file-format-based language in Liven... one that maybe gets sensibly revised and extended to accommodate the font, style, scaling, and styles issues you raised?"

That is the work: a language for diagrams and charts in Liven's own files, drawn by Liven's own engine.

---

## Evidence {#evidence}

**[F01] Tug's language is a closed set of forms with no coordinates.** A spec names a form and its parts and relations, and the form decides every position. There are six diagram forms (`flow`, `sequence`, `layers`, `stack`, `states`, `tree`) and ten chart forms (`bar`, `line`, `area`, `sparkline`, `dots`, `histogram`, `spans`, `heat`, `bullet`, `scatter`). Read from Tug's `tugdeck/crates/tuggraphics/src/diagram/` and `chart/`, and from its plugin's reference for both. **(verified)**

**[F02] The diagram forms are about 7,000 lines of Rust.** `diagram/` is 6,921 lines by `wc -l`, of which `spec.rs`, the checking of a spec, is 1,852, `flow.rs` 1,102, `states.rs` 785, `pen.rs` 639, `stack.rs` 612, `sequence.rs` 530, `layers.rs` 489 and `tree.rs` 292. The chart forms' own files were not counted. **(verified for the diagram half)**

**[F03] Much of Tug's engine serves a web page and has no use here.** Its forms write a small drawing program which an SVG renderer reads; text is measured in rounds because a page measures with its canvas; and a figure carries a table view, hover regions and references to files and commits. Liven draws with Core Graphics and measures with Core Text directly. **(verified, `tuggraphics/src/draw/`, `measure.rs`, `chart/mod.rs`)**

**[F04] Tug's forms are sized in fixed pixels for a transcript.** Type is 13, 12 and 11 px by role (`TypeRole::fixed_size`), a connector is 2 px wide, a margin 16 px, and a figure is meant to stay within 1,040 px. A Liven frame is 1080 by 1920 by default and is watched as video. What sizes read well in a frame was not measured. **(the constants verified; the legibility claim is judgment)**

**[F05] Tug's diagram has one plain look, owned by one pen.** `diagram/pen.rs` draws every box, key disc, connector and label chip, "so the forms say only where". Its marks are thin outlines and 2 px lines. Liven's looks are strong manners: Neomod is solid enamel parts with no line and one hard shadow, Tooled is bright hide with a light edge (`docs/neomod.md`, `docs/tooled.md`). **(verified by reading; no diagram has been drawn in either look)**

**[F06] Liven already has every mark a form would write.** `rect`, `disc`, `path`, `line` and `text` with the paint keys, groups, `id` names, and placement `on` a named thing (`docs/liven.md`, "The shapes", "Groups", "Anchors"). A style holds a palette of roles, the widths a line is drawn at in `[drawing]`, a shadow and a face. **(verified)**

**[F07] Liven's acts already cover a figure's entrances.** `draw` reveals a stroke along its length, `appear` grows and fades a thing in where it stands, `move` takes it to another pose, and each is timed at a marker, which may quote the narration (`docs/liven.md`, "The acts, in order", "Narration"). **(verified)**

**[F08] The engine already turns one entry into many shapes.** A cast member is a saved group of shapes that a scene puts on the Stage by name, and `each` makes many of one over rows of data (`docs/liven.md`, "Cast members", "Data: each over rows"). How either is expanded inside `Scene.swift` was not read. **(the features verified; the mechanism not read)**

**[F09] The Storyboard set roughs aside.** `briefs/liven-storyboard-brief.md` lists as a non-goal "a still the assistant draws for a proposed shot, so the video can be judged as boards before anything is animated. Wanted, and explicitly later." A shot is `proposed` while it holds nothing (`Sources/LivenAppCore/BreakdownList.swift`). **(verified)**

**[F10] "Figure" already means something else in Liven.** `Sources/LivenKit/Shapes/Figures.swift` holds `line`, `arc`, `polygon` and `star`, which `docs/liven.md` calls the figures, and `briefs/liven-figures-brief.md` uses the word for people and animals. **(verified)**

**[F11] Both projects name color by role and set type in IBM Plex.** A Liven scene asks for `blue` and the style decides; a Tug figure asks for `good` or `series-1` and the theme decides. Liven's `ink` is the one role name the two share today. **(verified, `Sources/LivenKit/Style.swift`; Tug's `draw/mod.rs`)**

---

## Decisions {#decisions}

**[B01] Liven gets its own language for diagrams and charts, written in Swift in LivenKit.** Nothing of Tug's is linked, vendored or fetched, and nobody needs a Tug checkout to build, change or understand it. This keeps the rule that the engine depends on Apple's frameworks alone. Linking Tug's compiler was proposed first and rejected by the user.

**[B02] Tug is the model: the same forms, the same field names, the same rules.** The sixteen forms of [F01] keep their names, and their parts keep Tug's spelling (`columns`, `edges`, `rows`, `series`, `tone` and the rest), so what is learned in one carries to the other and a Tug spec can be rewritten as a Liven one by rote. The rules carry too: no x and no y, a budget for each form, and a diagram or chart that is over its budget or has a slip in it still draws. Tug's Rust is the reference for each form's layout, and Tug's golden specs are the first test cases.

**[B03] They are called diagrams and charts, never figures.** **(my call on the names)** A scene writes a `[[diagram]]` or a `[[chart]]` table, each with a `form`, beside `[[shape]]` or inside a shot. The code is `Sources/LivenKit/Forms/`. "Figure" is taken twice over [F10].

**[B04] The language is TOML, in the scene file.** A diagram or chart is part of a scene as a shape is, takes `at` and `size` to place and scale its box, and is edited, undone and saved with the scene.

**[B05] A form writes ordinary Liven shapes, each part named.** The form's output is a group of `rect`, `path`, `line` and `text` shapes [F06], not a picture of its own. So every part is drawn, styled, selected, shown on the Score and addressed as any shape is, and another thing can land `on` a box. Nothing new is drawn below the form. One shape that drew the whole diagram itself was considered and rejected: its parts could not be timed, selected or anchored without building all of that a second time.

**[B06] Sizes are shares of the box, not pixels.** Type, gaps, corner radii and line widths follow the size the diagram or chart is drawn at, with a floor on type so nothing is drawn too small to read in a frame. Budgets are set for a frame and are tighter than Tug's [F04]. The numbers are found by drawing, not carried over.

**[B07] A diagram is drawn in the look's manner, through one pen.** One pen draws every box, connector, label and chart mark, as Tug's does [F05], and it draws them through the style: its `[drawing]` widths, its shadow, its face. A box in Neomod is a part of that manner and not a thin outline. Each built-in look maps the four tones (`good`, `bad`, `caution`, `outside`), the accent and the eight series colors onto its own paints. A look with no mapping of its own takes a fallback, so a diagram draws in any style.

**[B08] Text is measured with Core Text in the face it is drawn in.** Layout asks for a string's size directly [F03]. A name too long for its place is cut with an ellipsis and secondary text wraps to two lines, as in Tug.

**[B09] Time is part of the language.** A `build` table binds a named part's arrival to a marker, so a box lands on the word that names it. A part with no entry arrives in the form's own order, spaced by the style's timing. The act is the part's kind's: a connector is drawn along its length, a box and a label appear, a bar grows from its base [F07]. A diagram or chart with no `build` and no motion asked for is whole from its first frame.

**[B10] A laid-out part is not moved by hand.** The form places it. Dragging a part on the Stage is refused, and the whole diagram or chart is moved and sized by its box. A part nudged out of place contradicts the form, and the next edit to the spec would have to decide whether to keep the nudge.

**[B11] What Tug has for explaining code is dropped.** No key discs, no `what` and `where`, no keyed table, no hover, no references to files or commits, no table view of a chart. They serve a transcript [F03].

**[B12] All sixteen forms are in scope; two come first.** One diagram form and one chart form prove the pen, the sizing, the looks and the builds. `layers` and `bar` are the simplest of each kind. The other fourteen are planned and follow, `flow` among the first of them: it is the most wanted and the hardest, since it routes edges round boxes [F02]. The pen, the sizing and the build table are made so that each later form is an addition and never a redesign.

**[B13] The Storyboard gets both uses.** A shot that explains something is a diagram or a chart and its builds, with no coordinates to write. A proposed shot may hold a diagram or a chart as its rough [F09], so its board shows a picture before anything else is drawn. A rough of something that is no diagram stays uncovered.

**[B14] Liven and Tug may drift.** Nothing shares bytes, so a form may grow apart from its model where a frame wants something a transcript does not. A common spec, interface or feature list between the two may be defined someday; nothing is done toward it now.

**[B15] No posted frame moves.** The work adds tables, forms and a pen that no posted Short uses. `./check-frames` must still print `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **How far the manner goes.** Whether a connector in Tooled is a tooled line and whether a box in Neomod casts the hard shadow can only be judged by eye. The first form drawn in each built-in look settles it, before a second form is written.
- **How a form's shapes enter the scene.** As a cast member's do, or by another path [F08]. Reading `Scene.swift` settles it; it decides whether a part's Score row, selection and `on` anchor come for nothing or need work.
- **What a rough is to the breakdown.** Whether a shot holding only a rough is still `proposed`, and how a rough is told from the shot's finished things. Not discussed.
- **Charts bound to a scene's data.** A scene can hold rows of data and make many of one over them. Whether a chart's `series` may read those rows, and whether its values may change over time, was raised and not settled. The first chart form takes its numbers written out.
- **Which form follows the first two.** `flow` is expected; the order of the rest was left to want.

---

## Non-goals {#non-goals}

- **Linking, vendoring or shelling out to Tug's compiler.** Rejected by the user [B01]: it ties Liven to another checkout and a Rust toolchain.
- **Reading Tug's drawing program or its JSON specs as a file format.** A Tug spec is rewritten by rote [B02]; no importer is built. *Reversed by `briefs/tug-diagram-reference-brief.md` [B10]: a Tug transcript's figures are now read from its markdown by `TugDiagrams`, still with no Tug code, tool or checkout, so [B01] holds.*
- **Anything for Tug.** The user expects Tug to pick up no Liven feature, and none is proposed.
- **One engine or one language for both projects.** Considered at the start and dropped: Tug derives every position and Liven states every position and time, and neither engine can stand in for the other.
- **Moving a laid-out part by hand.** Rejected [B10].
- **Keys, the keyed table, hover and references.** Dropped [B11].
- **A pie or donut chart.** Tug has none, on purpose, and the forms are Tug's [B02].
- **A shared spec with Tug.** Later, if ever [B14].
- **A movie made from a Tug explanation.** Floated in the first proposal and not wanted here. *Reversed by `briefs/tug-diagram-reference-brief.md` [B10]: a Tug transcript saved as markdown is now a reference for Make Treatment from Reference….*

---

## Exit {#exit}

An arc, and more after it, each usable without the next:

1. **The pen and the first diagram form, still.** The `[[diagram]]` table and its refusals, the pen, the sizing by the box, text measured and fitted, and `layers` writing its shapes; the tones and series colors mapped in each built-in look; an example scene, and its picture in every built-in look judged by eye with the user before anything is built on it. The reference's words in `docs/liven.md`. The frame gate holds.
2. **Builds.** The `build` table, a part's arrival on a marker or in the form's order, the act each kind of part takes, the parts on the Score, and the refusal of a drag on a part.
3. **The first chart form.** `[[chart]]` and `bar`, with a number's formats and an axis, on the same pen and builds.
4. **The other forms.** `flow` first, then the rest by want, each a form file, its budget, its tests against the model's golden specs, and its words in the reference.
5. **The Storyboard's rough.** A diagram or chart as a proposed shot's picture on its board, once the open question about a rough is settled.

The first must land before any other. The second and third stand on it and on nothing else. The fourth wants the second, so that a new form's parts build as they arrive. The fifth wants only the first.
