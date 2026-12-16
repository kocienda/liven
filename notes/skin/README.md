# The skin's rule sheets

One file a part of the skin, written before anything of that part is drawn. A rule sheet is the study of its part (`docs/quests.md`, The study); the order of work, the charter and the playbook are in `docs/creatures.md`. The part's card, `<part>-card.md`, is written from it and governs how the part is built and what passes; a sheet's section 10 gives the card its views and numbers and is not itself the bar. The record before 2026-12-15 is the frozen `notes/skin-run.md` and `notes/liven-method.md`.

A rule sheet is to a part of the skin what the method notes' entries are to a bone or a muscle: what the part is, what it stands on, every form it has, the measures that set it, what it does on each creature, and how a person's measures are read off a photograph. It is written from facts that are looked up, in our own words and round numbers, with each source and its license named. It is detailed on purpose: a face is made of its details, and a rule that is not written here will not be built.

The sheets: `eye.md`, `brow.md`, `nose.md`, `cheek.md`, `mouth.md`, `chin.md`, `jaw.md`, `ear.md`, `vault.md`, `neck.md`. The eye's is written first and is the pattern; what the user changes in it is changed here in the same turn.

## The template

Every rule sheet has these sections, in this order, under these headings. A section with nothing to say says so in a sentence; none is left out.

### 1. What it is, and where it ends

The part in two or three sentences. Then its borders: each a named line, what it is placed from on the skull, and the neighbor it is shared with. A border already built by a neighbor is taken as it stands, and the sheet says which step built it.

### 2. Anchors

A table of everything the part reads from the skull and the muscles we have: the landmark, edge or surface, its name in `reels/props/skull.toml` (the `let`, `fn` or mesh `id`), and what the part takes from it. A part reads this head's real bone and muscle; it writes no number for a person. An anchor the skull does not have yet is named as one to add, with the bone or muscle it belongs to.

### 3. Forms

Each form the part has, one entry each: a pad, a hollow, an edge, a fold, a plane, an opening. For each:

- what it is and what lies under it (bone, muscle, fat, cartilage, nothing);
- where it stands, from the anchors;
- its size and its depth over what is under it, looked up, with the source;
- how it meets the forms beside it: sharply, softly, or along one of the lines of section 4.

### 4. Creases and lines

Each crease, groove, fold and line that is there at rest, one entry each: where it runs, from which anchor to which; what ties it down or makes it; how deep and how sharp it is; and whether it is there on everyone or only by a measure. A line that appears only under a pull is named here and marked for M3; one that only age adds is marked for C2.

### 5. Measures

A table: the measure's name as the param will be written, what it changes, its range, the plain person's value, and which forms and lines it moves. Measures already named in the method notes or already taken from photographs are carried in under their names, not renamed. A person is set by continuous measures, never by a type: a named type (hooded, Roman, full) is a place in the range, given as an example.

### 6. Across the creatures

A table with a row for the person and for each of the horse, the cow, the mouse, the dog and the cat: what the part is on that creature, which measures carry it there and at what values, and any form the creature has that a person does not (named, and added to section 3 as that creature's). Where a creature has no such part, the row says so.

### 7. Reading a person from photographs

For each measure of section 5: the view it is read in (front or profile), the two or three points it is ruled between, the ratio it is written as, and what in the photograph spoils the reading (a turned head, a smile, a lens too near). Then the rows the build will rule on Jobs, and what it must be within.

### 8. Motion

Which muscles under the part move which of its forms and lines, in which direction, and what must stay whole when they do. This section is built in M1 to M3, not in the part's own build; it is written now so the build leaves room for it.

### 9. Means

Two things learned on the eye's trial, which hold for every part. A part that moves is written in the pose where its skin is most gathered, so that motion only stretches skin: a region carried toward skin that stays put crushes it. And a part's patch stands on the side of its host at an address of real width, never at a host's pole, where nothing can be addressed.

How each form and line is made in the engine: which are surface, which are relief, which are a shell or a lock, which are real meshes under the skin, and how the part's borders are left so that its neighbors join it. Anything the engine cannot do is named as a gap, for a brief.

### 10. The build's sheets and bar

What is particular to this part beyond the build step's shape in `notes/skin-run.md`: the views that matter most for it, the measures the variants sheet must show, the test from the front that says it reads, and the numbers it must meet.

### 11. Sources

Each source used, with what was taken from it and its license. Facts only, in our own words.

### 12. Open questions

At most four, each answerable by the user in a word or a sentence.
