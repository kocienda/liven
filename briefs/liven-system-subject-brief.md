<!-- tug-brief: 37396b6a -->
# Any app as a subject

**Purpose:** Liven should be able to shoot an app that knows nothing of Liven. After the shoot module and the agent, it can only shoot an app that implements the subject protocol, which today is a debug Tug.

---

## Purpose {#purpose}

The user's second ask was to "extend this so that Liven can drive *any* app to generate screenshots and video screen captures", and later, of staging: "This isn't a Liven ←→ Tug feature exclusively." The direction brief, `/u/src/tug/briefs/filming-direction-brief.md`, answers with one subject contract and two adapters ([B01] there). This brief is the second adapter: the one that needs nothing from the app.

---

## Evidence {#evidence}

**[F01] The recorder already films any app.** The agent's recorder takes a window by its number or an application by its bundle id; nothing in it is Tug's (`spikes/stage-capture/main.swift`, and [F01] of `briefs/liven-shoot-agent-brief.md`). **(verified for Tug's window; no other app was filmed)**

**[F02] Accessibility and synthesized input are one grant, held by the responsible process.** The spike, executed from a Tug session, reported Tug's Accessibility grant as its own; opened by LaunchServices it reported none (`spikes/stage-capture/reports/preflight-*.json`). Posting events to another app rides the same grant. Nobody has yet granted Accessibility to a Liven process, so nothing below has been run. **(the attribution is verified; the adapter's behaviour is not)**

**[F03] Tug's harness shows the two ways to deliver input, and their costs.** Posted to the session, events go to the frontmost app and move the real pointer; a `vids` driver that did so warns that "a take that needs the front of the screen stalls" and that overlapping typing interleaves. Posted to a pid, keys arrive without the app being frontmost, but mouse events had to be rebuilt inside the app as `NSEvent`s, which only a cooperating app can do (`tugapp/Sources/TestHarness/NativeEventHandlers.swift:352-440` in Tug). **(verified in Tug's code)**

**[F04] A covered window stops painting unless the app opts out.** Tug's pid mode turns occlusion detection off for itself (`MainWindow.keepRenderingWhenCovered`). An app that knows nothing of Liven cannot be asked to. **(verified in Tug's code; other apps not measured)**

**[F05] Apple Events are refused under the hardened runtime without an entitlement.** [F10] of the direction brief. **(verified)**

---

## Decisions {#decisions}

**[B01] The system adapter implements the subject contract with macOS alone.** Launch by LaunchServices, by bundle id or path, with documents to open. `window.get` and `window.setContentSize` through the app's Accessibility window. `locate` by an Accessibility query. `act` by an Accessibility action where the element offers one, and by a synthesized event where it does not. `wait` on an Accessibility condition or a quiet period. `quit` by the app's own Quit.

**[B02] An anchor for any app is an Accessibility query.** A role, with a title, identifier or value to match, and an optional path of such steps from the window. It answers in window points, top-left origin, the same space the cooperative adapter answers in, so a shoot bundle reads the same whichever adapter made it.

**[B03] A system shoot holds the front of the screen, and says so.** The subject is brought to the front for the perform phase, the adapter confirms it is frontmost before every synthesized event, and it stops the shoot when it is not ([F03], [F04]). The adapter does not declare `background`. A shoot file that asks for a system subject is refused by anything that promised to run unattended in the background.

**[B04] Actions before events.** Pressing a button, picking a menu item and setting a value go through Accessibility actions, which move no pointer and need no particular place on screen. Synthesized keys and clicks are for what has no action: typing into a view, a drag, a hover.

**[B05] A shoot can always be stopped by hand.** One key, read by the agent for as long as a system shoot performs, ends it and releases any held modifier or button. An event source that owns the keyboard without a way out is not shipped.

**[B06] The subject is one Liven launched.** [B08] of the direction brief. A shoot file may name an app already running only with an explicit key that says so, and the command echoes that it will drive a live app before it does.

**[B07] Nothing is typed that the shoot file does not state.** No pasteboard reads, no credentials from the keychain, no text from the environment. What a shoot types is in the file or in the setup program's own verbs, where a reader can see it.

**[B08] A simple shoot needs no program.** Launch, open a document, size the window, wait, press and type at beat times, measure anchors: all of it is the shoot file ([B04] of the direction brief). The setup program remains for what needs a loop.

---

## Open Questions {#open-questions}

- **Which apps prove it?** Two or three apps of different kinds have to be shot before this is believed: an AppKit document app, a web-view app, and one with heavy custom drawing whose Accessibility tree is thin. The user has not said which apps matter to them.
- **How is the pointer shown?** With events posted to the session the real pointer moves and the stream can include it. Whether a shoot wants the real pointer or one Liven draws from the acts' record, at whatever size and with whatever click mark the style gives, is a question of look. It is a spike of Liven's own kind before it is a decision.
- **Where do unattended system shoots run?** A shoot that holds the screen cannot share a Mac with its user. A virtual machine with its own grants is the likely answer and nothing here has tried one.

---

## Non-goals {#non-goals}

- **AppleScript and Apple Events.** [B10] of the direction brief.
- **Driving an app in the background.** Only a cooperating subject can do it honestly ([F03], [F04]).
- **Recording what the user does.** That is Input Monitoring and a different feature.
- **A release Tug as a special case.** It is any app, shot this way.

---

## Exit {#exit}

**An arc**, after `briefs/liven-shoot-agent-brief.md`. Its first steps:

- Accessibility under the agent's own identity: the grant asked for through `liven grants`, and the attribution proved as the spike proved Screen Recording's.
- Launch, window and `locate` for one plain AppKit app, with a shoot file and no program.
- Actions, then synthesized keys and clicks, with the frontmost check and the stop key in place before the first event is posted ([B03], [B05]).
- The same shoot file's shape run against a web-view app and a custom-drawn one, and what each could not reach written down.
- The adapter and the anchor queries written into `docs/liven.md`.
