<!-- tug-brief: 15d19a2d -->
# Neomod's finish: materials, bearing and marks, and one pass over the cast

**Purpose:** Neomod's nine rules say how a thing is built, but not what it is made of, which way it faces, or how the small marks that recur are drawn, so each member chose its own finish and the cast is uneven. This work writes three more rules, names the palette's shade and shine tones, and goes over the whole cast once to them.

This follows `briefs/liven-neomod-language-brief.md`, whose nine rules and 58 redraws are on main as `8f5c40e`, and rests on the spike under `spikes/drawing-manner/neomod/finish/`, whose `notes.md` holds the user's rulings in their own words.

---

## Purpose {#purpose}

The user, on 2026-11-29, after the language round landed and with the whole cast in view: "I want to pull together better rules and make the whole cast more consistent and high quality. Let's try to settle much better on: WHAT ARE THE RULES HERE FOR NEOMOD."

What the user saw:

- "Lots of animals are looking up, their whole face is pointed up that's true for rooster and duck and hummingbird and it makes no sense to me. These animals should just be looking straight to the side."
- "The head tilted on lots of the people doesn't really make sense. Maybe we keep it but cut it way down, less than half of what it is."
- "We have different kinds of highlighting that we need to regularize. If we look at goggles or display or laptop, we get the double bluish highlighting, whereas when we look at shield and sun and light bulb and star and coin, it's this single white highlighting."
- "The *enamel* idea is good, but it's applied inconsistently. We need to figure out what it means."
- "The sparkle on clock can actually be re-targeted to be the red notification circle we see elsewhere. Notifications need to retain that red circle, but let's try giving it the star points, maybe just a little."
- "The face of horse has that white mark and it looks bad. Remove it."
- "Pin looks great now. It has that inset, the shading, and the ground it sits on. Let's see if we can *plus* coffee with that inset for the inside of the cup and the coffee itself."
- "Eye is bad." "Coin is bad. It has this shine on it that makes no real sense." "Take the shine off of the stopwatch face and put it on the outer bezel." "The thumb in thumbs-up should be more straight up." "Button needs something, a shine or something."
- "Rose and tulip and flower are beautiful."

---

## Evidence {#evidence}

**[F01] The cast draws its shine in two unlike forms.** Glass takes two diagonal bands in `turquoise` (`laptop`, `display`, `desktop`, `phone`, `goggles`, `camera`, `webcam`). Enamel and metal take an arc with a dot past its end, in a tint so pale it reads as white beside the glass (the heart's is `#ffd9d2`, the sun's `#fff6c9`). Eighteen members write `#ffffff` for it: `bell`, `bush`, `cloud`, `coin`, `earbuds`, `flower`, `mushroom`, `mouse`, `pointing-hand`, `rabbit`, `star`, `seaweed`, `rose`, `stopwatch`, `shield`, `sunflower`, `tulip`, `thumbs-up`. The `button` has none. **(verified by grep over `Sources/LivenKit/Styles/neomod/props/` and on the sheets)**

**[F02] Shade tones are written by hand, member by member.** `style.toml`'s palette has 20 body and light roles and no shade or shine tone for any. Across the props the tones that read as red's shade are spelled three ways (`#a3161d`, `#b01e24`, `#a51b20`) and cream's four (`#bdb59d`, `#b3ac98`, `#b3ab95`, `#b3ab94`). A member painted through a `paint` param shades with a veil of `black` instead, which follows the paint. **(the hexes verified by grep; that each is its role's shade is read from the color, not from every use)**

**[F03] The upturned heads are one number each in the rig.** These rest with `[group.head] tilt` set: `duck` −20, `rooster` −20, `turtle` −22, `flamingo` −16, `snake` −12, `crow` −10. The `hummingbird`'s body is pitched −14 and its head follows. In the spike, setting the duck's and the rooster's to 0 and the hummingbird's head to +14 leveled each with no other edit, and the heads still join their necks. **(verified in the props and on `marks.png`)**

**[F04] Eleven of the people rest with the head at 13°.** `adult`, `boy`, `bust`, `crowd`, `elder`, `girl`, `grandpa`, `kid`, `neighbor-woman`, `relative` at ±13, and `gal` at 5, `desk-worker`, `grandma` and `lady` at −4. The rest have no resting tilt. **(verified by grep)**

