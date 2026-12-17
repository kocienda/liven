<!-- tug-brief: 8cf997bf -->
# Collage: the image finder as a tool of its own

**Purpose:** Move `imagefind` out of Liven into its own private repository, renamed `collage`. Liven then calls it as an outside tool. In the same arc, collage gets image sources you can add and remove through configuration, and a strict policy that honors what each site and each image allows.

---

## Purpose {#purpose}

The user asked:

> Let's factor out the `imagefind` command. Let's give it its own repository. Let's rename it too. I suggest the name `collage`. As we do so, let's build in support for searching publicly accessible sources with a strict policy to honor robots.txt and other licenses and restrictions that are imposed by the site and on individual images. Additionally, let's build in support to do paid searches with these services like Kagi that have API keys. So I want to plug in new image search at will adding them and removing them as the local configuration changes.
>
> First, let's just get this project off into its own separate repository, and then let's update the local sources here to call on this new program.

Later in the conversation the user settled three more things:

- the repository is private;
- the user's configuration lives in `~/.config/collage/`;
- the `.secrets` file moves with the tool, since nothing else in Liven needs it.

The user also asked for this to be one brief carrying one arc.

---

## Evidence {#evidence}

**[F01] `imagefind` is already a package of its own.** `Tools/imagefind/` has its own `Package.swift`, a library `ImageFindKit` (13 files), the executable `imagefind`, and `ImageFindKitTests` with saved pages as fixtures. That's about 1,800 lines, built on Apple's frameworks with nothing downloaded. **(verified)**

**[F02] Its history is two commits:** `dabb87da` and `3c5cdca9`, both under `Tools/imagefind/`. **(verified, `git log -- Tools/imagefind`)**

**[F03] It already has more than the request assumes.**
- `Search.sourceNames` lists `kagi`, `commons`, `wellcome`, `loc`, `vecteezy`, `depositphotos`, `brave-api`, `google-cse` and `web`, with `loc` and `web` off unless asked for.
- Three of those are keyed services: `KAGI_API_KEY`, `BRAVE_SEARCH_API_KEY`, and `GOOGLE_CSE_KEY` with `GOOGLE_CSE_ID`.
- `Robots.swift` already enforces `robots.txt`, including crawl delays.
- `Blocklist.builtIn` bars some domains (`eyewiki.org` among them).

What it lacks: the source list is fixed in code, and nothing reads an image's own license or a page's `noai` signals. **(verified, `Sources/ImageFindKit/Search.swift`, `Robots.swift`, `main.swift`)**

**[F04] Keys come from a `.secrets` file found by walking up from the current folder.** `Secrets.find(from:)` does that walk, and the environment wins over the file. Liven's root `.secrets` holds one key, `KAGI_API_KEY`, and `.gitignore` line 20 ignores it. Nothing in Liven's own sources reads it. Once the tool lives in another checkout, walking up from Liven's root would no longer find a key kept beside the tool. **(verified)**

**[F05] Where Liven names the tool:**
- the `Justfile` recipes `imagefind` and `test-imagefind`, near line 195;
- `CLAUDE.md`'s `Tools/imagefind/` entry and the `parts/` entry's "fetched with `just imagefind`";
- `parts/tools.md`, "Photographs and the web";
- `parts/steps/gather.md`, `parts/steps/map.md` and `parts/README.md`.

`parts/nose.md` mentions it in a dated log line, which records the past. **(verified, grep)**

**[F06] The names are free:** there is no `~/Mounts/u/src/collage` and no GitHub repository `kocienda/collage`. **(verified)**

**[F07] `vids` already finds Liven the same way this brief has Liven find collage:** an environment variable (`LIVEN_REPO`) with a fixed fallback path. **(verified, `CLAUDE.md`)**

---

## Decisions {#decisions}

**[B01] The repository is `~/Mounts/u/src/collage`, private on GitHub, with its history kept.** It is made with `git subtree split --prefix Tools/imagefind`, so `dabb87da` and `3c5cdca9` come with it. Creating the GitHub repository and pushing to it are outward acts, done only when the user says so in the session that does them.

