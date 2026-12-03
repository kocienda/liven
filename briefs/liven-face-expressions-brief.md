<!-- tug-brief: 535812af -->
# Face expressions for every person

**Purpose:** A person in the cast has one expression, and a story told with people needs each of them to show what they feel. This brief gives every person a face whose parts are set one at a time, composed into named expressions, and animated, in both styles.

---

## Purpose {#purpose}

The user is making a video, `knowing.liven`, three stories told with pictures. On import the app made cast members for it, three of them people: a king, a Persian soldier and the Pythia. In the user's words: "these people need to have specific expressions on their face to communicate something about who they are and what they're doing", and "the current people that we have in the built in cast only have one expression."

The user proposed drawing the emoji faces of the Complete Cast Milestones and carrying their expressions over to the people, so that any person can take any expression. The conversation kept the goal and changed the route: the emoji faces are taken apart into what each part of a face does, and the parts are put back together to make expressions. The user: "we need to provide sufficiently rich control over these different components so that we can build the expressions and animate them in a way that will be useful as we try to use them."

This reverses `briefs/liven-emoji-faces-brief.md`, which draws the emoji `face` first and leaves people as an open question. The user: "This is the result of actually trying to use the things that we made. Reversal is not a problem."

---

## Evidence {#evidence}

**[F01] The video is in Neomod, and its three people were made by the assistant.** `knowing.liven` names the style `neomod`; its `props/` folder holds thirteen cast members written on 2026-12-03, among them `king.toml`, `persian-soldier.toml` and `pythia.toml`. The shot `never-played` draws `king` at scale 3.81 and `persian-soldier` at 4.31. **(verified)**

**[F02] Every Neomod person carries the same face.** All 18 built-in people in `Sources/LivenKit/Styles/neomod/props/` have shapes with the ids `lids`, `brows` and `mouth` and a part `eyes`. The mouth's outline is the same in every one, written at one of three places: the adult's, the child's (40 px lower: `boy`, `girl`, `kid`) and the bust's (`bust`, `crowd`, `desk-worker`). The three generated people have the adult's mouth outline exactly. **(verified by reading the `d` of every `mouth` shape)**

**[F03] Tooled's people carry the same three ids, drawn differently and less evenly.** Its features are stroked lines, not filled outlines. Most people share one mouth; `elder` and `gent` differ by a pixel or two, `grandma` and `lady` are mirrored, and `grandpa` has no shape with the id `mouth`. **(verified the same way)**

