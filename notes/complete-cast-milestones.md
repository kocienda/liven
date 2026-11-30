# The Complete Cast Milestones (CCM)

**CCM 0.5, 2026-11-29.** One list for everything the built-in cast might reasonably hold, in versioned milestones.

The list itself is in `notes/ccm/`. This document says what the list is, how it was built, how big the work is, and what has to be decided before any of it is drawn.

## The short of it

- Milestones m1 to m4 name **1,540 cast members**: 160 in m1, and 1,380 new ones in m2 to m4. m5, map outlines, adds a list of 579 that are generated from data, not drawn.
- The three outside systems hold 13,587 names between them. Only 1,325 of those are a new member. The rest are a duplicate of a member already defined (852), a variant of one (8,157), two members put together (1,251), or excluded (2,002).
- Every outside name has a row that says which cast member it lands on and which milestone defines that member. That is the cross-reference.
- At the pace of the m1 arcs, about ten members an arc in all three styles, the 1,380 new members are roughly 138 arcs. The variants are a second body of work on top, and most of it depends on engine work that does not exist yet (see "What the engine and the app need").
- The canonicalizing is a first pass. About 500 synonyms were written by hand; the rest matched by rule or by exact name. It has known errors, listed under "What is still wrong".

## Milestones

| Milestone | Source | Names in the source | Members it defines |
|---|---|---|---|
| m1 | The cast once every arc laid out in the session `liven/rotund-plaid` has landed | 160 | 160 |
| m2 | Unicode emoji, version 18.0 | 1,923 (3,963 with skin tones) | 848 |
| m3 | Lucide icon names, as of 2026-11-27 | 2,140 | 312 |
| m4 | SF Symbols names, the set shipped with macOS 27 | 9,524 | 220 |
| | m1 to m4 | | **1,540** |
| m5 | Map outlines, from Natural Earth | 579 | 579, generated |

**A member is defined once, in the earliest milestone that names it.** A later milestone that names the same thing gets a cross-reference, never a second member. So m4 is small because m1 to m3 already hold most of what SF Symbols names, and it would be much larger if it had come first.

### m1: the cast as planned (160)

`notes/ccm/m1.tsv` lists every name with its category. m1 is complete: all 160 have landed, the same 160 in `tooled`, `default` and `neomod`.

**Landed is worked out, never written.** A member has landed when it has a file in all three styles' `props/`, and no list says so by hand. `Tests/LivenKitTests/CastRegistryTests.swift` reads `registry.tsv` and the three `props/` folders, holds that every cast file is a registry row, and reports the count landed in each milestone.

**A member may land ahead of its milestone, and keeps its milestone.** `bed` (m2), `sofa` (m3), `lamp` (m3) and `fireplace` (m4) have landed with the cast of 164; each counts as landed in its own milestone. The emoji "couch and lamp" is a composition of `sofa` and `lamp`, not a member.

139 of the 160 are also named by at least one of the three outside systems.

### m2: Unicode emoji (848 new members)

Source: `emoji-test.txt` for Emoji 18.0, the fully-qualified entries. Skin-tone sequences are left out, since a member takes its skin through the `skin` param. That leaves 1,923 names.

| What an emoji name became | Count |
|---|---|
| A new member | 832 |
| A duplicate of a member already defined | 122 |
| A variant of a member | 917 |
| Two members put together | 51 |
| Excluded | 1 |

The 848 members are the 832 plus 16 that no single emoji names but several are variants of (`banknote`, `fist`, `keycap`, `square` and so on). `bed` has landed ahead of its milestone, so 847 are left to draw. The names are the naming pass's of 0.5, in `notes/ccm/renames-0.5.md`.

New members by emoji group:

| Group | New members |
|---|---|
| Objects | 181 |
| Travel & Places | 129 |
| Food & Drink | 126 |
| People & Body | 110 |
| Animals & Nature | 108 |
| Symbols | 82 |
| Activities | 76 |
| Smileys & Emotion | 19 |
| Flags | 1 |

