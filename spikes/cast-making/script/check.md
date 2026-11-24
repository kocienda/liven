# The check

The copy of `Examples/narration.liven` the job ran on had the MD5 `35d0f1c843443fee0ccec962419c3297` before Make Cast for Script… and the same after both members were drawn: the scene file is byte for byte as it was. Its `narration.txt` and `narration.words.json` were not touched either; `[narration]` still names the script alone.

What the assistant did after the confirmation, as the transcript showed it: for each of `picture` and `style-file` in turn, one Write of `props/<name>.toml`, a Check of it, stills alone on the day and the night ground and at 96, 48 and 24 px, each looked at, then `liven check` of both props and of the scene. It used neither member in the scene, as the prompt says it must not, and told the user how to.

Seen: in a scene's conversation the stills of a prop file were named "Draw frame at 0 s", since the window named a still of a prop only in a prop document. Mended: a still of a prop beside the scene is named Draw prop with the member's name (`ToolPresenting`).

`stills/` holds each member's full form on both grounds, drawn with `liven still <prop> --style carved|carved-night --size 240`; the repository ignores every PNG, so that command draws them again.
