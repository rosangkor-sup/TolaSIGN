#!/usr/bin/env python3
"""Check text files for common Windows encoding damage."""

from __future__ import annotations

import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {".swift", ".md", ".yml", ".yaml", ".json", ".plist", ".py", ".sh"}
BAD = [
    "\u00e2\u20ac",
    "\u00c3\u00a9",
    "\u00c3\u00a2",
    "\ufffd",
]

errors: list[str] = []
for path in ROOT.rglob("*"):
    if not path.is_file() or path.suffix.lower() not in TEXT_SUFFIXES:
        continue
    if path.name in {"check_encoding.py", "normalize_encoding.py"}:
        continue
    data = path.read_bytes()
    if data.startswith(b"\xef\xbb\xbf"):
        errors.append(f"{path.relative_to(ROOT)}: has UTF-8 BOM")
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError as exc:
        errors.append(f"{path.relative_to(ROOT)}: not UTF-8 ({exc})")
        continue
    for token in BAD:
        if token in text:
            errors.append(f"{path.relative_to(ROOT)}: mojibake token {token!r}")

if errors:
    for error in errors:
        print(error)
    sys.exit(1)
print("Encoding OK")
