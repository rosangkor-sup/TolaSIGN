#!/usr/bin/env python3
"""Create a clean source zip of the TolaSIGN project for GitHub upload."""

from __future__ import annotations

import pathlib
import zipfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUTPUT = ROOT / "TolaSIGN-source.zip"
INCLUDE = [
    ".github",
    ".gitattributes",
    ".gitignore",
    "LICENSE",
    "README.md",
    "project.yml",
    "TolaSIGN",
    "scripts",
    "docs",
]
EXCLUDE_PARTS = {".git", "build", "Payload", "__pycache__"}
EXCLUDE_NAMES = {"TolaSIGN-source.zip", "TolaSIGN-unsigned.ipa"}


def files_to_add() -> list[pathlib.Path]:
    result: list[pathlib.Path] = []
    for item in INCLUDE:
        path = ROOT / item
        if not path.exists():
            continue
        if path.is_file():
            result.append(path)
            continue
        for child in path.rglob("*"):
            if not child.is_file():
                continue
            if any(part in EXCLUDE_PARTS for part in child.relative_to(ROOT).parts):
                continue
            if child.name in EXCLUDE_NAMES:
                continue
            result.append(child)
    return sorted(result)


def main() -> None:
    files = files_to_add()
    with zipfile.ZipFile(OUTPUT, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as archive:
        for path in files:
            archive.write(path, path.relative_to(ROOT).as_posix())
    print(f"Wrote {OUTPUT} ({OUTPUT.stat().st_size:,} bytes, {len(files)} files)")


if __name__ == "__main__":
    main()
