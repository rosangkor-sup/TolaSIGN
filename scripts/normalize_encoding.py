#!/usr/bin/env python3
"""Normalize repository text files to UTF-8 without a BOM."""

from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {".swift", ".md", ".yml", ".yaml", ".json", ".plist", ".py", ".sh"}
BOM = b"\xef\xbb\xbf"

changed: list[str] = []
for path in ROOT.rglob("*"):
    if not path.is_file() or path.suffix.lower() not in TEXT_SUFFIXES:
        continue
    data = path.read_bytes()
    if not data.startswith(BOM):
        continue
    try:
        text = data[len(BOM):].decode("utf-8")
    except UnicodeDecodeError as exc:
        print(f"{path.relative_to(ROOT)}: not UTF-8 after BOM ({exc})")
        sys.exit(1)
    path.write_text(text, encoding="utf-8", newline="")
    changed.append(str(path.relative_to(ROOT)))

if changed:
    print("Removed BOM from:")
    for item in changed:
        print(f"  {item}")
else:
    print("No BOMs found")
