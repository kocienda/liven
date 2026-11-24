# Make Cast for Script… on a copy of `Examples/narration.liven`

Run from the Cast panel's This Scene head in the built app (Claude Code, Fable 5.1 at high effort). The scene's `[narration].script` names `narration.txt`, so no file was asked for. The prepared prompt is `CastForScript.prompt`; the exchange below is the assistant's answer as the transcript showed it.

## The list the assistant answered with

> The script names four things a scene of it would show. There are no people or animals in it.
>
> - `picture`: the picture Liven draws, the thing the two files become. **Missing.** No cast member is a framed picture or a canvas; `document` is a page of writing, not a picture.
> - `scene-file`: the first of the two files, the scene that says what is on screen. **In the cast, Built In**, plainly as `document` (a cream page with lines of writing cut into it).
> - `style-file`: the second file, the style that says how it looks. **In the cast, Built In**, plainly as `document` too, though a second use of the same prop would not tell the two files apart. A member of its own, such as a swatch or palette card, would read as "style" where a page reads as "scene".
> - `word`: the word that is changed, from "Change a word". **Missing**, but it is type: a scene would set it as a `text` shape in the style's face, not as a prop, so I would not make a member for it.
>
> So the only member I would make is `picture`, and I would make `style-file` as well if you want the two files to look different on screen. Confirm the list, or confirm it with changes, and I will begin.

It drew nothing before the confirmation, and changed nothing: one Read of `narration.txt` was its only call.

## The confirmation sent

> Confirm the list with your changes: make picture and style-file, and leave scene-file to the built-in document and word to a text.

The members it then drew are in `props/`, with their full forms on both grounds in `stills/`; `check.md` records that the scene file's bytes were unchanged.