The large reductions, each a call of mine:

- **Faces (110 names) are expressions of the one `face`.** Only a face that is another creature (ghost, alien, clown, ogre) is its own member.
- **Country and region flags (262 names) are variants of `flag`**, by a `country` value. They are their own track; see "Decided".
- **A man, a woman and a person in one role are one member.** `firefighter` is one member that takes who it is and its skin, as the people of m1 do.
- **Gestures and postures (walking, shrugging, bowing) are poses of `adult`**, 57 names.
- **Families, couples and kisses (38 names) are variants of three members** built from the people, as `crowd` is.
- **Clock times, moon phases, heart colors, colored squares and circles, keycaps, arrows by direction and the lettered buttons** are each one member with a value.

### m3: Lucide (312 new members)

Source: the icon names in the `lucide-icons/lucide` repository on 2026-11-27, 2,140 names (the package was at 1.82.0).

| What a Lucide name became | Count |
|---|---|
| A new member | 299 |
| A duplicate of a member already defined | 370 |
| A variant of a member | 669 |
| Two members put together | 447 |
| Excluded, as interface vocabulary | 355 |

The 312 members are the 299 plus 13 implied by their variants (`chevron`, `currency`, `clef`).

Lucide is mostly families. `file-heart`, `file-lock` and 55 more are `document` with something on it; `folder-*` is 35 names; `square-*` and `circle-*` are 220 names that are another icon in a frame. Those became compositions and variants. What is new is mostly what emoji lack: charts, git, shapes, ports and cables, household and workshop things. Its layout, alignment and text-formatting marks are cut; see "The interface vocabulary is cut".

### m4: SF Symbols (220 new members)

Source: the names in `CoreGlyphs.bundle` on this Mac, 9,524 names, with Apple's own categories and its list of restricted symbols.

| What an SF Symbols name became | Count |
|---|---|
| A new member | 194 |
| A duplicate of a member already defined | 360 |
| A variant of a member | 6,571 |
| Two members put together | 753 |
| Excluded | 1,646 |

The 220 members are the 194 plus 26 implied by their variants. Of the excluded, 427 are Apple's restricted names and brand marks and 1,219 are interface vocabulary.

SF Symbols is a small set of ideas multiplied by a grammar: `.fill`, `.circle`, `.square`, `.slash`, `.badge.plus`, and about 1,400 names that are a symbol redrawn for another script. Nearly all of it reduces:

- 1,109 names are a digit or a letter in a circle or square: one member, `character-badge`.
- 414 names are `figure.*`, a person doing one of 86 activities. They are poses of `adult` here, which is a large call; see "Decisions for you".
- 608 names are a symbol with a badge, which is a composition.
- About 200 names are a car's dashboard lights and views, held under `car` and one `dashboard-light`.

**Restricted, 427 names.** Apple marks 663 symbols as usable only to refer to its own products and features (iPhone, HomePod, AirPods, FaceTime, iCloud, Messages and so on). Where such a name is a generic thing the cast already has, it cross-references that member: `iphone` lands on `phone`, `macbook` on `laptop`, `icloud` on `cloud`. Where it is only the product, or a brand's mark (`apple.logo`, the PlayStation and Xbox logos), it is excluded and nothing is drawn for it.

## How a member is named

One rule governs every member's name, in this order.

1. The plain noun for the thing, singular, American spelling, lowercase and hyphenated.
2. One word where one will do and two at most. A third word needs its reason written beside it.
3. No joining word and no possessive. A thing with a thing is a composition or a variant, never a name.
4. The thing, not the emoji's meaning: `theater-masks`, not `performing-arts`.
5. A qualifier only to part two members that would share a word: `polar-bear` beside `bear`.
6. Two names merge when one drawing with one param draws both, and the lesser becomes a variant of the greater.
7. No name starts with `my-`, which is kept for the tests' made-up props.

