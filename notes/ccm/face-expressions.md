# Face expressions: what the emoji names reduce to

The 110 emoji names that `notes/ccm/xref-m2-emoji.tsv` gives the cast member `face` as an expression are a vocabulary and nothing more: a checklist of what a face may say. Nothing is drawn from any emoji. Each name is reduced here to the states of a face's parts, the eyes, the two lids, the two brows and the mouth, and each style draws those states once, in its own manner, in its face set. A person wears the set, so every person takes every expression.

The 110 names reduce to 42 expressions over 19 drawn states and 4 neutral ones per style. 88 names map to an expression; 22 wait for an extra or are a movement of the head. The user confirmed the table on 2026-12-03. The amounts are a first reading, tuned on each style's sheet without changing a state's or an expression's name.

## The expressions

Each cell is a state, with an amount where it is not 1. A blank cell is the part's neutral: eyes `open`, lids `open`, brows `level`, mouth `flat`. `L` and `R` set one side. `rest` is each style's own resting face and is not in the table.

| Expression | Eyes | Lids | Brows | Mouth | Gaze |
|---|---|---|---|---|---|
| `neutral` | | | | | |
| `blank` | | `shut` | | | |
| `smile` | | | | `smile` 0.6 | |
| `happy` | | `happy` | `raised` 0.3 | `smile` | |
| `grin` | | | `raised` 0.3 | `grin` | |
| `beam` | | `happy` | `raised` 0.3 | `grin` | |
| `laugh` | | `shut` | `raised` 0.6 | `grin` | |
| `wink` | | R `shut` | L `raised` 0.4 | `smile` | |
| `kiss` | | | | `pucker` | |
| `smooch` | | `happy` | | `pucker` | |
| `adore` | `wide` | | `raised` | `grin` 0.7 | |
| `smug` | | `half` | R `cocked` | `smirk` | |
| `wicked` | | `half` 0.5 | `knit` | `grin` | |
| `skeptical` | | `half` 0.5 | R `raised` | | |
| `unamused` | | `half` | | `frown` 0.4 | `[1, 0]` |
| `eyeroll` | | | `raised` 0.5 | `frown` 0.3 | `[0, -1]` |
| `grimace` | | | `sad` 0.3 | `grit` | |
| `sigh` | | `shut` | `sad` 0.5 | `open` 0.3 | |
| `relieved` | | `shut` | `raised` 0.4 | `smile` 0.4 | |
| `pensive` | | `shut` | `sad` 0.5 | `frown` 0.3 | |
| `asleep` | | `shut` | | `open` 0.2 | |
| `tired` | `narrow` | `half` | `sad` 0.3 | `frown` 0.3 | |
| `confused` | | | L `sad` 0.6, R `raised` 0.5 | `wry` | |
| `worried` | | | `sad` | `frown` 0.6 | |
| `sad` | | `half` 0.5 | `sad` 0.6 | `frown` | |
| `surprised` | `wide` 0.6 | | `raised` | `open` 0.5 | |
| `shocked` | `wide` | | `raised` | `open` | |
| `stunned` | `wide` | | `raised` | | |
| `pleading` | `wide` | | `sad` | `frown` 0.3 | |
| `anguish` | | | `sad` | `wail` | |
| `fear` | `wide` | | `sad` | `wail` 0.5 | |
| `weary` | | `shut` | `sad` | `wail` | |
| `confounded` | | `shut` | `knit` 0.6 | `wavy` | |
| `yawn` | | `shut` | `raised` 0.5 | `open` | |
| `angry` | | `half` 0.5 | `knit` | `frown` | |
| `furious` | `wide` 0.4 | | `knit` | `grit` | |
| `huff` | | `shut` | `knit` | `frown` | |
| `yum` | | `happy` | | `smile` | |
| `zany` | `wide` | | L `raised`, R `knit` | `grin` | |
| `queasy` | | `half` | `sad` 0.6 | `wavy` | |
| `woozy` | | L `half` | L `sad` 0.5, R `raised` 0.5 | `wavy` | |

The table has 41 rows; with `rest` there are 42 expressions.

## The states

The states the table needs, which each style draws:

| Part | Neutral | Drawn states |
|---|---|---|
| eyes | `open` | `wide`, `narrow` |
| lid | `open` | `half`, `shut`, `happy` |
| brow | `level` | `raised`, `knit`, `sad`, `cocked` |
| mouth | `flat` | `smile`, `grin`, `open`, `frown`, `wail`, `pucker`, `wavy`, `grit`, `smirk`, `wry` |

A style may add states its own `rest` needs.

