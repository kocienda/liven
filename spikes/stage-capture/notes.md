# stage-capture

Run 2026-12-08, on macOS 27.0.1. This folder has no `spike.toml` on purpose: it asks nothing about how a picture should look, so `liven spike` does not list or draw it. It is kept because `main.swift` is the seed of the stage agent's recorder.

## The two questions

1. Can ScreenCaptureKit, from another process, record a background Tug window at a steady 30 frames a second, with its corners and shadow?
2. Which process is a Screen Recording request charged to, and how often does the system ask again?

Both answers are yes-shaped: it can, and the charge goes to whichever app is responsible for the process, so the recorder has to be a process of its own.

## What was run

`main.swift` builds to `StageSpike.app` (`build.sh`), a windowless app with four modes: `preflight`, `request`, `windows` and `record`. Each writes `<out>/<mode>.json`, since an app opened by LaunchServices has no stdout.

The subject was the `vids` driver `vd-short-time.test.ts`, run by `./vid shot short-time --record-only` (`subject.sh`). It launches a `Tug-apptest` instance in the background, with its window one level below normal, stages for about 260 s, then Tug records itself for 28 s with its own `captureBurst`.

## Recording

| | Outside (ScreenCaptureKit) | Tug's own burst |
|---|---|---|
| Length | the whole 330 s run, one stream | 28.4 s, under its 30 s cap |
| Frames | 9,674, every one complete | 861 |
| Rate | 29.3 a second, steady in every 30 s stretch | 30.3 a second |
| Gap between frames | median 34 ms, p95 37 ms, worst 48 ms | median 33 ms, p95 36.9 ms, worst 38 ms |

`reports/record-own-grant.json` is the run made under the spike's own grant. A run made earlier on Tug's borrowed grant gave the same numbers.

- **Corners and shadow are in the picture**, with alpha around them. With the shadow on, the window is drawn smaller than the buffer asked for (a content scale of 0.906 in that run), so a buffer sized from the window's frame alone loses resolution. The frame's own `contentRect` says where the window sits.
- **A window resized mid-stream is scaled down to fit the buffer the stream began with**. The recorder starts after staging, or updates its configuration on a resize.
- **Asking for 30 frames a second gives 29.3.** Ask for 60 and choose frames by timestamp.
- **One stream ended by itself.** In the first run the stream stopped after 4 s with error -3815, "Failed to find any displays or windows to capture", two seconds after the window first appeared. It never happened again in two further runs. The recorder restarts a stopped stream on the window as it then is, and logs the stop.

## Who holds the grant

| How the spike was started | Responsible process | Screen Recording | Accessibility |
|---|---|---|---|
| Executed directly from a Tug session's shell | `dev.tugapp.app` | yes, Tug's | yes, Tug's |
| Opened by LaunchServices, before a grant | `com.kocienda.liven.stage-spike` | no | no |
| Opened by LaunchServices, after the grant | `com.kocienda.liven.stage-spike` | yes, its own | no |

The three reports are `reports/preflight-*.json`. The system's own record (`~/Library/Group Containers/group.com.apple.replayd/ScreenCaptureApprovals.plist`) logged the directly executed captures against the release `Tug.app`.

## Where the app lives

A request made by the app while it sat in `/tmp` never reached System Settings. `tccd` logged `kLSApplicationNotFoundErr` for the bundle id: LaunchServices had no record of an app there, so there was nothing to list. Installed in `~/Applications` and registered with `lsregister -f`, the same binary was listed and granted.

## Asked again every 30 days

The approvals record holds a policy for each app: 2,592,000 s (30 days) for 13 of the 17 apps on this Mac and 7,776,000 s (90 days) for the other 4. This was read from the record. No prompt was witnessed.

## Apple Events are refused

`tccd` logged that under the hardened runtime `kTCCServiceAppleEvents` "requires entitlement com.apple.security.automation.apple-events but it is missing". The agent sends none.

## Not answered

- Whether a window wholly covered by others keeps delivering frames. The subject was in the background; whether anything covered it was not measured.
- Why the one stream stopped.
- Accessibility under the agent's own identity. The spike holds no such grant and none of these runs needed one.

## Left on the Mac

`~/Applications/StageSpike.app` and its Screen Recording grant. To remove both: delete the app, then `tccutil reset ScreenCapture com.kocienda.liven.stage-spike`.
