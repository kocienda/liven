# Default: the spike's notes

A first draft of the `default` look, drawn to be looked at, changed and approved. These notes say what each sheet tries, the rules as the drawings now stand, what the drawings suggest for the brief's two open questions, and what the engine could not draw. They are the material the rules are approved from, not the rules: `docs/default.md` and the shipped style folder are written after approval.

## The sheets

Each is drawn from this folder with `liven` from the repository root's build, into `spikes/drawing-manner/out/`.

| Sheet | Picture | What it tries |
|---|---|---|
| `sheet.liven` | `default.png` | Tiles' eight things (document, folder, chat, clock, lock, gear, person, rocket) at 240 px on the day ground: flat pieces on a 60 px grid, an even gap, neutral pieces with one signal color each, a name under each. Every part that could move is its own group with its pivot where it would turn. |
| `sheet.liven --style styles/default-night.toml` | `default-night.png` | The same drawing on the night ground, with no second copy of it. |
| `sizes.liven` | `default-sizes.png`, `default-sizes-night.png` | The eight things as props (`props/`), each with a full form, a small form and a mark, used at 96, 48 and 24 px on both grounds. |
| `motion.liven` | `default-motion.png` (a strip, `--strip 0,4,8`) | Six things moving by their own parts only: the clock's hands, the lock's shackle, the gear, the person's arm, the rocket's flame, the chat's dots. |

The two looks are `styles/default.toml` and `styles/default-night.toml`, each other's `twin`.

## The draft rules

**Register.** Neutral and technical: clean geometry and flat color, the opposite of Tooled's warm hand. Nothing struck, stitched, cut or wobbled.

**Pieces.** A thing is a few flat pieces, each a square or rounded tile, a round, a half or quarter round, a pill, or a corner cut on the diagonal. At 240 px a piece measures 54, 114, 174 or 234 px: whole cells of a 60 px grid less the gap. Tiles' corner radius is 12, a dot or a pill is fully round, and a bubble is rounder (56).

**The gap.** An even 6 px of ground between any two pieces at 240 px. The gap is the manner's only line: it draws the parts, so there is no outline and no light edge. Small things keep the gap at about 2 px on screen (see "Forms by size").

**The grid.** Both grounds are ruled faintly at 60 px, and a thing stands with its gaps on the ground's lines, so the ground and the drawing share one grid. In a scene that is a half-cell placement (centers at 30 past a multiple of 60, see the gaps below).

**Palette.** Every thing is mostly neutral and carries one signal color, the part that says what it is for: the hour gone by on the clock, the keyhole of the lock, the hub of the gear, the last line of the document. The rocket's flame is the one second color allowed, since a flame is its own signal.

| Role | Day | Night | Use |
|---|---|---|---|
| `paper` | `#fbfcfd` | `#e6e9ee` | the light neutral: sheets, faces, a rocket's body |
| `steel` | `#9ca5b1` | `#7d8794` | the middle neutral: frames, tabs, fins, metal |
| `graphite` | `#363d48` | `#525c6b` | the dark neutral: bodies, marks, hands, heads |
| `letter` | `#363d48` | `#e6e9ee` | names and titles |
| `signal` | `#2f6bd8` | `#4c86f0` | the house accent, the same as `blue` |
| `blue`, `teal`, `green`, `amber`, `yellow`, `orange`, `red`, `pink`, `violet` | | | the signal colors, one to a thing |
| `white`, `gray`, `ink` | | | the shared roles every scene names, mapped onto `paper`, `steel` and `graphite` |

By night the neutrals step down so paper does not glare, graphite steps up well off the ground (`#525c6b` on `#16191e`; the first try at `#3d4552` sank into it), and the signals step up a little to hold their weight.

**Grounds.** `default` is the day look, a cool light gray (`#dde1e6`) ruled at 60 px in `#cdd2d9`; its twin `default-night` is a dark slate (`#16191e`) ruled in `#232930`. No shadow on either.

**Faces.** Titles in IBM Plex Sans Bold, the style's face. Names in the sheets in IBM Plex Mono Medium, in capitals, tracked 160: a technical label. A prop's own name, drawn by `label = true`, comes in the style's face instead (see the gaps).

