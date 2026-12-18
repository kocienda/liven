# Material patterns

## The question

Can wood's rings and knots, marble's veins and denim's twill, drawn as a pattern in color, as relief or as both, make oak, marble and denim read as their materials on a lit ball?

The materials library (`briefs/material-library-brief.md`, [F04] and Non-goals) left these three as "the texture work after this": pattern kinds, bumps that catch the light, and gloss that varies. The question is answered by:

- which of the three each material needs;
- whether today's engine can draw it well enough when it is faked by hand;
- and so what engine work the texture work has to be.

## References

Rounds 1 and 2 used none: the patterns were drawn from what an oak board, a marble slab and a pair of jeans look like.

Round 3 has a reference board in `reference/`, fetched with `just collage` on 17 December 2026, six runs, for looking and measuring only. Each folder keeps the tool's `manifest.md`, with each image's address and page. The images not chosen were deleted at once.

- **`oak-flat/`** ("flat sawn oak board grain"): eight flat-sawn white and red oak boards and flooring from timber and flooring sellers, a stock site and Commons. Taken from it:
  - one broad cathedral in the middle of a face, with long straight lines along both edges;
  - the figure is made by rows of open pores along each ring, not by bold lines;
  - low contrast between earlywood and latewood;
  - a warm honey color, about `#c4925a`.
  - Most useful: `14.jpg`, a planed board under a marking gauge.
- **`oak-quarter/`** ("quarter sawn oak ray fleck"): five quartersawn boards and a veneer. Taken from it: the rays as pale, glossy flakes across straight, close lines. Not drawn this round, since no member is quartersawn.
- **`oak-knot/`** ("oak board knot"): four knots in rough-sawn and weathered oak. Taken from it:
  - a dark, oval heart, often split by a check that runs along the grain;
  - the board's own rings swirl round it in an eye shape;
  - a dead knot is ringed by its bark.
- **`marble/`** ("polished carrara marble slab"): five slabs and samples from Commons and stone sellers. Most useful: `02.jpg`, a polished sample with a 10 mm scale bar. Taken from it:
  - a blue-white ground, about `#eef0f2`;
  - veins blue-gray, about `#7d8594`, from under 1 mm to 2 mm wide;
  - veins that run mostly one way and braid, gathered into clouded gray bands with clear white between, each vein broken, feathered and of varying strength.
- **`denim-raw/`** ("raw denim twill close up"): six close-ups of raw selvedge denim. Most useful: `10.jpg`, two faces of the cloth flat. Taken from it:
  - a steep right-hand twill, its rib about four threads;
  - an indigo warp, about `#26385e`, dominating the face;
  - the undyed weft showing only as small pale flecks, so the cloth reads as a heathered indigo, not as a striped one.
- **`denim-worn/`** ("worn faded denim jeans"): three pairs of worn jeans. Taken from it: fading pales the crests of folds, the knees and the seams toward a soft mid blue, never toward gray.

## Round 1

Three movies, `oak.liven`, `marble.liven` and `denim.liven`. Each shows the library's material on one lit ball 500 px across, four ways:

- as it is today;
- with the pattern laid on in color;
- with the pattern as relief and no color;
- with both.

The ball is lofted from 17 rings (`props/*-ball.toml`), with no look of its own; the use's `material` gives it. Each pattern is a 200 px square of hand-written path data over the ball's front, at the address [0.5, 0]:

- the color is toned art;
- the relief is a `relief` part of the same paths.

Every pattern here is therefore a fake (see Faked). The lighting is the materials notebook's. The pictures judged were drawn full size from each movie, since the round's sheets are small.

### Oak

- **Today:** vertical streaks and a mottle. It reads as a wood-colored ball, not as a piece of oak.
- **Figure in color:** eight cathedral arches and a knot. This is the first ball that says "a board of oak". But it says it as a drawing: the arches are evenly spaced, one even width and perfectly smooth, so the figure looks inked onto the ball. The soft latewood bands under the lines barely show at 0.35 opacity.
- **Figure as relief:** grooves 4 px wide and 1 px deep. They catch the light, but they read as carving. Wood's figure is in its color, not its depth.
  - The grooves break into dashes where the surface turns away. They fade out near the top.
  - All eight converge into a fan at the bottom pole.
  - The knot's relief does not show at all.
- **Color and relief:** the color carries it and the relief adds only the dashes.

### Marble

