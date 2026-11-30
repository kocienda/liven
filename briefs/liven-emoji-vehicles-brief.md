<!-- tug-brief: 4d81d6b0 -->
# Emoji cast: vehicles

**Purpose:** The built-in cast has one thing that travels, the `rocket`. The emoji milestone names 62 more, by road, rail, water and air, and a vehicle that crosses a frame has to roll without sliding.

---

## Purpose {#purpose}

The fourth of the sixteen briefs that break the emoji milestone (m2 of `notes/complete-cast-milestones.md`) down by topic, as the user asked. It holds the vehicles and the things of the roadside and the track.

---

## Evidence {#evidence}

**[F01] The topic is 63 members in three emoji subgroups.** Read from `notes/ccm/registry.tsv` at CCM 0.4: transport-ground 43, transport-water 10, transport-air 10. **(verified)** At CCM 0.5, after the naming pass, the topic is 62 members.

**[F02] The cast holds one of them.** `rocket` is a Sign drawn heading up and to the right, with the parts `mark` and `flame` and the gesture `flicker` (`briefs/liven-rigged-cast-brief.md` [B11]). `traffic-light` is already counted an m2 member. **(verified)**

**[F03] An animal that walks carries a stride, so its feet do not slide.** The horse of `Examples/animals.liven` is carried at its walk's `stride` per `span`; `CastRigTests` rows hold `strides`. Nothing of the kind exists for a wheel. **(verified by reading `Tests/LivenKitTests/CastRigTests.swift`)**

**[F04] The names below are the registry's at CCM 0.5.** The naming pass of `notes/ccm/renames-0.5.md` gave each member the cast's own word, merged near-duplicates and cut what no scene uses: `tram-car` is a variant of `tram`, and the others named here keep theirs. **(verified)**

**[F05] Variants that land here.** Four vehicles "oncoming", seen from the front (`bus`, `car`, `police-car`, `taxi`); `airplane` arriving and departing; `traffic-light` on its side; `wheelchair` motorized; `bullet-train` with a rounder nose. **(verified in `notes/ccm/xref-m2-emoji.tsv`)**

---

## Decisions {#decisions}

**[B01] The members are this topic's m2 rows of `notes/ccm/registry.tsv`.** The lists in [B05] are the registry's at CCM 0.5, after the naming pass of `notes/ccm/renames-0.5.md`; a member the pass merged or cut is not drawn.

**[B02] Each member is drawn in all three styles under one name, by the rules the m1 cast was drawn by**: `briefs/liven-rigged-cast-brief.md` [B03], [B12] as revised, [B16] and [B18]. The batch size is the one the pilot of `briefs/liven-emoji-food-brief.md` [B04] sets.

**[B03] A vehicle is a new kind, Vehicle, in a new category, `vehicles`.** Its standard parts are `body`, `wheel-front`, `wheel-back` and `window`, with a gesture `roll` that turns the wheels once, and a `stride`, the ground one turn covers, so a scene carries it without sliding as it carries the horse. A boat has `body` and `sail` or `wake` and the gesture `bob`; an aircraft has `body` and `propeller` or `rotor` and the gesture `spin`. `briefs/liven-rigged-cast-brief.md` [B04] allows a sixth kind where a class of several members fits none, and about fifty members fit none. The first batch settles the kind's names on its own members and shows the contract rows before drawing.

**[B04] Every vehicle is drawn side-on, standing level on one ground line, and faces the same way.** The way is the one the cast's walking animals face, read from `horse` by the first batch, so a car and a horse cross a frame together. A scene turns one round with a flipped `scale`. `rocket` keeps its heading.

**[B05] Three batches, one arc each, opened on this brief.**

| Arc | Members |
|---|---|
| `liven-emoji-road` (22) | `bus`, `trolleybus`, `minibus`, `ambulance`, `fire-truck`, `police-car`, `taxi`, `car`, `suv`, `pickup-truck`, `delivery-truck`, `semi-truck`, `tractor`, `race-car`, `motorcycle`, `scooter`, `wheelchair`, `auto-rickshaw`, `bicycle`, `kick-scooter`, `skateboard`, `roller-skate` |
| `liven-emoji-rail` (20) | `locomotive`, `railway-car`, `bullet-train`, `train`, `metro`, `light-rail`, `station`, `tram`, `monorail`, `cog-railway`, `bus-stop`, `highway`, `railroad-track`, `oil-drum`, `gas-pump`, `wheel`, `police-light`, `traffic-light`, `stop-sign`, `barricade` |
| `liven-emoji-sea-and-air` (20) | `lighthouse`, `anchor`, `life-ring`, `sailboat`, `canoe`, `speedboat`, `cruise-ship`, `ferry`, `motorboat`, `ship`, `airplane`, `small-airplane`, `parachute`, `seat`, `helicopter`, `suspension-railway`, `gondola`, `cable-car`, `satellite`, `ufo` |

The things that are not vehicles (`station`, `bus-stop`, `stop-sign`, `gas-pump`, `lighthouse`, `anchor`) are Signs in `vehicles` or `places` as `registry.tsv` says. The batches run one at a time within this brief.

**[B06] A vehicle is told from its neighbors by one feature, written down before it is drawn.** The road batch holds fourteen boxes on wheels. `ambulance` has its cross and light bar, `fire-truck` its ladder, `taxi` its roof sign, `police-car` its light bar, `pickup-truck` its open bed, `tractor` its great back wheel. A batch looks at its members side by side at 64 px before it shows them, since that is where they merge.

**[B07] "Oncoming" is left as a recorded variant with nothing drawn.** A front view is a second drawing a member in three styles, four times, for a view a scene rarely wants. `airplane` gets the poses `climb` and `descend`, a tilt of the whole. `traffic-light` gets a pose a lamp (`stop`, `wait`, `go`), which no emoji asks for and every scene with one will.

**[B08] Each batch ends as an m1 batch did.** Every member passes `liven check` alone in each of its forms in all three styles, the cast's tests are green, and `./check-frames` prints `1149 frames, 0 differ`.

---

## Open Questions {#open-questions}

- **Whether a wheel's stride needs anything of the engine.** [B03] assumes a `stride` on a `roll` works as it does on a `walk`. The first batch checks by carrying `car` across a frame; if it does not, the change is small and is made there, and the brief is brought up to date.
- **How many of the eleven rail members survive the list pass.** If few, `liven-emoji-rail` and `liven-emoji-road` are recut.

---

## Non-goals {#non-goals}

- **Drivers and passengers.** A vehicle is drawn empty. A person riding one is `briefs/liven-emoji-people-brief.md`'s `cyclist` or a scene's own group.
- **SF Symbols' 200 dashboard lights and car views**, which are m4.
- **Perspective or three-quarter views.** Side-on is the cast's view of a thing that moves along a line.

---

## Exit {#exit}

**Three arcs, the first `liven-emoji-road`**, each walking a batch as `briefs/liven-emoji-food-brief.md`'s Exit describes. The first arc also adds the Vehicle kind to the contract and to `docs/liven.md`'s rig table, and an example scene of a car and a bicycle crossing a frame.
