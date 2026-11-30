# CCM 0.5: the m2 naming pass

Every rename, merge and cut the naming rule of `notes/complete-cast-milestones.md` makes in m2, old name beside new, grouped by the twelve topics of the emoji briefs. A name not listed keeps its name. The user answered it as it stands on 2026-11-29, and it is applied to `registry.tsv`, the three `xref` files and the three `rules` files as CCM 0.5.

- **rename**: the member keeps its drawing and takes the new name. The emoji's word stays in `xref-m2-emoji.tsv`'s `source name`, so it still finds the member.
- **variant of**: a merge. One drawing with one param draws both, so the lesser becomes a variant of the member named, and its emoji rows land there.
- **composition of**: a merge. The emoji is a member put with another or with itself, and stops being a member.
- **cut**: no scene has a use for it. Its emoji row becomes `excluded`, as the cut of 0.2's were.
- **takes in m3's `x`** or **m4's**: the new name is a later milestone's member of the same thing, so that member folds into the m2 one, which is the earliest to name it.

225 renames, 38 merges into a variant, 9 merges into a composition and 1 cut. m2 goes from 896 members to 848, and the ten members it takes in leave m3 and m4.

## Animals (6)

| Old | New | Change | Why |
|---|---|---|---|
| `water-buffalo` | `buffalo` | rename |  |
| `pig-nose` | `pig` | variant of | its snout alone, a small form |
| `paw-prints` | `pawprint` | rename | singular |
| `baby-chick` | `chick` | rename |  |
| `hatching-chick` | `chick` | variant of | pose `hatching` |
| `spiral-shell` | `shell` | rename |  |

## Food (39)

| Old | New | Change | Why |
|---|---|---|---|
| `kiwi-fruit` | `kiwi` | rename |  |
| `hot-pepper` | `chili` | rename |  |
| `leafy-green` | `lettuce` | rename |  |
| `ginger-root` | `ginger` | rename |  |
| `root-vegetable` | `radish` | rename | the emoji draws a radish |
| `meat-on-bone` | `shank` | rename |  |
| `poultry-leg` | `drumstick` | rename |  |
| `cut-of-meat` | `steak` | rename |  |
| `french-fries` | `fries` | rename |  |
| `stuffed-flatbread` | `gyro` | rename |  |
| `shallow-pan-of-food` | `paella` | rename |  |
| `pot-of-food` | `stew` | rename |  |
| `bowl-with-spoon` | `bowl` | rename |  |
| `green-salad` | `salad` | rename |  |
| `canned-food` | `can` | rename | takes in m3's `can`, the same thing |
| `bento-box` | `bento` | rename |  |
| `cooked-rice` | `rice` | rename |  |
| `curry-rice` | `curry` | rename |  |
| `steaming-bowl` | `ramen` | rename |  |
| `roasted-sweet-potato` | `sweet-potato` | rename | `sweet` parts it from `potato` |
| `fried-shrimp` | `tempura` | rename | `shrimp` is the animal |
| `fish-cake-with-swirl` | `fish-cake` | rename |  |
| `moon-cake` | `mooncake` | rename |  |
| `soft-ice-cream` | `soft-serve` | rename | a cone, not the cup of `ice-cream` |
| `birthday-cake` | `cake` | rename |  |
| `glass-of-milk` | `milk` | rename |  |
| `teacup-without-handle` | `teacup` | rename |  |
| `bottle-with-popping-cork` | `champagne` | rename |  |
| `cocktail-glass` | `cocktail` | rename |  |
| `beer-mug` | `beer` | rename |  |
| `clinking-beer-mugs` | `beer` | composition of | two `beer` touching |
| `clinking-glasses` | `wine-glass` | composition of | two flutes touching; a flute is a shape of `wine-glass` |
| `tumbler-glass` | `tumbler` | rename |  |
| `pouring-liquid` | `tumbler` | variant of | pose `pouring` |
| `cup-with-straw` | `soda` | rename |  |
| `beverage-box` | `juice-box` | rename |  |
| `fork-and-knife-with-plate` | `place-setting` | rename |  |
| `fork-and-knife` | `cutlery` | rename |  |
| `kitchen-knife` | `knife` | rename |  |

