# The GPU painter's acceptance sheets

This folder is the record the GPU painter is accepted by. It is not a spike in the sense of `spikes/README.md`: it asks no question about how something should look, it has no `spike.toml`, no rounds and no movies, and `liven spike --list` does not list it. Nothing in the tree reads it.

## The sheets

The GPU painter (`Sources/LivenKit/GPU/`) painted every picture Core Graphics painted. Whether it painted them well enough to be the default was judged by eye, on one sheet per look of `Looks/looks.toml`, 58 of them: the look's Core Graphics reference at the left, the same look as the GPU painter paints it in the middle, and where the two differ at the right, the reference faint with every pixel off in red and every failing tile outlined.

The sheets are pictures, which `.gitignore` keeps out of the tree, so they are written beside the looks' references and not here:

```
~/Library/Caches/liven/gpu-painter-sheets/<look>.png
```

They were written by `liven looks --painter gpu --sheets ~/Library/Caches/liven/gpu-painter-sheets` against the Core Graphics references. Core Graphics is gone now, with `--painter`, and the references are the GPU painter's own, so the same command without `--painter` writes sheets of the painter against its own references, which is what `./check-looks --sheets <dir>` does.

## The readings

`spikes/target-frames/individual.liven`, 1920 × 1080, 271 frames, on an M4 Max, read by `liven timing` on 2026-12-05. The target is a frame in 16.7 ms.

| What is painted | Time |
|---|---|
| Core Graphics, a frame | 235 ms median, 123 to 411 ms |
| GPU cold, the movie's first frame, nothing kept | 109 ms |
| GPU cold, a late frame painted alone (8.5 s) | 186 ms |
| GPU warm, a frame with what rests kept | 8.3 ms median, 3.2 to 23.8 ms |
| GPU moved, a kept sprite set down 40 px over (8.5 s) | 11 to 14 ms |

The warm median is over all 271 frames, each painted a second time. The frames over 16.7 ms are the movie's first, where the most things move at once. The commands, from before `--painter` was removed with Core Graphics:

```bash
liven timing spikes/target-frames/individual.liven --painter cg --frames 0..270
liven timing spikes/target-frames/individual.liven --painter gpu --frames 0..270 --repeat 2
liven timing spikes/target-frames/individual.liven --painter gpu --at 8.5 --moved 40,0
```

## A moving hand, and a union used as a clip

`spikes/hand-in-depth/turning.liven`, 632 × 700, one hand of 72 shapes turning, its member as at `10f882864c`, on an M4 Max, read by `liven timing` from a `./build --full` on 2026-12-05. The hand's 33 line shapes each name `sil` as their `clip`, a hidden `op = "union"` path of 31 of its shapes.

Before (frames 10 to 20):

| What is painted | Time |
|---|---|
| Core Graphics, a frame | 9.2 to 10.0 ms |
| GPU, a frame, cold or warm | 7.5 to 12.7 ms |
| of which plan | 3.2 to 3.9 ms |
| of which tessellate, cold / warm | 1.1 to 1.3 ms / 0.2 ms |
| of which encode | 0.7 to 1.0 ms |
| of which gpu | 2.2 to 7.4 ms |
| of which readback | 0.2 ms |

Each GPU picture is 74 items, 11 draws, about 34,500 triangles and 33 clips in 9 pages. The commands, from before `--painter` was removed:

```bash
liven timing spikes/hand-in-depth/turning.liven --painter cg --frames 10..20
liven timing spikes/hand-in-depth/turning.liven --painter gpu --frames 10..20 --repeat 2
```

**Where plan goes.** A `sample` of the GPU run over every frame puts the plan's time under `Scene.masks(of:at:memo:)`, in `Scene.posed`, in Core Graphics' boolean union (Clipper's `Execute`, `AddPath` and the path rebuilt from its result): the union `sil` is folded together from its 31 operands in every frame, only to be clipped to.

**What `gpu` is.** `gpu` is the time from the command buffer's `commit()` to `waitUntilCompleted()`. Read off the buffer's own times with a probe not kept in the tree, it is the GPU's own work and not a wait: about 0.4 ms between the kernel's start and the GPU's, 2.3 to 2.7 ms of execution, and 0.1 ms between the GPU's end and the wait's return, with the first pictures of a run slower (5 to 9 ms of execution) while the GPU comes up. The Stage's surface path (`MetalPainter.surface`) commits and waits the same way, so the Stage pays it too. The work is the painter's sampling: a picture is painted 2× its pixels a side under multisampling and reduced, so this hand fills a multisampled 1264 × 1400 target. That is the antialiasing the looks are held to, not a small fix, and is left for work of its own.

After (frames 10 to 20, the first picture of each run left out as the GPU comes up), with a union read only as a clip no longer combined by the GPU painter and every clipped item sharing one painted clip:

| What is painted | Before | After |
|---|---|---|
| Core Graphics, a frame | 9.2 to 10.0 ms | 9.4 to 10.0 ms |
| GPU, a frame, cold / warm | 7.5 to 12.7 ms | 4.3 to 13.1 ms / 2.9 to 6.0 ms |
| of which plan | 3.2 to 3.9 ms | 0.41 to 0.53 ms |
| of which tessellate, cold / warm | 1.1 to 1.3 ms / 0.2 ms | 1.4 to 1.5 ms / 0.1 ms |
| of which encode | 0.7 to 1.0 ms | 0.2 to 0.3 ms |
| of which gpu | 2.2 to 7.4 ms | 2.0 to 6.5 ms |
| of which readback | 0.2 ms | 0.2 ms |

Each GPU picture is now 74 items, 3 draws and 2 clips in 1 page where it was 11 draws and 33 clips in 9 pages. The plan is near the 0.26 to 0.33 ms of the same hand with its clips taken out; what is left of a GPU picture is mostly the GPU's own sampling, above. Core Graphics still combines the union once a frame, because it clips 33 shapes to one outline faster than to the union's 31 operands: as one path by the winding rule a frame took 21.0 to 23.8 ms, and as a mask drawn once and shared 14.0 to 17.1 ms.

## What the Stage's override does not yet match

Under the GPU painter the Stage sets a dragged, nudged or typed-into sprite down at once, before its edit is read. Until the edit is read, a thing placed `on` the moved thing stays where it was, a sized box's rounded corners stretch with it, and a skew of a box already placed by a matrix, or a typed scale, fit or cast member size, shows nothing early.

## Accepted, and the default

The user looked over the sheets of all 58 looks, written on 2026-12-05 by `liven looks --painter gpu --sheets` and ending `58 looks, 0 differ`, and accepted the GPU painter on 2026-12-05.

It was made the default everywhere, the looks' references were drawn again by it and accepted, and then Core Graphics was removed as a painter: the `Painter` switch, `LIVEN_PAINTER`, `--painter` and View ▸ Paint on the GPU went with it, and with them `./check-frames`. The GPU painter is now Liven's only painter, with no fallback: a Mac with no Metal device is refused with a plain error. Core Graphics stays as a bitmap library, for the readback, PNGs, the looks' comparison and the sheets.