**[F04] `lids` and `brows` are one shape each, holding both sides.** Each is a single path with two subpaths, the left and the right. Nothing addresses one side. **(verified in both styles' `adult.toml`)**

**[F05] Neomod's resting face is not symmetric.** One brow is raised and the mouth turns up at one end: "the deadpan" its files describe. So a resting face is already a choice for each side, and not a blank. **(verified in `neomod/props/face.toml` and `adult.toml`)**

**[F06] A pose can already reshape a feature.** `adult`'s poses `wave` and `hips` each give `mouth` a new `d`. Two outlines with matching subpaths morph, and two written with the same number of segments morph exactly as written (`docs/liven.md`, "Morphing an outline"). **(verified)**

**[F07] A sprite holds one pose at a time.** A go to a pose moves every thing any of the member's poses names "to its value in the pose, or its written value where the pose says nothing" (`docs/liven.md`, "A cast member's poses"). So a go to a pose that only changes the face puts a raised arm back down. **(verified in the document; not tried in a render)**

**[F08] A movie cannot move one part of a sprite on its own.** A sprite's parts move by a go to one of its poses or by a play of one of its gestures. I found no way for a movie to turn a sprite's head alone. **(read from `docs/liven.md`; not confirmed in the engine's source)**

**[F09] A pose lives in one member's file.** Twenty expressions on 18 people in two styles would be 720 hand-written poses, and a generated member would have none.

**[F10] The emoji `face` in Neomod already wears the people's features**: "the people's own face on it: two black eyes half under their lids, one brow raised, and a mouth turned up at one end" (`neomod/props/face.toml`). **(verified)**

**[F11] A small form does not take a pose, and that does not block this work.** A use drawn under its form's height rests. A person's small form is used under 80 px; the video draws its people near four times their height. The emoji `face` is the thing used at text size. **(verified in `king.toml`'s `[form.small]` and the movie's scales)**

**[F12] 110 emoji names are expressions of `face`**, listed in `notes/ccm/xref-m2-emoji.tsv`, and `briefs/liven-emoji-faces-brief.md` [B02] already calls for reducing them to a table of part states. **(verified)**

**[F13] Both styles are held to the same names.** The cast's contract gives a kind of member the same parts, poses and gestures in every style, and `CastRigTests` refuses a member that lacks one. **(verified in `docs/liven.md`)**

---

## Decisions {#decisions}

**[B01] The face's parts are the thing built, and a named expression is a saved setting of them.** The parts are the eyes, the two lids, the two brows and the mouth. Each has a small set of named states. An expression such as `worried` names one state for each part and costs no drawing. This is the user's direction: take the emoji faces apart, and recompose.

**[B02] The emoji names are the vocabulary, and nothing is drawn from them.** The 110 names of [F12] are reduced to a table: one row a name, one column a part, each cell a named state. The table says which states have to exist. It is written first and shown to the user before a state is drawn, as the faces brief required. An expression is named for the feeling in a short word (`smile`, `worried`, `smug`), and two emoji that reduce to the same states are one expression.

**[B03] The states are drawn once for each style, in a face set that belongs to the style.** A member does not carry expressions. It says where its face sits, and the style's set is placed there. So a new person, built in or made by the assistant, wears every expression from the day it is written, which answers [F09].

**[B04] Both styles are done in the first arc.** The user: "Need to do both files in the 1st arc." Neomod and Tooled each get their own drawings under the same state names and the same expression names, which [F13] requires. Tooled's set has a rule for a head that faces the other way ([F03]).

**[B05] Each part's states are one family, written alike, so any two blend.** Every mouth state is written with the same points, and so are the brow states and the lid states. That is what [F06] needs for a clean change from one to another, and it is what makes an amount possible.

**[B06] A state takes an amount from 0 to 1.** Each part has a neutral state: lids open, brows level, mouth flat and shut. Amount 0 is the neutral, 1 is the state as drawn, and a number between is the blend. A faint smile and a full one are the same state. The user asked for this in the first arc: "We need to add this richness now."

**[B07] The left and right lid and the left and right brow are set apart.** A wink and one cocked brow are settings, not drawings. A state is drawn for one side and placed for both. The resting face of each style is itself an expression, `rest`, which gives each side its own state, so Neomod keeps its deadpan ([F05]).

**[B08] The eyes take a gaze and a size.** Gaze is a direction, with a length from 0 to 1 that says how far the pupils go toward the edge of the eye. Size runs from narrow to wide. Both are moves of what is already drawn.

**[B09] The face is set on its own, apart from the body's pose.** A change of expression leaves the arms, legs and head where they are, and a change of pose leaves the face as it is. This is the one real addition to the engine, and it removes the limit of [F07].

**[B10] An expression never moves the head, and the head is set on its own as well.** The user: "An expression doesn't move the head. It's just about the face. We need to be able to move the head separately." A sprite's head takes a tilt and a small shift from the movie directly, apart from the face and apart from the pose, which [F08] says is not possible today. `nod` and the poses' own head tilts go on working.

**[B11] The file format says the face in one plain place, in words a person can read and change.** The user will set most faces by asking the assistant and will come back to change them: "we need very, very clear support in the file format to make sure that we can get what we want." The shape:

```toml
[[shot.prophecy.shape]]
cast-member = "king"
id = "croesus"
expression = "smug"                       # every part at once, from the style's set
face = { brow-left = "raised", mouth = { to = "smile", amount = 0.4 }, gaze = [1, 0] }
head = { tilt = -6 }

[[go]]
use = "croesus"
expression = "worried"                    # the face changes; the pose does not
at = 4.2
dur = 0.5

[[go]]
use = "croesus"
face = { lid-right = "shut" }             # one part changes; the rest of the face stays
at = 6
```

- The face's keys are `eyes`, `gaze`, `lids`, `lid-left`, `lid-right`, `brows`, `brow-left`, `brow-right` and `mouth`. `lids` and `brows` set both sides.
- A value is a state's name, or `{ to = "<state>", amount = <0 to 1> }`.
- `expression` sets every part. `face` beside it changes the parts it names, over the expression.
- On a go, `expression` replaces the whole face and `face` alone changes only what it names. A go may carry a pose's `to` as well, and takes `dur`, `ease` and `stagger` as any go does, so the brows can lift before the mouth opens.
- A gesture plays over any face: `blink` shuts whatever the lids are set to and gives them back.

The key names above are this brief's. The arc may change one where the engine's existing words read better, and keeps the shape.

**[B12] A movie can name its own expressions.** `[expression.<name>]` in a movie holds a setting of the parts, used by name as the style's are. An expression the user and the assistant work out for one character is then written once and reused.

**[B13] A wrong name is refused with the list of right ones.** `liven check` refuses a state or an expression that does not exist and prints what there is, as a go to an unknown pose is refused today. `liven check` on a member lists its face's parts and states beside its poses and gestures, and `liven still <member>` can draw a member in a named expression. The assistant and the user both read the same list.

**[B14] The Inspector shows the face of a selected person.** The user: "some support in the inspector is required." A Face section holds an expression pop-up, a pop-up and an amount slider for each part with the two sides of the lids and brows linked or apart, a gaze control, and the head's tilt. It writes exactly the keys of [B11], so what the assistant wrote can be changed by hand and the reverse.

**[B15] The assistant is told the vocabulary and writes members that wear the set.** Its instructions gain the parts, the state names and the expression names of the movie's style, and the rule for a new person's face, so a member it makes says where its face sits and a shot it writes can give a person an expression. The fixtures under `Tests/LivenAppTests/Fixtures/instructions/` move with them.

**[B16] Existing members are brought to the set by the files' upgrade, and no frame changes.** The 18 people in each style, the emoji `face`, and members already written into a document, the user's three among them, come to say where their face sits. A resting face drawn from the set is the face drawn today: `./check-frames` reports no frame that differs.

**[B17] The emoji `face` wears the same set, and its use at text size still waits.** [F10] makes it one more wearer. At a size where its small form is drawn, its expression is noted and not shown, as a pose is, until a small form can take one ([F11]). The same holds for a person drawn small.

**[B18] `briefs/liven-emoji-faces-brief.md` is superseded in its order and its first open question.** People come first and are the reason for the work. Its arcs for the extras and for the cat, the sun and the moon stand, and follow this one.

---

## Open Questions {#open-questions}

- **Whether Tooled's uneven faces become one face.** `elder`, `gent` and `grandpa` differ from the rest ([F03]). One set means they take the common face, or a member says which part it does not have. This is a question of how those three should look, and it is settled on a sheet the user sees.
- **Whether a gaze can name a thing to look at.** A direction is in [B08]. "Looks at the violin" needs the place of another thing on every frame. I would add it if the engine gives a sprite's place cheaply, and leave it otherwise.
- **How many mouth states the first arc draws.** The table of [B02] gives the true number. My estimate is six for the mouth, four for a brow and three for a lid in each style.

---

## Non-goals {#non-goals}

- **Lip movement with the narration.** The user: "Let's leave lip movement with the narration as a separate feature. I think it's a great idea, but let's get the rest of the support in first." It will use the same mouth family.
- **The extras.** Tears, sweat, a flush, hearts and stars for eyes, hats, glasses and hands are added shapes, not states of the four parts. They are the faces brief's second arc.
- **110 members, or 110 drawings.** Refused in the faces brief and still refused.
- **Expressions as poses in each member's file.** Rejected for [F07] and [F09]: a pose would drop the body's pose, and each member would need its own copy.
- **A small form that takes a pose.** It is the cast groundwork's, and this work does not wait on it.
- **Faces for the animals.** `cat` and the rest take the table's names later, drawn for each animal.

---

## Exit {#exit}

**An arc, `liven-face-expressions`.** Its work, in the order it has to land:

1. The table of [B02], shown to the user before anything is drawn.
2. The engine: a style's face set, a member's place for its face, the face and the head each set apart from the pose, amounts, sides and gaze, with `liven check` and `liven still` reading them.
3. Neomod's states and Tooled's, each on a sheet of every state and every named expression on several people, with the existing members upgraded and no frame differing.
4. The Inspector's Face section and the assistant's instructions.
5. The user's video: the king, the soldier and the Pythia given expressions, as the proof that it is useful.
