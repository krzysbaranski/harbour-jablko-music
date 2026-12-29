#!/usr/bin/env python3
"""Build a spec-compliant Sailfish OS noarch RPM for harbour-applemusic without rpmbuild.

Generates standard RPM v3.0 format (Lead + Header-style Signature + Immutable Main Header +
gzip-compressed SVR4 newc CPIO payload) compatible with Sailfish OS rpm and pkcon install-local.
"""

from __future__ import annotations

import gzip
import hashlib
import os
import stat
import struct
import time
from dataclasses import dataclass
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

PKG_NAME = "harbour-applemusic"
PKG_VERSION = "0.2.0"
PKG_RELEASE = "1"
PKG_ARCH = "noarch"
PKG_SUMMARY = "Apple Music launcher for Sailfish OS with persistent Gecko session"
PKG_DESCRIPTION = (
    "Dedicated Sailfish OS launcher for Apple Music (music.apple.com) using the "
    "native Sailfish OS 5 / Gecko 153 renderer (sailfish-captiveportal -sparse) "
    "with persistent Apple ID session cookies, custom app icons, and optional "
    "storefront/profile configuration."
)
PKG_LICENSE = "MIT"
PKG_GROUP = "Applications/Multimedia"

# RPM data types
RPM_INT16_TYPE = 3
RPM_INT32_TYPE = 4
RPM_STRING_TYPE = 6
RPM_BIN_TYPE = 7
RPM_STRING_ARRAY_TYPE = 8
RPM_I18NSTRING_TYPE = 9

# RPM dependency flags
RPMSENSE_LESS = 1 << 1
RPMSENSE_EQUAL = 1 << 3
RPMSENSE_RPMLIB = 1 << 24

# RPM header region tags
RPMTAG_HEADERSIGNATURES = 62
RPMTAG_HEADERIMMUTABLE = 63

# Signature header tags
RPMSIGTAG_SHA1 = 269
RPMSIGTAG_SHA256 = 273
RPMSIGTAG_SIZE = 1000
RPMSIGTAG_MD5 = 1004
RPMSIGTAG_PAYLOADSIZE = 1007

# Main header tags
RPMTAG_HEADERI18NTABLE = 100
RPMTAG_NAME = 1000
RPMTAG_VERSION = 1001
RPMTAG_RELEASE = 1002
RPMTAG_SUMMARY = 1004
RPMTAG_DESCRIPTION = 1005
RPMTAG_BUILDTIME = 1006
RPMTAG_BUILDHOST = 1007
RPMTAG_SIZE = 1009
RPMTAG_LICENSE = 1014
RPMTAG_GROUP = 1016
RPMTAG_OS = 1021
RPMTAG_ARCH = 1022
RPMTAG_FILESIZES = 1028
RPMTAG_FILEMODES = 1030
RPMTAG_FILERDEVS = 1033
RPMTAG_FILEMTIMES = 1034
RPMTAG_FILEMD5S = 1035
RPMTAG_FILELINKTOS = 1036
RPMTAG_FILEFLAGS = 1037
RPMTAG_FILEUSERNAME = 1039
RPMTAG_FILEGROUPNAME = 1040
RPMTAG_SOURCERPM = 1044
RPMTAG_FILEVERIFYFLAGS = 1045
RPMTAG_PROVIDENAME = 1047
RPMTAG_REQUIREFLAGS = 1048
RPMTAG_REQUIRENAME = 1049
RPMTAG_REQUIREVERSION = 1050
RPMTAG_FILEDEVICES = 1095
RPMTAG_FILEINODES = 1096
RPMTAG_FILELANGS = 1097
RPMTAG_PROVIDEFLAGS = 1112
RPMTAG_PROVIDEVERSION = 1113
RPMTAG_DIRINDEXES = 1116
RPMTAG_BASENAMES = 1117
RPMTAG_DIRNAMES = 1118
RPMTAG_PAYLOADFORMAT = 1124
RPMTAG_PAYLOADCOMPRESSOR = 1125
RPMTAG_PAYLOADFLAGS = 1126
RPMTAG_ENCODING = 5062


@dataclass
class PackageEntry:
    install_path: str
    is_dir: bool
    mode: int
    data: bytes
    mtime: int


