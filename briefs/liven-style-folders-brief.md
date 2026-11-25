# A style is a folder: Tooled out of code, and a cast that belongs to its style

**Purpose:** `tooled` is written into the engine and the app as Swift, and there is one cast, drawn in Tooled, that every style gets. A style should be something authored and distributed as assets alone, and the cast a scene draws should be its style's.

This is the first of four briefs from one sketch. The others are `briefs/liven-prop-rig-brief.md`, `briefs/liven-default-manner-brief.md` and `briefs/liven-rigged-cast-brief.md`. This one comes first and the others stand on it.

---

## Purpose {#purpose}

The user asked: "How does the `tooled` style exist in the app now? Ideally, it would be *external* to the core of the app, such that we could author a whole new style and distribute it as *assets* rather than as some combination of assets and code." And: "The cast *must match* the style. I thought that was part of what the style provided to us, eh?"

Neither holds today. Tooled is a combination of code and text held in code, and the cast is one global list drawn in Tooled whatever style a scene is in.

---

## Evidence {#evidence}

**[F01] The two Tooled looks are Swift dictionaries.** `Style.tooled`, `Style.tooledNight`, `Style.tooledPalette(night:)` and `Style.tooledDrawing` in `Sources/LivenKit/Style.swift` hold the ground, palette, type, `[drawing]` table, wobble and `twin`. They are already the exact shape of a style TOML: `Style.load` merges them as it merges a parsed file. `liven` is a third dictionary there; `tug` is the type's own default values. **(verified)**

**[F02] The cast is 21 prop files held as Swift strings.** `Sources/LivenKit/BuiltInProps.swift` is 3,704 lines: `document`, `folder`, `clock`, `lock`, `neighbor`, `baker`, `uncle`, `kid`, `flamingo`, `rooster`, `dog`, `cat`, `laptop`, `code`, `robot`, `chip`, `arrow`, `check`, `cross`, `heart`, `face`. Each is prop TOML as text. The app names a built-in by a stand-in file under `/Liven Built In/props`, a folder never on disk (`BuiltInProps.standIns`, `Cast.builtInFile(named:)`). **(verified)**

**[F03] Tooled's palette is laid under every style in code.** `Style.borrowed`, `Style.hex`, `Style.has` and `Style.dark` fall back to `tooledDayRoles` or `tooledNightRoles` for any role a style's palette lacks, chosen by the ground's lightness. This is what lets the Tooled cast load in `liven`, and it is Tooled by name in the engine. **(verified)**

**[F04] A use's label is Tooled's rule in code.** `Props.label` in `Sources/LivenKit/Prop.swift` writes the word in capitals, tracked 180, in `letter`, 19 px at 240 px and up and 10 px at 96. None of it is a style value. **(verified)**

**[F05] The app names Tooled in four places.** `docs/tooled.md` is carried as the one manner text (`Carried.manner`, `Reference.manner`) and sent under the heading "Tooled, the drawing manner" in `Sources/LivenAppCore/ClaudeCode.swift`, whose `propDrawing` and `tooledRules` say to draw in Tooled; `NewProp.swift` writes a starter "in the Tooled manner"; `PropDocument.swift` shows a prop standing alone on `tooled` and `tooled-night`; `Styling.builtIn` offers `Style.builtIn`. **(verified)**

**[F06] What Tooled draws with is already generic.** The light edge, the tube `core`, forms by size, `shed_below`, `lines = "scale"`, line widths by height and wobble are engine features read from a style's `[drawing]`. A style file can ask for all of them today. **(verified)**

**[F07] The engine already carries a resource bundle.** The built-in Plex fonts ship in `liven_LivenKit.bundle`, found beside the binary or in the app's `Contents/Resources` by `FontCatalog.builtInFolder`; `build` and the Xcode project copy it. `vids` takes the package and gets the bundle with it. **(verified)**

**[F08] A preset already installs `styles/` and `props/`.** `Presets/tug/` is a folder with a `preset.toml` and library files, added in Settings ▸ General with Add Preset…. It installs into the library's flat `styles/` and `props/`; nothing ties a prop to a style. **(verified)**

**[F09] In `liven` the cast is Tooled drawings on a dark, system-colored scene.** This follows from [F02] and [F03]: the members' colors resolve to Tooled's and their manner is Tooled's. Inferred from the code, not drawn and looked at.

---

## Decisions {#decisions}

**[B01] A style is one folder of assets.** It holds the day look, its twin where it has one, the manner's text for the assistant, the starter New Prop writes, and `props/`, the style's cast. Nothing in it is code. This is what makes a style something a person can author and hand to another.

