<!-- tug-brief: a9570cc1 -->
# Faster loading of skull movies

**Purpose:** Opening a movie that uses the skull, or any large member in depth, takes far too long: the Lit reel is about 22 s from open to its first picture. Make loading, and the first picture, fast.

---

## Purpose {#purpose}

The user: "Make liven file loading faster. Takes *way* too long now." The movies being worked on now are the creature work's, built on `reels/props/skull.toml`, an 8,314-line member in depth with lofted, wrapped and occluded meshes. The earlier load work (`spikes/load-memory/README.md`) was measured on the cast sheet, `spikes/target-frames/individual.liven`, and brought it to about 3.5 s; it never measured a skull movie.

---

## Evidence {#evidence}

All readings on 2026-12-17, on `24afdfb248`, by `liven timing <movie> --load` and `--at 0` from `.build/incremental/debug/liven` (the optimized file-by-file build).

**[F01] The skull movies are where loading is slow now.** Cold loads, wall then processor time:

| Movie | Load | `expand` |
|---|---|---|
| `reels/lit.liven` | 9,575 / 21,768 ms | 8,847 / 20,200 ms |
| `reels/skull-bench.liven` | 1,842 / 6,394 ms | 1,133 / 1,117 ms (sweep 601 / 4,937) |
| `notebooks/skull/07-muscles.liven` | 1,231–1,640 / 1,501–1,879 ms | 1,091–1,434 ms, wall equal to processor: one thread |
| `spikes/target-frames/individual.liven` | 4,287 / 16,086 ms | 688 / 6,053 ms |
| `notebooks/nose/12-six-settings.liven` | 89 / 84 ms | 59 / 56 ms |

**(verified)**

**[F02] One skull use spends about 1.4 s on one thread working out its kept `let`s on the tree.** `liven timing notebooks/skull/07-muscles.liven --load --bingo-calls`: 1,864,882 Bingo calls worked out and 16,216 answered from kept, 1,157 ms in calls, 1,045 of them in the file's own `fn`s (`fRh`, `pc`, `fdp`, `fw`, `ryt` and others, each called 17,000–60,000 times with no call answered from kept). A sample of the Lit reel's load puts about 3,150 of `CastMembers.expand`'s 3,800 samples under `Scope.keepingLets()`, nearly all of it in `Context.gathered` (`list(k, count, …)`), with the time in the tree's own costs: `Context.value`, retain and release, `Bingo.Value` copies, array copies and dictionary finds. **(verified)**

**[F03] Every use of the skull works its kept `let`s out again, though they come out the same.** A use's table of kept `let`s is looked up under one key (`CastMemberFile.swift`, about line 1015): the filled program's key, every beat's value and the light's mark. A use in another shot reads its own markers' times and possibly its own light, and a use with another `with` fills another program, so the Lit reel's seven `human` uses in six shots make seven tables. None of the skull's `let`s or `fn`s reads a beat, `light_` or time, and none reads `$finish`, `$skin_scatter`, `$occlusion`, `$muscles`, `$eye_bare` or `$brow_skin` (grep of `reels/props/skull.toml`), so all seven tables come out identical. A copy of the reel with every skull use given one `with` loaded no faster (9,801 ms), which places the division in the beats and light of the key rather than the params. **(verified, the last cause by elimination: the per-shot beats are read from the code and its comment, not counted at run time)**

**[F04] The first picture builds every shot's meshes, not the shot on screen.** `liven timing reels/lit.liven --at 0`: 12,565 ms, of which `plan` is 12,463. With `--surfaces` the picture at t = 0, in the first shot, lists 362 surfaces of 2,741,438 triangles, the occlusion shot's skulls among them. `Scene.warmForms(at:)` (`Scene.swift:1252`) warms every key of `formPlaces` with no regard to which forms are drawn at `t`. **(verified)** Whether `workedOrder`'s draw order also visits forms not drawn at `t` was not read. **(not verified)**

**[F05] The first picture's time is occlusion, already across the cores.** A sample of the Lit reel's first picture puts about 4,200 of `Scene.plan`'s 4,840 samples under `Scene.sized` → `Scene.opened` → `Occlusion.open` → `MeshRays`. `Occlusion.open` already splits its vertices through `Wrap.across`. So the gain is in doing less of it, not in spreading it. **(verified)**

**[F06] Occlusion is already cached by content.** `OcclusionKey` (`Sources/LivenEngine/Occlusion.swift:281`) is made of `SurfaceDigest`s of the surface's positions, normals and each source, the owner, the reach, the ray count and the albedos. A result is one share a vertex. The other surface caches (`WrapKey`, `LandingKey`, `SheetCastKey`) are keyed by digests the same way. **(verified by reading)**

**[F07] `LoadMemory` already carries a load's kept work to the next load, within one process.** The expansion's memos (`CastMembers.ExpandMemos`, `kept` among them) are read through `behind`, the previous load's. A member's own text keys its work by `TextIDs`, which as read are ids handed out in the process, not digests, so nothing of it survives a relaunch as it stands. **(verified by reading; the `TextIDs` reading should be confirmed before relying on it)**

---

## Decisions {#decisions}

**[B01] A kept `let`'s value is shared by every use whose inputs to it are the same.** Its key is what the `let` reaches (`Program.reaches`): the values of the holes it reaches, the beats it reads, the light it reads, the lists it reads, the frame if it reads it, and the member's text. Not the whole filled program and every beat. A `let` that reads none of what differs between uses is worked out once for all of them. This is what removes [F03]'s seven-fold work, and it also lets `LoadMemory` keep more across an edit. What would revisit it: a `let` whose value depends on something its reach does not name, which would be a bug in `reaches` and is held by the same rule `LoadContext` already states.

