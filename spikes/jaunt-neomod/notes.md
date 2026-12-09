# Jaunt in Neomod

## The question

What is the least jaunt at which Neomod's hardware reads as lively and its living things as alive, with nothing reading as rubber or jelly?

It is answered by a number for Neomod's `[motion] jaunt`, below 1, chosen by the user from rows of settings drawn side by side, and then, at that number, by whether the look carries anything by default and by each carriage behavior's default `amount`.

## References

None.

## Round 1

**What was drawn.** Six movies, one a cast member: `lock`, `cart` and `phone` for hardware, `gal`, `dog` and `tree` for living things. Each has five rows, top to bottom `jaunt` 0, 0.15, 0.25, 0.4 and 0.6, each row one sprite 150 px tall that writes its own `jaunt` and makes the same six moves: `slide-in`, `nod`, `hop` 500 px to the right, `press`, `toss` back, `hop-out`. No row writes a `carriage`, so each move brings its own trimmed list at the provisional default amounts (0.5, `roll` 1). Each movie's sheet is twelve stills, two a move, and each is rendered to `out/r1/<member>.mp4`.

**What was seen.** Read off the sheets and off `liven trace` of each row's place and skew, not off the videos played, which this round's author cannot watch.

| `jaunt` | The 500 px hop | Its landing on a living thing | What else |
|---|---|---|---|
| 0 | flat: no wind, no arc, a straight eased slide | nothing | every thing takes the written time whatever it weighs |
| 0.15 | no wind, an arc 11 px high | a settle of 0.2° of skew | the lock lands 0.03 s after the dog |
| 0.25 | winds back 3 px, an arc 19 px high | 0.4° | the lock 0.03 s after the dog |
| 0.4 | winds back 7 px, an arc 30 px high | 0.7° | the lock 0.07 s after the dog |
| 0.6 | winds back 11 px, an arc 45 px high | 1.1° | the lock 0.10 s after the dog |

- **Hardware** (`lock`, `cart`, `phone`). Metal and plastic give nothing at any row: the lock's skew is 0 throughout and the phone's peaks at 0.17° at 0.6. What the dial changes on hardware is its time by weight, its wind and its arc. At 0.15 the wind is under a pixel and the heavier lock is a frame behind the dog; at 0.4 and 0.6 the wind and the lag are plainly on the sheet (`slide_mid`, `hop_mid`, `out_wind`).
- **Living things** (`gal`, `dog`, `tree`). The settle is the only give, and it is small at every row: a degree of skew at 0.6. Nothing reads as rubber or jelly at any setting drawn. At 0.15 the hop has no wind and an arc 11 px high on a 150 px sprite, which on the sheet is the row at 0 moved a little late.
- **The toss** turns the same full turn in every row, 0 included: its turn is the move's own param and not the dial's. A tossed gal or tree is the least Neomod picture on the sheet at any setting, and that is the move's, not the setting's.
- **`hop-out`** winds back visibly at 0.4 and 0.6 (`out_wind`), slightly at 0.25, and not at 0.15.

**The answer so far.** 0.15 reads as 0 on these sheets; 0.25 is the lowest row at which a wind and an arc are there at all; 0.4 is the lowest at which they are plainly seen. By "felt, not seen" that points at 0.25, with 0.4 the setting to choose if 0.25 plays as nothing.

**The user's answer.** "0.25", chosen from 0.15, 0.25, 0.4 and lower still, with 0.25 recommended. Neomod's `jaunt` is 0.25. Passed over: 0 and 0.15, which read as the plain move; 0.4 and 0.6, at which the wind and the arc are seen rather than felt.

## Round 2

**What was drawn.** All at Neomod's `jaunt`, 0.25. The six members again, now in three rows, one a candidate for what the style carries by default: the moves' own carriage alone; the style adding `settle`; the style adding `settle` and `lean`. Each row writes the list it would resolve to as its own `carriage`, every name at its default amount. And six movies of one carriage behavior each, put on by `behave` and moved by written moves alone, in rows at `amount` 0.25, 0.5, 0.75 and 1: `amount-settle` and `amount-stretch` on the dog (the stretch row drops 300 px and lands hard first), `amount-lean` on the cart, `amount-trail` on the gal, `amount-face` on the paper plane, and `amount-roll` on `props/cart-roll.toml`, a copy of the Jaunt behaviors reel's rolling cart whose wheels' amount is a param. The face and roll movies have a fifth row at amount 4, which at 0.25 is true: the wheel turns exactly as far as it rolls and the plane points fully along its way. Each movie is rendered to `out/r2/<movie>.mp4`. No material read as jelly in round 1, so no `materials.liven` was drawn.