def collect_entries(build_time: int) -> list[PackageEntry]:
    entries: list[PackageEntry] = []

    def add_dir(install_path: str) -> None:
        entries.append(
            PackageEntry(
                install_path=install_path,
                is_dir=True,
                mode=stat.S_IFDIR | 0o755,
                data=b"",
                mtime=build_time,
            )
        )

    def add_file(src_path: Path, install_path: str, perms: int = 0o644) -> None:
        raw = src_path.read_bytes()
        entries.append(
            PackageEntry(
                install_path=install_path,
                is_dir=False,
                mode=stat.S_IFREG | perms,
                data=raw,
                mtime=int(src_path.stat().st_mtime),
            )
        )

    add_file(
        ROOT / "bin" / PKG_NAME,
        f"/usr/bin/{PKG_NAME}",
        0o755,
    )

    add_file(
        ROOT / f"{PKG_NAME}.desktop",
        f"/usr/share/applications/{PKG_NAME}.desktop",
        0o644,
    )

    for size in ("86x86", "108x108", "128x128", "172x172"):
        icon_src = ROOT / "icons" / size / f"{PKG_NAME}.png"
        if not icon_src.is_file():
            raise FileNotFoundError(
                f"Missing icon {icon_src}. Run scripts/generate_icons.py first."
            )
        add_file(
            icon_src,
            f"/usr/share/icons/hicolor/{size}/apps/{PKG_NAME}.png",
            0o644,
        )

    entries.sort(key=lambda e: e.install_path)
    return entries


def build_cpio_newc(entries: list[PackageEntry]) -> bytes:
    chunks: list[bytes] = []

    def pad4(length: int) -> bytes:
        rem = length % 4
        return b"\x00" * ((4 - rem) % 4)

    for idx, entry in enumerate(entries, start=1):
        name_bytes = ("." + entry.install_path).encode("utf-8") + b"\x00"
        filesize = 0 if entry.is_dir else len(entry.data)
        nlink = 2 if entry.is_dir else 1
        header = (
            f"070701"
            f"{idx:08x}"
            f"{entry.mode:08x}"
            f"{0:08x}"
            f"{0:08x}"
            f"{nlink:08x}"
            f"{entry.mtime:08x}"
            f"{filesize:08x}"
            f"{0:08x}"
            f"{0:08x}"
            f"{0:08x}"
            f"{0:08x}"
            f"{len(name_bytes):08x}"
            f"{0:08x}"
        ).encode("ascii")
        chunks.append(header)
        chunks.append(name_bytes)
        chunks.append(pad4(len(header) + len(name_bytes)))
        if filesize > 0:
            chunks.append(entry.data)
            chunks.append(pad4(filesize))

    trailer_name = b"TRAILER!!!\x00"
    trailer_hdr = (
        f"070701"
        f"{0:08x}{0:08x}{0:08x}{0:08x}{1:08x}{0:08x}{0:08x}"
        f"{0:08x}{0:08x}{0:08x}{0:08x}{len(trailer_name):08x}{0:08x}"
    ).encode("ascii")
    chunks.append(trailer_hdr)
    chunks.append(trailer_name)
    chunks.append(pad4(len(trailer_hdr) + len(trailer_name)))

    raw_cpio = b"".join(chunks)
    block_rem = len(raw_cpio) % 512
    if block_rem:
        raw_cpio += b"\x00" * (512 - block_rem)
    return raw_cpio


def pack_header(region_tag: int, tag_entries: list[tuple[int, int, object]]) -> bytes:
    sorted_tags = sorted(tag_entries, key=lambda t: t[0])

    data_store = bytearray()
    index_records: list[tuple[int, int, int, int]] = []

    def align_store(align: int) -> None:
        rem = len(data_store) % align
        if rem:
            data_store.extend(b"\x00" * (align - rem))

    for tag, rtype, value in sorted_tags:
        if rtype == RPM_INT16_TYPE:
            align_store(2)
            offset = len(data_store)
            vals = value if isinstance(value, (list, tuple)) else [value]
            for v in vals:
                data_store.extend(struct.pack(">H", int(v) & 0xFFFF))
            count = len(vals)
        elif rtype == RPM_INT32_TYPE:
            align_store(4)
            offset = len(data_store)
            vals = value if isinstance(value, (list, tuple)) else [value]
            for v in vals:
                data_store.extend(struct.pack(">I", int(v) & 0xFFFFFFFF))
            count = len(vals)
        elif rtype == RPM_STRING_TYPE:
            offset = len(data_store)
            data_store.extend(str(value).encode("utf-8") + b"\x00")
            count = 1
        elif rtype == RPM_I18NSTRING_TYPE:
            offset = len(data_store)
            vals = value if isinstance(value, (list, tuple)) else [value]
            for v in vals:
                data_store.extend(str(v).encode("utf-8") + b"\x00")
            count = len(vals)
        elif rtype == RPM_STRING_ARRAY_TYPE:
            offset = len(data_store)
            vals = list(value)
            for v in vals:
                data_store.extend(str(v).encode("utf-8") + b"\x00")
            count = len(vals)
        elif rtype == RPM_BIN_TYPE:
            offset = len(data_store)
            raw = bytes(value)
            data_store.extend(raw)
            count = len(raw)
        else:
            raise ValueError(f"Unsupported RPM type: {rtype}")
        index_records.append((tag, rtype, offset, count))

    nindex = len(index_records) + 1
    trailer_offset = len(data_store)
    neg_index_bytes = (-16 * nindex) & 0xFFFFFFFF
    trailer = struct.pack(">IIII", region_tag, RPM_BIN_TYPE, neg_index_bytes, 16)
    data_store.extend(trailer)

    full_index = [(region_tag, RPM_BIN_TYPE, trailer_offset, 16)] + index_records

    intro = b"\x8e\xad\xe8\x01\x00\x00\x00\x00" + struct.pack(">II", nindex, len(data_store))
    index_bytes = b"".join(struct.pack(">IIII", *rec) for rec in full_index)
    return intro + index_bytes + bytes(data_store)


