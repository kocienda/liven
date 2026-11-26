# Animals: twelve more, every one able to get about, every bird able to fly

**Purpose:** The built-in cast has four animals, and they barely move: the cat cannot walk at all and no bird can fly. Liven needs more standard animals, each rigged for the way it really gets about, and every bird rigged to fly, to perch, and to go from one to the other.

This is the thirteenth batch of the cast, beside the twelve of `briefs/liven-rigged-cast-brief.md`, and follows that brief's rules for a member wherever this one does not say otherwise.

---

## Purpose {#purpose}

The user, on 2026-11-26: "We need (at least!) five more standard animals in the built-in casts: clown fish, wallaby, crow, hummingbird, and owl. All birds rigging must support a flying cycle and a transition between perching and flying and back. All animals need a proper locomotion rigging. Suggest a few more animals and add a 13th brief."

---

## Evidence {#evidence}

**[F01] The cast has four animals, in all three styles.** `dog`, `cat`, `rooster` and `flamingo`, each `category = "animals"`, drawn in profile facing right in the 240 px box. **(verified by listing the three `props/` folders)**

**[F02] The cat has no legs in its rig and no gait.** Its contract row is the parts `head`, `eyes` and `tail` and the gestures `blink`, `nod` and `wag`. The dog, the rooster and the flamingo have a `walk`. **(verified in `Tests/LivenKitTests/CastRigTests.swift`)**

**[F03] No bird can fly.** A bird has one `wing`, and its `flap` is that wing swung 20 degrees three times, a wing lifted where it stands (`default/props/rooster.toml`). There is no second wing, no pose with the wings spread and no cycle of flight. **(verified)**

**[F04] A walk is a cycle in place.** `[gesture.walk]` has a `span` of one stride, each leg swung back planted and forward with its `shin-` bent, the far leg half a stride behind; a sprite plays it with `count`, each pass a span after the last, and the scene carries the sprite across the frame (`docs/liven.md`, "Gestures"; `Examples/rig.liven`). **(verified)**

**[F05] A gesture moves parts, by name.** It is keyed by a part or a shape's `id`, each entry an accent with `at`, `dur`, `tilt`, `by`, `scale`, `fade`, `color`, `wave`, `count` and `decay` (`Rig.gestureAccentKeys`). Parts nest, each `in` another (`Rig.swift`). So a part that holds every other part can carry the whole animal up and down inside a cycle. Inferred from the nesting; no member has such a part today.

**[F06] A pose is a named picture a sprite is taken to.** `[pose.<name>]`, reached by a `[[go]]` with `use` over a duration, changing a part's place, tilt and scale and a path's `d`, which morphs (`docs/liven.md`; `PathMorph.swift`). Every animal has `rest` and `alert`. **(verified)**

**[F07] The Animal kind's parts are written down.** `head`, `eyes`, `lids`, `mouth`, `ears`, `tail`, `wing`, two legs in profile (`leg-near`, `leg-far`) or four (`leg-front-near` and the rest), and a `shin-` for each (`CastRigTests.kinds`). There is no fin, no second wing and no body part. **(verified)**

**[F08] Each manner says how an animal is drawn.** A true silhouette in profile, one body color and one small accent, a face plain but present, a near limb joined to the body it grows from, and a head turned to us where the profile leaves no room for a face, as the cat's is (`docs/tooled.md`, "People, animals and plants" and "An animal's face"; `docs/default.md` and `docs/neomod.md`, "People and animals"). **(verified that the sections exist; their text was read for `briefs/liven-figures-brief.md`)**

**[F09] `mouse` is taken.** It is a device in batch 2 of `briefs/liven-rigged-cast-brief.md`. **(verified)**

---

## Decisions {#decisions}

**[B01] Twelve animals are added.** The user's five, `clownfish`, `wallaby`, `crow`, `hummingbird` and `owl`, and seven more, each chosen because it gets about in a way the cast cannot yet show: `duck` (walks, swims and flies), `horse` (a four-beat walk and a gallop), `rabbit` (a short hop), `frog` (a leap from a crouch), `turtle` (a slow crawl), `snake` (no limbs at all) and `butterfly` (flight that is not a bird's). That makes sixteen animals.

**[B02] Every animal has a gait: a cycle of its own way of getting about, played in place.** It is a gesture with a `span` of one cycle that joins its own start, so `count` repeats it with no seam, and the scene carries the sprite ([F04]). It is named for what it is:

| Animal | Gaits |
|---|---|
| `dog`, `cat`, `turtle` | `walk` |
| `horse` | `walk`, `gallop` |
| `wallaby`, `rabbit` | `hop` |
| `frog` | `leap` |
| `snake` | `slither` |
| `clownfish` | `swim` |
| `rooster`, `flamingo`, `crow` | `walk`, `fly` |
| `duck` | `walk`, `swim`, `fly` |
| `owl`, `hummingbird`, `butterfly` | `fly` |

**[B03] A gait is the animal's real one, not a wiggle.** Every limb takes part. A planted foot stays level and goes back; a lifted one comes forward bent. A quadruped's legs move in the order its gait has, diagonal pairs in a walk, and the body rises and falls with the stride. A hop and a leap gather, push and land. A swim runs a wave down the body to the tail with the fins working. This is what "proper" asks, and each gait is judged as a strip of frames, not as a file.

**[B04] The cat gets legs and a walk; the dog's, the rooster's and the flamingo's walks are held to [B03].** The cat is the one animal with no gait ([F02]). The other three are looked at as strips and corrected only where they fall short. The cat's drawing changes only as far as legs that can step need.

