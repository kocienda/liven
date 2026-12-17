#!/usr/bin/env bash
# Run collage, the image finder, which lives in a repository of its own. `run` uses, in order: the checkout
# `COLLAGE_REPO` names, built and run (for working on collage itself); the `collage` installed on PATH (`just install`
# in collage's checkout); else `collage` beside Liven's main checkout, built and run (found by git's common directory,
# so an arc's worktree finds the same one). `test` runs a checkout's tests, `COLLAGE_REPO`'s or the one beside Liven.
#
#   Scripts/collage.sh run <args>…   run collage with <args>
#   Scripts/collage.sh test          run collage's own tests
set -euo pipefail

mode="${1:-}"
shift || true

is_checkout() { grep -qs 'name: "collage"' "$1/Package.swift"; }

sibling() {
    local common
    common=$(git -C "$(dirname "$0")/.." rev-parse --path-format=absolute --git-common-dir)
    echo "$(dirname "$(dirname "$common")")/collage"
}

checkout() {
    local repo
    if [[ -n "${COLLAGE_REPO:-}" ]]; then repo="$COLLAGE_REPO"; else repo=$(sibling); fi
    if ! is_checkout "$repo"; then
        echo "collage: no collage checkout at $repo (set COLLAGE_REPO to one)" >&2
        exit 1
    fi
    echo "$repo"
}

run_checkout() {
    swift build --package-path "$1" -c release -q --product collage
    exec "$1/.build/release/collage" "${@:2}"
}

case "$mode" in
    run)
        if [[ -n "${COLLAGE_REPO:-}" ]]; then
            repo=$(checkout)
            run_checkout "$repo" "$@"
        elif installed=$(command -v collage); then
            exec "$installed" "$@"
        else
            repo=$(sibling)
            if is_checkout "$repo"; then run_checkout "$repo" "$@"; fi
            echo "collage: not installed on PATH and no checkout at $repo (run \`just install\` in collage's checkout, or set COLLAGE_REPO)" >&2
            exit 1
        fi
        ;;
    test)
        repo=$(checkout)
        exec swift test --package-path "$repo"
        ;;
    *)
        echo "usage: Scripts/collage.sh run <args>… | test" >&2
        exit 2
        ;;
esac
