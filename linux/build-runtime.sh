#!/bin/sh
# Build the native Linux runtime (SimpleGraphic and its Lua modules) from the
# upstream SimpleGraphic sources at a given commit or tag.
#
#   build-runtime.sh <simplegraphic-ref> <output-dir>
#
# The output directory receives libSimpleGraphic.so, the Lua C modules and
# every bundled shared library they need, all resolving each other through
# $ORIGIN. Upstream sources are used unmodified.
set -eu

ROOT=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd -P)
SG_REF=${1:?usage: build-runtime.sh <simplegraphic-ref> <output-dir>}
OUT=${2:?usage: build-runtime.sh <simplegraphic-ref> <output-dir>}
WORK=${POB_RUNTIME_WORK_DIR:-$ROOT/build/runtime}
SG_URL=https://github.com/PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic
TRIPLET=x64-linux-dynamic-release

fail() {
    printf '%s\n' "$*" >&2
    exit 1
}

for tool in cmake ninja git gcc g++ patchelf pkg-config python3 zip unzip curl tar; do
    command -v "$tool" >/dev/null 2>&1 || fail "missing required tool: $tool"
done

SRC=$WORK/src
BUILD=$WORK/build
INSTALLED=$WORK/vcpkg_installed
mkdir -p "$WORK"

if [ ! -d "$SRC/.git" ]; then
    git clone --filter=blob:none --no-checkout "$SG_URL" "$SRC"
fi
git -C "$SRC" fetch --tags --force origin
git -C "$SRC" reset --hard --quiet
git -C "$SRC" checkout --force --detach "$SG_REF"
git -C "$SRC" submodule update --init --recursive --depth 1
SG_COMMIT=$(git -C "$SRC" rev-parse HEAD)

# Release-only variant of vcpkg's dynamic Linux triplet: every dependency is a
# shared library, so SimpleGraphic and the Lua modules share one LuaJIT.
TRIPLETS=$WORK/triplets
mkdir -p "$TRIPLETS"
cat > "$TRIPLETS/$TRIPLET.cmake" <<'EOF'
set(VCPKG_TARGET_ARCHITECTURE x64)
set(VCPKG_CRT_LINKAGE dynamic)
set(VCPKG_LIBRARY_LINKAGE dynamic)
set(VCPKG_CMAKE_SYSTEM_NAME Linux)
set(VCPKG_BUILD_TYPE release)
set(VCPKG_FIXUP_ELF_RPATH ON)
EOF

# Upstream only builds with MSVC. patch-simplegraphic.py and the force-included
# sg-compat.h carry the few adjustments Linux needs.
python3 "$ROOT/linux/patch-simplegraphic.py" "$SRC"

# Always bootstrap: the vcpkg binary has to match the submodule's commit.
"$SRC/vcpkg/bootstrap-vcpkg.sh" -disableMetrics

DEPS=$INSTALLED/$TRIPLET
COMPAT="-include $ROOT/linux/sg-compat.h"
cmake -S "$SRC" -B "$BUILD" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POSITION_INDEPENDENT_CODE=ON \
    -DCMAKE_C_FLAGS="$COMPAT" \
    -DCMAKE_CXX_FLAGS="$COMPAT" \
    -DVCPKG_OVERLAY_TRIPLETS="$TRIPLETS" \
    -DVCPKG_TARGET_TRIPLET="$TRIPLET" \
    -DVCPKG_HOST_TRIPLET="$TRIPLET" \
    -DVCPKG_INSTALLED_DIR="$INSTALLED" \
    -DLuaJIT_LIBRARY_RELEASE="$DEPS/lib/libluajit-5.1.so" \
    -DLuaJIT_INCLUDE_DIR="$DEPS/include/luajit-2.1"
# luasocket is built by hand below: upstream's CMake target lists the Winsock
# sources.
cmake --build "$BUILD" --target SimpleGraphic lcurl lua-utf8 lzip

SOCKET=$SRC/libs/luasocket/src
gcc -O2 -fPIC -shared -o "$BUILD/socket.so" -I"$DEPS/include/luajit-2.1" \
    "$SOCKET/auxiliar.c" "$SOCKET/buffer.c" "$SOCKET/compat.c" "$SOCKET/except.c" \
    "$SOCKET/inet.c" "$SOCKET/io.c" "$SOCKET/luasocket.c" "$SOCKET/options.c" \
    "$SOCKET/select.c" "$SOCKET/tcp.c" "$SOCKET/timeout.c" "$SOCKET/udp.c" \
    "$SOCKET/usocket.c" "$DEPS/lib/libluajit-5.1.so"

rm -rf "$OUT"
mkdir -p "$OUT"
OUT=$(CDPATH= cd -- "$OUT" && pwd -P)
cp "$BUILD/libSimpleGraphic.so" "$OUT/libSimpleGraphic.so"
# Lua's default cpath loads "./<module>.so".
cp "$BUILD/liblcurl.so" "$OUT/lcurl.so"
cp "$BUILD/liblua-utf8.so" "$OUT/lua-utf8.so"
cp "$BUILD/liblzip.so" "$OUT/lzip.so"
cp "$BUILD/socket.so" "$OUT/socket.so"

# vcpkg's ANGLE has no display backend on Linux, so it cannot create a context.
# OpenGL ES is native here: bind SimpleGraphic to the system's libEGL/libGLESv2
# (Mesa or the vendor driver), the same pair GLFW opens for the window.
patchelf --replace-needed liblibEGL_angle.so libEGL.so.1 \
    --replace-needed liblibGLESv2_angle.so libGLESv2.so.2 "$OUT/libSimpleGraphic.so"

# Bundle every dependency that comes from vcpkg; system libraries (glibc,
# libstdc++, EGL/GLES, X11, Wayland) stay with the host.
bundle_deps() {
    LD_LIBRARY_PATH="$DEPS/lib:$OUT" ldd "$1" | awk '$3 ~ /^\// { print $3 }' | while read -r lib; do
        case "$lib" in
            "$DEPS"/*)
                name=$(basename "$lib")
                if [ ! -e "$OUT/$name" ]; then
                    cp -L "$lib" "$OUT/$name"
                    bundle_deps "$OUT/$name"
                fi ;;
        esac
    done
}
for lib in "$OUT"/*.so; do
    bundle_deps "$lib"
done
for lib in "$OUT"/*.so*; do
    patchelf --set-rpath '$ORIGIN' "$lib"
done

printf '%s\n' "$SG_COMMIT" > "$OUT/SIMPLEGRAPHIC_COMMIT"
printf 'runtime for SimpleGraphic %s: %s\n' "$SG_COMMIT" "$OUT"
