<!-- tug-brief: b2101a67 -->
# A build identity for each Liven variant

**Purpose:** The debug and the release Liven are the same app to macOS: one bundle id, one name, one icon. Each variant should be its own app, as Tug's variants are, with the release app named Liven under the current icon and the debug app named Liven-debug under a black-and-white one.

---

## Purpose {#purpose}

The user's request: "The infrastructure of the Liven app must be made similar to what we do in Tug, where each build variant gets its own bundle ID. The app names need to be updated too, so that the release app is Liven and maintains the current app icon. The debug app gets renamed to Liven-debug, and needs a new B+W version of the app icon."

Today a debug Liven and a release Liven can stand side by side only because they are built into two folders. macOS cannot tell them apart: they share settings, a Dock identity, a row in System Settings and the ownership of the `.liven` type, and nothing on screen says which one is in front.

---

## Evidence {#evidence}

**[F01] Both Liven bundles carry one identity.** `build` writes `com.kocienda.liven` and the executable name `Liven` into every bundle with a `sed` over `App/Info.plist`, whatever the configuration. `App/Info.plist` hard-codes `CFBundleName` and `CFBundleDisplayName` as `Liven` and `CFBundleIconFile` as `AppIcon`. `Liven.xcodeproj` sets `PRODUCT_BUNDLE_IDENTIFIER = com.kocienda.liven` and `PRODUCT_NAME = Liven` in both its Debug and Release configurations. **(verified)**

**[F02] The two bundles differ only by folder.** The `Justfile` puts the release bundle at `./Liven.app` and the debug one at `.build/Debug/Liven.app`. `build` and the `Justfile`'s `_quit` find a running Liven by `pgrep -x Liven` and then by the folder its executable runs from, and both say in their comments that this is because the bundle id is shared. **(verified)**

**[F03] Tug computes an identity from the profile and the branch, in one place.** `/u/src/tug/tugrust/scripts/bundle-id-from-cwd.sh` and `product-name-from-cwd.sh` map (profile, branch) to a bundle id and a product name: `dev.tugapp.app` and `Tug` for release on `main`, `dev.tugapp.app.debug` and `Tug-debug` for debug on `main`, and `<profile>-<slug>` forms for other branches. Tug's `Justfile` recipes ask these scripts and spell no id themselves. **(verified)**

**[F04] Tug stamps the identity into the built bundle.** The recipe exports `TUG_PRODUCT_NAME`, which the project reads as `PRODUCT_NAME`, so the app file and the executable take the variant's name. `assign-bundle-id.sh` then writes `CFBundleIdentifier`, `CFBundleName` and `CFBundleDisplayName` into the built `Info.plist` before signing. Its comments say why both name keys: System Settings lists apps by `CFBundleName`, and variants with one name are indistinguishable rows. **(verified)**

**[F05] Tug's debug icon is chosen per configuration and is black and white.** `Tug.xcodeproj` sets `ASSETCATALOG_COMPILER_APPICON_NAME = DevAppIcon` for Debug and `AppIcon` for Release. `/u/src/tug/resources/AppIcon-dev-1024b.png` is the release mark in black on white. **(verified)**

**[F06] Liven's icon is a scene Liven draws.** `Scripts/make-icon.sh` draws frame 0 of `App/icon.toml` with `liven still` and packs it as `App/AppIcon.icns`. The scene is a dark plate and five tiles, each a role of the scene's own palette (`plate`, `t1` to `t5`). **(verified)**

**[F07] A gray version of the icon reads well on an even ramp.** A copy of `App/icon.toml` with the palette set to plate `#161616` and tiles `#3d3d3d`, `#666666`, `#909090`, `#c0c0c0`, `#f2f2f2` was drawn with the bundled `liven` and looked at: every tile stands apart from its neighbors. The tiles' true luminance was worked out by hand and not drawn; it puts the purple and the pink tiles at about 85 and 104 of 255, close enough that they would nearly merge. **(the ramp verified by eye; the luminance figures computed, not drawn)**

**[F08] The app's settings follow the bundle id; its other data does not.** The app reads `UserDefaults.standard`, which macOS keys on the bundle id. `Drafts` and `TranscriptStore` hard-code the folder `Application Support/Liven`, and `ClaudeCode` hard-codes the same name for its working folder and its temporary folder. `Keychain.service` is the literal `com.kocienda.liven.anthropic-api`. **(verified)**

**[F09] The `.liven` type is exported and owned by every bundle.** `App/Info.plist` declares `com.kocienda.liven-scene` under `UTExportedTypeDeclarations` and claims it with `LSHandlerRank` `Owner`. Two apps with different bundle ids built from this plist would both export and own the type. That LaunchServices then picks one unpredictably is my understanding of its behavior, not something tested here. **(the plist verified; the consequence inferred)**

**[F10] A worktree's Liven shares the user's bundle id.** Recorded in this project's memory from earlier work: System Events addressed the wrong app when a worktree Liven and the user's own were both running. **(recorded earlier, not reproduced now)**

---

## Decisions {#decisions}

