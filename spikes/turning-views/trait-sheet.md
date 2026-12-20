# A person's trait sheet

A trait sheet is written before a person is cast. It says, in words, the three or four things that make the
person read as themselves, in the order they matter, and where in a casting each one is said. It is short on
purpose: a caricature pushes three or four traits, and a casting that pushes everything reads as nobody
(round 16, folio 38).

## The form

One row a trait, three or four rows, ranked: the first is the one that must survive at 96 px.

| Rank | Trait, in words | Kind | Said by |
|---|---|---|---|
| 1 | what is seen, in a phrase | silhouette, feature, expression or prop | a number, a menu word, or a part of the person's own |

**Kind** is one of four:

- **silhouette**: it changes the black outline at some view. Judged on the likeness sheet's silhouette row.
- **feature**: it is inside the outline: an eye, a brow, a nose's shape seen from the front, a mole.
- **expression**: the face and bearing the person rests in: lids, brows, mouth, gaze, how the head is carried.
- **prop**: a thing worn or carried: glasses, a hat, a collar, a tie.

**Said by** is one of three, and names it exactly:

- **a number** the head already has, with the value: `nose_out = 0.09`.
- **a menu word** the head already has: `beard = "curtain"`.
- **a part of the person's own**, drawn for this person alone and named: a hairpiece, a hat.

## The rule

**A trait that maps to none of the three stops the work.** It is not answered by a new mechanism in the head.
The sheet is shown to the user with the trait marked *unmapped* and what it would take: a new word on a menu,
a part drawn for this person, or a number the head lacks. The casting waits for the answer (the head's five
rules, `CLAUDE.md`).

A trait sheet also says what was left out on purpose, so a later round does not add it back.

## How it is used

1. Write the sheet from photographs looked at, not from memory. Three or four traits; rank them.
2. Cast honestly: trace the front and the profile (`lincoln-trace.liven`) and set the numbers the tracing
   shows are wrong.
3. Push only the sheet's traits. A push of the whole casting (`lincoln-push.liven`) is a quick look at where
   the person lies from the default head, not the caricature.
4. Judge on the likeness sheet (`folio-39-likeness-lincoln.liven`): the ring, the silhouettes, 96 px. Each
   trait is checked in the row its kind names.

## Lincoln, as the example

| Rank | Trait, in words | Kind | Said by |
|---|---|---|---|
| 1 | A beard round the jaw and chin with no mustache; the upper lip bare | silhouette | menu word: `beard = "curtain"`, with the number `beard_cover = 0.55` |
| 2 | A long, gaunt face: hollow cheeks under high cheekbones, a long chin | silhouette | numbers: `head = 47`, `head_w = 33`, `full = -0.7`, `cheek_y = 0.38`, `chin_l = 2.5` |
| 3 | Deep-set eyes under a heavy brow, and a long nose that falls steeply to a blunt tip | feature | menu word `brow_shape = "heavy"`; numbers `eye_deep = 1`, `ridge = 1`, `nose_out = 0.09`, `nose_bulb = 0.04`, `nose_arch = 0.2`, `mouth_y = 0.15` |
| 4 | A tired, grave rest: heavy lids, brows drawn up at the middle, a mouth that turns down; the head carried forward | expression | numbers: `eyes_state = "sleepy"` at 0.55, `brows_state = "sad"` at 0.45, `mouth_state = "frown"` at 0.3, `look_y = -0.25`. **The bearing is unmapped**: see below |

Left out on purpose: the mole (gone at 96 px, kept as a detail by `mole = 1`), the large ears (true, but pushed
they take the front silhouette over from the beard), the stovepipe hat (a prop that says the costume more than
the man; it would be a part of his own if a movie wants it), the unruly hair (his hairpiece exists; it is not
what says him).

**Two things on this sheet stop at the rule:**

- *The nose's length.* Every casting states `nose_l` and the head reads it nowhere. Trait 3 is carried by the
  nose's reach, its tip's rounding and the mouth's height instead, and it still ends a fifth above his in the tracing
  (folio 37). This is a number the head declares and drops, not a new mechanism; wiring it moves every
  person's nose, so it waits for the user.
- *The bearing.* The head has no turn of the head on the neck: `tilt` and `turn` are declared and read by
  nothing. Trait 4's carried-forward head is shown by turning the whole bust (folio 36, Faked). It waits for
  the user.
