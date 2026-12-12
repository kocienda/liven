<!-- tug-brief: f8ee89f5 -->
# A face's worth of carriers on one surface

**Purpose:** A lofted mesh may carry its regions by at most 16 parts. A face's skin is one surface moved by about 30, so the skin cannot follow every point its muscles move.

---

## Purpose {#purpose}

`#skin` builds a person's skin as one loft in `reels/props/skull.toml`, each region of it carried by a part a muscle moves (`notes/liven-method.md`, `#skin`, "THE PLAN" and "PHASE 1, THE TRIAL"). Phase 1 was a gate: prove the means on a bare skin before any feature is drawn, and send any engine gap to a brief and an arc, never to a workaround in the model. The means works. The one gap is the count of carriers.

---

## Evidence {#evidence}

**[F01] The trial skin uses all 16 carriers and is short 14.** — `reels/props/skull.toml`'s mesh `skin` is carried by the jaw, `lip-u`, `lip-l`, the two corners, the two cheeks' middles, the brows' six points, the two upper lids' caps and one still part for the held places: 16. Not carried, each a point the skull already moves by number (`reels/skull-pose-points.txt`): the two lower lids, the lips' four quarter points and four end points, the nostrils' two wings and the chin's two pads. That is 30, before the ears' lobes or any fold of phase 4. **(verified: counted in the file; the 37 skin points are 16 free, 12 loose and 9 held)**

**[F02] The lack is seen.** — In `reels/out/skin-trial-mouth.png` a lowered corner parts from a lower lip carried only at its middle; in the first draw of the brows, two carried points a side and no middle stood a raised brow as a zigzag. **(verified by drawing)**

**[F03] The limit is one number.** — `SurfaceBones.mostCarriers` (`Sources/LivenEngine/SurfaceBones.swift`) is 16, refused above it there, in `CarriedRegionSpec` (`Sources/LivenEngine/CarriedRegions.swift`) and where a member's regions are gathered (`Sources/LivenKit/CarriedRegions.swift`). A vertex keeps four shares, each naming its carrier by a byte (`CarriedShare.index`, `uchar4` in `Shaders.swift`), and the carriers reach `surface_carried_vertex` as a run of `SurfaceCarrier` rows, 32 bytes each, handed by `setVertexBytes` in `PaintPicture.swift`. Nothing is a fixed array of 16. **(verified by reading)**

**[F04] `setVertexBytes` takes up to 4 KB.** — 64 rows are 2 KB and fit as written; more would want a buffer. **(the 4 KB figure is Metal's documented limit, not measured here)**

**[F05] A carried surface is cheap.** — The trial skin, 16 carriers, paints in about 3 ms a frame at 800 px with three pulls moving, against 10 to 13 ms for the muscled skull. **(verified with `liven timing`)**

---

## Decisions {#decisions}

**[B01] A mesh carries regions by at most 64 parts.** A face needs about 30 and phase 4 will add some; 64 doubles that, fits `setVertexBytes` with no new buffer ([F04]) and stays inside the byte a share names its carrier by. A vertex still goes with at most four.

**[B02] Nothing else of a carried region changes.** How shares are worked, how overlapping regions divide, and a region's keys stay as they are; the trial found no fault in them. A mesh's 16 joints (`SurfaceBones.most`) stay 16.

**[B03] The proof is a fixture with more than 16 carriers, drawn.** A surface carried by, say, 24 parts, each moving its own region, held by a test that each region goes with its own carrier, and the existing refusal tests moved to the new number. The reference (`docs/liven.md`, "A carried region") and `CLAUDE.md` say the new number.

---

## Non-goals {#non-goals}

- **A precedence among overlapping regions.** Considered when the jaw's blanket region halved the lips'; answered in the model by ending the jaw's region under the lip, which is also truer to a face.
- **More than four carriers a vertex.** Nothing in the trial asked for it.
- **A workaround in the model**, such as splitting the skin into two meshes that meet: it is one surface by decision.

---

## Exit {#exit}

**An arc.** Raise `SurfaceBones.mostCarriers` to 64 and the messages and tests that state it; confirm the painter hands that many rows whole; add the fixture of [B03] with its test; update `docs/liven.md` and `CLAUDE.md`; `./check-tests` and `./check-looks`, with no look differing.