A rename changes a member's name in `registry.tsv` and the `cast member` column of the `xref` files, and leaves the `source name` alone, so the outside system's word still finds its member. `Tests/LivenKitTests/CastRegistryTests.swift` holds the part of the rule a machine can check: every name is lowercase letters, digits and hyphens; no name appears twice; none starts with `my-`; and, for a milestone that has had its naming pass, no name has more than three words or holds `-with-`, `-and-`, `-of-`, `-in-`, `-on-` or a possessive. m1's names are settled. Each later milestone gets its pass when its turn comes.

## The list files

All in `notes/ccm/`, tab-separated.

| File | What it holds |
|---|---|
| `registry.tsv` | One row a cast member of m1 to m4, 1,540 rows: its name, the milestone that defines it, a category, the emoji, Lucide and SF Symbols names that are this member, and how many variants and compositions land on it |
| `m1.tsv` | The 160 of m1, each with its category |
| `xref-m2-emoji.tsv` | One row an emoji name: what it became, the cast member, the milestone that defines that member, and the variant's detail |
| `xref-m3-lucide.tsv` | The same for every Lucide name |
| `xref-m4-sf-symbols.tsv` | The same for every SF Symbols name |
| `renames-0.5.md` | The naming pass of 0.5: every rename, merge and cut it made in m2, old name beside new, by topic |
| `m5-maps.tsv` | The list of map outlines, 579 rows: the member's name, its group, the place's name, what it is part of, and its flag's cross-reference |
| `rules-m2-emoji.tsv`, `rules-m3-lucide.tsv`, `rules-m4-sf-symbols.tsv` | The hand-written judgments: each synonym, each variant, each exclusion |

**To find where a thing is defined**, look its outside name up in the `xref` file for its system. To see everything that names one member, read its row in `registry.tsv`. For example, `bulb` is defined in m1, and is the emoji "light bulb", Lucide's `lightbulb` and SF Symbols' `lightbulb`.

Each `xref` row has one of five dispositions:

| Disposition | Meaning |
|---|---|
| `member` | This name defines a new cast member, in this milestone |
| `same` | A duplicate: the member is already defined, in the milestone named |
| `variant` | The member named, differing by a pose, a param, a gesture or a count |
| `composition` | Two members together, the second on or in the first: a badge, or a slot filled |
| `excluded` | Nothing is drawn, and the row says why |

## Versioning

- **The version is `CCM <major>.<minor>`.** This is 0.5. It becomes 1.0 when the registry has been reviewed and the open decisions below are settled.
- **A member's milestone never changes.** Once a name is defined in m2 it stays an m2 member, whatever is added later.
- **A new source is a new milestone**, m5 and on, resolved against everything before it. It can add members and cross-references; it cannot move one.
- **A correction is a minor version.** Merging two members that turn out to be one, splitting one, renaming one, or changing a disposition is recorded in the changelog at the foot of this document, with the names.
- **A new idea with no outside source** goes into the next open milestone as a member with no cross-reference, and is listed in the changelog.

## How the list was built

1. **Reduce each name to its base.** Each system's own grammar was stripped by rule: an emoji's gender, hair and direction; a Lucide name's frame and trailing modifiers; an SF Symbols name's fill, frame, slash, badge and script.
2. **Apply the hand-written rules.** The `rules-*.tsv` files rename a base to the cast's own word (`magnifyingglass` to `magnifier`), make it a variant, or exclude it.
3. **Match against the registry so far**, m1 first, then each milestone in order, ignoring hyphens, dots and spaces. A match is a `same`. No match defines a member.

**Names only.** Nothing was taken from any system but its list of names and categories. No glyph, outline or image was read, and none should be when the members are drawn: each is designed for Liven in the three manners from the feature that names it, as `briefs/liven-rigged-cast-brief.md` [B18] says.

The reduction was done with scratch `awk` outside the repo, and the scripts were not kept, since the repo's tooling is Swift. The rules files are kept. To regenerate the list for a new milestone, the reduction should be written once as a Swift tool; see "Decisions for you".

## Scope

