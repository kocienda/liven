# IBM Plex as Liven's built-in content typeface

**Purpose:** Liven's content (the type drawn into frames, stills and movies) is set in Apple's SF by default and whenever a face goes missing. Liven is not Apple and its content is not Apple content, so IBM Plex should be built in, shipped with its license, and used as the default, with SF available only when a scene asks for it by name.

---

## Purpose {#purpose}

The user, in their own words:

> When it comes to *Liven typographic content*, I do not want to use Apple's SF fonts at all. We are not Apple and this is not Apple content. No SF. The user interface for the app can continue to use SF as the system font. No problem. Content is another matter. If the user explicitly asks for SF, they can have it for content, just not by default.
>
> In place of SF, I want IBM Plex family fonts, both proportional and monospace, in all its variants, to be built in and distributed and used in content as the default font family. … Ensure that we include the proper licensing and notices.

---

## Evidence {#evidence}

**[F01] The `liven` look sets its type in SF.** Its `[type] font` is `systemFont`, the word `"system"` (`Sources/LivenKit/Style.swift:137`), which `Style.type` draws as `NSFont.boldSystemFont`. `liven` is the look New writes, so every new scene starts in SF. **(verified)**, read from the code.

**[F02] Every "face not found" path falls back to SF.** When a named face cannot be found, the engine draws the system's bold instead in four places: `Style.type` (`Style.swift:115-116`), `Drawing.type` (`Canvas.swift:83`), `FontCatalog.Face.font` for the `system` face (`Fonts.swift:39`), and `FontCatalog.styleFont` (`Fonts.swift:159`, where nil from it reaches `Drawing.type`'s fallback). `FontCatalog.face(named:)` answers `"system"` with the system bold (`Fonts.swift:137-142`). **(verified)**, read from the code.

**[F03] Two shapes hard-code SF Rounded Black as content.** These are the window shape's numeral (`Sources/LivenKit/Shapes/Basic.swift:34`) and the pile's slot numerals (`Sources/LivenKit/Pile.swift:146`), both `NSFont.systemFont(weight: .black)` with the `.rounded` design. The posted Shorts draw both: `Tests/LivenKitTests/Fixtures/vids/short-shell.toml` uses `numeral`, and `short-layout.toml` uses `choreography = "pile"`. **(verified)**, read from the code and fixtures.

**[F04] Strip labels are set in the system UI font.** `Drawing.strip` labels each frame with `CTFontCreateUIFontForLanguage(.system, 13, …)` (`Sources/LivenKit/Strip.swift:34`). That text is drawn into the strip picture that `still --strip` and `draw_frame`'s `through` produce. **(verified)**

**[F05] The `tug` look already names Plex, but only works because Plex is installed on this Mac.** `Presets/tug/styles/tug.toml:46` and the engine's own default (`Style.swift:40`) name `IBMPlexSans-Bold`. Nothing in the package carries the font: `~/Library/Fonts` here holds 16 IBM Plex Sans OTFs, version 3.005, "Copyright 2018 IBM Corp." (per `system_profiler SPFontsDataType`). On a Mac without Plex, `tug` silently falls back to SF ([F02]). **(verified)**

**[F06] The package ships no font and declares no resources.** `Package.swift` gives no target any `resources`. `build` copies into `Contents/Resources` only the `liven` binary, `App/AppIcon.icns` and `docs/liven.md` (`build:68-71`). vids depends on this package as a local path (CLAUDE.md), so anything the engine carries has to reach vids through SwiftPM. **(verified)**

**[F07] `FontCatalog` already has an ordered set of places and lists them under headings.** `Place` is `scene, library, mac`, nearest wins (`Fonts.swift:9-20`). Font files in a `fonts/` folder are registered for the process only (`register`, `Fonts.swift:97-103`). `liven fonts` prints one heading per place (`FontCatalog.text`). The inspector's Font section (`Sources/LivenAppCore/FontFields.swift:31-33`) and the `&` completion (`FontCompletion.swift:23-30`) each map `Place.allCases` to "This Scene", "Shared" and "On This Mac". **(verified)**