## Hands (13)

| Old | New | Change | Why |
|---|---|---|---|
| `raised-back-of-hand` | `raised-hand` | variant of | the back turned |
| `hand-with-fingers-splayed` | `raised-hand` | variant of | fingers splayed |
| `hand-with-index-finger-and-thumb-crossed` | `finger-heart` | rename |  |
| `love-you-gesture` | `love-you-hand` | rename | the sign is named by its phrase; `love-hand` reads as `heart-hands` |
| `sign-of-the-horns` | `horns-hand` | rename |  |
| `call-me-hand` | `shaka` | rename |  |
| `raised-fist` | `fist` | variant of | pose `raised` |
| `palms-up-together` | `cupped-hands` | rename |  |
| `flexed-biceps` | `biceps` | rename |  |
| `mechanical-arm` | `prosthetic-arm` | rename |  |
| `mechanical-leg` | `prosthetic-leg` | rename |  |
| `ear-with-hearing-aid` | `ear` | variant of | `aid = true` |
| `biting-lip` | `mouth` | variant of | pose `biting` |

## Home (19)

| Old | New | Change | Why |
|---|---|---|---|
| `one-piece-swimsuit` | `swimsuit` | rename |  |
| `womans-clothes` | `blouse` | rename |  |
| `folding-hand-fan` | `hand-fan` | rename | m4 has the electric `fan` |
| `clutch-bag` | `clutch` | rename |  |
| `shopping-bags` | `shopping-bag` | rename | singular |
| `thong-sandal` | `flip-flop` | rename |  |
| `mans-shoe` | `dress-shoe` | rename |  |
| `running-shoe` | `sneaker` | rename |  |
| `high-heeled-shoe` | `high-heel` | rename |  |
| `womans-sandal` | `sandal` | rename |  |
| `ballet-shoes` | `ballet-shoe` | rename | singular |
| `womans-boot` | `boot` | rename |  |
| `womans-hat` | `sun-hat` | rename |  |
| `billed-cap` | `baseball-cap` | rename |  |
| `military-helmet` | `helmet` | rename | takes in m4's `helmet`, the same thing |
| `rescue-workers-helmet` | `rescue-helmet` | rename |  |
| `mouse-trap` | `mousetrap` | rename |  |
| `lotion-bottle` | `lotion` | rename |  |
| `roll-of-paper` | `toilet-paper` | rename |  |

## Media (13)

| Old | New | Change | Why |
|---|---|---|---|
| `performing-arts` | `theater-masks` | rename | the thing, not the meaning |
| `framed-picture` | `picture-frame` | rename |  |
| `artist-palette` | `palette` | rename |  |
| `sewing-needle` | `needle` | rename |  |
| `musical-score` | `sheet-music` | rename |  |
| `level-slider` | `fader` | rename |  |
| `musical-keyboard` | `piano` | rename | m1's `keyboard` is the computer's |
| `long-drum` | `conga` | rename |  |
| `film-frames` | `film-strip` | rename |  |
| `film-projector` | `projector` | rename |  |
| `video-camera` | `camcorder` | rename |  |
| `red-paper-lantern` | `paper-lantern` | rename |  |
| `diya-lamp` | `diya` | rename |  |

## Nature (11)

| Old | New | Change | Why |
|---|---|---|---|
| `sheaf-of-rice` | `sheaf` | rename |  |
| `four-leaf-clover` | `shamrock` | variant of | `leaves = 4` |
| `nest-with-eggs` | `nest` | rename |  |
| `empty-nest` | `nest` | variant of | `eggs = 0` |
| `snow-capped-mountain` | `mountain` | variant of | `snow = true` |
| `camping` | `campsite` | rename | the thing, not the act |
| `beach-with-umbrella` | `beach` | rename |  |
| `desert-island` | `island` | rename |  |
| `national-park` | `park` | rename | takes in m3's `park`, the same thing |
| `ringed-planet` | `planet` | rename |  |
| `wind-face` | `wind` | rename | the thing, not a face; takes in m3's `wind`, the same thing |

