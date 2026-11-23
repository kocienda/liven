
## Features.
- the model's first responses seem to show that it has *absolutely no idea what Liven is*. Its first responses are like, "Hmmm... how do I draw something?". Can we do better somehow?
- full font support
- collision detection: would that also be a potential use for *bingo*, a scripting language for the app?
- transition of colors
- would some kind of Keynote-style magic move (or equivalent) simplify how the model can think about setting up more complex transitions between scenes?



## Bugs/Missing
- min size of prompt/transcript must be sized to fit all the status bar items
- ⌃⌘I should pop the AI settings (like in Tug)
- Style items in the inspector hug the right margin too closely. need more air.


-----


You know what? I freaking *loved* working in Macromedia Director back in the day. This feels a little like it, and to the extent that it does, *I am down for it*. 
But... can we lean in more to the ethos of Director? You know:
- beefing up the timeline
- making the time values topmost in the timeline. beats should go below it
- heh... *lingo*! I think we could consider adding a language called *bingo* and that would be like the coolest thing ever. maybe we don't need it yet though. alas.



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