**[B02] One use's kept `let`s are worked out across the cores, in waves by what they reach.** `let`s with no reach between them are worked out at once; the order is the reach graph's, not the names'. The values are the same as one thread's. The gain depends on how long the skull's chains of dependent `let`s are, which is measured in the arc.

**[B03] The kept pass runs through the flat program where it can.** `Bingo.Compiled` is extended from frame formulas to the pass that makes the kept table, yielding to the tree at anything it cannot do exactly, as it does today. Its values are held equal to the tree's by a test, as `BingoCompiledTests` holds the frame formulas'.

**[B04] A picture builds only the forms it draws.** `warmForms`, and the draw order where it visits forms, take the forms drawn at `t`: not in a shot that is not live, not left out, not hidden. Another shot's meshes are built when a picture of it is asked for. Every picture stays the picture it is drawn alone (the repo's rule); only when the work is done moves.

**[B05] Work that survives a relaunch is kept in a cache on disk, never in the movie.** The `.liven` file stays one TOML text file. The heavy work belongs to the member, which many movies share and which is edited outside the app, so it is kept by content where every movie, the app and the command all find it, and a change to its inputs is a miss rather than a stale read. A bundle format was considered and rejected ([Non-goals](#non-goals)).

**[B06] The cache is content-addressed and lives under `~/Library/Caches/Liven/<build>/`.** Every entry's key is a digest of everything it was worked out from, so no entry is ever invalidated, only missed. `<build>` names the engine build, so results from another build are never read. The debug and release apps share it unless the build differs.

**[B07] Occlusion is cached on disk first, then the kept `let` tables.** Occlusion is the larger cost ([F04], [F05]) and its key is already digests ([F06]). The kept tables come second: their key becomes [B01]'s key over a digest of the member's text in place of `TextIDs` ([F07]), and their values (`Bingo.Value`, numbers, points, lists and words) are written in a format of the cache's own. Other surface results (lofts, wraps, landings, sheet casts) are cached only where a reading after these shows they cost.

**[B08] The cache is held to a size, an age and its build.** At the app's launch and at the command's first write, folders of `~/Library/Caches/Liven/` named for another build are removed. Each entry is one file; a read sets its modification date, which is its last use. After a write takes the folder past its cap, 2 GB by default, the least recently used entries are removed until it stands at three quarters of the cap, and entries unused for 30 days are removed in the same sweep. The sweep runs off the main thread and never blocks a load. macOS may also empty `Caches` under disk pressure, which is harmless.

**[B09] The cache is safe for several processes at once.** The app, the command and the tests may share it. An entry is written to a temporary file in the same folder and renamed into place; a reader takes a missing, short or unreadable entry as a miss and works the value out. A sweep that finds a file gone goes on.

**[B10] The tests never use the user's cache.** A test run uses a cache folder of its own, or none, so a test's result never depends on what an earlier run left, and `LoadMemoryTests`' rule, a warm load equal to a cold one, extends to a load from the disk cache equal to one with none.

**[B11] The readings are recorded beside the earlier load work.** `spikes/load-memory/README.md` gains the skull movies as targets: the Lit reel and `notebooks/skull/07-muscles.liven`, each its cold load, its phases and its first picture, before the arc and at its end, and a reopen from the disk cache.

---

## Open Questions {#open-questions}

- **How much [B02] and [B03] buy on the skull.** Both depend on the shape of the skull's `let`s, the length of its chains and how much of the pass the flat program can take. The arc measures each after [B01] and keeps or drops it by the reading.
- **Whether the cap and age should be a setting.** 2 GB and 30 days are defaults chosen here, not from a measurement of how large a working set of skull movies is. The arc reads the cache's size after opening the creature work's movies and says whether the default holds.

---

## Non-goals {#non-goals}

- **A bundle format for `.liven`.** Rejected: the work is the member's and shared across movies, the file is edited by the user, the assistant, `liven upgrade` and git without the app, so a bundle's saved data would have to be checked by digest anyway, and a directory in place of a text file reaches `SceneFile`, `refer`, Save As, drafts, watching, the document type and `vids`.
- **The cast sheet's load.** `spikes/target-frames/individual.liven`'s 4.3 s is the earlier arcs' subject; this work may move it and does not aim at it.
- **`reels/skull-bench.liven`'s sweep** (4.9 s of processor time). A cost of its own, measured here and left.
- **Changing how occlusion is cast.** [B04] and [B07] do less of it; the casting itself stays as it is.

---

## Exit {#exit}

One arc. Its steps, in order:

1. Record the baseline readings ([B11]).
2. Key kept `let`s by what each reads ([B01]); read the Lit reel's `expand` again.
3. Warm only the forms drawn at `t` ([B04]); read the first picture again.
4. Work one use's `let`s in waves across the cores ([B02]); keep it by the reading.
5. Run the kept pass flat ([B03]); keep it by the reading.
6. The disk cache: its folder, build cleanup, cap, age and atomic writes ([B06], [B08], [B09], [B10]), with occlusion its first entry ([B07]).
7. The kept `let` tables in the disk cache ([B07]).
8. Record the end readings, a reopen from the cache among them, and run `./check-tests` and `./check-looks`.