## Each emoji name's expression

The names are those of `xref-m2-emoji.tsv` whose cast member is `face` and whose detail starts `expression:`. A name with an extra (a tear, a hat, a hand) maps to the expression its face makes without it. Two names that reduce to the same states are one expression.

| Expression | Emoji names |
|---|---|
| `neutral` | neutral face |
| `blank` | expressionless face |
| `smile` | slightly smiling face; smiling face; smiling face with tear; smiling face with sunglasses; upside-down face |
| `happy` | smiling face with smiling eyes; smiling face with halo; smiling face with hearts; smiling face with open hands |
| `grin` | grinning face; grinning face with big eyes; nerd face; cowboy hat face; face with tongue |
| `beam` | beaming face with smiling eyes; grinning face with smiling eyes; grinning face with sweat |
| `laugh` | grinning squinting face; face with tears of joy; rolling on the floor laughing; squinting face with tongue |
| `wink` | winking face; winking face with tongue |
| `kiss` | kissing face; face blowing a kiss |
| `smooch` | kissing face with closed eyes; kissing face with smiling eyes |
| `adore` | smiling face with heart-eyes; star-struck |
| `smug` | smirking face |
| `wicked` | smiling face with horns |
| `skeptical` | face with raised eyebrow; face with monocle; thinking face |
| `unamused` | unamused face |
| `eyeroll` | face with rolling eyes |
| `grimace` | grimacing face; cold face |
| `sigh` | face exhaling |
| `relieved` | relieved face |
| `pensive` | pensive face; disappointed face; downcast face with sweat |
| `asleep` | sleeping face; sleepy face |
| `tired` | face with bags under eyes |
| `confused` | confused face; face with diagonal mouth |
| `worried` | worried face |
| `sad` | frowning face; slightly frowning face; crying face; sad but relieved face; face with head-bandage |
| `surprised` | face with open mouth; hushed face |
| `shocked` | astonished face; face screaming in fear; exploding head |
| `stunned` | flushed face |
| `pleading` | pleading face; face holding back tears |
| `anguish` | anguished face; frowning face with open mouth |
| `fear` | fearful face; anxious face with sweat |
| `weary` | weary face; tired face; loudly crying face; hot face |
| `confounded` | confounded face; persevering face; sneezing face |
| `yawn` | yawning face |
| `angry` | angry face; angry face with horns |
| `furious` | enraged face; face with symbols on mouth |
| `huff` | face with steam from nose |
| `yum` | face savoring food |
| `zany` | zany face |
| `queasy` | nauseated face; face vomiting |
| `woozy` | woozy face; face with spiral eyes; distorted face |

## The names that wait

- Wait for an extra that is the whole of the face (20): face with hand over mouth; face with open eyes and hand over mouth; face with peeking eye; saluting face; shushing face; disguised face; partying face; dotted line face; face in clouds; face without mouth; lying face; shaking face; zipper-mouth face; drooling face; cracking face; melting face; money-mouth face; face with crossed-out eyes; face with medical mask; face with thermometer.
- Are a movement of the head and no expression (2): head shaking horizontally; head shaking vertically.

88 names in the table above and 22 here are the 110.

## The proof on a video

A copy of a video in Neomod whose three people the assistant had drawn, a king, a Persian soldier and a priestess, each with the adult face written out as shapes. `liven upgrade props` gave each a `[face]` naming the set `neomod` and no `[face.own]`, and a 480 px still of each drew the same bytes before and after. The movie is all shots, so each person is a sprite in a shot, and each change in time is a `[[go]]` at the file's top level that names the sprite `<shot>/<id>` and lands on words the narration says.

| Shot | Person | Starts | Changes to | On the words |
|---|---|---|---|---|
| `never-played` | king | `worried` | `happy` | "a most excellent teacher" |
| `never-played` | soldier | `skeptical` | `smile` | "a most excellent teacher" |
| `pythia` | priestess | `relieved` | `woozy` | "channel" |
| `croesus-at-delphi` | king | `smug` | `worried` | "Is this a good idea" |
| `croesus-at-delphi` | priestess | `pensive` | `asleep` | "communes with the god" |
| `prophecy` | priestess | `stunned`, `gaze = [-1, 0]` | | |
| `prophecy` | king | `surprised` | `beam` | "destroy a great empire" |
| `his-own` | king | `shocked` | | |
| `his-own` | soldier | `smug`, `head = { tilt = 5 }` | | |

Only `never-played` drew any of the three before; the other four shots were empty, and the people were placed in them for the proof. A marker's name takes no hyphen, since a go's `at` reads one as a minus.