**Members.** 1,380 new members in three styles is 4,140 cast member files, each with a full, a small and a mark form. The cast today is 492 files, 164 members in three styles.

| Milestone | New members | Arcs at 10 a batch |
|---|---|---|
| m1, what is left | 0 | none: m1 is complete |
| m2 | 848 | about 85 |
| m3 | 312 | about 31 |
| m4 | 220 | about 22 |
| m5 | 579 | none: generated by a tool, in one arc that writes the tool |

The m1 batches run 3 to 12 subjects an arc, one at a time, each with review rounds. Nothing in this list makes a member cheaper to draw than those were.

**Variants.** 8,157 outside names are variants. Most are not drawings:

- Several thousand are a fill, a frame (in a circle, in a square), a slash or a script. One rule for each covers every member.
- About 1,100 are a character in a badge, which is one member with text.
- The rest are real: 110 expressions of `face`, 262 flags, 86 activities and 57 postures of a person, the moon's phases, a clock's times, a battery's levels. Each is a pose or a value someone has to draw, in three styles.

**Compositions.** 1,251 names. If a badge and a slot are each one convention, these cost nothing to draw. Without that, each is a member.

**The real size is set by two things**: whether expressions, activities and flags are variants or members, and whether a frame and a badge are engine features.

## What the engine and the app need

None of this is in the current engine, and each item changes the count above.

- **A small form cannot take a pose.** A sprite drawn in its small or mark form rests. Emoji are used small, so 110 expressions as poses of `face` would all show the resting face at emoji sizes. Either a form takes poses, or each expression is a member.
- **A frame and a badge.** "In a circle", "in a square", "slashed" and "with a plus at its corner" account for more than 4,000 names. Each wants to be one thing a sprite says, not a drawing a member.
- **A value that picks a drawing.** A flag's country, a clock's time, a moon's phase and a battery's level are a param that chooses among drawn states. Today that is a pose a sprite goes to, which is the right shape for a few states and the wrong one for 262.
- **Text in a member.** `keycap`, `character-badge` and the lettered buttons take a character. `button` already carries a word; the rule for how a member sets text in each manner is not written.
- **The Cast panel at 1,600 members, and 1,900 with the maps.** It has five categories and a search box. This list needs about twenty categories, and probably a second level.
- **The assistant's cast list.** A prompt carries one line a built-in member, 164 lines now. At 1,540 it cannot; the list has to be sent by category or searched by a tool.
- **Size and tests.** The cast is 2.9 MB of text in 492 files. At this scale it is about 29 MB in 4,700 files, before the maps, read at launch and held to a contract a member in `CastRigTests`.

## Decided

Settled by the user on 2026-11-27.

1. **Faces are expressions of the one `face`.** The 110 stay variants in the registry. If a small form still cannot take a pose when m2's faces are drawn, they become members then, and that is recorded as a correction.
2. **Flags are their own track, on the one `flag` member.** A manner may treat the flag's shape in its own way, the cloth, its fly and its pole, so the three styles differ. The colors and the design of the field are the flag's own and do not change.
3. **The interface vocabulary is cut.** See the next section.

## The interface vocabulary is cut

179 members of m3 and m4 were layout, alignment, text-formatting and editing marks, with a few leftovers of the reduction among them: `align`, `panel`, `layout`, `text-format`, `rectangle`, `columns`, `heading`, `italic`, `margin` and the like. They are icons for a toolbar, not things for a scene, and they are out of the registry.

The 1,574 outside names that landed on them (355 of Lucide's, 1,219 of SF Symbols') are now `excluded` in the `xref` files, each row saying it was cut in 0.2 and which member it had been. So the cut can be read back, and undone a name at a time.

Kept, though close to the line: `chevron`, `undo`, `redo`, `crop`, `merge`, `diff`, the charts, the git marks and the shapes.

## Decisions for you