def build_lead(name_ver_rel: str) -> bytes:
    name_bytes = name_ver_rel.encode("utf-8")[:65]
    name_padded = name_bytes + b"\x00" * (66 - len(name_bytes))
    return struct.pack(
        ">4sBBHH66sHH16s",
        b"\xed\xab\xee\xdb",
        3,
        0,
        0,
        0x00FF,
        name_padded,
        1,
        5,
        b"\x00" * 16,
    )


def build_rpm(output_path: Path) -> Path:
    build_time = int(time.time())
    entries = collect_entries(build_time)
    raw_cpio = build_cpio_newc(entries)
    gz_payload = gzip.compress(raw_cpio, compresslevel=9, mtime=build_time)

    dir_to_idx: dict[str, int] = {}
    dirnames: list[str] = []
    basenames: list[str] = []
    dirindexes: list[int] = []

    filesizes: list[int] = []
    filemodes: list[int] = []
    filerdevs: list[int] = []
    filemtimes: list[int] = []
    filemd5s: list[str] = []
    filelinktos: list[str] = []
    fileflags: list[int] = []
    fileusernames: list[str] = []
    filegroupnames: list[str] = []
    fileverifyflags: list[int] = []
    filedevices: list[int] = []
    fileinodes: list[int] = []
    filelangs: list[str] = []

    total_size = 0
    for idx, entry in enumerate(entries, start=1):
        parent_dir = os.path.dirname(entry.install_path)
        if not parent_dir.endswith("/"):
            parent_dir += "/"
        base = os.path.basename(entry.install_path)
        if parent_dir not in dir_to_idx:
            dir_to_idx[parent_dir] = len(dirnames)
            dirnames.append(parent_dir)
        dirindexes.append(dir_to_idx[parent_dir])
        basenames.append(base)

        fsize = 0 if entry.is_dir else len(entry.data)
        total_size += fsize
        filesizes.append(fsize)
        filemodes.append(entry.mode)
        filerdevs.append(0)
        filemtimes.append(entry.mtime)
        filemd5s.append("" if entry.is_dir else hashlib.md5(entry.data).hexdigest())
        filelinktos.append("")
        fileflags.append(0)
        fileusernames.append("root")
        filegroupnames.append("root")
        fileverifyflags.append(0xFFFFFFFF)
        filedevices.append(1)
        fileinodes.append(idx)
        filelangs.append("")

    require_names = [
        "sailfish-browser-sparse",
        "sailfish-browser-common",
        "qtmozembed-qt5",
        "rpmlib(CompressedFileNames)",
        "rpmlib(PayloadFilesHavePrefix)",
    ]
    require_flags = [
        0,
        0,
        0,
        RPMSENSE_RPMLIB | RPMSENSE_LESS | RPMSENSE_EQUAL,
        RPMSENSE_RPMLIB | RPMSENSE_LESS | RPMSENSE_EQUAL,
    ]
    require_versions = [
        "",
        "",
        "",
        "3.0.4-1",
        "4.0-1",
    ]

    main_tags = [
        (RPMTAG_HEADERI18NTABLE, RPM_STRING_ARRAY_TYPE, ["C"]),
        (RPMTAG_NAME, RPM_STRING_TYPE, PKG_NAME),
        (RPMTAG_VERSION, RPM_STRING_TYPE, PKG_VERSION),
        (RPMTAG_RELEASE, RPM_STRING_TYPE, PKG_RELEASE),
        (RPMTAG_SUMMARY, RPM_I18NSTRING_TYPE, [PKG_SUMMARY]),
        (RPMTAG_DESCRIPTION, RPM_I18NSTRING_TYPE, [PKG_DESCRIPTION]),
        (RPMTAG_BUILDTIME, RPM_INT32_TYPE, build_time),
        (RPMTAG_BUILDHOST, RPM_STRING_TYPE, "localhost"),
        (RPMTAG_SIZE, RPM_INT32_TYPE, total_size),
        (RPMTAG_LICENSE, RPM_STRING_TYPE, PKG_LICENSE),
        (RPMTAG_GROUP, RPM_I18NSTRING_TYPE, [PKG_GROUP]),
        (RPMTAG_OS, RPM_STRING_TYPE, "linux"),
        (RPMTAG_ARCH, RPM_STRING_TYPE, PKG_ARCH),
        (RPMTAG_FILESIZES, RPM_INT32_TYPE, filesizes),
        (RPMTAG_FILEMODES, RPM_INT16_TYPE, filemodes),
        (RPMTAG_FILERDEVS, RPM_INT16_TYPE, filerdevs),
        (RPMTAG_FILEMTIMES, RPM_INT32_TYPE, filemtimes),
        (RPMTAG_FILEMD5S, RPM_STRING_ARRAY_TYPE, filemd5s),
        (RPMTAG_FILELINKTOS, RPM_STRING_ARRAY_TYPE, filelinktos),
        (RPMTAG_FILEFLAGS, RPM_INT32_TYPE, fileflags),
        (RPMTAG_FILEUSERNAME, RPM_STRING_ARRAY_TYPE, fileusernames),
        (RPMTAG_FILEGROUPNAME, RPM_STRING_ARRAY_TYPE, filegroupnames),
        (RPMTAG_SOURCERPM, RPM_STRING_TYPE, f"{PKG_NAME}-{PKG_VERSION}-{PKG_RELEASE}.src.rpm"),
        (RPMTAG_FILEVERIFYFLAGS, RPM_INT32_TYPE, fileverifyflags),
        (RPMTAG_PROVIDENAME, RPM_STRING_ARRAY_TYPE, [PKG_NAME]),
        (RPMTAG_REQUIREFLAGS, RPM_INT32_TYPE, require_flags),
        (RPMTAG_REQUIRENAME, RPM_STRING_ARRAY_TYPE, require_names),
        (RPMTAG_REQUIREVERSION, RPM_STRING_ARRAY_TYPE, require_versions),
        (RPMTAG_FILEDEVICES, RPM_INT32_TYPE, filedevices),
        (RPMTAG_FILEINODES, RPM_INT32_TYPE, fileinodes),
        (RPMTAG_FILELANGS, RPM_STRING_ARRAY_TYPE, filelangs),
        (RPMTAG_PROVIDEFLAGS, RPM_INT32_TYPE, [RPMSENSE_EQUAL]),
        (RPMTAG_PROVIDEVERSION, RPM_STRING_ARRAY_TYPE, [f"{PKG_VERSION}-{PKG_RELEASE}"]),
        (RPMTAG_DIRINDEXES, RPM_INT32_TYPE, dirindexes),
        (RPMTAG_BASENAMES, RPM_STRING_ARRAY_TYPE, basenames),
        (RPMTAG_DIRNAMES, RPM_STRING_ARRAY_TYPE, dirnames),
        (RPMTAG_PAYLOADFORMAT, RPM_STRING_TYPE, "cpio"),
        (RPMTAG_PAYLOADCOMPRESSOR, RPM_STRING_TYPE, "gzip"),
        (RPMTAG_PAYLOADFLAGS, RPM_STRING_TYPE, "9"),
        (RPMTAG_ENCODING, RPM_STRING_TYPE, "utf-8"),
    ]

    main_header = pack_header(RPMTAG_HEADERIMMUTABLE, main_tags)
    header_and_payload = main_header + gz_payload

    sig_tags = [
        (RPMSIGTAG_SHA1, RPM_STRING_TYPE, hashlib.sha1(main_header).hexdigest()),
        (RPMSIGTAG_SHA256, RPM_STRING_TYPE, hashlib.sha256(main_header).hexdigest()),
        (RPMSIGTAG_SIZE, RPM_INT32_TYPE, len(header_and_payload)),
        (RPMSIGTAG_MD5, RPM_BIN_TYPE, hashlib.md5(header_and_payload).digest()),
        (RPMSIGTAG_PAYLOADSIZE, RPM_INT32_TYPE, len(raw_cpio)),
    ]
    sig_header = pack_header(RPMTAG_HEADERSIGNATURES, sig_tags)
    sig_pad = b"\x00" * ((8 - (len(sig_header) % 8)) % 8)

    lead = build_lead(f"{PKG_NAME}-{PKG_VERSION}-{PKG_RELEASE}")
    rpm_bytes = lead + sig_header + sig_pad + header_and_payload

    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(rpm_bytes)
    return output_path


def main() -> int:
    out_file = ROOT / "dist" / f"{PKG_NAME}-{PKG_VERSION}-{PKG_RELEASE}.{PKG_ARCH}.rpm"
    built = build_rpm(out_file)
    print(f"Built {built} ({built.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
