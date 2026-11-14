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

Once a day GitHub Actions looks for an upstream release that has not been published here yet, so a new upstream version reaches Linux within about a day. For a new upstream tag such as `v0.23.1` it:

1. checks out that exact upstream tag;
2. builds the native runtime ([SimpleGraphic](https://github.com/PathOfBuildingCommunity/PathOfBuilding-SimpleGraphic) and the Lua C modules) from upstream sources, at the commit embedded in the `SimpleGraphic.dll` that release ships;
3. assembles the application, verifies it is self-contained and starts it under a virtual display;
4. publishes a release with the same tag, title and patch notes, plus a `.tar.gz` and its SHA-256 file.

Each release tag points at the upstream commit it was built from. If several upstream releases are waiting, they are published one after another in the same day. Existing releases are never overwritten. A specific tag can be built from **Actions → Publish Linux release → Run workflow**.

## What differs from the Windows build

- **Runtime.** SimpleGraphic is compiled for Linux from the upstream sources. `linux/patch-simplegraphic.py` and `linux/sg-compat.h` hold the handful of portability fixes; nothing is forked.
- **Graphics.** Windows uses ANGLE to translate OpenGL ES to Direct3D. Linux has OpenGL ES natively, so the runtime binds to the system libraries instead.
- **Updater.** The in-app updater downloads Windows binaries, so it is switched off (`linux/patch-lua.py`). The `pob2` launcher updates the whole application instead.
- **SimpleGraphic older than `linux/runtime-min-ref`** does not compile on Linux. Upstream releases that ship an older one are built with that minimum instead. Between the two, the runtime only dropped `SetBlendMode` and the mask argument of `DrawImage`, neither of which the application uses.

## Background and known limitations

This port came out of a single working session whose goal was to get Path of Building 2 running natively on one Linux desktop, modelled on the [macOS fork](https://github.com/pat1175/PathOfBuilding-PoE2-macOS). Keep that in mind when deciding how much to rely on it.

**What was actually tested.** One machine: an Arch-based distribution (CachyOS) under Hyprland, running through XWayland, with upstream v0.23.1. The application starts, renders the passive tree, loads its Lua C modules and can make HTTPS requests. Installing, updating and rejecting a corrupted download were exercised with a locally built archive. Other distributions, GPUs and drivers, native Wayland, HiDPI scaling, and features such as character import and trade search were not tested individually.

**The release workflow was written before it could be run.** When this README was written the repository had not been published, so the CI build on Ubuntu, its package list and its startup test had never executed. The first runs may fail and need fixes; check the Actions tab if a release you expect is missing.

**Why the port needed more than a recompile.** SimpleGraphic contains Linux code paths, but upstream only ever builds it with MSVC on Windows, so they had drifted:

- Upstream's pinned LuaJIT port did not install on Linux and crashed at startup when `LUA_PATH` was unset. It is repaired rather than replaced, because the application depends on that exact LuaJIT version: newer ones reject the first line of `Launch.lua`.
- A few sources relied on headers and Win32 names that MSVC provides implicitly, and one portable function was only compiled on Windows.
- The ANGLE library that vcpkg builds for Linux has no display backend, so no window could be created. The runtime is rebound to the system's OpenGL ES libraries instead.
- LuaSocket is compiled separately because upstream's build lists the Windows socket sources.
- The SimpleGraphic commit shipped with v0.23.1 does not compile on Linux at all, hence the newer minimum described above.

All of this is applied at build time by small, tolerant scripts on top of unmodified upstream sources. That keeps the fork thin, but it also means **an upstream change to SimpleGraphic or to the updater code in `Launch.lua` can break the build** until someone adjusts those scripts. When that happens no new release appears and the previously installed version keeps working.

**Other limitations.**

- x86_64 only, and the window runs through X11/XWayland.
- Releases can trail upstream by up to a day, or longer if a build breaks.
- The in-app "Check for Update" does nothing; updates only arrive through the `pob2` launcher.
- The bundled runtime links its own OpenSSL and curl, which are only refreshed when the runtime is rebuilt for a new SimpleGraphic version.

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