**Forms by size.** Every form is drawn in the full form's 240 units, so a form is a redrawing rather than a scaling:

- **Full**, 96 px and up: every piece, the 6 unit gap (2.4 px at 96), the name under it.
- **Small**, under 80 (drawn at 48): pieces parted by 12 units (2.4 px), the fussiest pieces shed or merged: the document's fold and top strip become one sheet, the folder's tab one piece, the clock keeps one hand, the lock's keyhole is a round, the gear's hub shrinks so ground still rings it.
- **Mark**, under 32 (drawn at 24): pieces parted by 20 units (2 px), one or two pieces and the signal color: the document is a sheet and one blue line, the chat a bubble and its tail, the clock four quarters whose gaps are the hands, the gear a wheel whose hole is its hub, the person a head over a half round, the rocket nose, body and fins.

The rule the drawings suggest: **the gap is held in pixels, never below 2, and the smaller the thing, the fewer its pieces.**

**Label.** The name under a thing at 96 px and up, in capitals and tracked, in `letter`, as the engine's `label = true` draws it.

**Wobble.** 0. The pieces stay flat and true moving and still; the motion study shows the even gap is what keeps a moving part legible against the parts that stand still, and a bent outline would blur it.

**Rigging.** A thing's moving parts are separate shapes or groups, each pivoting where it would turn (a hand at the clock's center, the shackle at its foot, an arm at the shoulder, the flame where it leaves the body, the folder's front at its hinge). The pieces-and-gaps manner makes this natural: a part that moves is already a piece of its own.

## The brief's open questions

**Does `default` still look like `liven` to a scene that names `liven`?** No. The drafts change the ground (light by day; by night a different slate, ruled in a grid rather than dotted), the neutrals and every signal color. Today the carried `default` is `liven`'s old values under a new name (`Sources/LivenKit/Styles/default/style.toml`), and a scene that names `liven` loads it (`Style.formerNames`), so shipping these drafts as `default` would redraw every such scene. The drawings suggest keeping those old values as a look of their own, which `liven` then names, loaded by its name and no longer offered, so an old scene draws as it did, rather than leaving `liven` pointing at the new `default` or `default-night`. The user decides.

**Does a gap need to be a style value?** Not on this evidence. Every piece is a shape of its own with its own size, so the gap is a fact of the drawing, not something the engine applies; a style value would change nothing that is drawn. What the gap does need is a rule in the manner's text, held across forms by redrawing ("6 units at 240, never below 2 px on screen"). A gap value would only start to mean something if the engine laid pieces out on a grid itself (a tile kind placed by cell), which is not this manner's ask.

## Gaps in the engine

Each is something the spike wanted and the engine could not give. Each is listed, not worked round.

- **A prop's rect radius scales only under `lines = "scale"`.** A prop with no line still has to say `lines = "scale"` for its rounded tiles to shrink with it; without it a small form's radius stays in frame pixels and the pieces come out as round blobs. The radius rides on the line, a key named for something this manner does not have.
- **The `[drawing]` table is all about a line.** Its line, detail, edge, offset and tone mean nothing to a manner with no line, so the default looks set only `wobble`. A manner whose one stroke is the gap has no row in the table to describe it.
- **A prop's name is set in the style's one face.** `label = true` draws the name in `[type] font`: a style's `[label]` sets the name's case, tracking, color and sizes, but not its face. So the sheets' Plex Mono names cannot be what a prop's own label draws without making Mono the face of every title too. The style has one face where this manner wants two, titles and labels.
- **A prop in this manner loads only in a look that has its roles.** `paper`, `steel`, `graphite` and `signal` are this palette's own, and only Tooled's roles are laid under every style, so `props/` here draws in `default` and `default-night` alone: `liven check props/clock.toml` fails in the fallback `tug`, and passes only with `--style styles/default.toml`. A prop cannot name the look it is drawn in, and a prop opened by itself in the app is shown on Tooled's grounds, so a `default` member needs either its roles laid under every style as Tooled's are or a prop that says its own look.
- **The ground's grid has no origin.** The grid's lines fall at 30 past every multiple of 60 in a 1920 by 1080 frame, so a thing whose gaps should sit on the grid stands at a half-cell. A ground cannot say where its grid starts, so the alignment is the scene's job and differs by frame size.
