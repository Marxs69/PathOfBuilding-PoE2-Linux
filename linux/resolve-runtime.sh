#!/bin/sh
# Print the SimpleGraphic commit to build the Linux runtime from for a given
# upstream PathOfBuilding-PoE2 checkout.
#
#   resolve-runtime.sh <upstream-checkout>
#
# Upstream's SimpleGraphic.dll embeds the commit it was built from, so every
# release can get the matching native runtime. Commits older than the one in
# runtime-min-ref predate SimpleGraphic's Linux support and do not compile
# here; for those the minimum is used instead (see the README for what
# changed in the runtime's Lua API in between).
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
SOURCE=${1:?usage: resolve-runtime.sh <upstream-checkout>}
SG_API=https://api.github.com/repos/PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic
MIN_REF=$(tr -d '[:space:]' < "$ROOT/linux/runtime-min-ref")

api() {
    if [ -n "${GH_TOKEN:-}" ]; then
        curl -fsSL -H "Authorization: Bearer $GH_TOKEN" "$1"
    else
        curl -fsSL "$1"
    fi
}

SHORT=$(python3 - "$SOURCE/runtime/SimpleGraphic.dll" <<'PY'
import re
import sys

data = open(sys.argv[1], "rb").read()
match = re.search(rb"SimpleGraphic v[0-9.]+-([0-9a-f]{7,40})", data)
print(match.group(1).decode() if match else "")
PY
)

if [ -z "$SHORT" ]; then
    echo "no SimpleGraphic commit embedded in the upstream DLL; using $MIN_REF" >&2
    printf '%s\n' "$MIN_REF"
    exit 0
fi

# "ahead" or "identical": the embedded commit contains the minimum.
COMPARE=$(api "$SG_API/compare/$MIN_REF...$SHORT")
STATUS=$(printf '%s' "$COMPARE" | python3 -c 'import json, sys; print(json.load(sys.stdin)["status"])')
case "$STATUS" in
    ahead|identical)
        api "$SG_API/commits/$SHORT" | python3 -c 'import json, sys; print(json.load(sys.stdin)["sha"])' ;;
    *)
        echo "upstream ships SimpleGraphic $SHORT ($STATUS relative to the Linux minimum); using $MIN_REF" >&2
        printf '%s\n' "$MIN_REF" ;;
esac
