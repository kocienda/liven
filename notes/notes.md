## Changes

OK. Let's step back and take stock on where we are with the Liven app, its tools, some of the straggling/missing/obsolete features, and what we're going to tackle and when. Here are my notes:

- The inspector sidebar should be reworked into a single accordion of sections, rather than stacked tabs. I need to be able to reorder the sections and open/close them at will. This should be its own brief. ![ScreenShot-2026-12-01-06-06-30.png](assets/ScreenShot-2026-12-01-06-06-30.png)
- *Acts* should probably renamed *Actions*.
- We need a different/better name for *Assistant* in the left sidebar
- The score must be vertically resizable with respect to the stage.
- We need a new *Storyboard* feature that allows me to look at a script and its breakdown in graphical form.
- Where is the script editor 
- Markers smash into each other in the score now. We need a better way to untangle and see markers when they becomes packed together. Do we need a section for markers in the inspector?
- We need a PiP shot type in the Breakdown.
- What other shot types do we need in the Breakdown?









I also want to be able to *refer* to other liven files so that scenes can be related, use the same content and cast members in the same way. Add this into the mix.


I want to do more complicated multiphase projects in AI coding tools. For me, it's not enough to say /plan for one line of work, and then do another/plan after that. So, I’ve been trying to add richer tools to Tug.

Here's how. A sketch is an idea. From a sketch, you can make a brief and then an arc, which represents one block of work. Multiple sketches, briefs, and arcs on the same topic join up to make a cycle, which these interfaces allow me to see and explore. 

Right now, creating these assets are still driven by slash commands. But... Yeah. Sure. Once I can properly display these complicated interrelations, I'll work on building controls into the user interface to initiate these elements and the lines of work they represent.



OK. I want dig in yet once more on the neomod style. I don't think we have a sufficiently complete desigbn language here yet, and some of the cast members are suffering as we try to comply with the (too limited) jauntiness rules we have now. Here's my assessment of the good and the bad. 

## The good:
- Many rectilinear cast members are *awesome*. I love the way they look: 
browser, building, clapperboard, clipboard, clock, file stack, laptop, notification.
- Some round shapes are good: globe, magnifier. The *shine* on these is just great.
- People: the general shape, proportions, and the smirk are good.

## The bad:
- Round and roundish shapes are very weak: cloud, face, target. In these example, we *try* to use the conventions we have available: neon, rotation, lamp. And it doesn't work.
- Unjustifiable rotation: face, headphones, heart, shield. Why rotated?
- Sign shapes: arrow, pin. These just don't work.
- Hand shapes: very weak. No life. Awkward. No jauntiness at all.
- Organic shapes: srpout, rose, tree, tulip, basically all the animals. None of these capture the *jauntiness*, and the be honest, the *quirkiness* we have achieved with people. We need to do better.

So OK. I think we simply need to go back and try some more. As we do so, we need *more rules and conventions* we can apply to make these cast members would individually, and to arrive at a set of rules that family well together sufficiently so that the cast style as a whole looks better.

How can we achieve this? I'm open to ideas. What do you think? Maybe:
- swoopy lines on round shapes?
- levels of shading to give depth to round shapes like cloud
- neon frames around shapes rather than neon in the drawing itself
- more angular swoopy parts to organic shapes to make them bolder designs, like we have done to people?
- *anything else you can suggest*

Let's dig in. Make a spike. Give me some things to look at and consider.


I'll read what the repo says is unfinished before answering: the notes, the briefs, and how symbols, props and Bingo stand today.

I say yes to all three, and I think the first two are one piece of work. I read the notes, the briefs' deferred items, `liven shapes`, `liven bingo`, `liven style liven`, and the assistant's instructions in `ClaudeCode.swift`.

## Why the graphics come out Apple-shaped

Three things in the code produce this:

- **The `liven` style says nothing about drawing.** It holds a ground, a palette, a shadow, five motion times and one font. Nothing tells the model what a drawn object looks like in Liven.
- **The reference points at `symbol` first.** `docs/liven.md` line 1989 says that for a mark the list lacks, "try `symbol` or `picture`". The assistant's instructions end with that part of the reference.
- **There is almost nothing to imitate.** The only drawn object in the house manner is `Examples/props/phone.toml`. The instructions have paragraphs for naming, casting, lettering and pacing, and none for drawing.

So the model reaches for the one rich source of glyphs it has, which is Apple's.

## What I'd build