1. **Activities.** The 86 `figure.*` activities and the emoji's sports and roles are people doing things. I split them: emoji roles and sports are members (`firefighter`, `surfing`), SF Symbols' figures are poses of `adult`. One rule should cover both.
2. **Apple's restricted names.** I excluded the product-only ones and mapped the generic ones. I am not a lawyer; using the names as a checklist of ideas is the intent, and it is worth a second opinion before m4 is drawn.
3. **A Swift tool for the reduction**, so the list can be regenerated when a source updates.
4. **The proposal for m5's next sets**, at the end of its section below.

## m5: map outlines

The outline of a place as a cast member: the world, continents, countries, and the first-level parts of a few countries.

### What the list looks like

`notes/ccm/m5-maps.tsv` lists 579: the first 333 below, and the 246 of waves 2 and 3 in the proposal further down, which the user accepted on 2026-11-27.

| Group | Members | Named |
|---|---|---|
| The world | 1 | `map-world` |
| Continents | 7 | `map-africa`, `map-north-america` |
| Countries and territories | 249 | `map-france`, `map-japan` |
| US states, with the District of Columbia | 51 | `map-us-california` |
| Canadian provinces and territories | 13 | `map-ca-ontario` |
| Australian states and territories | 8 | `map-au-queensland` |
| The United Kingdom's nations | 4 | `map-uk-scotland` |

- The countries and territories are the regions Unicode gives a flag, less the twelve that are not a place of their own on a map (the European Union, the United Nations, a few islands). So every country's row cross-references its flag in m2.
- Every name begins `map-`, since `map-georgia` and `map-us-georgia` are different places, and `map-turkey` must not meet the bird.
- The place names past the first 333 are Natural Earth's own and want one pass for English: it has "Bretagne", "Lombardia" and "Canary Is." where the cast would say Brittany, Lombardy and Canary Islands.

### Where the data comes from

| Source | License | Holds | Use |
|---|---|---|---|
| Natural Earth | Public domain | Countries, and first-level parts, at three levels of detail (1:110m, 1:50m, 1:10m), as shapefiles and GeoJSON | **The one to use.** One source, no attribution owed, already simplified |
| US Census cartographic boundary files | Public domain | US states and counties | If the states want more detail than Natural Earth's |
| Statistics Canada boundary files | Open Government Licence, Canada (attribution) | Provinces and smaller | Same, for Canada |
| Australian Bureau of Statistics, ASGS | CC BY 4.0 (attribution) | States and smaller | Same, for Australia |
| geoBoundaries | CC BY 4.0, most of it | Every country's parts, several levels | Countries Natural Earth's medium file lacks |
| OpenStreetMap | ODbL, share-alike | Everything | Avoid: its terms would reach the cast files |
| GADM | Non-commercial only | Everything | Avoid |

Natural Earth's medium (1:50m) first-level file covers exactly nine countries, the United States, Canada and Australia among them, with 73 parts for those three. Its detailed (1:10m) file covers every country.

### Whether Liven can draw them

Yes, today, with no engine change. A `path` takes SVG path data of straight lines, and one `d` may hold several outlines, so a country with islands is one shape.

I checked it by drawing six real outlines from Natural Earth with this checkout's `liven`: Australia, Canada and Japan from the countries file, and California, Ontario and Queensland from the first-level file. All six passed `liven check` and drew correctly, Canada with its 794 points and all its islands as one shape.

What that check showed:

- **The coarse (1:110m) countries are too coarse for a small country.** Japan came out as 65 points and looks cut from card. The medium file is the one to draw from.
- **Each outline needs its own projection.** I used a plain one, scaled by the place's middle latitude, and it is good enough for most. The far north, Alaska with Hawaii, and places that cross the date line (Russia, Fiji) each need care.

### Why m5 is not like the others

- **It is generated, not drawn.** A map member is one `path` from data. A Swift tool reads the GeoJSON, projects and fits each outline to the 240 px box, and writes the cast member files. The data is converted once and the files are committed, so nothing is fetched to build.
- **The three manners differ by paint, not by shape.** Tooled gives the outline its cut line and light edge, Default a flat piece, Neomod its enamel and hard shadow. The outline is the same in all three.
- **The small and mark forms are the same outline simplified further**, which the tool can also do.