- **Today:** blotches. They read as clouded stone or plaster.
- **Veins in color:** now it is marble, but cartoon marble: cracks of one width, each outlined by a gray halo. Real veins are soft, feathered and branching, wider in places, and fade into the stone.
- **Veins as fissures:** read as a cracked plaster ball. Polished marble is smooth, so a vein is never a groove. Relief is wrong for marble.
- **Color and relief:** no better than color alone.

### Denim

- **Today:** a dull blue ball with soft streaks. It reads as cloth but not as denim.
- **Twill in color:** the diagonal ribs say "twill", but as a regular hatching laid over the ball. The ribs are too even and too bright, and they swirl into the poles. The patch ends in a visible edge on the right, where the hand-placed art stops.
- **Twill as ridges:** the best denim here. The ridges catch the light on their lit sides and shade on the others, which is what makes a twill read as woven and not printed. Same faults as the color version:
  - the ribs pinch to a point at both poles;
  - the patch edge shows;
  - the pattern is too regular.
- **Color and relief:** close to the ridges alone.

### What round 1 says

**Each material needs a different part:**

| Material | Pattern in color | Relief | Gloss that varies |
|---|---|---|---|
| oak | needs it | no | maybe (a finish catching the grain) |
| marble | needs it, and the soft kind | wrong | not tested |
| denim | helps | needs it | no |

**Hand-placed art and relief are the wrong tools at every size.** Even where the reading is right, the round shows why:

- **A patch covers one side.** The pattern ends at an edge, and on a ball it pinches at the poles.
- **A hand-written pattern is regular.** Rings, veins and ribs need jitter at every scale: uneven spacing, wavering lines, slubs. Written by hand that is endless path data, and every member of every material would need its own.
- **Relief is geometry.** Fine relief breaks into dashes, costs vertices for every line, and cannot shrink below a pixel. A twill at a fifth of this size would turn to moiré.
- **Gloss cannot be varied at all.** A finish that shines on the latewood and not on the earlywood cannot be drawn.

**So the answer to "do we need engine work?" is yes.** The look these sheets point at needs a pattern computed for every point of the surface while it is painted:

- driven by a few numbers in the material's table, the way `mottle` and `grain` are today;
- able to change the color, the normal (a bump, not geometry) and the gloss at once;
- faded toward its average color as it shrinks below a pixel, so it never shimmers.

### Questions for the user

1. **Is the color figure the right goal for oak and marble?** That is, a figure that is softer and irregular but still a caricature of the real thing, as Neomod draws everything else. Or should these look closer to the real material?
2. **Does a ball show patterns fairly?** Wood and cloth are seldom balls. Should round 2 draw each pattern on a board, a column and a draped cloth beside the ball?
3. **Round 2 can't draw a computed pattern without engine work.** It can only draw softer, less regular hand-written patterns, to settle what the computed one should look like. Is that worth a round, or does round 1 already answer enough to write the engine brief?

### The user's answers to round 1 (17 December 2026)

1. **A dial from caricature to real.** Keep the caricature, the simplified Neomod drawing, but every pattern must also be able to aim at the real material. Each pattern takes one number from 0 to 1: 0 the caricature, 1 the real material. Everything between is a blend of the two approaches across the whole range, not a switch. Round 2 shows each pattern at several stops of that dial, so the blend itself is judged.
2. **Shapes fit for each material.** Judge each pattern on the shapes the material is really made into: a board or plank, a column or turned leg, and a draped or folded cloth, beside the ball.
3. **Pin the look down before the brief.** Round 2 draws better hand-written fakes to settle what the computed patterns should look like at each end of the dial. The spike then hands on the engine support those patterns need, so the engine gives the best chance of an excellent result rather than the least that draws something.

## Round 2

