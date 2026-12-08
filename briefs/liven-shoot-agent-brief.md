<!-- tug-brief: 98d39c66 -->
# The agent: recording a shoot, and holding the grants

**Purpose:** A shoot needs pictures, and recording another app's window needs a grant from macOS that must belong to Liven whoever started the shoot. Liven has no recorder and no permissions posture at all.

---

## Purpose {#purpose}

The direction brief, `/u/src/tug/briefs/filming-direction-brief.md`, decides that Liven records every subject with ScreenCaptureKit ([B02] there) and that one agent process holds the grants ([B06] there). `briefs/liven-shoot-brief.md` builds the shoot without pictures. This brief adds the pictures, the process that takes them, and everything macOS asks of that process.

---

## Evidence {#evidence}

The spike is `spikes/stage-capture/` in this checkout; `notes.md` there has the runs and `main.swift` is a working recorder in one file.

**[F01] The recording works.** One ScreenCaptureKit stream on a background Tug window, from another process: 9,674 frames over 330 s, every one complete, 29.3 a second in every 30 s stretch, median gap 34 ms, p95 37 ms, worst 48 ms, corners and shadow in the picture with alpha around them. **(verified)**

**[F02] Three behaviours to design for.** A window resized mid-stream is scaled down into the buffer the stream began with. With the shadow on, the window is drawn smaller than a buffer sized from its frame (a content scale of 0.906 in one run); each frame's `contentRect` says where the window sits. Asking for 30 frames a second gives 29.3. **(verified)**

**[F03] One stream stopped by itself.** Error -3815, "Failed to find any displays or windows to capture", 4 s into the first of three runs, two seconds after the window first appeared. It did not recur. **(verified; cause unknown)**

**[F04] The grant goes to the responsible process.** The same signed binary was charged to `dev.tugapp.app` when executed from a Tug session's shell, and to itself when opened by LaunchServices (`reports/preflight-*.json`). **(verified)**

**[F05] The app must be where LaunchServices can find it.** A request made from `/tmp` was never listed; `tccd` logged `kLSApplicationNotFoundErr`. From `~/Applications`, registered with `lsregister -f`, it was listed and granted. **(verified)**

**[F06] The spike was signed as the agent would be.** Developer ID, hardened runtime on, no entitlements. Recording needed none. **(verified)**

**[F07] Liven is signed without the hardened runtime today.** The project sets `ENABLE_HARDENED_RUNTIME = NO` and `ENABLE_APP_SANDBOX = NO` for both configurations, the `build` script signs with no `--options runtime`, and the built bundle shows `flags=0x0(none)`. Debug and release have different bundle ids, `com.kocienda.liven.debug` and `com.kocienda.liven`. The command is bundled at `Contents/Resources/liven`. **(verified)**

**[F08] The system asks again on a schedule.** The approvals record holds 30 days for most apps on this Mac and 90 for a few. Read from the record, not witnessed.

**[F09] Whether a wholly covered window keeps delivering frames is not known.** The spike's subject was in the background; whether anything covered it was not measured.

---

## Decisions {#decisions}

**[B01] The agent is a windowless app inside `Liven.app`, opened by LaunchServices.** It hosts the shoot module, the recorder and, later, the system adapter. `liven shoot run` finds or opens it and hands it the shoot over a socket; the command itself never records ([F04]). A helper bundle inside the app, with its own bundle id, is what lets it be opened without bringing Liven's windows up.

**[B02] The agent has one bundle id for debug and release.** A grant is keyed to the bundle id and the signing identity. Two ids would mean two grants and a prompt each ([F07]). The agent's id does not change with the build.

**[B03] A build of Liven registers its agent.** Whatever builds `Liven.app` leaves the agent where LaunchServices has a record of it ([F05]). Where that is for a debug build made in the checkout, and whether registration alone is enough from a build directory, the arc settles by trying it; the spike proved `~/Applications`.

**[B04] The recorder films the perform phase of a shoot, one window-filtered stream.** It starts after staging, on the window at its final size, with a buffer sized from the frame's own content rect so the window is never scaled ([F02]). It asks for 60 frames a second and stamps every frame with its own time; choosing 30 of them is the reader's job. It restarts a stream the system stops and writes each stop into `shoot.json` ([F03]). The subject's window comes from `window.get`'s window numbers, not from a guess by size.

**[B05] All of the subject's windows are in the picture.** Menus, popovers and sheets are windows of their own. The filter takes the subject's application, not one window, when the subject can open them; a subject that draws everything in one window is filmed as one. The shoot file says which, and the default is the application.

**[B06] The pictures are frames or a movie, chosen by the shoot.** Frames as PNG with each one's time in `shoot.json`, which is what `vids` composes from today, or a movie written by the same writer `writeMovie` uses. The cursor is off by default.

**[B07] `liven grants` says what the agent holds and asks for what it lacks.** It reports Screen Recording and Accessibility as the agent sees them, opens the right pane of System Settings on request, and says in plain words that the grant belongs to Liven's agent and is asked for again by the system about once a month ([F08]). A shoot that needs a grant it lacks stops before launching the subject and says which.

**[B08] Liven turns the hardened runtime on.** The agent is signed with it from the first build ([F06]), and the app and the command follow in this arc, with no entitlements added unless a build proves one is needed. Notarizing is not part of this arc; the runtime is what notarizing will ask for first.

**[B09] The agent's socket follows the subject protocol's socket contract.** An owner-only directory, mode 0600. It accepts a shoot only from the user who owns it.

---

## Open Questions {#open-questions}

- **Does a covered window keep delivering frames?** [F09]. Settled by one run of the recorder with a window placed over the subject. If it does not, a shoot of a subject without `background` has to hold the front of the screen, which the system-subject brief assumes anyway.
- **What does the monthly prompt do to an unattended shoot?** [F08]. If the prompt blocks capture until answered, `liven grants` should say when the next one is due, which the approvals record holds. Nobody has seen the prompt arrive mid-shoot.

---

## Non-goals {#non-goals}

- **The system's content-sharing picker.** It needs a click per capture.
- **Recording the display.** [B11] of the direction brief.
- **Sound.** No shoot here needs the subject's audio; the stream can carry it later.
- **Notarizing and distribution.** [B08].
- **The Accessibility adapter.** `briefs/liven-system-subject-brief.md`. This arc reports the grant and does not use it.

---

## Exit {#exit}

**An arc**, after `briefs/liven-shoot-brief.md`. Its first steps:

- The agent bundle, its fixed id, and the build's registration of it ([B01]–[B03]), proved by `liven grants` reporting the agent as its own responsible process.
- The recorder, lifted from `spikes/stage-capture/main.swift`, with the buffer, rate and restart rules of [B04].
- `liven shoot run` handing a shoot to the agent, and frames with times in the bundle.
- The covered-window run ([F09]).
- The hardened runtime across the app and the command ([B08]).
- One real shoot of Tug through its subject door, compared against the spike's numbers.
- The spike's app and grant removed from the Mac once the agent holds its own, with the user's confirmation.