**[F08] Menlo is used as content, but it is not SF.** `Examples/chirp.toml:29` and the vids fixture `vhome-chirp.toml:27` set `font = "Menlo-Bold"`. **(verified)**

**[F09] IBM Plex is licensed under the SIL Open Font License 1.1, with "Plex" a Reserved Font Name.** The OFL allows the fonts to be bundled and redistributed with software, including commercial software. It requires the copyright notice and the license to travel with the fonts, forbids selling the font files on their own, and keeps the reserved name off modified versions. It places no conditions on documents or pictures made with the fonts. This is from knowledge of the license, not read from a file in this repo; the arc confirms it against the `LICENSE.txt` IBM ships with the release it bundles.

**[F10] Plex's embedding bits should allow Convert to Paths.** `TextPaths`' gate (`FontEmbedding`) refuses only Restricted License, Preview & Print and bitmap-only `fsType`. Plex is expected to be installable (`fsType` 0). This is inferred, not measured; a test over the bundled files confirms it.

---

## Decisions {#decisions}

**[B01] SF is never content by default; the app's UI keeps the system font.** Only content changes: frames, stills, movies and strips. Underling, the inspector, the transcript, the timeline and every other window keep `NSFont.systemFont`. This is the user's line between interface and content.

**[B02] IBM Plex is carried in the engine as a LivenKit resource.** The static OTF faces go under `Sources/LivenKit/Fonts/IBMPlex/`, declared with `resources: [.copy(…)]`. Carrying them in LivenKit means `liven`, `Liven.app` and vids all get them from one place ([F06]). Static faces are used rather than variable ones so the PostScript names `font` already takes (`IBMPlexSans-Bold`, `IBMPlexMono-Regular`, …) keep resolving unchanged. `build` copies `liven_LivenKit.bundle` into `Contents/Resources`, where both the app and the bundled `liven` binary find it, and `Liven.xcodeproj` does the same. Nothing is fetched at build time; the files are checked into the repo.

**[B03] The families carried are Plex Sans, Sans Condensed, Serif and Mono, in every weight with its italic.** That is about 60 files, roughly 10 MB. It covers the user's "proportional and monospace, in all its variants" for Latin text. The script families are outside this brief ([Non-goals](#non-goals)).

**[B04] `FontCatalog` gains a built-in place, between the library and the Mac.** The lookup order becomes: `fonts/` beside the scene → the library's `fonts/` → **built in** → this Mac. A scene or a library can still override Plex with its own files. The bundled Plex beats any Plex the Mac has installed, so a scene draws the same on every machine and stops depending on the user's `~/Library/Fonts` ([F05]). The built-in faces are registered for the process the same way a `fonts/` folder's are. The new place appears as a heading wherever places are listed: `liven fonts`, the inspector's Font section and the `&` completion ([F07]) each show **Built In**.

**[B05] Plex replaces SF as the default and as every fallback.**
- The `liven` look's `[type] font` becomes `IBMPlexSans-Bold`, matching `tug`'s.
- Every "face not found" fallback in [F02] becomes IBM Plex Sans Bold from the bundle, never the system bold.
- Strip labels ([F04]) become Plex Sans.

**[B06] The window and pile numerals move to Plex Sans Bold, and their frames move on purpose.** Plex has no Black weight, so Bold, its heaviest, stands in for SF Rounded Black ([F03]). This changes frames of the posted Shorts. That is allowed because the change is meant: CLAUDE.md's frame rule covers changes "not meant to alter a posted Short". The `./check-frames` reference cache is re-made once, deliberately, and the commit message says so. Every other frame must still compare equal.

**[B07] SF stays available when a scene asks for it.** `font = "system"`, and a `[type] font = "system"`, keep drawing the system's bold, and an SF face named from the Mac keeps resolving through the Mac place. Nothing reaches SF unless a scene names it. The docs (`docs/liven.md` near line 179), the `FontCatalog.text` hint line and the assistant's lettering instructions (`ClaudeCode`) are reworded to say this: Plex is the default, and `system` is SF on request.

