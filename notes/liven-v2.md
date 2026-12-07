Liven started as a flat drawing tool, made of vector shapes, text and paint. Over the last few arcs it gained a real sense of depth. The easiest picture is a **pop-up book you can film**. You still draw flat things, but now you can stand them in a world, light them, put a camera in front of them, and give some of them actual 3D bodies.

## The 3D features, ELI5

**A camera.** You say where it stands (`at`), what it looks at (`look`), how wide its lens is (`lens`) and whether it's tilted (`roll`). It can be flat-on (orthographic) or have real perspective. It can push in, pan or zoom over time with `move`s, or have its position worked out by formula every frame. A bare `[camera]` gives you the same flat picture as before, so nothing changes until you ask.

**Standing things in the world.** Every flat drawing can be given a `depth` and a `plane`, and one of three ways to face the camera:
- a **card** is like a poster on a wall. It tilts and narrows as the camera moves around it.
- a **billboard** is like a cardboard cutout that always turns to face you. It grows as it walks toward the camera.
- a **held** thing is like a caption stuck to the lens. It always faces you at the same size.

**Sets.** A cast member can be a little stage: walls, a floor, **marks** where actors stand (a move's `on`), **views** the camera can jump to, and a **haze** that fades distant things toward the sky.

**Light.** A scene can name a sky color, a sun direction and lamps. With those you get:
- limbs shaded in two tones on the side away from the light
- cast shadows laid onto a named receiver, such as a floor
- contact shadows under feet
- distance haze
- planes that dim when turned away
- glass that tints near a lamp

**Skeletons.** A cast member whose joints have three numbers becomes a puppet in depth. Each part can `turn` (smoothly blended between poses). A `reach` bends two bones so a hand lands on a target, which is simple inverse kinematics. A `look` aims a head at something. A puppet can ride a 3D **route**, like a walker on a path.

**Real 3D bodies.** There are three solid shapes:
- `limb`: a tapered tube between two joints
- `ball`: a sphere
- `block`: a box with rounded corners

Each is drawn as the outline the camera actually sees, so a ball stays round from every angle and a block shows the right faces. Flat **marks** like a painted eye can sit on one side of a form and vanish when that side turns away.

**Meshes.** A `mesh` is a surface you make by stacking rings along an axis, like a clay pot on a wheel (the egg fixture). It's shaded by the light. Flat art such as eyes and a mouth can be laid onto its skin and turns with it. "Locks" (hair, horns) can grow out of it at a point on its surface.

**The painter.** All of this goes through Liven's own Metal renderer, which uses a depth buffer so nearer things cover farther ones. A frame only re-tessellates what moved.

## Bingo, ELI5

Bingo is **spreadsheet formulas for animation**. Any value can be `= something`, and it's worked out fresh for each frame from the time `t`.

- **Values** can be numbers, 2D points, 3D points, lists, words, and now **turns** and **transforms** for depth work.
- **Building blocks** are `let` (name a value), `fn` (a little function), `if … then … else`, and one bounded loop, `sum`, capped at 1,000.
- **Reading the world**: a formula can ask where another thing is (`at`), how big it is (`size`), and where along its outline a point falls (`along`, `heading`, `length`). It can ask where a skeleton joint is in the world (`joint`, `joint_seen`). It can ask what the light is doing (`facing`, `shade`). In a simulation it can ask how fast something moves or whether it hit something (`vel`, `hit`).
- **Time travel**: `ago` and `at_time` work a formula out as of another moment, which is how followers trail a leader and echoes are made.
- **Helpers**: 3D math (`rotx`, `roty`, `rotz`, `project`), easing curves, `noise`, color `mix`, and text `format` and `join`.
- **Data**: read a CSV or JSON list, and `each` makes one copy per row.
- **Reuse**: behaviors (`behave = "bob"`) are packaged formulas you can stack on anything.
- **Speed**: formulas are parsed once, values that can't change are cached, and the hot ones are compiled to a flat register program.

## What typical 3D engines do that we can't

- **No importing models.** There's no OBJ, glTF or FBX. Solids are only limb, ball, block and lofted meshes. You can't sculpt a car or a dragon.
- **No textures or materials.** There's no UV-mapped images, normal maps, PBR, reflections, refraction or specular highlights. Lighting is deliberately stepped: two tones, a shade and a shine.
- **No real shadow mapping.** A cast shade falls only onto a receiver you name, not onto everything automatically. There's no ambient occlusion or global illumination.
- **No skinned meshes.** A skeleton moves rigid parts and tubes between joints. It doesn't bend one continuous skin like a game character.
- **2D physics only.** Simulated things collide and flock in the picture plane, not in depth.
- **No post effects.** There's no glow, blur, bloom or depth of field. Neomod's own docs list "No glow" as a known gap.
- **Not interactive.** There's no game loop, input, or play-at-60-fps-while-you-steer. Liven makes movies and stills.
- **Small scenes.** A diagram or a set has budgets. The engine is tuned for thousands of things, not millions of triangles.
- **Bingo is not a general programming language.** There's no mutable state outside physics `step`s, and no open-ended loops. It's formulas, not scripts.
- **The camera never changes a cast member's form.** A sprite picks its detail level from its written size, not from how close the camera gets.

## What we can do that they can't (or not easily)

- **Flat art and 3D live together natively.** Cards, billboards and held labels mix with solid forms. Vector outlines stay crisp at any resolution, and lines can keep their ink width as a plane tilts away. Game engines fake this 2.5D look with effort; here it's the default.
- **Any frame can be drawn alone.** You don't need to play from the start to reach frame 900, because the time is enough. That's true even with simulation, since the bake is worked out up front and kept.
- **The whole movie is two text files.** It can be diffed, versioned, and written or edited by the assistant from a sentence, and checked by `liven check`.
- **It's timed to speech.** A beat can say "land when she says *budget*", and the shots, storyboard sheet and animatic for an editor fall out of the same file.
- **The look is swappable.** The same movie redraws in another manner. Cast members pick a simpler form and thinner lines when they're drawn small.
- **Formulas can read other things' outlines and the past.** "Ride along that curve," "trail where the leader was 0.2 s ago," "point the head at that joint." In most engines that's custom script code.
- **Data becomes motion.** A CSV turns into a bar chart or a crowd with one `each`.
- **Handwriting and diagrams are built in.** A `pen = "hand"` text writes itself stroke by stroke. A `[[diagram]]` lays itself out from names alone.

**The short version:** Liven isn't trying to be Unity or Blender. It's a pop-up book with a camera, puppets and a little clay, driven by spreadsheet formulas and timed to a voice. It's much weaker at realism and much stronger at authored, explainable, text-defined motion graphics.
