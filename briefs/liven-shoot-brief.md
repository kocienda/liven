<!-- tug-brief: db1e170b -->
# Shoots: Liven drives a subject

**Purpose:** Liven should be able to run a shoot: launch an app, stage it, drive it on a timeline, measure named parts of its window, and leave a bundle a movie can bind to. Today it can do none of that.

---

## Purpose {#purpose}

Liven draws; it has never driven anything. The direction brief, `/u/src/tug/briefs/filming-direction-brief.md`, decides that Liven is the conductor of a shoot and gives the vocabulary (subject, shoot, anchor, shoot bundle) and the subject protocol ([B07] there). This brief is the first Liven piece: everything a shoot needs except the pictures, which are `briefs/liven-shoot-agent-brief.md`.

---

## Evidence {#evidence}

**[F01] Bindings are the only way a recorded app reaches a movie.** `Bindings` (`Sources/LivenKit/Canvas.swift:6-33`) holds `cells` (rects in frame pixels, where a shape tucks to), `crops` (rects in captured pixels), `source` (a printf pattern for the capture's frames, frame 0 at the capture's t = 0) and `point` (captured pixels per point of the window). `capture(_ t:)` (`Canvas.swift:197-213`) loads a frame through `source`. It is read from `<movie>.bind.json` or `--bind`. **(verified)**

**[F02] `vids` computes those bindings from a driver's rects.** It flattens the rects under `notes` in a driver's `shot.json` by dotted path (`strip.0`, `bars.2`), converts each to frame pixels under a held camera view (`cells`) and to captured pixels (`crops`), and writes the file (`Sources/ComposeKit/Short.swift:169-204` in `vids`). The cells depend on a camera view, which is `vids`' composition; the crops depend only on the rect and the scale. **(verified)**

**[F03] A movie already has a clock a shoot can share.** `[beats]` names moments, and an act such as `tuck = { cell = "strip.0", dur = 0.5 }` lands a shape on a bound rect (`Sources/LivenKit/Scene.swift:9`, `Schedule.swift:89`). A driver today repeats those times by hand as a table of seconds. **(verified)**

**[F04] The command's parser is hand-rolled and its verbs are taken as they come.** `Sources/liven/main.swift:249-274` holds the option lists and the loop. `take` is an existing verb (`main.swift:278`) and `shots` is another (`:610`). **(verified)**

**[F05] The package has a place for logic that needs no window.** `LivenKit` is the movie language, `LivenAppCore` the app's logic without a window, and `liven` and `LivenApp` the two executables (`Package.swift:29-36`). **(verified)**

**[F06] What a driver does, by kind.** Across `vids`' drivers: evaluate script and wait on a condition in one card (118 uses), press keys (45), measure an element (39), dispatch a control action (36), size the window (35), drive a session's stream (26), set the zoom (22), spawn a session (20), seed a ledger (15), type (14), pick a menu item (13). A scene is `.at(ms, act)` and `.mark(name, ms)` (`tests/app-test/site-clips/_site-clips.ts:239-278` in Tug). **(verified)**

---

## Decisions {#decisions}

**[B01] The shoot module is a library target of its own.** It holds the subject contract, the cooperative adapter, the conductor, the shoot file's reading and the shoot bundle's writing. It depends on nothing of LivenKit's drawing, so the agent can host it and a test can drive it against a fake subject ([F05]).

**[B02] A subject is one contract.** Launch, the core verbs of the subject protocol, the subject's own verbs by name, and quit. The cooperative adapter implements it over the protocol's socket. The system adapter of `briefs/liven-system-subject-brief.md` implements the same contract later, and the conductor cannot tell which it has.

**[B03] A shoot file is TOML with four parts.** The subject (an app, how to launch it, the window's size), the anchors to measure by name, an optional setup command, and acts at times. A time is seconds or a beat's name. It may sit beside a movie and read that movie's `[beats]`, so an overture and its shoot share one clock ([F03]). Whether the shoot's keys live inside the movie file or in a file beside it is the arc's to settle against `Scene.swift`'s key list; the requirement is one clock.

**[B04] A shoot runs in four phases.** Launch the subject and say `hello`. Stage: size the window, run the setup command if there is one, wait for settled. Measure the anchors. Perform: run the acts at their times, noting each one's delivery time and each mark. The recorder, when there is one, runs across the perform phase only, which is why it starts on a window already at its final size ([F06] of the direction brief).

**[B05] The setup command reaches the subject through Liven.** The conductor opens a shoot socket of its own and names it to the setup command in the environment. Over it a program sends any core verb, any of the subject's own verbs, `anchor` to name a rect it measured itself, and `note` to attach named JSON to the bundle. The subject's socket takes one client, and that client is Liven. This is the escape hatch of [B04] of the direction brief, and it is how `vids` keeps its staging logic.

**[B06] `shoot.json` is the bundle's record.** It carries the subject's name and version, the window's content size and scale, every anchor's rect in window points, the marks, each act as delivered with its time, each frame's time when there are pictures, and the notes. Times are seconds from the start of the perform phase.

**[B07] Bindings are read from a bundle.** `Bindings` gains a reading from a shoot bundle: `crops` from each anchor's rect and the scale, `source` and `point` from the bundle. `cells` need a view of the frame the bundle does not know ([F02]), so they come from the caller, as a view by name or a rect, and the existing `bind.json` reading stays for callers that compute their own.

**[B08] The command is `liven shoot`.** `liven shoot run <file>` runs a shoot and prints one line of JSON naming the bundle, as `render` and `check` do. `liven shoot check <file>` reads a shoot file and reports what is wrong with it without launching anything. `take` is not available ([F04]).

**[B09] The protocol's normative text moves into Liven's documentation.** The table in [B07] of the direction brief becomes a section of the reference, with each verb's fields, so an app's author can implement it from Liven's documentation alone.

---

## Open Questions {#open-questions}

- **Does a shoot's time start at the movie's t = 0?** An overture plays over the head of the recording, so the two clocks are meant to be one. Whether a shoot may also start late in a movie, for footage cut into a later shot, is not settled; the arc settles it against how `footage` shots are placed.

---

## Non-goals {#non-goals}

- **Pictures.** This arc's bundle has no frames. The recorder is the agent's brief.
- **The system adapter.** Its own brief.
- **A staging language.** A shoot file states; a program computes ([B04] of the direction brief).
- **Camera views, rings and insets.** Those are `vids`' composition and stay there; a setup program may hand them through as notes ([B05]).
- **A panel in `Liven.app`.** The command comes first.

---

## Exit {#exit}

**An arc.** Its first steps, roughly in order:

- The subject contract and a fake subject for tests, speaking the protocol over a socket.
- The cooperative adapter and the conductor's four phases against the fake.
- The shoot file's reading and `liven shoot check`.
- The shoot socket, `anchor` and `note`, with a setup program in a test.
- `shoot.json`, the bundle reading in `Bindings`, and `liven shoot run`.
- The protocol and the shoot file written into `docs/liven.md`.
- One real run against Tug's subject door (`briefs/subject-door-brief.md` in Tug), if that arc has landed; the fake is enough to land this one.
