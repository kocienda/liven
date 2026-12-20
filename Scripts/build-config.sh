#!/bin/sh
# How Liven's code is compiled: the one place that says what each way is called, what `swift build` is told for it and
# where it builds. `build`, `check-tests`, `check-looks` and the scripts in Scripts/ ask here and spell no flags of their
# own.
#
#   Scripts/build-config.sh <config> args      the `swift build` arguments, the scratch folder among them
#   Scripts/build-config.sh <config> options   the same less the scratch folder, for a build in a folder of its own
#   Scripts/build-config.sh <config> scratch   the scratch folder, relative to the checkout
#   Scripts/build-config.sh <config> bin       the folder its products are reached by, `<scratch>/bin`
#   Scripts/build-config.sh <config> link      after a build: point `<scratch>/bin` at swift build's products, print it
#
#   config         what it is                                          swift build
#   optimized      the everyday build: every test, timing, look, the   -c debug -Xswiftc -O, file by file
#                  shipped app; about 10 s after a one-file change
#   unoptimized    for stepping through in the debugger                -c debug (-Onone)
#   whole-module   optimized a whole module at a time, only to         -c release
#                  compare against; about 4x slower to build
#
# Why `optimized` says `-c debug`: SwiftPM's release configuration always optimizes a whole module at once and refuses
# -no-whole-module-optimization, so a file-by-file optimized build has to be its debug configuration with -O laid over
# its -Onone. The binary is optimized; the word is SwiftPM's. That configuration also keeps -enable-testing, which
# `@testable` needs, and defines DEBUG, which nothing in Sources/ reads. SwiftPM names a folder inside the scratch folder
# after its configuration (`out/Products/Debug`), so every script reaches the products through `<scratch>/bin` instead.
set -e
usage() { echo "usage: $0 <optimized|unoptimized|whole-module> <args|options|scratch|bin|link>" >&2; exit 2; }
[ $# -eq 2 ] || usage

case "$1" in
  optimized) OPTIONS="-c debug -Xswiftc -O" ;;
  unoptimized) OPTIONS="-c debug" ;;
  whole-module) OPTIONS="-c release" ;;
  *) echo "build-config: unknown config '$1'" >&2; usage ;;
esac
SCRATCH=".build/$1"

case "$2" in
  args) echo "$OPTIONS --scratch-path $SCRATCH" ;;
  options) echo "$OPTIONS" ;;
  scratch) echo "$SCRATCH" ;;
  bin) echo "$SCRATCH/bin" ;;
  link)
    # shellcheck disable=SC2086
    PRODUCTS="$(swift build $OPTIONS --scratch-path "$SCRATCH" --show-bin-path)"
    ln -sfn "$PRODUCTS" "$SCRATCH/bin"
    echo "$SCRATCH/bin" ;;
  *) echo "build-config: unknown field '$2'" >&2; usage ;;
esac
