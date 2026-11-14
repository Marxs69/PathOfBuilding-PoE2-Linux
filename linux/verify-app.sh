#!/bin/sh
# Check that an assembled application directory is self-contained.
#
#   verify-app.sh <app-dir>
set -eu

APP=${1:?usage: verify-app.sh <app-dir>}
APP=$(CDPATH= cd -- "$APP" && pwd -P)

fail() {
    printf 'verify: %s\n' "$*" >&2
    exit 1
}

for file in pob2 Launch.lua manifest.xml installed.cfg install.sh Modules/Main.lua \
    lua/xml.lua SimpleGraphic/Fonts libSimpleGraphic.so lcurl.so lua-utf8.so lzip.so socket.so; do
    [ -e "$APP/$file" ] || fail "missing $file"
done
[ -x "$APP/pob2" ] || fail "pob2 is not executable"

for binary in "$APP/pob2" "$APP"/*.so*; do
    [ -L "$binary" ] && continue
    case "$(file -b "$binary")" in
        *"ELF 64-bit"*x86-64*) ;;
        *) fail "not an x86-64 ELF file: $binary" ;;
    esac
    # Run from elsewhere so only $ORIGIN, not the working directory, can
    # satisfy a dependency.
    MISSING=$(cd / && env -u LD_LIBRARY_PATH ldd "$binary" | grep 'not found' || true)
    [ -z "$MISSING" ] || fail "unresolved libraries in $binary: $MISSING"
    # Everything that is not a system library must come from the app itself.
    FOREIGN=$(cd / && env -u LD_LIBRARY_PATH ldd "$binary" | awk '$3 ~ /^\// { print $3 }' |
        grep -v -e "^$APP/" -e '^/lib' -e '^/usr/lib' || true)
    [ -z "$FOREIGN" ] || fail "$binary loads libraries from outside the app: $FOREIGN"
done

if ldd "$APP/libSimpleGraphic.so" | grep -q angle; then
    fail "libSimpleGraphic.so still links against ANGLE"
fi
grep -q 'updateDisabled' "$APP/Launch.lua" || fail "the in-app updater is not disabled"

echo "verify: $APP is self-contained"
