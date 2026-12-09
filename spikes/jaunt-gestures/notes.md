# Jaunt gestures

Which of the cast's gestures pass intent, weight and settle at Neomod's jaunt (0.25, settled by `spikes/jaunt-neomod/`)?

Every movie is drawn at a top-level `jaunt = 0.25`. The six shared gestures are drawn before and after their rule: left, the member as it was, copied into `props/<name>-was.toml` from `Tests/LivenKitTests/Fixtures/cast-before-jaunt/props/`; right, the member as it is now. The nine others are drawn as they stand, one movie each, as a strip.

## Round 1

One member a gesture with the rule applied: `dude` and `dog` nodding, `dude` waving, `button` pulsing, `archive` taking.

Seen: nothing on the sheets tells before from after. Read by `liven trace`: the dog's nod is the same tilt frame for frame (6.82°, −3.04°, −5.47°, …) and its settle after it is 4 × 0.25 × flesh's give 0.08 = 0.08°, below what the trace prints; the button's swell leaves a frame later (the wind, 0.02 of the swell, dips it 0.1% first) and reaches the same 1.06; plastic's give, 0.01, leaves its settle at a thousandth. The change is felt rather than seen, as [B00] asks, and no amount shows as an effect, so none is lowered.

## Round 2

The rule on every member. Each of the six with three or four members, hardware and living both: `shake` on lock, card, bell and cart; `nod` on dude, dog, rabbit and robot; `blink` on gal, cat and crow; `wave` on dude, gal and robot; `pulse` on button, heart, bell and clock; `take` on archive, crate and trash. And the nine audited gestures, two members each.

Seen in the six: before and after match on every sheet, as round 1's numbers said they would at this setting. `shake` and `blink` are unchanged files.

### The six

| Gesture | Changed | How |
|---|---|---|
| `shake` | no | Every member's `shake` names root parts or shapes on them; the rule's overlap is for a part with joints above it, so it touches no member. It stops true, with no settle. |
| `nod` | 36 members | Wound by `anticipate = 0.08 × jaunt` onto `linear` (the curve an accent with no `ease` runs on); settled after it by a swing of `4 × jaunt × give`° over `0.3 + 0.5 × ring` s; ears and an antenna hung from the head take that settle 0.04 × jaunt s later. |
| `blink` | no | Its strip passes: a lid closes and opens, nothing to wind or settle. |
| `wave` | 17 members | The forearm wound as the nod; a hand beyond it follows 0.04 × jaunt s later, swinging a further `jaunt × give` of the forearm's swing. |
| `pulse` | 87 members | Wound by 0.08 × jaunt onto `linear`; settled as the built-in `pulse` move settles, share 0.4, with a `by` where the pulse has one so the parts stay together. |
| `take` | 5 members | Wound by 0.08 × jaunt onto `linear`, not `out-cubic`, so it is unchanged at 0; settled as `pulse`, the lid kept on its box by a `by`. |

Each changed gesture that wrote no `span` now writes the length it had, so a counted play keeps its beat.

### The nine, audited

| Gesture | Members drawn | Intent | Weight | Settle | Verdict |
|---|---|---|---|---|---|
| `walk` | dude, horse | One leg swings forward bent while the other stays planted; reads as a step. | Feet land level and stay put while planted. | Both stand back on their feet at the end. | pass |
| `flap` | crow, owl | The wing lifts from the side and comes back; small when played standing, since it is made for a bird in its `flight` pose. | The wing turns about its shoulder. | Folds back to where it began. | pass |
| `sway` | tree, flower | A slow lean about the foot, the crown carrying it. | Rooted: the foot never moves. | Returns to true over seconds, with no snap. | pass |
| `grow` | tree, sunflower | Shrinks to the ground and grows back up to full size; reads as growing from nothing. | Stem and trunk lead, crown and head follow. | Arrives at full size and stops; no bounce. | pass |
| `land` | crow, duck | A leg reaches down and the foot plants; reads as touching down. | The body stays level over the planting leg. | The feet stand as they began. | pass |
| `flicker` | flame, rocket | The flame's tongue changes shape and comes back. | Light: it moves at once and fast. | Loops back to its start; nothing to settle. | pass |
| `ring` | bell, phone | A rock back and forth, as a ring. | Each turns about where it hangs or stands. | Comes back to true and stops. | pass |
| `wag` | dog, cat | The tail swings from its root. | The body stays put; only the tail goes. | Back to where it hung. | pass |
| `type` | laptop, keyboard | Keys dip in turn. | Short presses, the case unmoved. | The keys come back up. | pass |

None fails, so none is changed.

## Faked

Nothing was faked.

## Findings

The six shared gestures are rebuilt by the rule above and passed as they are at 0.25. The nine others pass unchanged. The findings go to `docs/neomod.md`.
