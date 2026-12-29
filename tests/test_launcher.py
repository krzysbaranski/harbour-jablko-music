#!/usr/bin/env python3
"""Validate bin/harbour-applemusic launcher URL, config.env, and profile isolation."""

from __future__ import annotations

import os
import stat
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LAUNCHER = ROOT / "bin" / "harbour-applemusic"


def make_mock_browser(tmp: Path) -> Path:
    mock = tmp / "mock-captiveportal"
    mock.write_text(
        "#!/bin/sh\n"
        "printf 'ARGS=%s\\n' \"$*\"\n"
        "printf 'XDG_DATA_HOME=%s\\n' \"${XDG_DATA_HOME:-}\"\n"
        "printf 'XDG_CACHE_HOME=%s\\n' \"${XDG_CACHE_HOME:-}\"\n",
        encoding="utf-8",
    )
    mock.chmod(0o755)
    return mock


def run_launcher(env: dict[str, str], extra_args: list[str] | None = None) -> dict[str, str]:
    cmd = ["/bin/sh", str(LAUNCHER)] + (extra_args or [])
    out = subprocess.check_output(cmd, env=env, text=True)
    parsed: dict[str, str] = {}
    for line in out.splitlines():
        if "=" in line:
            k, v = line.split("=", 1)
            parsed[k] = v
    return parsed


def main() -> int:
    assert LAUNCHER.is_file(), f"Missing launcher: {LAUNCHER}"
    # Check syntax with sh -n
    subprocess.check_call(["/bin/sh", "-n", str(LAUNCHER)])

    with tempfile.TemporaryDirectory() as tmpdir:
        tmp = Path(tmpdir)
        mock = make_mock_browser(tmp)
        home = tmp / "home"
        home.mkdir()

        base_env = {
            "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
            "HOME": str(home),
            "SAILFISH_CAPTIVEPORTAL_BIN": str(mock),
        }

        # 1. Default launch -> Polish storefront home, default persistent profile
        res1 = run_launcher(base_env)
        assert res1["ARGS"] == "-sparse https://music.apple.com/pl/home", res1
        assert res1["XDG_DATA_HOME"] == "", res1

        # 2. Explicit CLI URL overrides default
        res2 = run_launcher(base_env, ["https://music.apple.com/pl/library/songs"])
        assert res2["ARGS"] == "-sparse https://music.apple.com/pl/library/songs", res2

        # 3. User config.env overrides storefront, path, and enables isolated profile
        cfg_dir = home / ".local" / "share" / "harbour-applemusic"
        cfg_dir.mkdir(parents=True)
        (cfg_dir / "config.env").write_text(
            'STOREFRONT="us"\nSTART_PATH="library/all-playlists"\nISOLATE_PROFILE="1"\n',
            encoding="utf-8",
        )
        res3 = run_launcher(base_env)
        assert res3["ARGS"] == "-sparse https://music.apple.com/us/library/all-playlists", res3
        assert res3["XDG_DATA_HOME"].endswith("/harbour-applemusic/profile-data"), res3
        assert res3["XDG_CACHE_HOME"].endswith("/harbour-applemusic/profile-cache"), res3
        assert Path(res3["XDG_DATA_HOME"]).is_dir()
        assert Path(res3["XDG_CACHE_HOME"]).is_dir()

    print("Launcher script tests PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