**1. A drawing manner, written down.** Add a `[draw]` table to the style: line weight, corner radius, how many shapes an object gets, how the palette is used (one hue plus its `-dark` partner and `ink`), and when a shadow is cast. Props read these as defaults, so restyling a scene restyles its cast. Add a matching `drawing` paragraph to the instructions, and reverse the reference's advice so `symbol` comes last.

**2. A built-in cast, written as props.** Forty to sixty everyday objects (document, folder, chat bubble, cursor, gear, clock, person, chart, cloud, lock, arrow) in that manner, with params for color and state. They would ship as text the way the twenty-one moves and eleven behaviors do. They are usable as they stand, and they are the examples the model imitates when it draws a new one. I think this is the most valuable item on the list.

**3. Cast-making as its own job.** Today a new prop is a side effect: the casting instruction says one "is written as `props/<name>.toml` beside the scene" in the middle of an animation prompt. I'd add New Prop to the Cast panel, opening a prop document whose assistant is told only to draw. Its loop would be: write the prop, draw it alone at three sizes on the style's ground, look, and fix. `loadDrawing(prop:)` already draws a prop standing alone. I did not check whether the sidebar's assistant runs in a prop document today; that is the first thing to read.

A second door would be "make the cast for this script": it reads the narration and proposes the members, each with a note. The animation prompt would then start with `@` names already there.

**4. Shape kinds the model can compose.** The kinds are `rect`, `disc` and raw `path`, and path data written by hand is where models draw worst. I'd add `line`, `arc`, `polygon` and `star`, with rounded corners. An object built from six named primitives is also easier to animate part by part than one opaque outline.

## Bingo

The biggest limit is that a formula gives only a number or a point, and `frame` takes only `at`, `size`, `tilt` and `opacity`. In order of value:

1. **More `frame` keys:** `scale`, `color` (a mix between two palette names), `stroke_width`, `radius`, and a `draw` share, so a line can grow by formula.
2. **Numbers as text:** a counter ticking up to `1,204` or `40%`. The data brief left number formats undecided ("L11"), and `liven bingo` lists no format function.
3. **Riding an outline:** `along('name', f)` and its direction. `PathMeasure` already measures outlines; Bingo cannot read it.
4. **Small helpers:** `remap`, `fract`, `ceil`, a `pulse`, and a per-copy `stagger`, so common shapes of time need no hand-rolled `if`.
5. **Strings by formula:** a color or kind chosen per copy, which the load brief deferred.

## Other leftovers

- **Physics handing back:** a settled ball cannot return to its acts; the physics brief left this undecided.
- **Editing a state on the canvas:** the transitions brief names it as the natural next stage.
- **Distribution:** notarizing, a license, and whether the Tug shapes stay in a published app are still open in your notes.
- **Sound beyond the take:** I found no music or effects track in the reference, but I did not look hard.

## Order

I'd write the drawing manner and the built-in cast first, the cast-making job second, the primitives third, and Bingo's `frame` keys and number text fourth. The first is mostly authoring, and drawing the forty props will show which primitives and style keys are missing. Before any brief, you and I should settle what "feels like Liven" means on five or six sample objects, because everything else copies them. I can draw those candidates in two or three manners as stills for you to pick from.








## Features

OK. The next major feature for Liven will be the ability to take a transcript meant to be spoke by voice and pace out and time the graphics to match the words. This feature should also work if I provide an audio file for the same task, in which case, you may need to do text-to-speech to determine the text (note that the Phraso app already does this, so no need to reinvent the wheel: /u/src/phraso).

These script and audio assets must be attachable to a prompt I can submit and must also shown specially in the transcript. The text should be shown specially as well, if it was recognized from audio, and in such a way that I can make corrections.

I want to freely refer to the text or the graphics to refine and hone the match-ups between script/text and the graphics.







## Bugs/Missing

-----


## color, opacity, magic-move
Make a 1920 × 1080 scene, 9 seconds long, in the liven style, called "Pick a plan".

At rest: a title "Pick a plan" near the top, and three plan cards in a row
(Basic, Plus, Pro). Each card is a group: a rounded rect with a thin stroke,
the plan's name, and a price. Under the row, a caption "Great choice" that is
not visible yet. To the right of the Pro card, a small "Best value" tag that
hangs from its top edge like a luggage tag.

Then three pictures, and the scene moves between them:

1. "compare" at 1.5 s: the cards spread wider apart, and the Basic and Plus
   cards lean back a little, sheared like cards on a shelf, and dim to about
   a third. Pro stays upright and full strength.