Three movies, one a material, each drawn at five stops of a `dial` param, 0 (Neomod's caricature), 0.25, 0.5, 0.75 and 1 (the real material), on the shapes the material is made into:

- `oak.liven`: a ball, a flat-sawn plank (a slab) and a turned column (a loft), from `props/oak-ball.toml`, `oak-plank.toml` and `oak-leg.toml`;
- `marble.liven`: a ball, a tabletop slab and a column, from `props/marble-ball.toml`, `marble-slab.toml` and `marble-column.toml`;
- `denim.liven`: a ball and a cloth hanging in folds (a mesh of rings in space), from `props/denim-ball.toml` and `denim-drape.toml`, and the real twill on balls of 120, 60, 30 and 15 px.

The full-size stills judged are `scratch/mp2-oak.png`, `scratch/mp2-marble.png` and `scratch/mp2-denim.png`.

### How the fakes were made

Round 1 typed its patterns as path data. Round 2 **works them out**: each ring, vein or rib is a `path` whose `through` points are a Bingo formula, repeated with `each`, and laid on the mesh as toned art. So each pattern is one function of a few numbers, and the dial moves those numbers. That makes the fakes a direct sketch of what the engine would compute per point.

**Wood and stone are worked out as fields in the object's own 3D space**; the art is only where the field's level lines meet the surface:

- **Oak** is a log's rings, cylinders round a pith. On the plank the pith runs behind the face and leans out toward it, so the rings meet the face as cathedral arches and long stripes. On the column the pith stood off the axis, so they meet it as long flames that point on the front. On the ball the pith ran through the middle, so they meet it as nested ovals round one end and broad flames at the waist.
- **Marble** is vein sheets, planes bent by a wave of several octaves, cutting the slab as lines, the column as lines that climb and fall round it, and the ball as arcs.

**Cloth is the other kind.** It is woven in its own sheet, so the twill is laid in the surface's own coordinates, by its address, and follows every fold of the drape.

### Oak

- **The field is right.** One log, one set of numbers, gives a plank, a column and a ball that are recognizably the same wood, each showing the figure its cut really shows. Nothing pinches and there is no patch edge: art past a slab's edge or a loft's limb is cut there, and the field has no seam.
- **The caricature (0)** is five or six clean, even rings and a knot as a dark oval in one ring. It reads at once as oak in Neomod's manner, the strongest caricature of the three.
- **The blend works across the whole range.**
  - Rings the caricature leaves out fade in between the ones it keeps, a quarter at a time.
  - The even spacing slides to uneven growth years.
  - Lines waver, thin and gain a soft latewood band on their outer side.
  - Pores come in from about 0.3.
  - At no stop does it look like two pictures laid over each other.
- **The real end (1)** reads as a real plank and a real turned leg.
  - **The knot, after the user's note:** at first it was a dark dot in a faint halo, which did not convince. It now has an elongated dark heart, tight rings of its own and a reddish halo, and the plank's rings flow round it. That reads far better. What a computed pattern needs for it is in the engine needs below.
- **Faults the engine would fix.**
  - **The library's grain and mottle fight the figure.** They come in with the dial, and at the real end they make blotches and streaks that ignore the rings. On the plank something seemed to run across the board, but that was the fake's own latewood bands, soft strokes that turn upright at each arch's nose: the engine's grain runs along `grain_way` as written (checked on a bare slab, 17 December 2026). Real wood's tone varies with its rings: earlywood lighter and latewood darker. The noise should be the ring field's, not a separate one.
  - **Every ring is one line of one width and one opacity.** Real latewood darkens steeply on one side and fades on the other. A stroke cannot draw that ramp; a field read per point draws it for nothing.
  - The column's flames all point on its center line. Real figure wanders more, which a computed field gives by bending the pith and the rings.

### Marble

- **The field is right here too.** The same sheets cut the slab, the column and the ball, and the veins go round the column and over the ball as one stone.
- **The caricature (0)** is three even, smooth veins. It reads as marble, a little like a cracked ball.
- **A first try was wrong, and the fix is a rule.** At first the veinlets lay at random angles, and the real end looked like crazed glaze: crossings everywhere. Real veins flow one way and braid. Now each veinlet branches off a main vein, near its direction (within 20 degrees) and its place. The slab at 0.75 and 1 reads as Carrara.
- **The blend works:** one smooth bend gains octaves, veinlets fade in, the width swells and thins along each vein, and a soft gray cloud comes in along the main veins.
- **Faults the engine would fix.**
  - **A vein faded by pieces breaks into dashes that read as cracks,** on the ball and column at 0.75 and 1. A vein's width and strength must vary smoothly along it, which a stroke cannot do and a field can: the vein's darkness is a function of the distance to its sheet, and the sheet's own noise thins and pools it.
  - **The cloud is a wide stroke,** so it has an edge and the same width all along. Real marble's clouding is a soft, wide fall-off on both sides of the vein, uneven along it, with some veins nearly all cloud and no line.
  - **Gloss is not tested** (polished marble is one gloss, so this matters less than for wood or denim).

### Denim

- **Laid by the surface's address, the twill follows the drape's folds** and reads as cloth, which a 3D field could not do: a field would slide the ribs across a moving fold.
- **On the ball it swirls into both poles,** the pinch round 1 saw. That is the honest result of a surface pattern on a surface with poles. Cloth never covers a ball in one seamless piece; a ball of denim is panels sewn together. So the pole is a fault of the ball, not of the method. A computed pattern laid by address should take a `turn` and a scale, so it can be set square to a form, and should be given a projection where an author wants no pinch.
- **The caricature (0)** is a bold pinstripe of ribs 14 px apart, readable but close to corduroy.
- **The blend works.** The pitch shrinks to 4.5 px, so ribs multiply and thin; they waver; pale streaks of slubbed warp come in.
- **The real end (1)** reads as fine denim at 300 px.
- **Faults the engine would fix.**
  - **The ridge is painted, not lit.** Each rib is a dark line under a light one, so in a fold's shade the light lines stay just as light and the twill looks printed on. This is the clearest evidence in the round for a bump on the shading normal: a ridge must be lit by the light, bright on the lit side of a fold and dark in its shade.
  - **At small sizes the strokes average out to a grayer blue** than the cloth's own (balls of 60 px and less), and at 120 px they make a faint moiré of curved lines. Moving, they would shimmer. A computed pattern must fade to its own average color as its pitch falls below a pixel, and stop drawing the ribs at all.
  - **Wear is missing.** Real denim fades on what stands proud, a fold's crest or a knee. That is a pattern read from the surface's curvature, which no fake here can reach.

### The dial: how caricature and real cross-blend

The round settles this. The dial is never a crossfade of two pictures. Each pattern has a few numbers, and the dial moves each along its own curve:

| What | At 0, the caricature | Toward 1, the real thing | How it moves |
|---|---|---|---|
| count (rings, veins, ribs) | few | many | the extra ones fade in between the kept ones, each at its own point of the dial, so the caricature's are a subset of the real ones |
| spacing | even | uneven (years, braids, slubs) | interpolated, `mix(even, jittered, d)` |
| waver | one smooth bend or none | several octaves | the finer octaves' amplitude is multiplied by the dial |
| line | one width, crisp, high contrast | thin, varying along its length, soft-sided, lower contrast | width, softness and contrast interpolated |
| secondary features (pores, veinlets, slub streaks, clouds, a knot's own rings) | none | present | each fades in over its own stretch of the dial |
| base noise (mottle, grain) | none, flat enamel | present, and tied to the pattern | multiplied by the dial |

Two things are not on the dial. The pattern's **field** is the same at every stop, so a dialed material is always the same piece of wood or stone. The **seed** is fixed too, so a member at 0.4 and at 0.6 is visibly the same object.

### Does the best quality need engine work? Yes.

The round answers it with pictures. Every fault left at the real end is a limit of art laid over a mesh, not of the look:

1. a line's darkness cannot ramp across it or swell along it (latewood, veins as dashes, clouds with edges);
2. a painted ridge is not lit (denim in shade);
3. the base noise is not the pattern's (wood's blotches);
4. at small sizes the strokes average to the wrong color and shimmer;
5. the fakes are heavy: the oak movie is about 1,500 strokes and the denim one about 3,400, and each member carries its own copy of the math.

The look itself is settled: the fields and the dial table above, drawn per point, are what the engine should compute. Its needs are in Faked, below, and they are the list for the brief.

### Questions for the user

1. **Are the real ends right?** That means oak at 1 (and its knot as redrawn), marble at 0.75 to 1, and denim at 1 on the drape. They set the targets the engine is built to.
2. **Is each caricature the Neomod you want?** Oak's five clean rings, marble's three even veins, denim's bold pinstripe. Or should a caricature already carry a little of the real thing, such as marble's veins braided at 0?
3. **Should round 3 cover more materials before the brief?** For example brick's courses, a woven basket, or stone that is not marble. Or are wood, stone and cloth enough to write the brief? Each exercises a different placement: a field in space, a field in space, and the surface's own coordinates.
4. **The default dial.** Should the library's materials name a default (say 0.3 for Neomod), with a movie or a use able to set its own?

### The user's answers to round 2 (17 December 2026)

- **The spectrum stays.** The idea of a dial from Neomod caricature to real is right, and it is kept.
- **The real end must be far more real.** Round 2's real ends are progress but not enough. The knot in oak at 1 was called out as unconvincing, and the whole real side has to read as the material itself for the dial to work.
- **Engine work first, and done completely.** Before any more drawing, the proper engine work for materials is worked out in full: what the engine must compute so the real end can be truly real, not only what the fakes here stood in for. The Faked list below is the starting point for that, not its limit.
- **Then the materials are redone on it.** Once the engine work lands, oak, marble and denim (and then the rest) are rebuilt on what it adds, judged on round 2's shapes across the dial.
- **Two briefs.** The work is laid out as two: one for the engine, and one for the materials, which waits on it.

## Round 3

The engine work of `briefs/material-patterns-engine-brief.md` has landed. Round 3 redraws oak, marble and denim on it, as `briefs/material-patterns-brief.md` says, [B02]:

- **Members with no art.** Every member of round 2 keeps its shape and loses its Bingo-made art and its `dial` param (`props/`). A use names the material and sets `real`, at 0, 0.25, 0.5, 0.75 and 1.
- **Two ends a material.** Each movie writes its material twice. `[material.<name>]` is Neomod's caricature, and `[material.<name>.real]` is the real end, matched to the reference board above. Both have the library's names, so they can move into Neomod's `materials.toml` as they stand.
- **Where each log stood.** A pattern laid in space is one field in a member's own space. So the plank and the column each say where their own log's pith stood, by a `pattern` on their mesh laid over the material's. This is round 2's "one log, one set of numbers", with the log placed per cut.
- **Judged on full-size stills.** The pictures judged were drawn full size into `scratch/` (`mp3-oak.png`, `mp3-marble.png`, `mp3-denim.png`), since the round's sheets are small. Each material was drawn and changed several times inside the round, and what follows is the last drawing of each.

### Oak

- **The caricature (0) is the best yet.** Ten-pixel rings in two clean tones read at once as wood in Neomod's manner, on the ball as nested ovals, on the plank as a cathedral and on the column as flames. It matches round 2's hand-drawn caricature with no art at all.
- **The blend works,** as round 2 asked: rings multiply, thin, waver and lose contrast, and the fiber streaks come in. At no stop is it two pictures.
- **The real end (1) reads as wood, but not as oak.** Contrast is now low and the fiber streaks run along the rings, as on the board. But it reads closer to ash or fir than to oak, for three reasons, each the engine's:
  - **No pores show.** Oak's figure is its rows of open pores. The engine sizes a pore as a share of the ring (0.12 of the ring's width each side). At a ring of 4 px a pore is under a pixel and fades to its mean. Wide enough rings to show pores read as pine.
  - **The knot is a flat oval in a halo.** Like the board's, it is oval, by `rise` (75° is needed before it shows), with a dark heart. But the trunk's rings stop at its edge, where the board's swirl round it in an eye. The rings blend with the knot's over only two rings (`knotFlow`), and a check down its heart cannot be written.
  - **The cathedral is a chain, not one arch.** A straight pith leaning toward the face puts one arch nose each ring width over the lean apart: 50 px at a lean of 0.08 and 16 px at 0.25, which reads as end grain. A real log tapers, so its rings are cones and its noses bunch in the middle of the board. `lean` and `bend` move the pith, not the rings' taper. The plank settles at a lean of 0.14, a fair cathedral with flanks.
