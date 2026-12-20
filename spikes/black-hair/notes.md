# Black hair

## The question

How is Black hair said in a few flat shapes, so it reads as that hair at every heading?

It is answered when a close crop, an afro and a head of locs each read as what they are at the front, the profile and the back, with nothing on the head that only reads as noise at a small size. The spike `turning-views` ended its rounds 14 and 15 with King's crop said by texture, 96 raised bumps and a curled hairline, and it did not read. This spike starts from a copy of that spike's head and castings (`props/`, `castings/`) so the two do not collide.

The model the spike works from is three words:

- **The cut.** A close crop has no curl to show at this size. It is said by where the hair stops: a hard hairline, a plain lower edge and a fade, the skin showing through in steps of tone.
- **The mass.** An afro is one shape, a few large uneven lumps in its outline.
- **The strands.** Locs, braids and twists are cylinders with a stroke pattern; cornrows are parted rows.

## References

`reference/` is empty. The pictures were looked at in the checkout's ignored `scratch/black-hair/` and are not kept in the tree.

- West African barbershop signs, found with `just collage`. Taken as an idea only: the hair is a flat black shape, the hairline is razor straight with a square corner at the temple, and a fade is one or two lighter bands over the ear and the nape.
- Paintings by Jacob Lawrence, found the same way. Taken: hair as one flat dark shape with no texture, the likeness in its outline.
- Dove's "Code My Crown" guide, read in the copy appended to the SIGGRAPH course notes "More Than Killmonger Locs". Taken: the vocabulary of cut, mass and strands. No figure, text or data of it is in the tree.
- The Open Source Afro Hair Library was looked at and nothing was taken: its license bars redistribution.

## Round 1

`king.liven` casts `king-cut`, King of round 12 with four changes of his casting: a front hairline of four points, flat across the forehead with a corner at the temple; `hair_fade = 6`; lower swells on top, side and back; a flat tone, `hair_flat = 1`; and `hair_nape = 4.5`. Four folios show him beside the round 12 crop, one view each and large: `folio-01-king-front.liven`, `folio-02-king-quarter.liven`, `folio-03-king-profile.liven` and `folio-04-king-back.liven`. The sheets to look at are `out/r1/folio-<nn>-<name>-full.png`, each drawn with `liven still`, since `liven spike` draws a folio with no named still as a strip of eight small frames.

The back of the head took most of the round, and the fault was the head's and not the hair's. The skull and the neck are two solids that cross. The neck ran up inside the skull as a thin wide blade, and its two back corners came out through the skull's underside above the hem. With skin on both that was invisible; with black hair on one it showed as two patches of skin in the cap. A separate nape solid hung from the hem to cover it stuck out as flaps and spikes at other headings, and was removed.

What the head gained and lost (`props/head.toml`, 2,140 lines before and 2,129 after):

- Out: the tight hair's machinery, its six functions, the curled hairline, the 96 relief bumps and the `tight` branches of the marks; and the nape as a solid of its own, with its strands.
- In: `hair_fade`, one number that lifts the hair's lower edge over the ears, and `fade_steps`, the tones of two level bands of skin-and-hair drawn at the sideburn.
- In: `hair_flat`, which paints the hair in one tone.
- Changed for every person: the neck above the ear's foot is a round column that stays inside the skull, narrowing above the hem; the hair's region runs under the skull's hem at the back, so the cap has no cut edge there; and the nape is a flat patch laid on the neck's own surface, from under the hem down `hair_nape` to a level hairline, `nape_w` its width.

The six people of round 12 were drawn from behind and from the side on the changed head. All hold with their castings unchanged.

What the sheet shows:

- The front reads far better. The flat hairline with its corners is King's, where the old one dipped in the middle and ran down the temples.
- The profile and 45 degrees read as a cut: the edge runs from the temple corner back over the ear, and the fade shows as two steps before and behind the ear.
- The back is one flat black cap with no holes, and under it a short nape that narrows to a level hairline.

What does not work yet:

- In profile the cap's hem still stands out behind the neck as a small ledge where the skull turns under.
- The fade's tones are a gray-brown, a mix of the hair's and the skin's color; a warmer step may read more as skin under short hair.
- The "before" column is round 12's casting on the changed head, so its nape is the new patch too.
- An earlier try at `hair_fade = 14` drew broad stripes round the back of the head and was wrong; the cut is only right when it is modest.

Not drawn in round 1: the afro and the locs.

Questions for review:

1. Is King's hair right by the cut, or does the crop want any mark on it at all?
2. Is the fade wanted on King, who wore his hair close and even, or is it a word for other people and King takes the hairline alone?
3. Go on to the afro and the locs on the next round?

## Round 2

The review of round 1 asked for the fade to be mended into clean bands, which round 1 now holds, and for the afro and the locs.

Each is a hairpiece of its own, a member the head holds by `hairpiece`, so the head gained nothing: `props/hair-afro.toml` and `props/hair-locs.toml`, about 65 lines each. `castings/hair-words.liven` casts them as `afro-study` and `locs-study` on King's head of round 12 with his flat hairline, as a study head. Nobody has been cast to wear them. Four folios show them, two views each: `folio-05-afro-front.liven`, `folio-06-afro-back.liven`, `folio-07-locs-front.liven` and `folio-08-locs-back.liven`, drawn as `out/r2/folio-<nn>-<name>-full.png`.