## People (45)

| Old | New | Change | Why |
|---|---|---|---|
| `skull-and-crossbones` | `crossbones` | rename |  |
| `pile-of-poo` | `poo` | rename |  |
| `clown-face` | `clown` | rename |  |
| `alien-monster` | `pixel-alien` | rename |  |
| `see-no-evil-monkey` | `monkey` | variant of | pose `see-no-evil` |
| `hear-no-evil-monkey` | `monkey` | variant of | pose `hear-no-evil` |
| `speak-no-evil-monkey` | `monkey` | variant of | pose `speak-no-evil` |
| `person-with-crown` | `crown` | composition of | a person wearing `crown` |
| `person-wearing-turban` | `turban` | rename | the thing worn; a person wearing it is a composition |
| `person-with-skullcap` | `skullcap` | rename | the thing worn; a person wearing it is a composition |
| `person-in-tuxedo` | `tuxedo` | rename | the thing worn; a person wearing it is a composition |
| `person-with-veil` | `veil` | rename | the thing worn; a person wearing it is a composition |
| `person-with-headscarf` | `headscarf` | rename | the thing worn; a person wearing it is a composition |
| `baby-angel` | `cherub` | rename |  |
| `santa-claus` | `santa` | rename |  |
| `hairy-creature` | `bigfoot` | rename |  |
| `getting-massage` | `massage` | rename |  |
| `getting-haircut` | `haircut` | rename |  |
| `person-with-white-cane` | `white-cane` | composition of | a person holding `white-cane` |
| `wheelchair-user` | `wheelchair` | composition of | a person in `wheelchair` |
| `person-in-suit-levitating` | `floating-man` | rename |  |
| `person-with-bunny-ears` | `bunny-dancers` | rename |  |
| `person-in-steamy-room` | `sauna` | rename |  |
| `climbing` | `climber` | rename | the person, not the act |
| `fencing` | `fencer` | rename | the person, not the act |
| `horse-racing` | `jockey` | rename | the person, not the act |
| `golfing` | `golfer` | rename | the person, not the act |
| `surfing` | `surfer` | rename | the person, not the act |
| `rowing-boat` | `rower` | rename | the person, not the act |
| `swimming` | `swimmer` | rename | the person, not the act |
| `bouncing-ball` | `dribbler` | rename | the person, not the act |
| `lifting-weights` | `weightlifter` | rename | the person, not the act |
| `biking` | `cyclist` | rename | the person, not the act |
| `mountain-biking` | `mountain-biker` | rename | the person, not the act |
| `cartwheeling` | `cartwheel` | rename |  |
| `wrestling` | `wrestlers` | rename |  |
| `playing-water-polo` | `water-polo` | rename |  |
| `playing-handball` | `handball` | rename |  |
| `juggling` | `juggler` | rename | the person, not the act |
| `person-in-lotus-position` | `lotus-pose` | rename |  |
| `taking-bath` | `bathtub` | composition of | a person in `bathtub` |
| `person-in-bed` | `bed` | composition of | a person in `bed` |
| `couple-with-heart` | `couple` | rename |  |
| `hugging` | `hug` | rename |  |
| `footprints` | `footprint` | rename | singular |

## Places (20)

| Old | New | Change | Why |
|---|---|---|---|
| `map-of-japan` |  | cut | m5's `map` draws Japan |
| `building-construction` | `building` | variant of | pose `scaffolded`, on m1's `building` |
| `houses` | `house` | composition of | two of m1's `house` |
| `derelict-house` | `house` | variant of | `state = derelict` |
| `house-with-garden` | `house` | variant of | `garden = true` |
| `japanese-post-office` | `post-office` | variant of | the Japanese mark on its sign |
| `love-hotel` | `hotel` | variant of | a heart on its sign |
| `japanese-castle` | `castle` | variant of |  |
| `wedding` | `chapel` | rename | the thing, not the event |
| `statue-of-liberty` | `lady-liberty` | rename |  |
| `hindu-temple` | `temple` | rename |  |
| `shinto-shrine` | `shrine` | rename |  |
| `bridge-at-night` | `bridge` | rename | takes in m3's `bridge`, the same thing |
| `foggy` | `bridge` | variant of | in fog |
| `night-with-stars` | `night-sky` | rename |  |
| `cityscape-at-dusk` | `cityscape` | variant of | `time = dusk` |
| `sunrise-over-mountains` | `sunrise` | variant of | over `mountain` |
| `sunset` | `sunrise` | variant of | `time = evening`; one sun on one horizon |
| `hot-springs` | `hot-spring` | rename | singular |
| `playground-slide` | `slide` | rename |  |

