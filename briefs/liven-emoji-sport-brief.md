<!-- tug-brief: 4624ac43 -->
# Emoji cast: sport, games and celebrations

**Purpose:** The built-in cast has a `controller`, a `puzzle` and a `target`, and nothing of a sport or a party. The emoji milestone names 70 things of play: balls and gear, games and toys, prizes, and the things of a celebration.

---

## Purpose {#purpose}

The tenth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It is the last of the ten briefs of plain things, which need nothing but the groundwork.

---

## Evidence {#evidence}

**[F01] The topic is 70 members in four emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: sport 27, event 20, game 19, award-medal 4. **(verified)**

**[F02] The cast holds five emoji of these subgroups**: `target`, `wand`, `puzzle`, `controller` and `sparkle`. **(verified in `notes/ccm/xref-m2-emoji.tsv`, the `same` rows)**

**[F03] Simulated things already bounce and collide.** A scene's `physics` gives a thing gravity, bounce and contact with walls and other things (`Examples/bounce.liven`). A ball of the cast is the first member a scene will want to drop. **(verified in `CLAUDE.md`'s account of `Simulation.swift` and the example)**

**[F04] Six event members are of Japanese festivals, and one game member is a tile.** `tanabata-tree`, `pine-decoration`, `japanese-dolls`, `carp-streamer`, `wind-chime`, `moon-viewing-ceremony`; `mahjong-red-dragon`, `flower-playing-cards`. **(read from the names)**

**[F05] Variants that land here.** `place-medal` as second and third. One heart variant, "as a card suit", sits beside the three suit members here. **(verified)**

**[F06] The names below are the registry's, and are not settled.** `cricket-game` was renamed to keep clear of the insect; `pool-8-ball`, `flag-in-hole`, `martial-arts-uniform`. The groundwork of sketch `fce767f1` renames, merges and cuts, and writes `notes/ccm/m2.tsv`. **(verified)**

---

## Decisions {#decisions}

**[B01] The members are this topic's rows of `notes/ccm/m2.tsv`.** The lists in [B04] are the registry's at 0.4 and give way to that file.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] Every member is a Sign in a new category, `play`**, unless the groundwork's categories say otherwise.

**[B04] Four batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-ball-games` (14) | `soccer-ball`, `baseball`, `softball`, `basketball`, `volleyball`, `american-football`, `rugby-football`, `tennis`, `flying-disc`, `bowling`, `cricket-game`, `field-hockey`, `ice-hockey`, `lacrosse` |
| `liven-emoji-sport-gear` (17) | `ping-pong`, `badminton`, `boxing-glove`, `martial-arts-uniform`, `goal-net`, `flag-in-hole`, `ice-skate`, `fishing-pole`, `diving-mask`, `running-shirt`, `skis`, `sled`, `curling-stone`, `military-medal`, `trophy`, `sports-medal`, `place-medal` |
| `liven-emoji-games` (19) | `yo-yo`, `kite`, `water-pistol`, `pool-8-ball`, `crystal-ball`, `joystick`, `slot-machine`, `game-die`, `teddy-bear`, `pinata`, `mirror-ball`, `nesting-dolls`, `spade-suit`, `diamond-suit`, `club-suit`, `chess-pawn`, `joker`, `mahjong-red-dragon`, `flower-playing-cards` |
| `liven-emoji-celebrations` (20) | `jack-o-lantern`, `christmas-tree`, `fireworks`, `sparkler`, `firecracker`, `balloon`, `party-popper`, `confetti-ball`, `tanabata-tree`, `pine-decoration`, `japanese-dolls`, `carp-streamer`, `wind-chime`, `moon-viewing-ceremony`, `red-envelope`, `ribbon`, `wrapped-gift`, `reminder-ribbon`, `admission-tickets`, `ticket` |

The batches run one at a time within this brief.

**[B05] A ball is round where a ball is round, with its true markings, and its outline is its body.** A ball is drawn square-on, its box fitted to it, so a scene that drops it under `physics` gets a ball that touches the floor where it looks to. A ball that rolls is told to be rolling by its markings turning, so each has a gesture `spin` about its center. This is the one place the manners' habits yield: Neomod's rules give a round thing an angle or a light, and a ball's markings (the seams of a `baseball`, the panels of a `soccer-ball`) are what name it.

**[B06] A sport's emoji that shows bat and ball is drawn as its gear together, one member.** `cricket-game`, `field-hockey`, `ice-hockey`, `lacrosse`, `ping-pong` and `badminton` are each a stick or a racket with its ball. The stick is a part, `stick`, and the ball a part, `ball`, so a scene can swing one at the other.

**[B07] A thing of a celebration has its one moment as a gesture.** `party-popper` has `pop`, `balloon` a `bob` on its string, `sparkler` and `firecracker` a `spark`, `wrapped-gift` is a Container with its `lid` and `inside`, `pinata` breaks. `fireworks` the member is one burst, drawn at rest; a show of them is `Examples/fireworks.liven`'s to make.

**[B08] A festival thing and a game piece are drawn from a written description, shown before drawing.** The eight of [F04] each have a true form a name does not give. The batch writes what each looks like and what it is for, and the user sees those with the contract rows; no glyph of any emoji font is read.

**[B09] The medals are one drawing with a pose a place.** `place-medal` is drawn as first, with the poses `second` and `third` changing its color and its numeral, a drawn digit and not text. `sports-medal` and `military-medal` are their own members.

**[B10] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether the card suits and `heart` should agree.** `spade-suit`, `diamond-suit` and `club-suit` are drawn here and `heart` is m1's. A hand of cards wants the four as a set, in one weight and two colors. `liven-emoji-games` shows the four together and the user says whether `heart` gets a pose `suit` or stands as it is.
- **How many of the festival things the list pass keeps.** If few, `liven-emoji-celebrations` folds into `liven-emoji-games`.

---

## Non-goals {#non-goals}

- **A person playing a sport**, which is `briefs/liven-emoji-people-brief.md`.
- **A playable game.** A `slot-machine` has a lever that pulls; it has no reels that land.
- **A playing card with a rank**, which would be text in a member and belongs to `briefs/liven-emoji-values-brief.md` if it is wanted.

---

## Exit {#exit}

**Four arcs, the first `liven-emoji-ball-games`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes, with an example scene of three balls dropped on a floor at the end of the first.