**[B05] Every bird has two wings, a `perch` and a `flight`, and a `fly`.** `wing` stays the near wing's name, so no scene breaks, and `wing-far` is added behind the body. `perch` is the bird standing with its wings folded, and is its `rest`. `flight` is a pose: wings spread, legs tucked, body laid along its line of travel. `fly` is the cycle of [B02], played in `flight`: both wings beating, the far one a little behind, the body rising on the downstroke.

**[B06] A bird goes from perching to flying and back, and both ways read as a bird doing it.** The scene's `[[go]]` to `flight` and back to `perch` is the transition ([F06]), so every frame between the two poses must be a possible bird: wings unfolding from the shoulder, never passing through the body. Beside it each bird has two short gestures, `take-off`, a crouch and a push, and `land`, wings braking and legs reaching, for the scene to play at the turn.

**[B07] This holds for the rooster and the flamingo too.** The user said all birds. Each gains `wing-far`, `flight`, `fly`, `take-off` and `land` in all three styles, a change to their contract said in the open; what they have today stays.

**[B08] Flight differs by bird, and the rig says how.** A crow rows with deep slow beats. An owl's wings are broad and its beat slow and silent, its face turned to us ([F08]). A hummingbird hovers: its `fly` is a blur of short fast beats with the body still, and its `flight` is upright. A duck's beat is fast and stiff. A flamingo flies stretched out, neck and legs in one line. A butterfly is not a bird: it has `fly` and a pose with its wings closed over its back, and no `take-off` or `land`.

**[B09] Each animal has a part that holds the rest, so a gait can lift it.** A `body` part, every other part in it, carries the rise of a hop, the bob of a stride and the dip of a wingbeat ([F05]). It joins the Animal kind's list with `wing-far` and `fin` and whatever else the twelve need, each a standard name where two animals share it ([F07]).

**[B10] Every animal is drawn in all three styles under one name and one contract**, by each manner's rules for an animal ([F08]), in the 240 px box, facing right, `category = "animals"`, with full, small and mark forms, the full form rigged and the others at rest. A member is not done until three exist.

**[B11] The clownfish rests afloat.** It has no ground: its `rest` is hanging level in the water and its `alert` a turn of the body, and its stripes are its one accent in every style.

**[B12] The flight rig is proved on one bird before the rest are drawn.** The crow, in one style, perching, taking off, flying, landing, shown as strips. What it teaches is written into the contract, and only then are the other birds and styles drawn.

**[B13] An example shows it.** `Examples/animals.liven`: a bird that takes off from a perch, flies across and lands, and an animal that walks in under it, read by the tests as every example is.

**[B14] No posted Short's frame moves.** `./check-frames` prints `1149 frames, 0 differ`.

---

## Calls you have not seen {#unseen-calls}

- The seven suggested animals are mine ([B01]); strike or swap any. Others considered and left out for now: bear, fox, elephant, dolphin, penguin, bee, octopus, squirrel. A penguin is a bird that cannot fly, which is why it is not here.
- The name is `clownfish`, one word.
- `wing` stays the near wing and `wing-far` is added ([B05]); the tidier pair `wing-near` and `wing-far` would break scenes that name `wing`.
- `flap`, the wing lifted where the bird stands, is kept beside `fly`.
- The owl's face is turned to us in all three styles ([B08]).
- The horse has two gaits and every other walker one ([B02]); a dog's run and a cat's are left out.
- An animal mouse is not on the list, since `mouse` is a device ([F09]).

---

## Open Questions {#open-questions}

- **Whether a pose's blend is enough to fold a wing.** A wing spread and a wing folded are far apart, and a straight blend of place, tilt and outline may pass through shapes no wing takes. If so a wing wants a joint of its own, a `wing-tip` on the `wing`, as a leg has a shin. The crow settles it ([B12]).
- **How a gait and the sprite's travel are kept in step.** A foot that goes back at one speed while the scene carries the sprite at another slides. Today the scene's author matches them by hand. Whether each gait states its stride, the distance one cycle covers, for the scene and the assistant to read, is seen when the first walker is put in `Examples/animals.liven`.
- **Whether Neomod's lit part and hard shadow suit an animal in the air.** Its shadow falls straight down under a thing. What a flying bird's shadow does is the manner's to say and is seen on Neomod's crow.

---

## Non-goals {#non-goals}

- **Bones, skinning or inverse kinematics.** A gait is rigid parts on joints and morphing outlines, as every rig here is.
- **Turning round or facing left.** An animal faces right; a scene flips the sprite.
- **Animals beyond the sixteen.** More come as a later batch.
- **Sounds.**
- **Redrawing the dog, the rooster and the flamingo.** They gain rig and are corrected where a gait needs it ([B04], [B07]).

---

## Exit {#exit}

**Two arcs, in turn**, since both change the Animal kind's contract:

- `liven-cast-birds`: the crow first, as [B12] says; then the Animal kind's new parts in `CastRigTests` and `docs/liven.md`; the owl, the hummingbird and the duck drawn and rigged in all three styles; the rooster and the flamingo given flight ([B07]); each bird shown as strips of its perch, take-off, flight and landing.
- `liven-cast-beasts`: the cat's legs and walk and the three old walks checked ([B04]); then the clownfish, wallaby, horse, rabbit, frog, turtle, snake and butterfly drawn and rigged in all three styles, each gait shown as a strip; `Examples/animals.liven` ([B13]); each manner's text given what it learned about an animal in motion.

Each ends with every animal passing `liven check` alone in its three forms in all three styles, the cast's tests green, and `./check-frames` printing `1149 frames, 0 differ`. They can run before, between or after the twelve batches of `briefs/liven-rigged-cast-brief.md`, never beside one.
