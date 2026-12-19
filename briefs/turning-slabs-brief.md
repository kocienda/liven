<!-- tug-brief: e8349eb0 -->
# Turning flat members: plates, the turn, slabs and art on a face

**Purpose:** A member that turns writes every turned point, slab, facing test and slot transform by hand today, and its corners show as stair-steps and chamfers and its slot content breaks edge-on. The engine should take a plate, a turn, a slab and art on a face as keys, and the faults should go.

---

## Purpose {#purpose}

This is the first of two briefs written from `briefs/turning-members-brief.md`, which holds the scheme as found, the rule the engine embodies and the limits on the work. Read it first; its findings and decisions are cited here as they are labeled there. This brief carries the first five steps of the user's order and the stop after them.

The user's words for the faults this part fixes: "the lid's rounded corners are five points joined by straight lines and show as stair-steps, and the glass's corners are three points and read as chamfers", and slot content "breaking where the glass is edge-on".

---

## Evidence {#evidence}

The direction brief's [F01] to [F13] stand. What is this part's own:

**[F14] A `frame.through` path must give exactly its written count of points, and its segments are fixed by its joins.** `Scene.checkFramedThrough` refuses a path with no `through`; each edge is one cubic and each round one more, whatever the points are (`Sources/LivenKit/FrameKeys.swift`, `Sources/LivenKit/Shapes/PathThrough.swift`). A round's radius is in box units, held to half of each edge it joins (`Through.round`). **(verified, read from the code)**

**[F15] The spike's turn about a point and its lay on the frame are three small functions.** `turnAt` turns a point about the member's middle `P0`, `flat` drops depth and grows a nearer point by `1 + 0.0005 * z`, with the view 22° above; 0.0011 warped the lid (`notes.md`, round 1). These two numbers are what the user calls "the view's pitch and how much nearer points grow". **(verified, read from the member)**

**[F16] Each detail is laid through its slab's own function and shown by its face's opacity.** Keyboard, trackpad, feet, vents, plate, boss and glass are four to twelve points through `onBase` or `onLid`, with `frame.opacity` set to the face's `seen` and `frame.z` a constant over the slab's (`[[shape]]` entries in the member). **(verified, read from the member)**

**[F17] A moving param is eased by a go and read in each frame.** A number or point param that a go's `params` or a pose sets is left as a hole and read through `Bingo.Now.param` (`Sources/LivenKit/ParamTracks.swift`). The spike's `spin`, `tumble`, `roll` and `open` are such params today. **(verified, read from `CLAUDE.md` and the code's names; the track's code not walked)**

---

## Decisions {#decisions}

**[B11] Before anything, reproduce the hook.** A small movie in `scratch/` reproduces the hook of [F07]: a closed four-point path with a `joins` round whose `frame.through` moves it, drawn large. Say whether it is an engine fault and fix it if it is, with a test. It comes first because the plate is built on the same path and would inherit it.

**[B12] A plate is a path written through points in a named plane of its part.** The plane is `top`, `front` or `side` and how far along its normal the plate stands; the points are two numbers in that plane. The engine turns it and lays it on the frame. This is the direction's [B05] made a key, and it replaces `lay`, `baseLay`, `lidLay` and every `list(k, 12, …)` of [F05].

**[B13] A plate's corner round is a radius in its own plane, turned as a true curve.** The round's tangent points and control points are worked in the plate's plane and each is carried by the turn, so the curve narrows with the plate and is smooth at any size. A plate's outline is therefore built in its plane and then laid, never laid and then rounded. Fixes [F06]; holds [B03].

**[B14] A flat sprite takes a turn of three numbers.** Spin about the vertical, tumble about the side-to-side axis, roll in the frame, applied in that order with the view's pitch added to the tumble, as the spike's `turnAt` does ([F15], [F10]). It is written on a use and eased by gos as a param is ([F17]). The view's pitch and how much nearer points grow are the member's own keys, with the spike's 22° and 0.0005 the laptop's values.

**[B15] A slab is one shape.** An outline, a thickness and two tones taken from its color, the lit tone and its shade by the engine's `Shade` rule or the role's named `-shade`. It draws its far face, its edge and its near face, as [F03] found. It replaces the three entries and four formulas a slab costs today, in the full form and the small.

