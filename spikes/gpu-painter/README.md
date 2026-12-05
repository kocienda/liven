# The GPU painter's acceptance sheets

This folder is the record the GPU painter is accepted by. It is not a spike in the sense of `spikes/README.md`: it asks no question about how something should look, it has no `spike.toml`, no rounds and no movies, and `liven spike --list` does not list it. Nothing in the tree reads it.

## The sheets

The GPU painter (`Sources/LivenKit/GPU/`) paints every picture Core Graphics paints. Whether it paints them well enough to be the default is judged by eye, on one sheet per look of `Looks/looks.toml`, 58 of them: the look's Core Graphics reference at the left, the same look as the GPU painter paints it in the middle, and where the two differ at the right, the reference faint with every pixel off in red and every failing tile outlined.

The sheets are pictures, which `.gitignore` keeps out of the tree, so they are written beside the looks' references and not here:

```
~/Library/Caches/liven/gpu-painter-sheets/<look>.png
```

One command writes them again, from any checkout, after `./build --no-launch`:

```bash
./Liven.app/Contents/Resources/liven looks --painter gpu --sheets ~/Library/Caches/liven/gpu-painter-sheets
```

It also checks each look as `./check-looks --painter gpu` does, and ends on `58 looks, 0 differ` when every look passes. Empty the folder first where a look has been renamed or removed, since a check writes only the looks it draws.

## The readings

`spikes/target-frames/individual.liven`, 1920 × 1080, 271 frames, on an M4 Max, read by `liven timing` on 2026-12-05. The target is a frame in 16.7 ms.

| What is painted | Time |
|---|---|
| Core Graphics, a frame | 235 ms median, 123 to 411 ms |
| GPU cold, the movie's first frame, nothing kept | 109 ms |
| GPU cold, a late frame painted alone (8.5 s) | 186 ms |
| GPU warm, a frame with what rests kept | 8.3 ms median, 3.2 to 23.8 ms |
| GPU moved, a kept sprite set down 40 px over (8.5 s) | 11 to 14 ms |

The warm median is over all 271 frames, each painted a second time. The frames over 16.7 ms are the movie's first, where the most things move at once. The commands:

```bash
liven timing spikes/target-frames/individual.liven --painter cg --frames 0..270
liven timing spikes/target-frames/individual.liven --painter gpu --frames 0..270 --repeat 2
liven timing spikes/target-frames/individual.liven --painter gpu --at 8.5 --moved 40,0
```

## What the Stage's override does not yet match

Under the GPU painter the Stage sets a dragged, nudged or typed-into sprite down at once, before its edit is read. Until the edit is read, a thing placed `on` the moved thing stays where it was, a sized box's rounded corners stretch with it, and a skew of a box already placed by a matrix, or a typed scale, fit or cast member size, shows nothing early.

## Making it the default

The GPU painter is off unless asked for: `--painter gpu` on the command, `LIVEN_PAINTER=gpu` in the environment, or View ▸ Paint on the GPU in the app. Once the sheets are accepted, one change makes it the default everywhere: in `Sources/LivenKit/GPU/Painter.swift`, `Painter.named(in:)` gives `.coreGraphics` where the environment names no painter, and that fallback becomes `.gpu` (with `LIVEN_PAINTER=cg` then the way back). The app's own setting, `Settings.painter` in `Sources/LivenAppCore/SceneLoad.swift`, falls back to Core Graphics the same way and changes with it. The looks' references stay Core Graphics' until they are drawn again on purpose.
