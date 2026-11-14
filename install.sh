#!/bin/sh
# Install or update Path of Building 2 for Linux from this fork's releases.
#
#   install.sh            install or update to the latest release
#   install.sh --auto     quiet update check, used by the `pob2` launcher
#   install.sh --from <release.tar.gz>   install a locally built archive
#   install.sh --uninstall
#
# User data (builds, settings) lives in $XDG_DATA_HOME/Path of Building (PoE2)
# and is never touched.
set -eu

main() {
    REPO=${POB2_REPO:-Marxs69/PathOfBuilding-PoE2-Linux}
    DATA_HOME=${XDG_DATA_HOME:-$HOME/.local/share}
    PREFIX=${POB2_PREFIX:-$DATA_HOME/pob2}
    BIN_DIR=${POB2_BIN_DIR:-$HOME/.local/bin}
    DESKTOP_DIR=$DATA_HOME/applications
    APP=$PREFIX/app
    MODE=${1:-install}

    ARCHIVE=
    case "$MODE" in
        install|--auto) ;;
        --from)
            ARCHIVE=${2:?usage: install.sh --from <release.tar.gz>}
            [ -f "$ARCHIVE" ] || fail "no such archive: $ARCHIVE" ;;
        --uninstall)
            rm -rf "$PREFIX"
            rm -f "$BIN_DIR/pob2" "$DESKTOP_DIR/pob2.desktop"
            echo "Path of Building 2 removed. Builds and settings were kept."
            return 0 ;;
        *) echo "usage: install.sh [--auto|--from <release.tar.gz>|--uninstall]" >&2; return 2 ;;
    esac

    [ "$(uname -s)" = Linux ] || fail "this installer is for Linux"
    [ "$(uname -m)" = x86_64 ] || fail "only x86_64 builds are published"
    for tool in curl tar sha256sum; do
        command -v "$tool" >/dev/null 2>&1 || fail "missing required tool: $tool"
    done

    mkdir -p "$PREFIX"
    WORK=$(mktemp -d "$PREFIX/.update.XXXXXX")
    trap 'rm -rf "$WORK"' EXIT HUP INT TERM
    CURRENT=
    [ -f "$PREFIX/version" ] && CURRENT=$(cat "$PREFIX/version")

    if [ -n "$ARCHIVE" ]; then
        NAME=$(basename "$ARCHIVE")
        TAG=v${NAME#PathOfBuilding-PoE2-}
        TAG=${TAG%-linux-x86_64.tar.gz}
        cp "$ARCHIVE" "$WORK/$NAME"
    else
        fetch_latest
    fi
    mkdir "$WORK/app"
    tar -xzf "$WORK/$NAME" -C "$WORK/app" --strip-components=1
    [ -x "$WORK/app/pob2" ] || fail "release archive has no pob2 executable"

    # Keep window settings across updates.
    for cfg in SimpleGraphic/SimpleGraphic.cfg SimpleGraphic/SimpleGraphicAuto.cfg imgui.ini; do
        [ -f "$APP/$cfg" ] && cp -p "$APP/$cfg" "$WORK/app/$cfg"
    done

    rm -rf "$PREFIX/app.old"
    [ -d "$APP" ] && mv "$APP" "$PREFIX/app.old"
    mv "$WORK/app" "$APP"
    rm -rf "$PREFIX/app.old"
    printf '%s\n' "$TAG" > "$PREFIX/version"

    mkdir -p "$BIN_DIR" "$DESKTOP_DIR"
    cat > "$BIN_DIR/pob2" <<EOF
#!/bin/sh
# Path of Building 2 launcher: update to the newest release, then start.
[ -n "\${POB2_NO_UPDATE:-}" ] || sh "$APP/install.sh" --auto || true
exec "$APP/pob2" "\$@"
EOF
    chmod 0755 "$BIN_DIR/pob2"
    cat > "$DESKTOP_DIR/pob2.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Path of Building 2
Comment=Offline build planner for Path of Exile 2
Exec=$BIN_DIR/pob2
Icon=$APP/pob2.png
Terminal=false
Categories=Game;Utility;
StartupWMClass=Path of Building (PoE2)
EOF

    if [ -n "$CURRENT" ]; then
        echo "Path of Building 2 updated: $CURRENT -> $TAG"
    else
        echo "Path of Building 2 $TAG installed. Start it with: pob2"
        case ":$PATH:" in
            *":$BIN_DIR:"*) ;;
            *) echo "Note: $BIN_DIR is not in your PATH." ;;
        esac
    fi
}

# Find the newest release and download its verified archive into $WORK.
fetch_latest() {
    TIMEOUT=30
    [ "$MODE" = --auto ] && TIMEOUT=4
    # The redirect of /releases/latest names the newest tag without using the
    # rate-limited API.
    LATEST_URL=$(curl -fsS -o /dev/null -w '%{redirect_url}' --max-time "$TIMEOUT" \
        "https://github.com/$REPO/releases/latest") || fail "could not reach GitHub"
    TAG=${LATEST_URL##*/}
    case "$TAG" in
        v[0-9]*) ;;
        *) fail "no published release found for $REPO" ;;
    esac

    if [ "$CURRENT" = "$TAG" ] && [ -x "$APP/pob2" ]; then
        [ "$MODE" = --auto ] || echo "Path of Building 2 $TAG is already installed."
        exit 0
    fi

    NAME="PathOfBuilding-PoE2-${TAG#v}-linux-x86_64.tar.gz"
    BASE="https://github.com/$REPO/releases/download/$TAG"
    echo "Downloading Path of Building 2 $TAG..."
    curl -fsSL --retry 2 -o "$WORK/$NAME" "$BASE/$NAME"
    curl -fsSL --retry 2 -o "$WORK/$NAME.sha256" "$BASE/$NAME.sha256"
    (cd "$WORK" && sha256sum -c --quiet "$NAME.sha256") || fail "checksum mismatch for $NAME"
}

fail() {
    # A failed background check must never block starting the installed app.
    if [ "${MODE:-}" = --auto ]; then
        exit 0
    fi
    printf 'pob2 install: %s\n' "$*" >&2
    exit 1
}

main "$@"
