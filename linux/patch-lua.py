#!/usr/bin/env python3
"""Disable the in-app updater in an assembled Linux build.

The upstream updater downloads Windows runtime files and restarts through
Update.exe. Linux builds are replaced as a whole by install.sh instead.
Every replacement must match exactly once, so upstream drift fails the build
instead of shipping a half-patched application.
"""
import pathlib
import sys


def replace_once(path: pathlib.Path, old: str, new: str) -> None:
    with path.open(newline="") as handle:
        text = handle.read()
    count = text.count(old)
    if count != 1:
        raise RuntimeError(f"expected one occurrence in {path}: {old!r}; found {count}")
    with path.open("w", newline="") as handle:
        handle.write(text.replace(old, new, 1))


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: patch-lua.py <app-dir>")

    app = pathlib.Path(sys.argv[1])
    launch = app / "Launch.lua"
    main_module = app / "Modules" / "Main.lua"

    replace_once(
        launch,
        "\tself.devMode = false\n",
        "\tself.devMode = false\n\tself.updateDisabled = os.getenv(\"POB_LINUX\") == \"1\"\n",
    )
    replace_once(
        launch,
        "\tif not self.devMode and not firstRunFile then\n",
        "\tif not self.devMode and not self.updateDisabled and not firstRunFile then\n",
    )
    replace_once(
        launch,
        "\tif not self.devMode and (GetTime() - self.lastUpdateCheck) > 1000*60*60*12 then\n",
        "\tif not self.devMode and not self.updateDisabled and (GetTime() - self.lastUpdateCheck) > 1000*60*60*12 then\n",
    )
    replace_once(
        launch,
        "\t\tif not self.devMode then\n",
        "\t\tif not self.devMode and not self.updateDisabled then\n",
    )
    replace_once(
        main_module,
        '\t\treturn launch.updateAvailable and launch.updateAvailable ~= "none"\n',
        '\t\treturn not launch.updateDisabled and launch.updateAvailable and launch.updateAvailable ~= "none"\n',
    )
    replace_once(
        main_module,
        '\t\treturn not launch.devMode and (not launch.updateAvailable or launch.updateAvailable == "none")\n',
        '\t\treturn not launch.devMode and not launch.updateDisabled and (not launch.updateAvailable or launch.updateAvailable == "none")\n',
    )


if __name__ == "__main__":
    main()