- **Measured against the board:**
  - ring width 4 px on a plank 140 px across, about a third of a real oak's share, kept wider so the rings survive the fade;
  - early `#c99862` and late `#ad784a`, near the board's honey and its low contrast;
  - latewood 0.25 of a ring, its edge 0.95;
  - an oiled coat of 0.35.
  - The waver's coarsest octave had to come down to 0.04: higher, it scallops the ball's waist and repeats the plank's arches.

### Marble

- **The caricature (0)** is one smooth, even gray vein a stretch, the same as round 2's, with no art. It reads as Neomod's marble.
- **The blend works.** Veins come in between the kept ones, waver, thin and cloud, and the ground cools from warm white to blue-white.
- **The real end (1) reads as veined white stone, not yet as Carrara.**
  - **Getting the veins to run like Carrara.** The first try's warp (`[0.45, 0.3, 0.18, 0.1]`) wound every vein into loops like a contour map. Less warp combed them into even parallel lines like brushed metal. The settled warp is `[0.35, 0.2, 0.1, 0.06]`, with 7 veins a spacing, braiding a little and mostly one way.
  - **Every vein is the same strength, evenly spread.** Carrara gathers its veins into clouded gray bands, with clear white between, and each vein breaks and feathers along its length. The engine's veins are as even in strength as they are in place: `swell` moves the width, but nothing groups the veins or breaks them.
  - **The ground grays.** Many overlapping clouds, plus a reflection of this movie's dark slate sky, make the real slab a shade grayer than the caricature, where the board's is whiter. The reflection was lowered to 0.15 and the cloud to 0.6. Some gray stays, which reads as dull polish.