### Decided for m5

Settled by the user on 2026-11-27.

1. **Borders are the United States' view first, with a view for each geography that draws them differently.** Only the `us` view is in scope; the others are named as possible and none is built. Natural Earth supplies them directly: its detailed countries come in 34 national views, `usa` among them, and every first-level part is tagged with how each view classes it. So the map takes a `view`, `us` by default, and another view is the same tool run on another file.
2. **Far-off parts are a param of their own.** Asked whether `inset` should be the default, the user answered that this should be its own prop, which I read as: its own param on `map`, set by the sprite, not folded into the place. The map takes `parts`: `inset` (moved beside the mainland, as a US map usually shows Alaska and Hawaii), `in-place` (where they truly are) or `mainland` (left out). `inset` is my default. Which parts of a place are far-off is not in the data and is a short table written by hand: Alaska and Hawaii, France's five overseas departments, Spain's Canaries, Portugal's Azores and Madeira, and a dozen more.
3. **One `map` member with a `place` value, over one annotated data file.** Three cast member files, one a manner, and the outlines in data.

### The data file, and parceling it out

One large file holds every outline, one row a place. Natural Earth's own annotations carry over, so a row can say everything needed to pick it or group it:

| Field | Example | What it allows |
|---|---|---|
| `id` | `us-ca` | The `place` value, from the ISO 3166 code |
| `name` | California | Labels |
| `level` | world, continent, country, part | Picking a tier |
| `part of` | `us` | Every part of one country |
| `continent`, `region` | North America, Northern America | Every country of a continent or a UN region |
| `kind` | State, Province, Territory | States without territories |
| `view` | `us` | Borders as one geography draws them |
| `far` | true for Alaska | The `parts` option |
| `d`, `box` | the outline | The drawing, at each level of detail |

So a scene, or the tool, takes just the rows it needs: one state, the 51 of the United States laid out as a map, or the countries of Europe.

**A path's outline can already come from data.** I checked it: a scene with three `[[data.place]]` rows, each holding a country's `d`, and one `path` with `each = "place"` and `d = "$d"`, passes `liven check` and draws all three. What is missing is choosing one row by its `id` in a cast member, which is the "value that picks a drawing" already listed under what the engine needs. Until then the tool can write a scene's rows beside it as its data file.

### Proposal: which first-level parts come next

I chose by three things: how often the place and its parts are named in everyday speech, how many people it covers, and how clean Natural Earth's data is for it. The counts are the conventional ones; Natural Earth's detailed file has a stray unnamed row in several of these countries, which the tool drops.

| Wave | Country | Parts | Note |
|---|---|---|---|
| 2 | Mexico | 32 | 31 states and Mexico City |
| 2 | Brazil | 27 | Already in the medium file |
| 2 | India | 36 | 28 states and 8 union territories; Natural Earth has all 36, with two of them typed wrongly |
| 2 | Germany | 16 | |
| 2 | Japan | 47 | |
| 2 | China | 31 | Provinces, autonomous regions and municipalities; in the medium file |
| 3 | France | 18 | Regions, 13 mainland and 5 overseas, built from 101 departments |
| 3 | Italy | 20 | Regions, built from 110 provinces |
| 3 | Spain | 19 | 17 communities and 2 cities, built from 52 provinces |
| 3 | United Kingdom | 4 | The nations already listed, built from 232 districts |
| 4 | South Korea | 17 | |
| 4 | Nigeria | 37 | |
| 4 | South Africa | 9 | In the medium file |
| 4 | Argentina | 24 | |
| 4 | Netherlands | 12 | Plus 2 special municipalities, far-off |
| 4 | Switzerland | 26 | |
| 4 | Indonesia | 38 | Natural Earth has 33; five provinces are newer than its data |
| 4 | New Zealand | 16 | Regions |
| Held | Russia | 85 | Many small parts, and the regions annexed from Ukraine make the view question sharp |