**[B01] There are two identities, chosen by the profile alone.** The release identity is bundle id `com.kocienda.liven`, app `Liven.app`, executable `Liven`, icon `AppIcon`. The debug identity is `com.kocienda.liven.debug`, `Liven-debug.app`, executable `Liven-debug`, icon `AppIcon-debug`. The user chose the two `main` identities now and left Tug's branch-slug rows for later, so the branch plays no part.

**[B02] The default `./build` is the release identity.** `./build` (optimized, incremental) and `./build --full` both build Liven; only `./build --debug` builds Liven-debug. The user's call: the everyday optimized build is the app they use.

**[B03] The mapping lives in one script that everything else asks.** A script under `Scripts/` takes a profile and answers the bundle id, the product name and the icon name. `build` and the `Justfile` read it and spell no id or name of their own. This is Tug's shape [F03], kept even at two rows so the branch rows have one place to be added.

**[B04] `build` stamps the whole identity into the bundle.** It names the bundle and the executable from the identity and fills the bundle id, both name keys and the icon file into `Info.plist`, which reads them from placeholders (`$(PRODUCT_NAME)` for the names, a build setting for the icon). The menu bar and the About panel of the debug app then say Liven-debug, as Tug's do [F04]. The release bundle stays at `./Liven.app` and the debug bundle at `.build/Debug/`, under its new name.

**[B05] The Xcode project carries the same two identities as static settings.** Its Debug configuration is Liven-debug with the debug id and icon, its Release configuration is unchanged, and `AppIcon-debug.icns` joins its resources. No build phase is needed: with no branch in the mapping, a configuration's settings say everything Tug's stamping script computes.

**[B06] The debug icon is the same scene on an even gray ramp.** A second icon scene beside `App/icon.toml` holds the same shapes with the palette of [F07], and `Scripts/make-icon.sh` packs it as `App/AppIcon-debug.icns`. An even ramp over true luminance, because luminance merges two tiles [F07]. The release icon and its scene are not touched.

**[B07] A running Liven is still found by its folder as well as its name.** `build` and `_quit` match the variant's executable name and keep the check on the executable's folder. A worktree's debug build has the same identity as the main checkout's [B01], so the name alone would quit the wrong one [F10].

**[B08] Only the release app exports and owns the `.liven` type.** Liven-debug declares `com.kocienda.liven-scene` as an imported type and claims it at rank `Alternate`, so a double-click on a scene opens Liven and the Finder's icon for it stays Liven's [F09]. This holds for a bundle from `build` and for one from Xcode's Debug configuration alike. Proposed by the model and not objected to.

**[B09] Each identity keeps its own settings and its own Application Support folder.** Settings split by themselves once the ids differ [F08]. The Application Support folder, and the temporary folder beside it, are named from the app's product name, so Liven-debug keeps drafts and transcripts under `Liven-debug/` and cannot touch the ones the user works with. The known cost: a scene opened in Liven-debug shows none of its transcript from Liven. The command-line `liven` and the tests keep reading `Liven/`. Proposed by the model and flagged to the user as the one to look at; not objected to.

**[B10] The API key's Keychain item is shared by both identities.** `Keychain.service` stays as it is [F08]. macOS will ask once for each identity to allow the read, which is less trouble than entering the key again in every variant. Proposed by the model and not objected to.

**[B11] A test holds the mapping, and the docs say it.** The two rows of [B01] and the stamped plist of a built bundle are asserted, as `/u/src/tug/tests/build-info/` asserts Tug's. `CLAUDE.md`'s entries for `build`, the `Justfile` and `App/` are brought up to date in the same work.

---

## Non-goals {#non-goals}

- **Branch-slug identities.** Tug's `<profile>-<slug>` rows for worktrees are left out by the user's choice. A worktree build takes the main identity of its profile, and [B07] is what keeps that safe.
- **A third identity for the full build.** Considered as the open question of whether the name Liven should be reserved for `--full`; the user chose one release identity for both optimized builds [B02].
- **Tug's stamping build phase and per-variant DerivedData.** Both exist in Tug because the identity there depends on the branch. With two static identities the project's own settings do the work [B05].
- **Per-instance data directories and an instance registry.** Tug's `instances/<id>/` layout and `tugtool host instance` serve many live copies; Liven needs only a folder per product name [B09].
- **Changing the release app's icon, id or data.** The release identity is exactly today's, so nothing the user has now moves.
- **A separate Keychain item per identity.** Rejected in [B10].

---

## Exit {#exit}

**An arc.** Its work, in the order that keeps each piece checkable:

- the mapping script [B03], with its test [B11];
- the placeholders in `App/Info.plist` and `build` stamping the identity, the type declaration of [B08] with it;
- the gray icon scene and `Scripts/make-icon.sh` packing both icons [B06];
- the `Justfile`'s bundle paths and `_quit` from the mapping [B07];
- the Xcode project's Debug settings and the new icon resource [B05];
- the Application Support folder named from the product name [B09], with the tests that assert `Liven/` kept true for the release name;
- `CLAUDE.md`.

The verdict is a debug and a release build standing side by side: two names in the Dock and the menu bar, two icons, two bundle ids read from the built plists, and a `.liven` file that opens in Liven. The frame gate is not at risk, since nothing in the engine changes, and `./check-frames` confirms it.