- **Measured against the board:** ground `#f2f3f5`, veins `#737c8e` at width 1.2 px with `swell` 1, veinlets within 16° of their vein and reaching 35 px, cloud 18 px.

### Denim

- **The caricature (0)** is a quiet diagonal rib in two near blues on a mid blue. It reads as cloth, but on the drape the twill comes out as stepped blocks. It is less clean than round 2's hand-drawn pinstripe.
- **The real end (1) does not read as denim.** It reads as carbon fiber or a technical weave. Three tries:
  - **`pitch = 4`:** ribs about 20 px apart in the picture, a coarse basketweave, half white.
  - **`pitch = 2`:** the threads fall near the fade size, and the whole weave fades at once. The ball goes to moiré and the drape to plain blue with twill only in the folds' darks.
  - **`pitch = 3`, the settled one:** the twill shows, but as a staircase, each row stepped a whole thread (the engine draws `twill_angle` "at the nearest whole step a row"). It does not show as a fine diagonal of round threads.
  - Across all three, the weft comes out as a stripe, never as denim's scattered pale flecks, so the cloth never looks heathered. The weft was darkened from `#d4d0c2` to `#8c96ad` so the face stays indigo, which costs those flecks altogether.
- **Wear works,** paling the fold crests toward `#5f7aa6`, as on the worn jeans. At 0.45 it went gray and was lowered to 0.3.
- **A seam down the ball.** A weave laid by the surface's own lengths does not close on a whole thread round a ring, so where round 0 meets round 1 the two sides do not meet. Round 2's art had a pinch at the poles but no seam. The balls are turned half round so the seam faces away, and the fault is in Faked.
- **Small, the real end goes gray-blue rather than indigo** at 60 px and below. The mean is the weave's own, as the engine promised, but its weft share is too large, for the same reason as the stripes.