**[B02] It is renamed whole.** The package, product and executable become `collage`, the library becomes `CollageKit`, and the tests become `CollageKitTests`. The usage text, the error prefix and the User-Agent all say `collage`. Liven keeps no `imagefind` alias: one name, used everywhere.

**[B03] It keeps Liven's rules for code.** Swift on Apple's frameworks only, nothing downloaded to build it, no Python.

**[B04] Keys live in `~/.config/collage/secrets`, and Liven's `.secrets` goes away.** The file keeps the same `NAME=value` format, is readable by the owner alone, and the environment still wins over it. The one key in Liven's `.secrets` moves there. Then Liven's `.secrets` and its `.gitignore` lines are removed. collage no longer walks up from the current folder to find keys, so a key's location no longer depends on where the command runs. collage's own `.gitignore` ignores `.secrets` anyway, as a guard.

**[B05] Liven calls collage as an outside tool.**
- `just collage …` builds and runs the checkout named by `COLLAGE_REPO`, or else `../collage` beside this checkout, as `vids` finds Liven [F07].
  - *Resolved in the arc:* "beside this checkout" means beside Liven's **main** checkout, found through git's common directory (`Scripts/collage.sh`), not beside the folder the command runs in. From an arc's worktree, `.tug/worktrees/<name>/../collage` would name another Liven worktree, or the worktree itself when the arc is called `collage`. The script also checks that the folder holds collage's `Package.swift` before it builds anything.
- If neither is there, it stops with one line naming where it looked.
- `just test-collage` runs collage's own tests.
- `Tools/imagefind/` and the `imagefind` and `test-imagefind` recipes are deleted.
- The documents in [F05] say `collage` in the same change.
- The rules in `parts/tools.md` stay as they are, only renamed: photographs only through this tool, queries written down before a paid run, no workarounds.
- `parts/nose.md`'s dated log line stays as it was written.

**[B06] Every source is a provider behind one Swift protocol.** A provider has:
- a name;
- a kind, `open` or `keyed`;
- the key names it needs;
- a call that turns a query into candidates.

Today's sources move under the protocol unchanged. Adding a provider means one file plus one line in the code's list. Which providers run, and their defaults, comes from configuration [B07], never from editing the code.

**[B07] Configuration is TOML.**
- `~/.config/collage/config.toml` sets which providers are on and the default flags.
- An optional project file, `.collage.toml` in the current folder or above it, lays its values over the user's.
- A config names a key's variable and never holds a key.
- A keyed provider whose key is missing turns itself off and says so in the run's report.
- `collage providers` prints each provider: its kind, and whether it is on, off, or missing a key.
- collage has its own small TOML reader for this. Liven's reader is internal to Liven, and pulling in a package is ruled out by [B03].

**[B08] A policy gate runs on every candidate before any image bytes are fetched.** For each site:
- `robots.txt`, as today;
- the `noai` and `noimageai` directives in a page's meta robots tag and in `X-Robots-Tag` headers;
- the TDM reservation protocol (`tdm-reservation`, by header or by `/.well-known/tdmrep.json`);
- a list of sites whose terms bar this kind of use. The list ships with the tool and the user can add to it. It replaces `Blocklist.builtIn`.

For each image, the gate reads the license from the provider's metadata where there is any (Commons, Openverse and the museum APIs give it), and otherwise from the file's IPTC or XMP `UsageTerms` and `WebStatement`. Each refusal is named in the report with its reason. The tool still never retries, never waits, and never poses as a browser.

How the gate reads the cases this decision did not spell out (settled while building it):
- The TDM file is read for the image's own host, unless a search engine's proxy relays the image, and for its page's host. A TDM file that cannot be read (a server error, a stall) refuses that host's images, as an unreadable `robots.txt` does: the reservation is unknown, so it is honored.
- A candidate's page is read for its directives when `robots.txt` lets the page be read. A page that cannot be read refuses nothing, since it has stated nothing.
- The image's own response is gated on its `X-Robots-Tag` and `tdm-reservation` headers before any of its body is read.
- A site on the barring list is never asked, by the gate or by anything else: its `robots.txt`, TDM file and pages are not read, so it states nothing, and an image of a `refuses` site relayed by a search engine's proxy is used, as the list says (settled at the audit).
- The shipped list is `Resources/barred-sites.txt`, each site `terms` (never used however reached) or `refuses` (never asked). A user adds to it in `~/.config/collage/barred-sites.txt`, written the same way.

