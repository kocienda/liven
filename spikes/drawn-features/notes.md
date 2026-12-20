# Drawn features

## The question

What controls does a facial feature need so that a traced real person reads as that person and can then be pushed
into a caricature? Round 1 is the nose alone. It is answered when the user, looking at the head's outline over a
photograph at the front and the profile and at the likeness sheet, says a traced nose reads as its owner's.

## The rules for a nose

Settled with the user on 2026-12-20. The principle: every edge of the nose is separated from the face by exactly one
thing, a tone or a line, never both.

1. The nose is the face's skin. It has no tone of its own.
2. Light goes first. The face's two tones fall on the nose as they fall on the face: one shaded flank and the
   underside.
3. A line appears only where light fails: where the nose and the cheek beside it are the same tone. Where the tone
   already changes across the edge, there is no line.
4. Lines live in valleys, never on peaks. The valleys are the crease round each wing and the base where the nose meets
   the lip. No line runs up the bridge or across the root.
5. A silhouette needs no help. Where the nose is seen against the background or the far cheek, its outline does the
   work.
6. One mark per edge, and marks never run side by side. Where two would sit within a line's width, the stronger stays:
   tone beats line, nostril beats underline.
7. The underside is one shaded plane. Its lower edge is the base line; there is no separate line under the nose.
8. Nostrils are the only darks: one deep tone, and they are holes, seen from the front and below.
9. A line is a tapered stroke. It starts from nothing, swells in the crease and ends in nothing. It never closes into
   an outline.
10. Likeness is in the shape, not the marks. The marks are the same for everyone; people differ by profile, tip and
    wings, and the caricature pushes those.

The most marks a view may hold: at the front, two wing creases, two nostrils and one flank-and-underside tone; at the
three-quarter, the near wing crease, one nostril and the underside tone; in profile, the outline, one wing crease and
one nostril.

Rule 3 is built with no logic per view: the crease is painted in the face's own shade tone, so it is lost wherever the
cheek or the flank beside it is already in shade.

## References

Photographs fetched with collage into the ignored `scratch/drawn-features/photos/`, looked at and measured there:
`nose-profile`, `nose-front`, `nose-quarter`, `nose-below`, `king-profile`, `king-front`, `nose-hooked`, `nose-button`.
Lincoln's and King's profile and front were traced from crops of these on a ruled grid. Nose against cheek was sampled
in five color photographs of `nose-front` and `nose-quarter`, patches placed by eye: the nose read lighter on the ridge
in two and darker in one, with no steady offset, so the nose takes no tone of its own.

## Round 1

In progress. `props/nose.toml` is one cage skin from a drawn profile of eight points and four front widths, held by the
head as a member of its own. Its border and its wings' backs are landed on the head's `skull` through `holder/<id>`,
its painted normals are melded into it, each nostril is a hole over a dark lining, and a tapered crease lies on the
face round each wing.

The border lands at depth 0. At 0.02 of the nose's length it stood off the face, and King's profile showed a slit of
background between his bridge and his face. A depth below 0 is refused.

The far edge at the three-quarter, where the nose stands in front of a cheek of the same tone, is the engine's
`edge_line`: the painter finds it in the picture at any view, and it reaches across the held use to the head's face.
Tried on the skin, it drew that edge well, and also a line all round the nose's border, since it is drawn where two
surfaces cross as well as where one ends in front of another, and the nose crosses the face along its whole border.
That is an outline, up the bridge and across the root, against rules 4 and 9, so the key is not on the skin. The nose
needs `edge_line` drawn at a step alone.

## Faked

- The wings stand a set height off the face, not at the depth traced from the profile photograph, where the real
  cheek falls further back than these heads' cheeks do.
- The menu widths of hooked, snub and button come from an earlier study's ratios, not from tracing.
- King's wing line was corrected by eye for the turn of his head in the photograph; `nose-broad` is King's trace.
- Drawn bare, a nose sits on a ball of its own, `seat`, in place of a face.