**[B08] The license and notices ship wherever the fonts do.**
- IBM's `LICENSE.txt` (the OFL 1.1 text with IBM's copyright line) sits unedited beside the fonts in `Sources/LivenKit/Fonts/IBMPlex/`. Because that folder is the resource bundle, the license reaches the app, `liven` and vids along with the fonts.
- A new `THIRD-PARTY-NOTICES.md` at the repo root names IBM Plex: its version, IBM's copyright, the OFL 1.1, where the files are and their source. `build` copies it into `Contents/Resources`.
- The app's About panel credits say "IBM Plex, © IBM Corp., licensed under the SIL Open Font License 1.1" and point to the full text.
- The font files are copied exactly as IBM publishes them and never modified, so the Reserved Font Name causes no problem.
- If a built-in Plex file is ever copied into a `fonts/` folder (by Add to Shared or `take`), its license file is copied with it.

**[B09] The bundled release should match the installed 3.005 Sans Bold if possible.** The `tug` look's text will now come from the bundle instead of `~/Library/Fonts` ([B04]). If the bundled outlines differ, every Short's type would move. So the arc bundles the Plex release whose Sans Bold draws the same as 3.005, and `./check-frames` is the proof. If no available release matches, the arc stops and asks the user ([Open Questions](#open-questions)). It does not quietly re-baseline.

**[B10] Rendered content needs no notice.** The OFL places no conditions on frames, movies or stills ([F09]), so exports carry nothing new. A test confirms that `FontEmbedding` allows the bundled faces, so Convert to Paths and Convert to Pen Path work on Plex ([F10]).

---

## Calls you have not seen {#unseen-calls}

- The resource folder is `Sources/LivenKit/Fonts/IBMPlex/`, and the notices file is `THIRD-PARTY-NOTICES.md` at the repo root. To change either, rename it in [B02] or [B08].
- The new place is named **Built In** in every listing. To change it, give [B04] another heading.
- Strip labels use Plex Sans, not Plex Mono. To change it, name Mono in [B05].
- No `[type] mono` style key is added. Plex Mono is built in and can be named, but no style makes it a default for code. To change it, add the key with `IBMPlexMono-Regular` as its default.
- `chirp`'s `Menlo-Bold` is left alone, because Menlo is not SF ([F08]). To change it, move those scenes to `IBMPlexMono-Bold`, which moves the `vhome-chirp` frames too.

---

## Open Questions {#open-questions}

- **Does a current Plex release draw Sans Bold the same as the installed 3.005?** This can only be settled by measuring: bundle a candidate release and run `./check-frames` with the numeral change held back. If none matches, the user decides between re-baselining the Shorts' type along with the numerals and bundling the older release.
- **How the SwiftPM resource accessor finds the bundle inside `Liven.app` and next to the bundled `liven`.** `Bundle.module` looks in a few candidate places, and the arc confirms that `Contents/Resources` is one of them for both binaries before relying on it, or else finds the bundle explicitly. This is a mechanical detail, not a product decision.

---

## Non-goals {#non-goals}

- **Changing the app's interface typeface.** The UI keeps SF as the system font ([B01]).
- **Removing SF as a choice.** A scene that names `system` or an SF face still gets it ([B07]).
- **Plex's script and CJK families.** Plex Sans Arabic, Devanagari, Hebrew, Thai, Thai Looped, JP and KR are not carried. JP and KR are tens of MB each. Any of them can be added later the same way.
- **Variable fonts.** Static faces keep the existing PostScript names working ([B02]).
- **Replacing every Apple face in content.** Only SF is excluded. Menlo and the Mac's other faces stay nameable.

---

## Exit {#exit}

An arc. The first steps, in this order:

1. Bring in the Plex release ([B09]), with its `LICENSE.txt`, as a LivenKit resource. Add the built-in place to `FontCatalog` and its heading to `liven fonts`, the inspector and the `&` completion.
2. Get the bundle into `Liven.app`, next to `liven`, and into the Xcode project. Run `./check-frames` with only this change and confirm the Shorts' type is unchanged.
3. Switch the defaults and fallbacks to Plex ([B05], [B07]), along with the docs, the hint line and the assistant's instructions.
4. Move the numerals ([B06]) and re-make the frame reference once, in its own commit.
5. Add the notices and the About credits ([B08]), plus the embedding test ([B10]).