### Neomod's default, `real` 0.3

The 0.25 column is the nearest to it. There, oak and marble read as good Neomod: still clean, with a first hint of the real thing. Denim at 0.25 shows its stepped weave, which is too busy for Neomod. This is not checked at 0.3 itself; round 4 should draw that stop.

### What round 3 says

- **The engine's patterns carry the caricature and the blend on their own,** for all three materials. The art of round 2, with its 1,500 and 3,400 strokes, is gone, and nothing pinches or ends at a patch's edge.
- **No real end is truly real yet.** Oak reads as wood, marble as veined stone and denim as a woven synthetic. Each falls short for reasons in the engine, not in the tables (Faked, "Found in round 3"), which brief B says are recorded and not fixed here.

### Questions for the user

1. **Are the caricatures right?** Oak's ten-pixel rings, marble's one vein a stretch and denim's quiet rib, each with no art at all.
2. **Is oak at 1 and marble at 1 close enough to settle the tables, with the engine faults below?** Or should the faults be fixed first, by an engine brief from Faked, and round 4 drawn on that?
3. **Denim at 1 does not work.** Does denim wait for the weave's faults to be fixed, or move on as a caricature only?
4. **Should round 4 draw the stops at 0 and 0.3,** Neomod's own setting, beside 1, rather than five even stops?

### The user's answers to round 3 (17 December 2026)

- **None is approved.** No material at either end is ready, and the tables are not settled.
- **Wait for the cage arc.** The arc that lays art on a cage is running, and round 4 waits for it to land.

## Faked

Everything in rounds 1 and 2 is drawn by art and relief laid over meshes; nothing is computed by the engine. Round 1's fakes were typed path data over a 200 px patch. Round 2's are worked out by Bingo, one path a ring, vein or rib, so they cover whole forms with no seam, but they are still strokes. Each fake below names what the engine would do in its place; together they are the list for the engine brief.