## Sport (28)

| Old | New | Change | Why |
|---|---|---|---|
| `pine-decoration` | `kadomatsu` | rename |  |
| `japanese-dolls` | `hina-dolls` | rename |  |
| `moon-viewing-ceremony` | `tsukimi` | rename |  |
| `wrapped-gift` | `gift` | rename |  |
| `reminder-ribbon` | `awareness-ribbon` | rename |  |
| `admission-tickets` | `ticket` | variant of |  |
| `rugby-football` | `rugby-ball` | rename |  |
| `tennis` | `tennis-ball` | rename | the thing, not the game |
| `bowling` | `bowling-pins` | rename | the thing, not the game |
| `cricket-game` | `cricket-bat` | rename | the thing, not the game |
| `field-hockey` | `hockey-stick` | rename | the thing, not the game; takes in m3's `hockey-stick`, the same thing |
| `ice-hockey` | `hockey-puck` | rename | the thing, not the game |
| `lacrosse` | `lacrosse-stick` | rename | the thing, not the game |
| `ping-pong` | `paddle` | rename | the thing, not the game |
| `badminton` | `shuttlecock` | rename | the thing, not the game |
| `martial-arts-uniform` | `gi` | rename |  |
| `flag-in-hole` | `golf-flag` | rename |  |
| `fishing-pole` | `fishing-rod` | rename |  |
| `running-shirt` | `jersey` | rename |  |
| `pool-8-ball` | `eight-ball` | rename |  |
| `game-die` | `die` | rename | takes in m3's `die`, the same thing |
| `mirror-ball` | `disco-ball` | rename |  |
| `nesting-dolls` | `nesting-doll` | rename | singular |
| `spade-suit` | `spade` | rename |  |
| `club-suit` | `club` | rename |  |
| `chess-pawn` | `pawn` | rename |  |
| `mahjong-red-dragon` | `mahjong-tile` | rename |  |
| `flower-playing-cards` | `hanafuda` | rename |  |

## Symbols (34)

| Old | New | Change | Why |
|---|---|---|---|
| `heart-with-arrow` | `heart` | variant of | on m1's `heart` |
| `heart-with-ribbon` | `heart` | variant of | on m1's `heart` |
| `broken-heart` | `heart` | variant of | pose `broken` |
| `heart-on-fire` | `heart` | variant of | on m1's `heart` |
| `mending-heart` | `heart` | variant of | bandaged |
| `anger-symbol` | `anger-mark` | rename |  |
| `sweat-droplets` | `sweat` | rename |  |
| `dashing-away` | `dash` | rename |  |
| `atm-sign` | `atm` | rename |  |
| `litter-in-bin-sign` | `litter-sign` | rename |  |
| `mens-room` | `men-sign` | rename |  |
| `womens-room` | `women-sign` | rename |  |
| `baby-symbol` | `baby-sign` | rename |  |
| `water-closet` | `wc` | rename |  |
| `no-one-under-eighteen` | `eighteen-plus` | rename |  |
| `place-of-worship` | `worship-sign` | rename |  |
| `atom-symbol` | `atom` | rename | takes in m3's `atom`, the same thing |
| `star-of-david` | `magen-david` | rename |  |
| `wheel-of-dharma` | `dharma-wheel` | rename |  |
| `star-and-crescent` | `crescent-star` | rename |  |
| `peace-symbol` | `peace-sign` | rename |  |
| `dotted-six-pointed-star` | `hexagram` | rename |  |
| `antenna-bars` | `signal-bars` | rename |  |
| `transgender-symbol` | `transgender-sign` | rename |  |
| `recycling-symbol` | `recycling` | rename |  |
| `trident-emblem` | `trident` | rename |  |
| `japanese-symbol-for-beginner` | `beginner-mark` | rename |  |
| `part-alternation-mark` | `alternation-mark` | rename |  |
| `eight-spoked-asterisk` | `asterisk` | rename | takes in m3's `asterisk`, the same thing |
| `eight-pointed-star` | `star` | variant of | `points = 8`, on m1's `star` |
| `sparkle-sign` | `sparkle` | variant of | m1's `sparkle` |
| `trade-mark` | `trademark` | rename |  |
| `diamond-with-a-dot` | `diamond` | variant of | a dot at its center |
| `chequered-flag` | `checkered-flag` | rename | American spelling |

