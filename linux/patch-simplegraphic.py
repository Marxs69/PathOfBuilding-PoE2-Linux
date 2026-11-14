#!/usr/bin/env python3
"""Source fixes SimpleGraphic needs to build on Linux.

Upstream only compiles with MSVC, so a few portable bits have drifted. Each
fix is skipped when its pattern is gone, so a commit where upstream already
fixed the problem still builds.
"""
import pathlib
import sys


def read(path: pathlib.Path) -> str:
    # newline="" keeps upstream's line endings byte for byte.
    with path.open(newline="") as handle:
        return handle.read()


def write(path: pathlib.Path, text: str) -> None:
    with path.open("w", newline="") as handle:
        handle.write(text)


def fix_luajit_port(root: pathlib.Path) -> None:
    # Upstream pins its own LuaJIT (the Lua sources rely on that exact
    # version), but the port is only exercised on Windows. Its configure
    # script is not executable, it installs the versioned binary as "luajit"
    # and then symlinks "luajit" onto itself, and its patch crashes at startup.
    tname = "COMMON_OPTIONS += 'INSTALL_TNAME=luajit'\n"
    for port in sorted((root / "vcpkg-ports" / "ports" / "luajit").glob("*")):
        configure = port / "configure"
        portfile = port / "portfile.cmake"
        if not configure.is_file() or not portfile.is_file():
            continue
        configure.chmod(0o755)
        text = read(configure)
        if "INSTALL_TSYMNAME" not in text and tname in text:
            write(configure, text.replace(
                tname, tname + "COMMON_OPTIONS += 'INSTALL_TSYMNAME=luajit-symlink'\n", 1))
        # The non-Windows fallback in upstream's LuaJIT patch calls
        # strdup(getenv(name)), which crashes whenever LUA_PATH is unset.
        wide_crt = port / "pob-wide-crt.patch"
        if wide_crt.is_file():
            write(wide_crt, read(wide_crt).replace(
                "#define _lua_getenvcopy(name) strdup(getenv(name))",
                "#define _lua_getenvcopy(name) (getenv(name) ? strdup(getenv(name)) : NULL)"))
            write(wide_crt, read(wide_crt).replace(
                "#define _lua_getenvfree(name) free(name)",
                "#define _lua_getenvfree(name) free((void *)(name))"))
        text = read(portfile)
        copy_tools = "vcpkg_copy_tools(TOOL_NAMES luajit AUTO_CLEAN)"
        if "luajit-symlink" not in text and copy_tools in text:
            write(portfile, text.replace(
                copy_tools,
                'file(REMOVE "${CURRENT_PACKAGES_DIR}/bin/luajit-symlink"'
                ' "${CURRENT_PACKAGES_DIR}/debug/bin/luajit-symlink")\n' + copy_tools, 1))


def fix_min_overload(root: pathlib.Path) -> None:
    # std::min(4ull, size_t) is ambiguous where size_t is unsigned long.
    path = root / "engine" / "render" / "r_texture.cpp"
    write(path, read(path).replace("(std::min)(4ull, ", "(std::min)(size_t(4), "))


def expose_utf8_indexing(root: pathlib.Path) -> None:
    # IndexUTF8ToUTF32 is portable and used everywhere, but its definition
    # sits inside the `#ifdef _WIN32` block of string helpers.
    path = root / "engine" / "common" / "common.cpp"
    text = read(path)
    start = text.find("\nIndexedUTF32String IndexUTF8ToUTF32(")
    if start < 0:
        return
    guard = text.rfind("#ifdef _WIN32", 0, start)
    if guard < 0 or "#endif" in text[guard:start]:
        return
    end = text.find("\n#endif", start)
    if end < 0:
        return
    eol = "\r\n" if "\r\n" in text else "\n"
    body = text[start + 1:end].rstrip("\r")
    text = text[:start].rstrip("\r") + eol + "#endif" + eol + body + text[end + len("\n#endif"):]
    write(path, text)


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: patch-simplegraphic.py <simplegraphic-checkout>")
    root = pathlib.Path(sys.argv[1])
    fix_luajit_port(root)
    fix_min_overload(root)
    expose_utf8_indexing(root)


if __name__ == "__main__":
    main()
