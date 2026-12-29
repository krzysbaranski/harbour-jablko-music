#!/usr/bin/env python3
"""Verify all QML and JS sources strictly comply with Sailfish OS Qt 5.6 / ES5 constraints."""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "qml"

FORBIDDEN_PATTERNS = [
    (re.compile(r"\blet\s+[A-Za-z_$]"), "ES6 'let' declaration"),
    (re.compile(r"\bconst\s+[A-Za-z_$]"), "ES6 'const' declaration"),
    (re.compile(r"=>"), "ES6 arrow function '=>'"),
    (re.compile(r"`"), "ES6 template literal backtick"),
    (re.compile(r"\?\."), "ES2020 optional chaining '?.'"),
    (re.compile(r"\?\?"), "ES2020 nullish coalescing '??'"),
    (re.compile(r"\.includes\s*\("), "ES6 Array/String.prototype.includes()"),
    (re.compile(r"\.startsWith\s*\("), "ES6 String.prototype.startsWith()"),
    (re.compile(r"\.endsWith\s*\("), "ES6 String.prototype.endsWith()"),
    (re.compile(r"\bObject\.assign\s*\("), "ES6 Object.assign()"),
    (re.compile(r"\bclass\s+[A-Za-z_$]"), "ES6 class syntax"),
]

QTQUICK_IMPORT_RE = re.compile(r"import\s+QtQuick\s+(\d+)\.(\d+)")


def strip_comments_and_strings(text: str) -> str:
    pattern = re.compile(
        r'//[^\n]*|/\*[\s\S]*?\*/|"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'',
        re.MULTILINE,
    )
    return pattern.sub(lambda m: "\n" * m.group(0).count("\n"), text)


def check_file(path: Path) -> list[str]:
    errors: list[str] = []
    raw = path.read_text(encoding="utf-8")

    for lineno, line in enumerate(raw.splitlines(), start=1):
        m = QTQUICK_IMPORT_RE.search(line)
        if m:
            major, minor = int(m.group(1)), int(m.group(2))
            if major > 2 or (major == 2 and minor > 6):
                errors.append(
                    f"{path.name}:{lineno}: QtQuick {major}.{minor} exceeds Sailfish Qt 5.6 (max 2.6)"
                )

    stripped = strip_comments_and_strings(raw)
    for lineno, line in enumerate(stripped.splitlines(), start=1):
        for regex, label in FORBIDDEN_PATTERNS:
            if regex.search(line):
                errors.append(f"{path.name}:{lineno}: forbidden {label}: {line.strip()}")

    return errors


def main() -> int:
    files = sorted(list(ROOT.rglob("*.qml")) + list(ROOT.rglob("*.js")))
    if not files:
        print("No QML/JS files found!", file=sys.stderr)
        return 1

    all_errors: list[str] = []
    for f in files:
        all_errors.extend(check_file(f))

    if all_errors:
        print("Qt 5.6 / ES5 compatibility check FAILED:", file=sys.stderr)
        for err in all_errors:
            print(f"  - {err}", file=sys.stderr)
        return 1

    print(f"ES5 & Qt 5.6 check PASSED across {len(files)} QML/JS files.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
