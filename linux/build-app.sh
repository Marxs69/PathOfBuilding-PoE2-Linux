#!/bin/sh
# Assemble a runnable Path of Building 2 directory for Linux.
#
#   POB_SOURCE_DIR=<upstream checkout> build-app.sh <runtime-dir> <output-dir>
#
# <runtime-dir> is the output of build-runtime.sh. The upstream Lua sources
# are copied as they are; only the Windows self-updater is switched off.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
RUNTIME=${1:?usage: build-app.sh <runtime-dir> <output-dir>}
APP=${2:?usage: build-app.sh <runtime-dir> <output-dir>}
SOURCE=${POB_SOURCE_DIR:?POB_SOURCE_DIR must point at an upstream PathOfBuilding-PoE2 checkout}
REQUIRED_LIBS="libSimpleGraphic.so lcurl.so lua-utf8.so lzip.so socket.so"

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

for tool in gcc python3; do
    command -v "$tool" >/dev/null 2>&1 || fail "missing required tool: $tool"
done
RUNTIME=$(CDPATH= cd -- "$RUNTIME" && pwd -P) || fail "invalid runtime directory"
SOURCE=$(CDPATH= cd -- "$SOURCE" && pwd -P) || fail "invalid POB_SOURCE_DIR"
[ -f "$SOURCE/src/Launch.lua" ] || fail "missing source file: $SOURCE/src/Launch.lua"
[ -d "$SOURCE/runtime/lua" ] || fail "missing runtime directory: $SOURCE/runtime/lua"
[ -d "$SOURCE/runtime/SimpleGraphic" ] || fail "missing runtime directory: $SOURCE/runtime/SimpleGraphic"
for name in $REQUIRED_LIBS; do
    [ -f "$RUNTIME/$name" ] || fail "missing runtime file: $RUNTIME/$name"
done

VERSION=$(sed -n 's/.*<Version number="\([^"]*\)".*/\1/p' "$SOURCE/manifest.xml" | head -n 1)
[ -n "$VERSION" ] || fail "could not read the version from $SOURCE/manifest.xml"

rm -rf "$APP"
mkdir -p "$APP"
APP=$(CDPATH= cd -- "$APP" && pwd -P)

for directory in Assets Classes Data Export Modules TreeData; do
    cp -RL "$SOURCE/src/$directory" "$APP/$directory"
done
cp "$SOURCE"/src/*.lua "$APP/"
cp -RL "$SOURCE/runtime/lua" "$APP/lua"
cp -RL "$SOURCE/runtime/SimpleGraphic" "$APP/SimpleGraphic"
cp "$SOURCE/changelog.txt" "$SOURCE/help.txt" "$SOURCE/LICENSE.md" "$APP/"
python3 "$ROOT/linux/patch-lua.py" "$APP"

# A manifest with branch and platform marks this as an installed release
# (not a development checkout) and gives the title bar its version number.
cat > "$APP/manifest.xml" <<EOF
<?xml version='1.0' encoding='UTF-8'?>
<PoBVersion>
	<Version number="$VERSION" branch="master" platform="linux" />
</PoBVersion>
EOF
# Keeps builds and settings in the user's data directory, not in the app.
: > "$APP/installed.cfg"

cp -P "$RUNTIME"/*.so* "$APP/"
gcc -Wall -Wextra -Werror -O2 "$ROOT/linux/launcher.c" -o "$APP/pob2" \
    -L"$RUNTIME" -lSimpleGraphic -Wl,-rpath-link,"$RUNTIME" -Wl,-rpath,'$ORIGIN'

cp "$ROOT/install.sh" "$APP/install.sh"
chmod 0755 "$APP/install.sh"

# The application icon only exists inside the Windows executable.
if command -v wrestool >/dev/null 2>&1 && command -v icotool >/dev/null 2>&1; then
    ICONS=$(mktemp -d)
    wrestool -x -t 14 "$SOURCE/runtime/Path{space}of{space}Building-PoE2.exe" -o "$ICONS/app.ico"
    icotool -x -o "$ICONS" "$ICONS/app.ico"
    LARGEST=$(ls -S "$ICONS"/*.png | head -n 1)
    cp "$LARGEST" "$APP/pob2.png"
    rm -rf "$ICONS"
else
    echo "warning: icoutils not found; building without an application icon" >&2
fi

printf '%s\n' "$APP"
