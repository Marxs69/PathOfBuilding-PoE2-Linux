# Path of Building 2 — Linux

Native Linux (x86_64) builds of [Path of Building Community for Path of Exile 2](https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2), with automatic releases matching upstream. No Wine.

This is a fork of the upstream repository. The application logic stays upstream and is shipped unmodified; the `linux` branch holds only what the fork owns: the Linux launcher, the build of the native runtime, packaging, and the releases. The upstream branches are left as they were forked.

> [!WARNING]
> **This fork was made with AI assistance and comes with no commitment.** The Linux tooling here (launcher, build scripts, workflow, installer) was written largely by an AI coding assistant and is maintained on a best-effort basis by one person, with no guarantee of support, fixes, or continued releases. It is not affiliated with or endorsed by the Path of Building Community team. Use it at your own risk, and please report problems with the application itself upstream only if you can reproduce them on the official Windows build.

## Install

```sh
curl -fsSL https://raw.githubusercontent.com/Marxs69/PathOfBuilding-PoE2-Linux/linux/install.sh | sh
```

This installs the latest release into `~/.local/share/pob2`, adds a `pob2` command to `~/.local/bin` and a "Path of Building 2" entry to your application menu.

**Updates are automatic.** Every time you start `pob2` it checks for a newer release (a few seconds at most, skipped when offline) and installs it before launching. Set `POB2_NO_UPDATE=1` to skip the check. Run the install command again to update by hand, or `sh ~/.local/share/pob2/app/install.sh --uninstall` to remove the application.

Builds and settings live in `~/.local/share/Path of Building (PoE2)` and are never touched by installs, updates or uninstalls.

### Requirements

- x86_64 Linux with glibc 2.39 or newer (Ubuntu 24.04, Debian 13, Fedora 40, current Arch, and later)
- OpenGL ES 3.0 through the system `libEGL`/`libGLESv2` (Mesa or the NVIDIA driver)
- X11 or XWayland, plus `curl` and `tar` for the installer

## How releases work

Every 15 minutes GitHub Actions looks for an upstream release that has not been published here yet. For a new upstream tag such as `v0.23.1` it:

1. checks out that exact upstream tag;
2. builds the native runtime ([SimpleGraphic](https://github.com/PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic) and the Lua C modules) from upstream sources, at the commit embedded in the `SimpleGraphic.dll` that release ships;
3. assembles the application, verifies it is self-contained and starts it under a virtual display;
4. publishes a release with the same tag, title and patch notes, plus a `.tar.gz` and its SHA-256 file.

Each release tag points at the upstream commit it was built from. Existing releases are never overwritten. A specific tag can be built from **Actions → Publish Linux release → Run workflow**.

## What differs from the Windows build

- **Runtime.** SimpleGraphic is compiled for Linux from the upstream sources. `linux/patch-simplegraphic.py` and `linux/sg-compat.h` hold the handful of portability fixes; nothing is forked.
- **Graphics.** Windows uses ANGLE to translate OpenGL ES to Direct3D. Linux has OpenGL ES natively, so the runtime binds to the system libraries instead.
- **Updater.** The in-app updater downloads Windows binaries, so it is switched off (`linux/patch-lua.py`). The `pob2` launcher updates the whole application instead.
- **SimpleGraphic older than `linux/runtime-min-ref`** does not compile on Linux. Upstream releases that ship an older one are built with that minimum instead. Between the two, the runtime only dropped `SetBlendMode` and the mask argument of `DrawImage`, neither of which the application uses.

## Building locally

Needs `cmake`, `ninja`, `gcc`/`g++` 14+, `patchelf`, `python3`, `zip`, `unzip` and the X11/Wayland development headers.

```sh
git clone https://github.com/PathOfBuildingCommunity/PathOfBuilding-PoE2 upstream
linux/build-runtime.sh "$(linux/resolve-runtime.sh upstream)" build/runtime-out
POB_SOURCE_DIR=upstream linux/build-app.sh build/runtime-out build/app
linux/verify-app.sh build/app
build/app/pob2
```

The first runtime build compiles all dependencies through vcpkg and takes a while; later builds reuse them.

## Licence

The tooling in this repository is [MIT](LICENSE). Path of Building and its bundled third-party components keep their own licences; see `LICENSE.md` inside each release.