- **A pattern, computed per point.** A pattern is evaluated in the lit fragment at every point of the surface as it is painted, from numbers in the material's table, never as geometry or art. Each kind is a small function of a few numbers and a seed:
  - `rings`: a log's growth rings round a pith. Numbers: the pith's place and way in the member's space, its lean and bend, the mean ring width, the spread of widths (the years), the latewood's share and its sharpness (a steep edge on one side, a fade on the other), the waver of each ring by octave, pores (count, length, darkness), and knots, each a place and size where the rings bend round a small pith of its own with its own tight rings and a dark heart.
  - `veins`: sheets through a stone. Numbers: the main veins' count, way and spacing, the veinlets' count and how near their main vein's way and place they branch, the waver by octave, the line's width and how it swells and thins along a vein, the cloud's width and darkness on either side, and the ground's color and its own soft variation.
  - `weave`: threads in a sheet. Numbers: the kind (plain, twill and its angle, satin), the pitch, the warp's and weft's colors, slubs (how often a thread thickens and pales), and the dye's streaks down the warp.
  - The library brief's other named kinds, brick's `courses` and a basket's weave, are not drawn in this spike and would be checked against the same rules.
- **Where a pattern is read: two placements.**
  - Wood and stone: **a field in the member's own 3D space**, read at each point's rest position, so a plank, a column and a ball cut from it show the figure their cut shows, and the pattern rides the mesh as it moves, bends and is pressed, as `mottle` does today.
  - Cloth: **the surface's own coordinates**, its address, so the weave follows every fold. It takes a scale and a turn, so it can be set square to a form.
  - A pattern names its placement, and a material gives the default (`rings` and `veins` in space, `weave` on the surface). A slab's faces, a cage and a mesh of rings in space have no axis, so a pattern placed in space needs its field's way written (as `grain_way` is today).
- **The dial.** One number, `real` (0 to 1), on a material and on any thing that names a material, the nearest winning as `material` does. It moves each of a pattern's numbers along its own curve, as the table in Round 2 sets out: features added between the kept ones at staggered points, `mix(even, jittered, real)` for spacing, octaves multiplied by it, and secondary features each fading in over its own stretch. The field and the seed do not move with it. Each kind carries its curves; a material may override a number at either end (`ring_width_0`, `ring_width_1`, or a table per end).
- **The pattern changes three things at once, each the material's to weight:**
  - **color**: the pattern's tones blended into the surface's color before it is lit, replacing `mottle` and `grain` where it is given, which are then read along the pattern (wood's tone varies with its rings; the base noise must be the field's own);
  - **a bump**: the shading normal tilted by the pattern's slope, so a twill's ribs and a knot's swell are lit by the scene's light, bright on the lit side of a fold and dark in its shade (painted ridges stay light in the shade: Round 2, Denim). No vertices are moved;
  - **gloss**: the highlight's strength and size scaled where the pattern lies, so a finish shines on latewood and not on open pores. Not drawn in this spike: nothing can fake it.
- **Wear.** A pattern's color and gloss eased toward a worn tone on what stands proud, read from the surface's curvature (denim's pale crests, a step's worn edge). Not drawn.
- **Filtering at small sizes.** Each kind knows its finest feature's size in px at the point painted. Below about two pixels it fades that feature toward its own mean, color, bump and gloss alike, so a twill at 30 px is the cloth's own blue and not a gray moiré, and nothing shimmers in motion. This is the pattern's own average, which the strokes in this spike get wrong (Round 2, Denim).
- **In the material's table and its `like` chain.** A material's `pattern = { kind, … }` table, its numbers keys like any look key, found through `like` key by key, so `wood` names `rings` and its general numbers, `oak` overrides the ring width, pores and color, and `pine` overrides them again. A use or a mesh may override any number, including `real` and the seed, so two boards of one oak are different boards.

### Found in round 3

Round 3 draws on the engine's own patterns and fakes nothing. These are what it would need for the real ends to read as the material, each found by drawing and described here as the next engine brief's material. None is fixed in the spike (`briefs/material-patterns-brief.md`, Non-goals).