- **The mass.** The afro is one ball of hair standing off the whole cranium. Above the hairline it comes forward over the forehead, and below it stops at the ears. It is painted in one flat tone, so every heading shows only its round outline. `big` sets how far it stands off the head. It was first drawn with six lumps of uneven size on its outline; they read as buns, and the user's word was that most afros are just round, so the lumps were removed.
- **The strands.** The locs are twenty-three cylinders that leave the crown, lie over the side of the head and hang to different lengths round the sides and the back, one short at each temple. Each wavers a little and is banded round in a second tone close to the hair's own, by the mesh's own `pattern`. `long` sets the longest and `thick` the width.

What the sheets show:

- The afro is round at the front and the back, and reads at once.
- The locs read as locs at all four headings, and the uneven lower edge does much of the work.

What does not work yet:

- In profile the afro is now round, its ball set back so its front stands only a little forward of the forehead (it first stood well forward, like a brim). A small corner is left where the ball meets the hairline, clearest at 45 degrees.
- The locs' bands are still rings; slanted strokes might say a loc's turns better.
- From the front the top of the head between the locs is bare cap.
- Both are on King's face, which is a study head and not a person.

Questions for review:

1. Is the small corner where the afro meets the hairline right, or should the front round into the forehead?
2. Should the locs' bands be slanted strokes rather than rings?
3. Who should wear each, so the next round casts a person and not a study head?

## Round 3

The user's review of round 2: Black hair should have texture, the light swirls tried before did not work, and something less contrasty might.

What was tried, on the afro, folio 9 (`out/r3/folio-09-afro-texture-full.png`):

- **A regular pattern, refused.** The mesh's own check pattern in a tone near the hair's read as a hairnet at every strength. The user called it unconvincing, rightly. Nothing on a lattice reads as hair.
- **The edge** (`props/hair-afro-edge.toml`). About 150 low bumps of uneven size are grown from the ball as locks at scattered addresses, so the outline is never a ruled curve. The fill stays flat.
- **The marks** (`props/hair-afro-nap.toml`). About 150 small crescents of uneven size and turn, a step lighter than the hair, are laid on the ball as toned art. On the shaded side they take the hair's own tone and vanish.
- **Both** (`props/hair-afro-both.toml`).

What the sheet shows:

- The edge alone reads as tightly curled hair at once, and it is the quietest of the three.
- The marks alone leave a ruled outline, so the hair still reads as a smooth cap with something drawn on it.
- The marks bunch in a few places and leave other lit places bare; their scatter wants evening out.

Questions for review:

1. Is the edge the answer, with the marks dropped or kept very sparse?
2. Should the bumps be smaller and more numerous, for a tighter curl?
3. King's close cut has almost no edge to break. Should his texture be the marks alone, or nothing?

## Round 4

The user's review of round 3: King's hair goes back to the close crop; the edge and the marks, and the bumps' size and number, are to be dials; and King had a real tight curl, so his crop wants texture too.

- **The afro's dials** (`props/hair-afro-curl.toml`, folio 11). `edge` is the share of up to 300 bumps that are grown, `curl` their size, and `nap` the share of up to 300 faint marks. All at 0 it is the plain round afro. `hair-afro-loose.toml`, `-mid.toml` and `-tight.toml` are thin files that hold it at one setting each, since a casting cannot reach a hairpiece's own params through the head. Loose, medium and tight read as three different heads of hair.
- **King's crop** (`king-crop` and `king-curl-a`, `-b`, `-c` in `castings/hair-words.liven`, folio 10). King wears the close crop of round 1 again. His curl uses the head's own tight texture marks, set by `hair_marks`, `hair_mark` and `hair_grain` in his casting; nothing was added to the head, which is still 2,129 lines.

What does not work:

- King's curl did not read at first: at all 768 marks and three tones the marks were specks, and the user saw no texture at all. The head's tight mark was then made a larger, fatter crescent (three values changed in `props/head.toml`, no line added, 2,129 lines before and after). It then showed, but too light and as a few scattered curls. The user's point settled it: this hair is evenly curled all over, so a sparse mark is the wrong idea. The tight texture now lays about 2,300 small marks evenly over the whole crop, at tones just above the hair's own, and no longer fades on the shaded side (the mark shape's `toned` was removed, one line fewer: 2,128 lines). The afro's `nap` marks are still the sparse kind and want the same change.
- The afro is still on the study head, which has King's face. Nobody is cast to wear it.

Questions for review:

1. For King, which of the three tones is right? Settled by the user on 2026-12-19: strong, `hair_mark = "#36302c"` with all 96 mark rows and `hair_grain = 1`. It is the casting `king-curl` in `castings/hair-words.liven`.
2. Which afro setting is the default?

## Faked

Nothing. The fade is art laid on the skull and the hairline is the casting's own points.