**What was seen**, read off `liven trace` of each row, since the videos cannot be watched by this round's author.

| Candidate | Hardware (`lock`, `cart`) | `phone` | Living (`gal`, `dog`) | `tree` |
|---|---|---|---|---|
| the moves' own | nothing but the nod's 5° tip | skew 0.09° | skew 0.41° (the hop's and the toss's settle) | nothing |
| `+ settle` | nothing: metal gives nothing | 0.27° | 2.15°, at the slide-in's arrival from beyond the edge; under a degree on screen | nothing: wood gives nothing |
| `+ settle, lean` | a lean of 11° as the lock and cart pull away and 6° as they stop | 8.5° | 8.5° | 8.7° |

So adding `settle` changes nothing on hardware or wood and a fraction of a degree on a living thing on screen; adding `lean` tips every thing visibly at each start and stop, the heavy things most, which is seen, not felt, and is the opposite of standing true.

| `amount` | `settle` (dog, skew) | `lean` (cart, tilt) | `trail` (gal, added to an arm's turn) | `stretch` (dog, aspect off true at landing) | `face` (plane, tilt) | `roll` (wheel, share of true) |
|---|---|---|---|---|---|---|
| 0.25 | 0.13° | 1.7° | 1.6° | 1.6% | 1.1° | 1/16 |
| 0.5 | 0.26° | 3.4° | 3.1° | 1.6% | 2.1° | 1/8 |
| 0.75 | 0.39° | 5.1° | 4.6° | 4.9% | 3.2° | 3/16 |
| 1 | 0.52° | 6.7° | 6.2° | 4.9% | 4.2° | 1/4 |
| 4 (true) | | | | | 16.9° | 1 |

**`roll` and `face` at Neomod's jaunt.** Both multiply by the jaunt held to 1, so at 0.25 a wheel at its default amount 1 turns a quarter of what it rolls, and the plane at 0.5 points 2° where its way is 17°. On the sheet (`out/r2/amount-roll.png`, `amount-face.png`) a quarter-turning wheel is a wheel that slips; that is put to the user with round 2's question.

**The defaults settled.** By "felt, not seen", the lower of two close values, each a number the dial then multiplies, so it must also read at the manner's full measure, `jaunt` 1, where each is four times what is drawn here:

- `settle` 0.5: at 0.25 a fraction of a degree, felt on a living thing as a stop that is not dead; at full measure about 1°, still a settle and not a wobble. 0.25 would leave it nothing at Neomod's setting.
- `stretch` 0.5: 1.6% off true at a hard landing here, about 6% at full measure; 0.75 and 1 are already 5% at Neomod's setting, which is seen.
- `trail` 0.5: 3° added to an arm here, 12° at full measure; at 1 the arm at full measure would swing 25°, seen.
- `lean` 0.25, down from the provisional 0.5: 1.7° here and about 7° at full measure; at 0.5 the cart leans 3.4° here and the metal lock 11° on a named move, which is seen, and 13° at full measure, near the clamp.
- `face` 0.5: unchanged; what `face` does at a low jaunt is the question put to the user, not a reason to move its default.
- `roll` 1: unchanged, for the same reason.

**The user's answer.** "Nothing", chosen from nothing, `settle`, and `settle` and `lean`, with nothing recommended. Neomod's style carries nothing of its own: each built-in move brings only its own `settle`, `roll` or `face`. Passed over: `settle` as a default, which adds under a degree on a living thing and nothing on metal, plastic or wood, too little to be felt at 0.25; `settle` and `lean`, which tips every thing 6 to 11 degrees at each start and stop, which is seen. The user did not say the quarter-turning wheel reads as slipping, so no engine need is recorded for `roll` or `face`. The defaults were written into `Sources/LivenKit/BuiltInBehaviors.swift` as settled above: `lean` 0.25, the rest unchanged, and the round redrawn so its sheets show them.

## Findings

Neomod's `jaunt` is 0.25; its style carries nothing; the carriage behaviors' defaults are `settle` 0.5, `stretch` 0.5, `trail` 0.5, `lean` 0.25, `face` 0.5 and `roll` 1; no material moves. They go into `docs/neomod.md`, "Rigging and motion", and Neomod's `style.toml` takes the `jaunt` when the arc switches it on.

## Faked

Nothing was faked.
