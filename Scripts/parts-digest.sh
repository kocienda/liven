#!/bin/sh
# The digest of the parts tool's source, `Tools/parts/Package.swift` and every file under `Tools/parts/Sources`, by path
# and bytes. `just parts` writes it beside the binary it builds, `Tools/parts/.build/release/parts.source`, and the two
# hook scripts compute it again and run the tool only where the two agree, so the judge the chain is held by is always
# the one its source says. One script, so the build and the hooks cannot reckon it two ways.
#
#   Scripts/parts-digest.sh [<root>]   prints the digest of the checkout at <root>, else the one this script is in
root=${1:-$(cd "$(dirname "$0")/.." && pwd)}
cd "$root" || exit 1
{ echo Tools/parts/Package.swift; find Tools/parts/Sources -type f ! -name '.*'; } \
    | LC_ALL=C sort | tr '\n' '\0' | xargs -0 shasum -a 256 | shasum -a 256 | cut -d' ' -f1