2. "chosen" at 4 s: Pro comes to the centre, a third larger. Its rect turns
   from blue to a green gradient and its stroke thickens and goes white.
   Basic and Plus fade out completely. The caption fades in. Stagger the
   cards slightly and use a soft spring.
3. Back to how the scene is written at 7.5 s.

On top of the pictures, two things written as acts of their own:

- When Pro arrives in "chosen", the tag swings on its hinge two or three
  times and settles, turning about its top edge, not its centre.
- At 5.5 s the Plus card's price does a mirror flip, as if turned over, and
  Pro's rect flashes amber once and comes back.

Use states for the three pictures and a go for each change, not a move per
card. Draw a still of each state to check it before you look at the motion,
then a strip across each transition.


## transitions

Make a new 1920 × 1080 scene, about 9 seconds, that shows off every kind of transition. Use beats so the timing reads clearly.

1. A row of three cards (rects with rounded corners) in different colours. The left and right cards start at opacity 0.4; the middle one is fully opaque.
2. Around 1 s, a move recolours the middle card to teal where it stands, then a second move gives it an ink outline 8 px wide that fades in.
3. Around 2 s, an accent flashes the middle card white and back, twice.
4. A sign above the cards hangs from its top edge (pivot at the top) and swings on that hinge with a decaying swing accent. Put a word on it that stays centred on the sign.
5. A banner rect with a two-stop linear gradient that, on a move, blends to another two-stop linear gradient at a different angle.
6. Skew the left card 15° on a move and then back to 0. Flip the right card horizontally with a two-number scale on a move, so it passes through zero width at its middle.
7. Then three named states:
   - "focus": the middle card comes forward, larger and tilted -3°, and the other two dim to 0.25 and slide outward.
   - "done": the middle card moves under a title, turns green, and a caption that rests at opacity 0 fades in. The other two cards disappear (opacity 0).
   - finish by going back to "rest".
   Go to each with a [[go]]: focus with a small stagger, done on a soft spring, rest with a stagger again.

Before you look at any motion, draw each state on its own (focus, done and rest) and check each picture. Then draw a strip across each go to check the motion between them, and draw frames at the colour change and the gradient blend. Fix anything that jumps; if liven check notes an overlap between a go and another move, retime it so the note goes away. Give every shape an id that says what it is.




## font & type

Make a 1280 × 720 scene, 8 seconds long, with four lines of type, each about 130 tall, stacked with even space between them.

First: "handwritten" in &SnellRoundhand-Bold, entering with !handwrite at 0.5 s, so each letter is written as a hand would write it.

Second: "by rule" in &Helvetica-Bold, set in capitals with case, not by retyping the text, with a draw from 2.5 s lasting 2 s whose pen is "hand".

Third: "the title case line" in &Georgia-Bold, set in title case with case, entering with !write-on at 4.5 s, so I can compare the edge-traced write-on with the handwriting above it.

Fourth: "small letters" typed as "SMALL LETTERS" in &Helvetica-Bold, set in small letters with case, wide tracking, left-aligned, appearing at 6 s.

Give every shape an id that says what it is. Draw a strip of 0.5 s to 4.5 s with guides on, so the pen paths show over the first two lines, look at it, and tell me which letters fell back to a wipe.


## bingo math: flock

Make a 6-second scene called "flock" on a dark ground.

Draw five small discs ("boid" copies, using each = 5) that wander around the middle of the frame. Each one drifts with noise(t, i) for x and noise(t, i + 10) for y, scaled to about 300 px, so they meander smoothly and each one differently.

Add a ring outline called "centre" that sits at the average of the five boids every frame, worked out with sum over their positions.

Add a thin triangle called "pointer" near the left edge that always turns to face the centre ring, using angle on the difference between the two positions.

Make the ring grow from nothing to full size over the first two seconds using ease('out-back', t / 2), and fade the pointer in by how close the centre is to it, using dist and smooth.

Then draw me a strip of the whole six seconds so I can see it move.



## bingo: physics

Make a 1080×1920 scene, 8 seconds long, that shows off physics. Turn on gravity and make all four edges of the frame walls.

- A teal floor near the bottom that rises slowly between 3 s and 5 s. It moves by its own acts and pushes the balls without being pushed.
- A violet paddle that sweeps left and right across the middle.
- Twelve pink balls, made with one `each`, falling from the top at slightly different places, with different masses and bouncing off each other. Each ball dims the moment it first hits the floor, and tilts to face the way it's moving.
- A yellow weight hanging on a spring from a small anchor that drifts across the top of the frame.
- Twenty small blue darts that start moving in random directions and settle into a flock, with a top speed.

