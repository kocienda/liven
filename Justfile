# Liven development commands
#
# The front door, not the machinery: `./build`, `./check-looks` and `Scripts/make-icon.sh` stay the
# scripts that do the work, each saying in its own head what it does, and a recipe here only names one. `just` lists
# them.

[private]
default:
    @just --list

# Build Liven.app (or, with `--debug`, Liven-debug.app) and liven, incrementally; relaunch the app if it runs from this bundle (`--full`, `--debug`, `--no-launch`, `--out`).
[group('build')]
build *ARGS:
    ./build {{ARGS}}

# Build the release app, optimized file by file, as Xcode's Release builds it.
[group('build')]
build-full:
    ./build --full

# The bundled liven finds the engine's resources beside it, in `Contents/Resources`, so it is the one to run.
# Run the liven of the last build (`just liven check Examples/hello.toml`).
[positional-arguments]
[group('build')]
liven *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    bin="{{RELEASE_APP}}/Contents/Resources/liven"
    [ -x "$bin" ] || { echo "liven: not built at $bin; run 'just build' first" >&2; exit 1; }
    exec "$bin" "$@"

# Two apps, so a debug and a release Liven stand side by side: Liven, the release, in the checkout's root, where
# `./build` writes by default and the bundled `liven` above runs from, and Liven-debug in the build folder, out of
# the way. What each is called is Scripts/build-identity.sh's to say, and no recipe here spells a name: the bundle
# is `<product name>.app` and its process the product name. Each app recipe builds without launching and then
# launches through its launch recipe, which quits the app running from that bundle first, so a recipe never leaves
# two of the same build open.
DEBUG_NAME := `Scripts/build-identity.sh debug product-name`
RELEASE_NAME := `Scripts/build-identity.sh release product-name`
DEBUG_APP := ".build/Debug/" + DEBUG_NAME + ".app"
RELEASE_APP := RELEASE_NAME + ".app"

# Build Liven optimized but incrementally, the everyday build, and open it.
[group('app')]
app:
    ./build --no-launch
    @just _relaunch {{RELEASE_APP}} {{RELEASE_NAME}}

# Build Liven-debug (unoptimized, quickest to compile) in the build folder and open it.
[group('app')]
app-debug:
    ./build --debug --no-launch --out {{DEBUG_APP}}
    @just _relaunch {{DEBUG_APP}} {{DEBUG_NAME}}

# Build Liven, optimized file by file, as Xcode's Release builds it, and open it.
[group('app')]
app-release:
    ./build --full --no-launch
    @just _relaunch {{RELEASE_APP}} {{RELEASE_NAME}}

# Open Liven-debug without building, quitting the one running from its bundle first.
[group('app')]
launch-debug:
    @just _relaunch {{DEBUG_APP}} {{DEBUG_NAME}}

# Open Liven without building, quitting the one running from its bundle first.
[group('app')]
launch-release:
    @just _relaunch {{RELEASE_APP}} {{RELEASE_NAME}}

# Quit this checkout's Liven-debug and Liven.
[group('app')]
stop:
    @just _quit {{DEBUG_APP}} {{DEBUG_NAME}}
    @just _quit {{RELEASE_APP}} {{RELEASE_NAME}}

[private]
_relaunch APP NAME:
    #!/usr/bin/env bash
    set -euo pipefail
    [ -d "{{APP}}" ] || { echo "launch: {{APP}} is not built; run the app recipe for it first" >&2; exit 1; }
    just _quit "{{APP}}" "{{NAME}}"
    open -n "{{APP}}"

# The app running from a bundle is found by its process name and then by its executable's folder, as `./build`
# finds it, never by bundle id alone: the same build from another checkout or worktree has the same id and the
# same name, and is left alone. Idempotent.
[private]
_quit APP NAME:
    #!/usr/bin/env bash
    set -uo pipefail
    for pid in $(pgrep -x "{{NAME}}" 2>/dev/null); do
        exe="$(ps -o comm= -p "$pid" 2>/dev/null)"
        [ -n "$exe" ] && [ "$(dirname "$exe")" -ef "{{APP}}/Contents/MacOS" ] || continue
        echo "stop: quitting {{NAME}} (pid $pid) from {{APP}}"
        kill -TERM "$pid" 2>/dev/null || true
        i=0
        while kill -0 "$pid" 2>/dev/null; do
            i=$((i + 1))
            [ "$i" -ge 20 ] && { kill -KILL "$pid" 2>/dev/null || true; break; }
            sleep 0.25
        done
    done
    exit 0

# Every test target, UnderlingTests, LivenEngineTests, LivenKitTests, LivenAppTests and LivenShootTests, on several cores at once, built optimized in .build/incremental: about 40 s warm.
[group('test')]
test:
    @just _check-tests test

# The painter's and the math's tests.
[group('test')]
test-engine:
    @just _check-tests test-engine --filter '^LivenEngineTests\.'

# The movie language and TOML reader's tests.
[group('test')]
test-kit:
    @just _check-tests test-kit --filter '^LivenKitTests\.'

# The app's logic that needs no window.
[group('test')]
test-app:
    @just _check-tests test-app --filter '^LivenAppTests\.'

# Underling's tests.
[group('test')]
test-underling:
    @just _check-tests test-underling --filter '^UnderlingTests\.'

