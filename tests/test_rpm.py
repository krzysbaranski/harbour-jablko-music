#!/usr/bin/env python3
"""Validate binary structure, digests, dependencies, and payload of the built .noarch.rpm."""

from __future__ import annotations

import gzip
import hashlib
import shutil
import stat
import struct
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RPM_PATH = ROOT / "dist" / "harbour-applemusic-0.2.0-1.noarch.rpm"

EXPECTED_FILES = {
    "./usr/bin/harbour-applemusic",
    "./usr/share/applications/harbour-applemusic.desktop",
    "./usr/share/icons/hicolor/86x86/apps/harbour-applemusic.png",
    "./usr/share/icons/hicolor/108x108/apps/harbour-applemusic.png",
    "./usr/share/icons/hicolor/128x128/apps/harbour-applemusic.png",
    "./usr/share/icons/hicolor/172x172/apps/harbour-applemusic.png",
}


def parse_rpm_header(buf: bytes, offset: int) -> tuple[dict[int, tuple[int, object]], int]:
    magic = buf[offset : offset + 8]
    assert magic == b"\x8e\xad\xe8\x01\x00\x00\x00\x00", f"Bad header magic at {offset}: {magic!r}"
    nindex, hsize = struct.unpack(">II", buf[offset + 8 : offset + 16])
    idx_start = offset + 16
    store_start = idx_start + nindex * 16
    store = buf[store_start : store_start + hsize]

    tags: dict[int, tuple[int, object]] = {}
    for i in range(nindex):
        tag, rtype, toff, count = struct.unpack(
            ">IIII", buf[idx_start + i * 16 : idx_start + (i + 1) * 16]
        )
        if rtype == 3:
            vals = list(struct.unpack(f">{count}H", store[toff : toff + count * 2]))
            tags[tag] = (rtype, vals[0] if count == 1 else vals)
        elif rtype == 4:
            vals = list(struct.unpack(f">{count}I", store[toff : toff + count * 4]))
            tags[tag] = (rtype, vals[0] if count == 1 else vals)
        elif rtype == 6:
            end = store.index(b"\x00", toff)
            tags[tag] = (rtype, store[toff:end].decode("utf-8"))
        elif rtype == 7:
            tags[tag] = (rtype, store[toff : toff + count])
        elif rtype in (8, 9):
            vals = []
            pos = toff
            for _ in range(count):
                end = store.index(b"\x00", pos)
                vals.append(store[pos:end].decode("utf-8"))
                pos = end + 1
            tags[tag] = (rtype, vals)
    return tags, store_start + hsize


def main() -> int:
    assert RPM_PATH.is_file(), f"RPM not found: {RPM_PATH}"
    raw = RPM_PATH.read_bytes()

    magic, major, minor, rtype, archnum = struct.unpack(">4sBBHH", raw[:10])
    osnum, sigtype = struct.unpack(">HH", raw[76:80])
    assert magic == b"\xed\xab\xee\xdb", "Invalid RPM lead magic"
    assert (major, minor) == (3, 0), f"Unexpected RPM version {major}.{minor}"
    assert rtype == 0, "Expected binary RPM type 0"
    assert archnum == 0x00FF, f"Expected noarch archnum 0x00ff, got {archnum:#x}"
    assert osnum == 1, "Expected Linux osnum 1"
    assert sigtype == 5, "Expected header-style signature (5)"

    sig_tags, sig_end = parse_rpm_header(raw, 96)
    sig_pad = (8 - ((sig_end - 96) % 8)) % 8
    main_start = sig_end + sig_pad
    main_tags, main_end = parse_rpm_header(raw, main_start)

    main_header_bytes = raw[main_start:main_end]
    payload_gz_bytes = raw[main_end:]
    header_and_payload = raw[main_start:]

    assert 62 in sig_tags
    assert sig_tags[269][1] == hashlib.sha1(main_header_bytes).hexdigest()
    assert sig_tags[273][1] == hashlib.sha256(main_header_bytes).hexdigest()
    assert sig_tags[1000][1] == len(header_and_payload)
    assert sig_tags[1004][1] == hashlib.md5(header_and_payload).digest()

    raw_cpio = gzip.decompress(payload_gz_bytes)
    assert sig_tags[1007][1] == len(raw_cpio)

    assert 63 in main_tags
    assert main_tags[1000][1] == "harbour-applemusic"
    assert main_tags[1001][1] == "0.2.0"
    assert main_tags[1002][1] == "1"
    assert main_tags[1021][1] == "linux"
    assert main_tags[1022][1] == "noarch"

    requires = set(main_tags[1049][1])
    for dep in (
        "sailfish-browser-sparse",
        "sailfish-browser-common",
        "qtmozembed-qt5",
    ):
        assert dep in requires, f"Missing Requires: {dep}"

    dirnames = main_tags[1118][1]
    basenames = main_tags[1117][1]
    dirindexes = main_tags[1116][1]
    filemd5s = main_tags[1035][1]
    filemodes = main_tags[1030][1]
    header_paths = {
        "." + dirnames[didx] + base: (md5, mode)
        for didx, base, md5, mode in zip(dirindexes, basenames, filemd5s, filemodes)
    }
    for expected in EXPECTED_FILES:
        assert expected in header_paths, f"Missing expected file in RPM header: {expected}"
        assert len(header_paths[expected][0]) == 32

    # Ensure /usr/bin/harbour-applemusic is executable (0755)
    assert (header_paths["./usr/bin/harbour-applemusic"][1] & 0o777) == 0o755

    if shutil.which("file"):
        file_out = subprocess.check_output(["file", str(RPM_PATH)], text=True).strip()
        assert "RPM v3.0 bin noarch" in file_out, f"Unexpected file(1) output: {file_out}"
        print(f"file(1): {file_out}")

    if shutil.which("bsdtar"):
        tar_list = subprocess.check_output(["bsdtar", "-tf", str(RPM_PATH)], text=True).splitlines()
        tar_set = set(tar_list)
        for expected in EXPECTED_FILES:
            assert expected in tar_set, f"Missing expected file in bsdtar listing: {expected}"

        with tempfile.TemporaryDirectory() as tmpdir:
            subprocess.check_call(["bsdtar", "-xf", str(RPM_PATH), "-C", tmpdir])
            tmp = Path(tmpdir)
            for rel_path in EXPECTED_FILES:
                extracted = tmp / rel_path.lstrip("./")
                assert extracted.is_file()
                actual_md5 = hashlib.md5(extracted.read_bytes()).hexdigest()
                assert actual_md5 == header_paths[rel_path][0]

            bin_mode = stat.S_IMODE((tmp / "usr/bin/harbour-applemusic").stat().st_mode)
            assert bin_mode == 0o755, f"Expected 0755, got {oct(bin_mode)}"

            desktop = (tmp / "usr/share/applications/harbour-applemusic.desktop").read_text(encoding="utf-8")
            assert "Exec=/usr/bin/harbour-applemusic" in desktop
            assert "Name=Apple Music" in desktop
            assert "Sandboxing=Disabled" in desktop

        print(f"bsdtar: verified & extracted {len(tar_set)} entries cleanly.")

    print("RPM binary & payload validation PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
