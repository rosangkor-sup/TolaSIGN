#!/usr/bin/env python3
"""Repair CP1252-misdecoded UTF-8 punctuation in repository text files."""

from __future__ import annotations

import pathlib

ROOT = pathlib.Path(__file__).resolve().parents[1]
TEXT_SUFFIXES = {".swift", ".md", ".yml", ".yaml", ".json", ".plist", ".py", ".sh"}
REPLACEMENTS = {
    "\u00e2\u20ac\u201d": "\u2014",  # em dash
    "\u00e2\u20ac\u201c": "\u2013",  # en dash
    "\u00e2\u20ac\u0153": "\u201c",  # left double quote
    "\u00e2\u20ac\x9d": "\u201d",  # right double quote
    "\u00e2\u20ac\xa6": "\u2026",  # ellipsis
    "\u00c2\u00b7": "\u00b7",  # middle dot
    "\u00e2\u2020\u2019": "\u2192",  # right arrow
    "\u00e2\u20ac\u02dc": "\u2018",  # left single quote
    "\u00e2\u20ac\u2122": "\u2019",  # right single quote
}

changed: list[str] = []
for path in ROOT.rglob("*"):
    if not path.is_file() or path.suffix.lower() not in TEXT_SUFFIXES:
        continue
    if path.name in {"fix_mojibake.py"}:
        continue
    text = path.read_text(encoding="utf-8")
    fixed = text
    for bad, good in REPLACEMENTS.items():
        fixed = fixed.replace(bad, good)
    if fixed != text:
        path.write_text(fixed, encoding="utf-8", newline="")
        changed.append(str(path.relative_to(ROOT)))

if changed:
    print("Repaired:")
    for item in changed:
        print(f"  {item}")
else:
    print("No mojibake found")