**[B02] The carried styles ship as files in the engine's resource bundle.** They sit beside the Plex fonts ([F07]), so `liven`, the app and `vids` all find them and nothing is fetched to build. `Style.tooled`, `tooledNight`, `tooledPalette`, `tooledDrawing` and the strings of `BuiltInProps.swift` become files there.

**[B03] An added style is the same folder.** A style a user adds comes through Add Preset… ([F08]) in the same layout a carried one has, so a carried style and a distributed one are read by one path.

**[B04] The cast belongs to the style.** A use of a member is found in `props/` beside the scene, then Shared, then the cast of the scene's style. The Cast panel's "Built In" lists the scene's style's cast. The user settled this: "cast by style".

**[B05] A member's name is a contract across styles.** `document` in one style and `document` in another share the name, the params and, once rigged, the parts and poses, and differ only in drawing. Switching a scene's style redraws its cast in the new style. The user settled this with [B04].

**[B06] A style that lacks a member falls back to the `default` style's.** So a new style can ship with a partial cast and a scene still loads. Until `default` has a cast (`briefs/liven-default-manner-brief.md`), `tooled`'s is the fallback.

**[B07] The label rule is the style's.** Case, tracking, color and sizes by height move from `Props.label` ([F04]) into the style, with Tooled's values written in Tooled's files.

**[B08] The assistant draws by the scene's style's manner.** The manner text sent, the instructions that name a manner, the New Prop starter and a prop window's default grounds ([F05]) are read from the style's folder. No instruction names Tooled in code.

**[B09] `liven` stays a name that loads.** The built-in look is to be called `default`; `liven` is kept as an alias of it so every scene that names `liven` still opens and draws as it did. The user agreed. The look's own redesign is `briefs/liven-default-manner-brief.md`; here only the name and the alias are settled.

**[B10] No frame moves.** This is a move of text and a change of lookup, not of drawing. `./check-frames` prints `1149 frames, 0 differ`, every example draws as before, and each of the 21 members drawn alone on both grounds is the same picture before and after.

**[B11] Assets only holds inside the engine's vocabulary.** A style built from line, edge, core, wobble, gradients, shadow and forms needs no code ([F06]). A manner that needs a way of drawing the engine lacks still needs engine work, and that is said in the reference so nobody is promised otherwise.

---

## Calls you have not seen {#unseen-calls}

- The folder's file names are `style.toml`, `style-night.toml`, `manner.md`, `starter.toml` and `props/`; the names are mine and the arc may choose others.
- The label rule is a `[label]` table in the style; it could instead be keys of `[drawing]`.
- `tug` stays as it is, the engine's fallback values and the Shorts' look, and is not made a folder here; say so if it should move too.
- `docs/tooled.md` stays in `docs/` as the reference and the style's `manner.md` is its carried copy, as the app carries it today; the alternative is one file that lives only in the style's folder.

---

## Open Questions {#open-questions}

- **What happens to `Style.borrowed`.** With the cast found by style, a member is drawn in its own style's roles and the fallback is not needed for the cast. A user's own prop written in Tooled's color names and used in another style still needs them. Either the fallback stays for the roles a scene names, or it goes and `liven check` names the missing role. The user was asked and has not said; the arc should take the first, which changes no scene, unless told otherwise.
- **How an installed style's cast is kept apart in the library.** The library's `props/` is flat ([F08]) and two styles will have a `document`. The style's folder has to stay whole when installed, or the props be kept by style; which is for the arc to settle against `Presets.swift` and `Library.swift`.

---

## Non-goals {#non-goals}

- **One portable cast for every style.** Considered and rejected by the user: a cast drawn once matches one manner only.
- **Redesigning `default`.** That is `briefs/liven-default-manner-brief.md`.
- **Parts, poses and gestures in a prop.** That is `briefs/liven-prop-rig-brief.md`.
- **New members.** That is `briefs/liven-rigged-cast-brief.md`.
- **A new way of drawing.** No engine drawing feature is added here.

---

## Exit {#exit}

**An arc.** Its raw material, in the order it must land:

- The styles' values and the cast written as files in the resource bundle, read by `Style.load` and the prop readers in place of the Swift text, with the frame gate and the members' pictures held equal.
- The cast looked up by the scene's style, with the fallback of [B06], through `Props.expand`, `Cast`, the Cast panel, Insert ▸ Prop, `CastList` and `liven take`.
- The label rule, the manner text, the starter and the prop window's grounds read from the style.
- `default` as the name, `liven` its alias, in `Style.builtIn`, `Styling`, what New writes and the examples.
- `CLAUDE.md`, `docs/liven.md` and `docs/tooled.md` brought up to date.