## Vehicles (17)

| Old | New | Change | Why |
|---|---|---|---|
| `mountain-railway` | `cog-railway` | rename |  |
| `tram-car` | `tram` | variant of |  |
| `fire-engine` | `fire-truck` | rename | American word |
| `lorry` | `semi-truck` | rename | American word |
| `racing-car` | `race-car` | rename |  |
| `motor-scooter` | `scooter` | rename |  |
| `motorway` | `highway` | rename | American word |
| `railway-track` | `railroad-track` | rename | American word |
| `fuel-pump` | `gas-pump` | rename | American word |
| `police-car-light` | `police-light` | rename |  |
| `construction` | `barricade` | rename | the thing, not the meaning |
| `ring-buoy` | `life-ring` | rename |  |
| `passenger-ship` | `cruise-ship` | rename |  |
| `motor-boat` | `motorboat` | rename |  |
| `mountain-cableway` | `gondola` | rename |  |
| `aerial-tramway` | `cable-car` | rename |  |
| `flying-saucer` | `ufo` | rename |  |

## Work (28)

| Old | New | Change | Why |
|---|---|---|---|
| `fax-machine` | `fax` | rename |  |
| `computer-disk` | `minidisc` | rename |  |
| `floppy-disk` | `floppy` | rename |  |
| `optical-disk` | `disc` | rename |  |
| `dvd` | `disc` | variant of | a label on it |
| `books` | `book` | composition of | a stack of m1's `book` |
| `rolled-up-newspaper` | `newspaper` | variant of | pose `rolled` |
| `outbox-tray` | `outbox` | rename |  |
| `inbox-tray` | `inbox` | rename |  |
| `ballot-box-with-ballot` | `ballot-box` | rename |  |
| `black-nib` | `nib` | rename |  |
| `card-index-dividers` | `index-dividers` | rename |  |
| `straight-ruler` | `ruler` | rename |  |
| `triangular-ruler` | `set-square` | rename |  |
| `card-file-box` | `file-box` | rename |  |
| `net-with-handle` | `net` | rename |  |
| `crossed-swords` | `sword` | rename | two crossed is a composition of `sword`; takes in m3's `sword`, the same thing |
| `bow-and-arrow` | `bow` | rename |  |
| `carpentry-saw` | `saw` | rename |  |
| `nut-and-bolt` | `hex-bolt` | rename | m1's `bolt` is lightning |
| `chains` | `chain` | rename | singular |
| `broken-chain` | `chain` | variant of | pose `broken` |
| `drop-of-blood` | `droplet` | variant of | `color = blood` |
| `adhesive-bandage` | `bandage` | rename |  |
| `funeral-urn` | `urn` | rename |  |
| `nazar-amulet` | `nazar` | rename |  |
| `identification-card` | `id-card` | rename |  |
| `dish` | `satellite-dish` | rename | the emoji's satellite antenna; `dish` reads as food |

## Third words kept

Every m2 name of three words after the pass, with the reason its third word is kept.

| Name | Why |
|---|---|
| `jack-o-lantern` | one English word, written with its hyphens |
| `fleur-de-lis` | one English word, written with its hyphens |
| `love-you-hand` | the sign is named by its phrase; `love-hand` reads as `heart-hands` |
