#!/usr/bin/env bash
# Run collage, the image finder, which lives in a repository of its own: the checkout `COLLAGE_REPO` names, else
# `collage` beside Liven's main checkout (found by git's common directory, so an arc's worktree finds the same one).
#
#   Scripts/collage.sh run <args>…   build collage and run it with <args>
#   Scripts/collage.sh test          run collage's own tests
set -euo pipefail

mode="${1:-}"
shift || true

if [[ -n "${COLLAGE_REPO:-}" ]]; then
    repo="$COLLAGE_REPO"
else
    common=$(git -C "$(dirname "$0")/.." rev-parse --path-format=absolute --git-common-dir)
    repo="$(dirname "$(dirname "$common")")/collage"
fi

if ! grep -qs 'name: "collage"' "$repo/Package.swift"; then
    echo "collage: no collage checkout at $repo (set COLLAGE_REPO to one)" >&2
    exit 1
fi

case "$mode" in
    run)
        swift build --package-path "$repo" -c release -q
        exec "$repo/.build/release/collage" "$@"
        ;;
    test)
        exec swift test --package-path "$repo"
        ;;
    *)
        echo "usage: Scripts/collage.sh run <args>… | test" >&2
        exit 2
        ;;
esac