**[B09] `--purpose` decides what a known license must allow.**
- `measure`, the default: what `parts/tools.md` allows today. Any license is fine, because the image is looked at, kept in `scratch/` and deleted.
- `reuse`: keeps only images whose license is known and compatible with MIT. No non-commercial, no share-alike, no all-rights-reserved, and no unknown. This is the license rule Liven itself is held to.
  - Compatible with MIT is read as CC0, public domain, CC BY, and a collection's statement that it knows of no restriction (the Library of Congress's "No known restrictions on publication"). CC BY asks for credit, and the manifest records the license and source that give it.
  - A license the source states that forbids the purpose skips the candidate before any request. An image whose source states none is fetched, then read for its file's license, and set aside unwritten if that license does not allow the purpose.

In both modes, every image's license and source (known or `unknown`) is written into `manifest.md` and `manifest.json`.

**[B10] Open providers are added where licenses are clean.** At least Openverse, plus museum and library collections with public APIs that state each image's license (the Smithsonian's open access and the Met's among them). These are what `--purpose reuse` relies on.

*Settled in the arc (2026-12-17):* the first set is the Art Institute of Chicago, the Cleveland Museum of Art and the Metropolitan Museum of Art, each asked with no key, each stating per image whether it is public domain and releasing those works as CC0, and each with a `robots.txt` that allows the API and the images. Openverse and the Smithsonian are not added, though this decision named both: Openverse's `robots.txt` disallows `/v1/images/` to every agent, and the Smithsonian's API answers but its image host, `ids.si.edu`, disallows every agent its `robots.txt` does not name. Collage obeys `robots.txt` [B08], and that rule is the purpose this one serves, so both are named in every run's report as not asked, with why. A work the museum holds in copyright is kept as a candidate, its license stated as reserved, so a run for measuring may still look at it and `--purpose reuse` sets it aside.

---

## Open Questions {#open-questions}

- Which museum APIs make the first set beyond Openverse. The arc chooses by which ones state a license for each image and need no key, or a free one.

---

## Non-goals {#non-goals}

- **No `imagefind` alias in Liven.** Two names for one tool is what the rename exists to end.
- **No change to the photograph rule in `parts/tools.md`.** What a part may fetch and keep stays the same; only the tool's name changes.
- **No browser, no headless fetch, no retries.** Collage's strictness is the point of it.
- **Not three briefs.** The user chose one brief and one arc, to save the overhead. The move lands first inside the arc, and the provider and policy work follows it.
- **No dependency on Liven or Tug.** Collage stands alone, so any project can call it.

---

## Exit {#exit}

**One arc, `collage`.** Its work runs in this order:

1. **Split.** Run `git subtree split --prefix Tools/imagefind`, push it into the new `~/Mounts/u/src/collage`, and rename it whole [B02]. Its tests must pass there before anything in Liven changes.
2. **Keys.** Move the key to `~/.config/collage/secrets` [B04], and remove Liven's `.secrets` and its `.gitignore` lines.
3. **Liven.** Add `just collage` and `just test-collage` [B05], delete `Tools/imagefind/` and its recipes, and update the documents in [F05]. Check by running `just collage --help` from Liven's root, and with `COLLAGE_REPO` pointed somewhere else.
4. **Providers and configuration** [B06], [B07], with `collage providers`.
5. **The policy gate and `--purpose`** [B08], [B09], tested against saved headers, pages and image metadata with no network, as the parser tests are today.
6. **New open providers** [B10].

Steps 1 to 3 touch two checkouts: the arc's worktree for Liven, and `~/Mounts/u/src/collage` for the tool. Collage's commits are made in its own repository. Creating the GitHub repository and pushing wait for the user's go [B01].