- **`rings`: pores sized on their own.** Oak's figure is its rows of open pores, about 0.2 to 0.3 mm across in rings 2 to 4 mm wide. The engine draws a pore as 0.12 of the ring's width each side, so pores vanish wherever rings are fine enough to look like oak. A pore needs its own width, in px, and a row of them should stay visible as a darker band when each pore alone falls below the fade.
- **`rings`: a log's taper.** Rings are cylinders round the pith, so a flat-sawn face shows a chain of arch noses one ring width over the lean apart. A real trunk's rings are cones, which bunch the noses into one cathedral in the middle of the face. The field needs a taper: ring radius growing along the pith.
- **`rings`: a knot the rings flow round.** The trunk's rings blend with a knot's over two rings (`knotFlow`), so they stop at its edge, where a real knot's swirl round it in an eye shape for several of its own sizes. The knot also wants a check, a dark split along the grain through its heart. And `rise` shows no elongation below about 75°, so the angle wants a scale a reader can predict.
- **`veins`: grouping and breaking.** Carrara's veins gather into clouded bands with clear stone between, and each vein's strength breaks and feathers along its length. The engine's veins are evenly placed and evenly strong. A vein wants a strength that varies along it by noise (gaps included), and the veins of a spacing want to cluster.
- **`weave`: a fine twill, not a staircase.** `twill_angle` is drawn "at the nearest whole step a row", so at any pitch large enough to see, a twill reads as stepped blocks, carbon fiber rather than denim. The rib wants a smooth diagonal of round, lit threads.
- **`weave`: flecks, not stripes, of weft.** Denim's undyed weft shows as scattered pale flecks between indigo floats. The engine shows it as a stripe along each rib, so the face goes half white or, darkened, loses the flecks altogether.
- **`weave`: the rib outlives the thread.** Seen from a distance, a twill's diagonal rib, four threads wide, still shows after each thread is below a pixel. The engine fades the whole weave as its thread fades, so between about 2 and 4 px a thread, the twill goes to moiré and then to nothing at once.
- **`weave`: a seam round a closed surface.** Laid by the surface's own lengths, a weave does not close on a whole thread round a ring, so a ball shows a seam where round 0 meets round 1. The period round should be fitted to a whole count of threads, as a weaver would.

### Seen beyond the patterns, after round 3

The user took these on 17 December 2026, with the first three and the sixth ranked as the largest steps toward a real end. Each is a gap in how the engine lights, sizes and shapes a material, not in its pattern.

- **A light with a size.** The scene's light is a point, so every material carries one hard pinpoint highlight and reads as plastic. Wood, stone and cloth are judged under a broad, soft light: an area light, or a light's own size, so a highlight spreads and softens as a real one does.
- **Light bounced into the shade.** The dark side of a form falls almost to black, its only fill the flat `sky`. Light returned by the surroundings keeps the shade colored and its pattern readable.
- **Something for polish to reflect.** `reflection` mirrors the sky above and the surface's own shade below and nothing else. Polished marble and varnished wood read mostly by what they reflect: a simple studio surround, a bright window or edge, for them to mirror.
- **A tone curve.** Highlights clip to a hard white disc, as on the marble ball. A film-like roll-off into white is among the cheapest cues of a photograph. Brief A left it out, and it is reopened here.
- **Light through stone.** Marble glows because light enters it and leaves softened, which `scatter`'s wrapped shading only fakes. Brief A left subsurface out, and it is reopened here for stone and skin alike.
- **A material in real units.** Pattern numbers are px of the member's own space, so oak's rings were drawn three times their real width to outlive the fade. A material written in millimeters, beside a member's real size, keeps every proportion true at any drawn size.
- **Detail averaged, not removed.** A pore, a vein or a thread fades out between 4 and 2 px, but a field of them still marks a real surface seen small: a row of pores as a darker band, a twill as a diagonal sheen. That is band-limited filtering, the pattern's average over each pixel's footprint, in place of fading a feature by its size.
- **Edges that catch the light.** A slab's edges are knife sharp; a real board's or slab's arris is eased and carries a line of light, one of the strongest cues of a made thing. The slab's square edge is already a known gap.
- **End grain shown.** The engine draws a block's end grain, but no member here shows it. A board seen from three-quarters, its end showing, is the honest check of a field in space.
- **Cloth's own construction.** Denim reads by crisp creases, seams, topstitching and its selvedge as much as by its twill. A weave cannot draw a seam or a stitch, and the drape is a smooth sheet where denim breaks into creases.
- **A swatch stage to judge on.** The rounds compare renders on a dark ground with bright product photographs. A flat swatch at a known scale, lit as its photograph is and drawn beside it, makes a round judged fairly. This is a tool, not a look.