Check it with liven check, and show me a strip from 0 to 8 seconds.


## bingo: past

Make a scene of a comet and its followers. A bright amber disc, the comet, travels a big figure-eight loop across the frame over 6 seconds and leaves a fading trail with echo (10 copies, gap 0.03). Six smaller teal discs follow it with ago, each a little further behind and a little smaller than the one before, so they read as a tail. Add a red ball that drops from the top under physics at 1 s and bounces on the floor. Give it an echo too, and add one grey disc whose frame formula stands it where the ball was half a second ago. Put a beat called apex at 2.5 s and a small white marker that stays at the comet’s place at that beat, using at_time(apex, at('comet')). Check the scene with liven check, then show me a strip of frames from 0 to 6 s.


-----


- the model's first responses seem to show that it has *absolutely no idea what Liven is*. Its first responses are like, "Hmmm... how do I draw something?". Can we do better somehow?
- full font support
- collision detection: would that also be a potential use for *bingo*, a scripting language for the app?
- transition of colors
- would some kind of Keynote-style magic move (or equivalent) simplify how the model can think about setting up more complex transitions between scenes?


You know what? I freaking *loved* working in Macromedia Director back in the day. This feels a little like it, and to the extent that it does, *I am down for it*. 
But... can we lean in more to the ethos of Director? You know:
- beefing up the timeline
- making the time values topmost in the timeline. beats should go below it
- heh... *lingo*! I think we could consider adding a language called *bingo* and that would be like the coolest thing ever. maybe we don't need it yet though. alas.


## bingo-1

Make a 1080×1080 scene, 8 seconds, called "pond".

A 9×9 grid of small discs fills the frame, evenly spaced. They pop in one after another from the top-left corner to the bottom-right, each a slightly different size, and every other one a shade lighter.

At 2 seconds a white ball drops from above the frame and lands in the centre with a small bounce. From the moment it lands, a ripple runs outward through the grid: each disc bobs up and down, the ones nearer the ball first and strongest, the far ones later and fainter, and the whole thing dies away over about three seconds.

Around the ball, 12 petals stand in a ring and turn slowly round it for the whole scene. A string of 8 beads trails off the ball's right side, each bead following the one before it a moment late, so the string whips when the ball bounces.

At 6 seconds the ball rolls off to the right and the ring and the beads go with it.





-----What is left over from the plan

- Nobody has looked at the app. The stage 7 audit says it never launched the built app, so the library panel, drag and drop, the prop window and Export Folder… are confirmed by reading code and by tests, not by eye. An hour of you using it on a real scene is the most useful next thing, and will produce a better list than I can.
- Three things the stage 7 audit left for you to weigh:
  - Bindings are not carried with a template.
  - Export Folder… in the app reads only the bindings it remembers per scene, where liven export also reads a .bind.json beside the scene.
  - Renaming a prop’s param changes only the prop’s text, not the scenes that use it.
- Open questions never settled:
  - What pile, short-layout’s coded choreography, becomes in the app.
  - What “distributed like Tug” requires: signing, notarizing, a licence.
  - Whether the Tug-specific shapes and the built-in tug look stay in a published app.
- Work in vids: replacing videos/vhome/chirp.toml with the rewrite, and a --props option on vid scene.

Leaning into Director

I’m for it, and the app is already most of the way there in shape: the canvas is the Stage, the library is the Cast, the timeline is the Score. Taking your three points:

- Time on top, beats below. This is a small, self-contained change to the timeline’s ruler. I’d do it first.
- A beefier timeline. This needs you to say what you miss, but the things that made the Score feel like the Score are a good menu:
  - a frame-numbered ruler you can switch to from seconds;
  - keyframes shown as dots inside each bar;
  - per-row hide and lock;
  - onion-skinning on the canvas;
  - dragging a row to change draw order;
  - cut, copy and paste of bars between rows.
- Bingo. Agreed that it’s the coolest and agreed that it can wait. What it should wait for is a scene that needs behaviour that acts and beats cannot say; that scene will tell us what the language is for. I’d record it now as an idea with a name, so it isn’t lost.

I’d suggest this order: you use the app and note what’s wrong, then one arc for “time on top” plus whatever of the Score menu you pick, with the audit leftovers folded in if they bother you in use.

Tell me which Score features you want and I’ll read the timeline as built and write the brief.