**[F05] The spike drew the candidates and the user chose.** `shine.png` set eight members in the cast's shine, in an arc and a dot of a stronger tint, and in the glass's pair of bands in a tint of the surface. `marks.png` set each changed member beside the cast's. The user's rulings, in `notes.md`:

- The shine is the pair of bands: "row three. keep round shine for things like moon and coffee. case by case, but round is better in these tight spots for round shapes." And of the thumb: "straight shine is better on thumb. Really is case by case."
- The badge has the "perfect number of points. clock can get a bright lamp/dot, when there is no number to display."
- The coin: "it's better, but bring back the dark field with the inset."
- The eye: "new eye is funny. just give it eyelashes and a thin eyelid. no eyebrow."
- Of the final sheet: "The rest look great!"

**(verified on the sheets and in the user's messages)**

**[F06] The spike's drawings are edits of the cast's own files, rigs intact.** Each `props/<name>-fin.toml` is the cast's prop with its full form changed, so its groups, poses and gestures are the cast's. Their small forms and marks are untouched and still draw the old member. The shine sheet's candidates are drawn in the scene over a `-bare` copy and exist in no prop. **(verified in the folder)**

**[F07] `liven still` draws the cast of the built bundle, not of the tree.** The first shine sheet showed the cast as it was before `8f5c40e`. Setting `LIVEN_CARRIED_STYLES` to the tree's `Sources/LivenKit/Styles` drew the current one; `liven sheet` does this by itself. **(verified)**

---

## Decisions {#decisions}

**[B01] Three rules are added to the nine: materials, bearing and marks.** The nine say how a thing is built. These say what it is made of, which way it faces, and how its recurring small parts are drawn, which is where the cast is uneven ([F01], [F03], [F04]). They are rules 10, 11 and 12 of "Drawing a thing" in `docs/neomod.md` and `manner.md`, and rule 5 (shine) is rewritten by [B03].

**[B02] Every part is one of five materials, and each has one finish.** This is what "enamel" means: a finish, not "whatever is unlit".

| Material | What it is | Shade | Shine |
|---|---|---|---|
| Enamel | any solid colored body: a heart, a pin, a button, a cart, a bloom, a shell | one tone darker, on the lower right | one, on its largest blank face |
| Metal | brass and steel: a bell, a coin, a key, a bezel | the same | one, along its rim or edge |
| Glass | a screen or a lens | none | one |
| Matte | paper, cloth, wood, fur, feather, and skin but for a raised finger or thumb | the same | none |
| Light | a lamp or a tube | none | none |

A face stays one flat tone, as rule 4 already says.

**[B03] One shine: a pair of diagonal bands, a long one and a short one, at the upper left, in a tint of the surface it sits on.** It is the glass's shine, which the user praised from the start, made the cast's. Three things hold for every shine:

- It is a tint of its surface and never pure white: turquoise on navy glass, pale pink on red, pale cream on yellow or brass. On a body painted through a param it is `cream` at part opacity, which is a tint of whatever lies under it.
- It stays on one blank surface. It never crosses from one part to another and never lies over content: the stopwatch's is on its brass case and not its dial.
- Its form is judged case by case where the pair does not fit. A round shape in a tight spot keeps the arc and the dot (the moon's crescent, the coffee's surface). A long narrow part takes one straight piece down its length (the thumb). The pair is the default and these are the exceptions, each settled on the sheet.

**[B04] The palette names a shade and a shine tone for each body role.** `style.toml` gains `<role>-shade` and `<role>-shine` for the roles that paint a body, and the props name them in place of the hand-written hexes ([F02]). One spelling per tone is what makes two red things the same red in shade. A body painted through a `paint` param keeps its veil of black, since a named tone cannot follow a param.

**[B05] Bearing: a head is level, a person's head tilts 5° at most, and a raised part goes straight up.** A beak or a muzzle points straight to the side; attitude is in the lid and the mouth, never in the pitch of the head. Every animal in [F03] rests level, and the `dog` and any other whose head is drawn pitched is redrawn level. The people in [F04] at 13° rest at 5° in the same direction. The thumbs-up's thumb is vertical.

**[B06] Marks: recurring small parts are drawn one way.**

- **One attention badge.** A red round with twelve short star points (`points = 12`, `inner` about 0.82, a small `radius`), with its count in cream, or an amber lamp where it has no count. It is the same on `app-tile`, `notification` and `clock`, where it takes the starburst's place.
- **An opening shows its inside.** A lit rim, an inner wall in a dark tone, and the contents below it, as the pin's eye and the spike's coffee and coin have. It goes on any member with a mouth, a well or a recess that reads at 64 px.
- **A detail that does not read at 64 px is left out.** The horse's blaze goes.

**[B07] The spike's drawings are the standard for their members.** `app-tile`, `notification`, `clock`, `coffee`, `eye`, `coin`, `stopwatch`, `rooster`, `duck`, `hummingbird`, `horse` and `thumbs-up` are taken from `props/<name>-fin.toml`, and `heart`, `sun`, `shield`, `button`, `bell`, `bulb` take row three of `shine.png` and `moon` its arc. Each gets its small form and mark brought to match ([F06]). The coffee's shaded side is drawn again cleanly where it meets the amber tube.

**[B08] The pass covers all 160 members, and most change little.** Every member is read against rules 10 to 12. Expected: a shine changed or added on each glossy member, the named tones in place of hexes, seven or more heads leveled, eleven people's heads eased, three badges, the insets, and the redraws of [B07]. A member already right is left alone. Rose, tulip and flower are the standard for plants and change only in the tones they name.

**[B09] The rig contract does not change.** Every change here is to a shape, a color or a resting number. No part, pose, gesture or slot is added, renamed or removed, so `liven check` prints each member's `rig:` line as before and `CastRigTests` holds unedited. A pose or gesture that names a head's tilt is read again after its rest changes, so the move still looks right.

**[B10] The rules and the palette are written first, and the cast is judged in batches on sheets.** `docs/neomod.md`, `manner.md` and `style.toml` change before any member, so the assistant's drawing in the app follows them from the first batch. Each batch is drawn with `liven sheet --style neomod` at 160 px and at 64 px and put to the user.

---

## Open Questions {#open-questions}

- **How level is level for a neck that curves?** The flamingo's, the turtle's and the snake's heads rest tilted on a neck drawn to carry them there. The rule levels the beak or muzzle; whether each neck is redrawn or the head alone is turned is seen on the sheet, member by member.
- **Which other skin takes a shine?** The thumb does. The pointing hand's finger is expected to, and the waving hand's fingers are not. The user says on the people's sheet.

---

## Non-goals {#non-goals}

- **No change to the nine rules but rule 5.** They stand as written.
- **No new redraws for build or attitude.** The language round did those. This pass is finish, bearing and marks, and the redraws of [B07].
- **No turquoise shine on everything.** Considered and turned down for a tint of the surface; turquoise is cold on red and yellow.
- **No arc and dot as the general shine.** It was row two of the sheet and was not chosen; it stays only as an exception ([B03]).
- **No brow on the eye, and no all-brass coin.** Both were drawn and turned down.
- **No shine over a dial, a screen's content or a word.**
- **No change to a rig's parts, poses or gestures** ([B09]).
- **No change to `tooled` or `default`, and no engine work.**

---

## Exit {#exit}

**An arc.** The spike folder must be committed before it opens, since the arc's worktree starts from the last commit. Its first steps, in the order they must land:

1. Write rules 10 to 12 and the new rule 5 into `docs/neomod.md` and `Sources/LivenKit/Styles/neomod/manner.md` together, with the materials table, and correct "Light" and "Jaunty" where they describe the shine ([B01], [B02], [B03], [B05], [B06]).
2. Add the `-shade` and `-shine` tones to `style.toml`, choosing each from the spellings in use ([B04], [F02]).
3. Bring the spike's members into the cast with their small forms and marks ([B07]). Judge on a sheet.
4. Signs, things and tech: the shine, the named tones, the insets. Judge on a sheet per category.
5. Animals: level heads, the named tones, shines on shells and eyes where they are glossy. Judge on a sheet, with the first open question.
6. People and hands: heads eased to 5°, the named tones, the hands' shines. Judge on a sheet, with the second open question.
7. Plants: the named tones and the shine's form, with rose, tulip and flower as the standard. Judge on a sheet.
8. Correct the manner's descriptions of the members that changed, and run `just test-kit`, `just test-app` and `./check-frames`, which must print `1149 frames, 0 differ`.