- **Wave 2 is 189 parts** and needs nothing the first list does not. Accepted; its rows are in `m5-maps.tsv`.
- **Wave 3 is 57 new parts** and needs the tool to merge small units into the regions people name. That merge is the one real addition. Accepted; its rows are in `m5-maps.tsv`.
- **Wave 4 is 179 parts.**
- **Groups come free.** With `continent` and `region` on every row, "Western Europe" or "Southeast Asia" is a selection of rows, not a new outline.

### Still open for m5

- What `parts` rests at when a sprite does not say. I have it at `inset`.
- Whether wave 4 is wanted.
- Nothing of m5 is built: no tool, no data file, no member. This is the list and the design only.

## What is still wrong

- **Exact-name matches can be false.** SF Symbols' `pin` is a pushpin, and matched m1's `pin`, a map pin. There will be others of that kind.
- **Near-duplicates were not all merged.** Where two systems use different words and no rule was written, there are two members: Lucide's `box` beside `crate`, Lucide's `info` beside the emoji's "information" button. The m3 and m4 member lists need one read-through for these.
- **Some members are implied**, named by no single source but hosting variants. Some are real (`chevron`, `currency`); some are artifacts of the reduction and should go. The cut of 0.2 took some of them.
- **Some member names are the source's, not ours.** `chart-no-axes-combined`, `chart-line-text-clipboard` and the like are in the registry as members and need either a name of ours or cutting.
- **Variant details are mechanical.** A detail such as "down; left" or "2; filled" is the stripped part of the name, not a described pose.
- **Categories are the source's own** past m1: an emoji subgroup or Apple's category list. Lucide's rows have none. The cast's own categories for the 1,380 members past m1 are not designed.
- **The m1 and m2 names are settled; m3's and m4's are not.** m2 has had its naming pass (see "How a member is named"). A name in m3 or m4 is still the source's word made lowercase and hyphenated, changed only where it met an earlier name.

## Changelog

- **0.1, 2026-11-27.** First cut. m1 to m4 defined: 160, 897, 424 and 297 members.
- **0.2, 2026-11-27.** Three decisions recorded: faces stay expressions of `face`; flags are their own track with each manner's own flag shape and the flag's true colors; the interface vocabulary is cut. The cut removed 179 members, 103 from m3 and 76 from m4, leaving 321 and 221, and made the 1,574 outside names on them `excluded`. m5, map outlines, added with a first list of 333 in `m5-maps.tsv`.
- **0.3, 2026-11-27.** m5 decided: borders in the United States' view first with a `view` for other geographies, a `parts` option for far-off parts, and one `map` member over one annotated data file. Proposal added for the next first-level parts in three waves. No rows changed.
- **0.4, 2026-11-27.** Waves 2 and 3 accepted: 246 rows added to `m5-maps.tsv`, 189 for Mexico, Brazil, India, Germany, Japan and China and 57 for France, Italy and Spain, making 579. Border views past `us` are named as possible only. Far-off parts are a param of their own on `map`.
- **0.5, 2026-11-29.** The list made true and m2 named. Landed is worked out from the three styles' `props/` and no longer written: `m1.tsv` loses its status column, m1 is complete at 160 of 160, and `bed`, `sofa`, `lamp` and `fireplace` have landed ahead of their milestones and keep them. The registry's `couch` is `sofa`, the cast's name, and "couch and lamp" is a composition of `sofa` and `lamp`. The naming rule is written, and m2's pass under it is in `notes/ccm/renames-0.5.md`: 225 renames, 38 merges into a variant, 9 merges into a composition and the cut of `map-of-japan`, whose emoji row is `excluded`. Ten m2 names now name a member m3 or m4 had defined (`asterisk`, `atom`, `bridge`, `can`, `die`, `helmet`, `hockey-stick`, `park`, `sword`, `wind`), and each folds into the m2 member, leaving m2 848, m3 312 and m4 220. Every `variants` and `compositions` count in `registry.tsv` is recounted from the `xref` files.