# The shoot's tests: the wire, the shoot file, the conductor and `liven shoot` against the fake subject.
[group('test')]
test-shoot:
    @just _check-tests test-shoot --filter '^LivenShootTests\.'

# `./check-tests` builds the tests once and runs them split across the performance cores, a test process a shard,
# printing XCTest's own line for each test. The run goes through `tugtool test run`, which passes the output through
# unchanged, keeps the exit status and records the run, so `tugtool test last --failures` names a red run's failures
# without a second run. With no tugtool that knows `test run` the bare script runs, unrecorded. `./check-tests
# --slowest` lists the tests that take the longest.
[private]
[positional-arguments]
_check-tests RECIPE *ARGS:
    #!/usr/bin/env bash
    shift
    bin="$(command -v tugtool 2>/dev/null || true)"
    if [ -z "$bin" ] || ! "$bin" test run --help >/dev/null 2>&1; then
        echo "[test] not recorded: no tugtool that knows test run" >&2
        exec ./check-tests "$@"
    fi
    exec "$bin" test run --suite {{RECIPE}} --kind swift --label {{RECIPE}} --needle "just {{RECIPE}}" -- ./check-tests "$@"

# The looks do not move: draw the reference pictures again and compare them by eye-level difference.
[group('test')]
looks *ARGS:
    ./check-looks {{ARGS}}

# Bingo is never slower: this checkout against the merge-base with main, a row a workload and a load, failing on any row past the noise (`Scripts/bench-bingo.sh`). Run it alone, after a change to any `Bingo*.swift`.
[group('test')]
bench-bingo *ARGS:
    Scripts/bench-bingo.sh {{ARGS}}

# The skull's skin holds what each part's quest passed on: its surfaces by measure and the eye by picture (notes/skin-run.md).
[group('test')]
skin:
    Scripts/check-skin.sh

# An arc's reel: draw its small movies' stills, render `reels/<arc>.liven` to the main checkout's `reels/out/<arc>.mp4` and write its sheet, so it outlives an arc's worktree.
[group('build')]
reel ARC:
    Scripts/make-reel.sh {{ARC}}

# A notebook's folios: draw each `notebooks/<book>/<nn>-<name>.liven`, or those named, into `notebooks/<book>/out/`, the index last (docs/folios.md).
[group('build')]
notebook BOOK *FOLIOS:
    Scripts/draw-notebook.sh {{BOOK}} {{FOLIOS}}

# Every lane runs even after one goes red, and the reds are named together at the end, so one red lane never hides
# the verdict of the next. Each lane is a unit on the call's block (declared in .tugtool/config.toml).
# The tests, then the looks.
[group('test')]
ci:
    #!/usr/bin/env bash
    report() { command -v tugtool >/dev/null 2>&1 && tugtool report unit "$@" >/dev/null 2>&1 || true; }
    lanes=(test looks)
    red=()
    report plan ci --unit lane --of "${lanes[@]}"
    for lane in "${lanes[@]}"; do
        report start ci "$lane"
        if just "$lane"; then report done ci "$lane" pass; else report done ci "$lane" fail; red+=("$lane"); fi
    done
    report finish ci
    if [ "${#red[@]}" -gt 0 ]; then
        echo "ci: red in ${red[*]} — tugtool test last --failures names a test's" >&2
        exit 1
    fi
    echo "ci: every lane green"

# Find and fetch reference photographs from across the open web into a scratch folder, with a manifest and a contact
# sheet (`just collage "dog nose close up profile" --out scratch/nose/photos`). collage is a tool of its own: the checkout
# COLLAGE_REPO names, else the `collage` installed on PATH, else the checkout beside Liven's; `--help` lists its flags.
[positional-arguments]
[group('generate')]
collage *ARGS:
    @Scripts/collage.sh run "$@"

# collage's own tests: its parsers against saved pages and its filters on generated pictures, with no network.
[group('test')]
test-collage:
    @Scripts/collage.sh test

# The parts chain's tools (parts/README.md): a rule of the chain that matters is a command here that fails. Its own
# package, Tools/parts/. `just parts lists nose` writes a part's traced contours into its maquette.
[positional-arguments]
[group('generate')]
parts *ARGS:
    #!/usr/bin/env bash
    set -euo pipefail
    source=$(Scripts/parts-digest.sh .)
    swift build --package-path Tools/parts -c release -q
    printf '%s\n' "$source" > Tools/parts/.build/release/parts.source
    [ $# -gt 0 ] || { echo "parts: built from source $source"; exit 0; }
    exec Tools/parts/.build/release/parts "$@"

# The parts tools' tests.
[group('test')]
test-parts:
    swift test --package-path Tools/parts

# Draw the app's, the debug app's and the scene files' icons from their scenes in App/.
[group('generate')]
icon:
    Scripts/make-icon.sh

# Remove SwiftPM's builds, the incremental one's scratch folder among them.
[group('clean')]
clean:
    swift package clean
    rm -rf .build/incremental

# Everything a build leaves: quits this checkout's apps, then removes .build (the debug bundle in it), the release
# bundle and Xcode's DerivedData/ here. The next build starts from nothing.
# Quit this checkout's Livens and remove every build, both bundles and DerivedData.
[group('clean')]
clean-all: stop
    rm -rf .build {{RELEASE_APP}} DerivedData