**[B16] The engine works out facing and order in each frame.** Which face of a slab is toward us comes from the turn; which part is in front comes from the plane between the two parts ([B04], [F04]). Where two parts cross, so that no plane orders them, `liven check` prints a note naming both; it is a note and never a refusal.

**[B17] A detail or a slot names the slab and the face it rides.** Flat art and a movie's slot content are written face on in that face's plane, show with the face and are drawn just over it. The face's whole transform is handed to the painter ([B06], [F09]). This replaces `onBase`, `onLid`, each detail's `frame.opacity` and `frame.z`, and the `pane` group, and fixes [F08]: content rides through edge-on with nothing to divide by.

**[B18] Each step lands with its tests and its section in `docs/liven.md`.** The laptop's parts as they come onto the new keys are a fixture of their own under `Tests/LivenKitTests/Fixtures/`, copied and never read from `spikes/` ([B08]). A look may be added for it; none that exists may change ([B10]).

**[B19] The arc ends at the user's stop, with pictures.** The laptop on the new keys so far, shown as: a sheet of spins by tumbles, open and shut; a close crop of the lid's and the glass's corners at 1500 px; and a movie's content riding the screen through edge-on. With them, a plain account of what worked, what did not and what could not be checked. Every picture is looked at before it is shown. Since `liven sheet` at spins and tumbles belongs to the second brief, the sheets here are movies with `each`, as the spike's `sheet-open.liven` is, kept in `scratch/`.

---

## Open Questions {#open-questions}

- **How the turn is spelled on a use.** A use's `turn` already means degrees about x, then y, then z for a member in depth ([F10]), and the flat sprite's turn is spin, then pitch plus tumble, then roll ([B14]). Whether the flat turn is a key of its own or the same key read by its member's kind is settled by reading "A member in depth" and `Scene.readTurn` against "Rigging a member". What would settle it: whether one member could ever want both.
- **Whether a plate and a slab are kinds or keys of a `path`.** A plate reuses a path's `through`, `joins` and paint; a slab adds a thickness and draws three things. `ShapeKinds.all`, the frame key table and the app's `ShapeFields` each list kinds, so the choice has a cost in each. Settled by reading those against "A path through points".
- **How a plate's turned outline reaches the painter.** Built again in each frame on the CPU as `frame.through` does, or the plane's transform handed to the painter as [B17] does for art. The second cannot carry the growth of nearer points across one plate unless that growth is part of the transform. Settled by drawing the lid both ways against the spike's round 2 picture.
- **Where the hinge stands until the second brief.** The hinge as a joint with an axis is the second brief's; until then the lid's turn about the base's back edge needs something. A part's plane given by a formula of `open`, or the joint brought forward, is the arc's call, and should be said at the stop.

---

## Non-goals {#non-goals}

- **Light, drawn views, `liven sheet` and the finished laptop.** The second brief's. The shine, the lid's shade and the front-view key are not carried onto the new keys here; the laptop at the stop is the turn alone with the panel's ordinary shadow.
- **Rounding a turned plate in the picture's plane.** Tried and wrong ([F06]).
- **Taking a face's transform apart for slot content.** The fault being fixed ([F08]).
- **Changing what `frame.through` or a `joins` round means for a path that is not a plate**, beyond fixing the hook if it is a fault.

---

## Exit {#exit}

**An arc**, `turning-slabs`. Its steps, in this order:

1. Reproduce the hook in a small movie, say whether it is an engine fault, and fix it if it is.
2. The plate: a path through points in a named plane of its part, turned and laid by the engine, its rounds true curves in its own plane. Proved on the lid's and the glass's corners.
3. The turn on a flat sprite: spin, tumble and roll on a use, eased by gos, with the view's pitch and the growth of nearer points as the member's keys.
4. The slab as one shape: outline, thickness, two tones, drawing its far face, edge and near face.
5. Facing and order worked out by the engine in each frame, with the `liven check` note where two parts cross.
6. A detail and a slot naming the slab and face they ride, placed by the face's whole transform.
7. `./check-tests` and `./check-looks`, and `just bench-bingo` if a `Bingo*.swift` file changed; then the stop's pictures and account ([B19]).
