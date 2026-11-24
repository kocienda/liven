# Three members from a sentence each

The loop proved with the real assistant (Claude Code, Fable 5.1 at high effort): the built app, New Prop… on This Scene of a scratch scene in `carved`, and one sentence sent in the prop window's assistant. An object, a person and an animal, none in the built-in cast.

`first/` is the first pass, before the instructions were mended: each member's prop and its full form on the day and the night ground. `props/` and `stills/` are the members made again after the mend, which is what the three now look like. Every still is `liven still <prop> --style carved|carved-night --size 240`. The stills are not kept in the repository, which ignores every PNG: that command draws each again from the prop beside it.

The exact sentences of the first pass were lost when the session was stopped mid-step; each is given here as the assistant's own `about` of that pass restates it.

## watering-can (object)

Sentence: a watering can, the old galvanized kind, with a long spout and a rose on its end.

First pass: a sound Carved drawing, bare body, cobalt band, tube handles and a struck rose. Wrong: the file kept the starter's opening comment and the comments beside its shapes, so the prop called itself a tag on a cord.

## firefighter (person)

Sentence: a standing firefighter in turnout gear, holding a hose nozzle.

First pass: the figure stood well, barn helmet, deadpan face, bands on the coat. Wrong: the starter's comments were kept, as above; the hose was held in both hands with the hose run to the ground in a way that read as a second figure at 96 px. The remake, from one hand on the hip and the nozzle in the other, reads at every size.

## owl (animal)

Sentence: a barn owl perched on a branch and facing us, its wings folded, with a heart-shaped face.

First pass: a barn owl with the heart face, walnut wings and bare toes on a branch. Wrong: the starter's comments were kept, as above.

Remade after the mend: the comments say what the owl is, the calls in its window read Read prop, Write prop, Check and Draw prop, and both grounds pass. Seen in the remake: its first three Draw prop calls failed with exit code 1 because the window's pictures folder was not there, and the assistant made the folder itself before drawing again. The connection makes that folder before every run (`ClaudeCodeConnection.send`), and a Liven that quits removes every session's pictures (`ClaudeCode.discardAllPictures`), so the likely cause is the rig and not the product: the earlier build was quit while this one's turn ran. One Liven taking away another's pictures is recorded as a follow-up.

## What the three showed, and the mends

- All three kept the starter's comments, so each finished member still described itself as a tag on a cord. Mended: `ClaudeCode.overStarter`, given to both connections' prop branch, says the starter is drawn over and its comments, the opening one and those beside the shapes, rewritten to say what the member is; the starter's own opening comment says the same.
- The prop window's transcript named its calls for a scene: Read scene, Edit scene, Draw frame at 0. Mended: `ToolPresenting.Place.prop` names them Read prop, Edit prop, Write prop and Draw prop.
- Each prop window opened taller than the last: its subtitle adds to the title bar, and the window's size was kept with it. Mended: the subtitle's height is measured and left out of the kept size.
- The drawing itself needed no new rule: every member followed Carved as `docs/carved.md` gives it, the hide and the flat paints, the light edge, tubes for handles and the hose, struck marks shed when small.
