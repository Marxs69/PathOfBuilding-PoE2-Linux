# Path of Building 2 — Linux

Native Linux (x86_64) builds of [Path of Building Community for Path of Exile 2](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2), released automatically to match upstream. No Wine.

This is a fork of the upstream repository. The application is shipped unmodified; the `linux` branch holds only the launcher, the runtime build, packaging and the release workflow.

> [!WARNING]
> **Made with AI assistance, with no commitment.** The Linux tooling was written largely by an AI coding assistant and is maintained best-effort by one person, with no guarantee of support, fixes or future releases. Not affiliated with the Path of Building Community team. Report application bugs upstream only if they also happen on the official Windows build.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/Marxs69/PathOfBuilding-PoE2-Linux/linux/install.sh | sh
```

Installs into `~/.local/share/pob2` and adds a `pob2` command and a menu entry.

- **Updates:** `pob2` checks for a newer release on every start and installs it first. Set `POB2_NO_UPDATE=1` to skip.
- **Uninstall:** `sh ~/.local/share/pob2/app/install.sh --uninstall`
- **Your data:** builds and settings stay in `~/.local/share/Path of Building (PoE2)` and are never touched.

**Requirements:** x86_64, glibc 2.39+ (Ubuntu 24.04, Debian 13, Fedora 40, current Arch), OpenGL ES 3.0 from the system `libEGL`/`libGLESv2`, X11 or XWayland, `curl` and `tar`.

## How releases work

Every 2 hours GitHub Actions looks for an upstream release not yet published here. For each one it checks out that tag, builds the native runtime ([SimpleGraphic](https://github.com/PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic)) from upstream sources, assembles and start-tests the application, and publishes a release with the same tag, title and notes. Existing releases are never overwritten.

## Differences from the Windows build

- **Graphics:** uses the system's OpenGL ES instead of ANGLE.
- **Updater:** the in-app updater is disabled, since it downloads Windows binaries; `pob2` updates the whole application instead.
- **Runtime version:** SimpleGraphic older than `linux/runtime-min-ref` does not compile on Linux, so older upstream releases are built with that minimum.

## Limitations

- Tested on one machine only: CachyOS, Hyprland through XWayland, upstream v0.23.1. Other distributions, GPUs, native Wayland and HiDPI are untested.
- SimpleGraphic is only built for Windows upstream, so the Linux build relies on small fixes applied at build time (`linux/patch-simplegraphic.py`, `linux/sg-compat.h`). An upstream change can break it; then no new release appears and the installed version keeps working.
- Releases can trail upstream by a few hours.
- The bundled OpenSSL and curl are only refreshed when the runtime is rebuilt.

## Building locally

Needs `cmake`, `ninja`, `gcc`/`g++` 14+, `patchelf`, `python3`, `zip`, `unzip` and the X11/Wayland and libuuid development headers.

```sh
git clone https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2 upstream
linux/build-runtime.sh "$(linux/resolve-runtime.sh upstream)" build/runtime-out
POB_SOURCE_DIR=upstream linux/build-app.sh build/runtime-out build/app
linux/verify-app.sh build/app
build/app/pob2
```

## Licence

[MIT](LICENSE.md), the same licence as upstream. `LICENSE.md` is upstream's file, unchanged, and also covers the third-party components bundled in each release.
