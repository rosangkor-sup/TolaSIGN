#!/usr/bin/env python3
"""Lightweight repository validation for TolaSIGN.

This does not compile Swift. It checks the files that can be validated on a
non-macOS host: JSON asset catalogs, plists, the XcodeGen YAML shape, and
balanced delimiters in Swift sources.
"""

from __future__ import annotations

import json
import pathlib
import plistlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[1]


def check_json() -> list[str]:
    errors: list[str] = []
    for path in ROOT.rglob("*.json"):
        try:
            json.loads(path.read_text(encoding="utf-8"))
        except Exception as exc:  # noqa: BLE001
            errors.append(f"{path.relative_to(ROOT)}: {exc}")
    return errors


def check_plists() -> list[str]:
    errors: list[str] = []
    for path in ROOT.rglob("*.plist"):
        try:
            with path.open("rb") as handle:
                plistlib.load(handle)
        except Exception as exc:  # noqa: BLE001
            errors.append(f"{path.relative_to(ROOT)}: {exc}")
    return errors


def check_swift_balance() -> list[str]:
    """Strip comments and string literals, then check bracket balance."""
    errors: list[str] = []
    pairs = {")": "(", "]": "[", "}": "{"}
    openers = set(pairs.values())

    for path in sorted((ROOT / "TolaSIGN").rglob("*.swift")):
        text = path.read_text(encoding="utf-8")
        out: list[str] = []
        i = 0
        state = "code"
        block_depth = 0
        while i < len(text):
            char = text[i]
            nxt = text[i + 1] if i + 1 < len(text) else ""

            if state == "code":
                if char == "/" and nxt == "/":
                    state = "line"
                    i += 2
                    continue
                if char == "/" and nxt == "*":
                    state = "block"
                    block_depth = 1
                    i += 2
                    continue
                if char == '"':
                    state = "string"
                    out.append(" ")
                    i += 1
                    continue
                out.append(char)
                i += 1
                continue

            if state == "line":
                if char == "\n":
                    state = "code"
                    out.append("\n")
                i += 1
                continue

            if state == "block":
                if char == "/" and nxt == "*":
                    block_depth += 1
                    i += 2
                    continue
                if char == "*" and nxt == "/":
                    block_depth -= 1
                    i += 2
                    if block_depth == 0:
                        state = "code"
                    continue
                i += 1
                continue

            if state == "string":
                if char == "\\":
                    i += 2
                    continue
                if char == '"':
                    state = "code"
                i += 1
                continue

        stack: list[tuple[str, int]] = []
        line = 1
        for index, char in enumerate("".join(out)):
            if char == "\n":
                line += 1
            if char in openers:
                stack.append((char, line))
            elif char in pairs:
                if not stack or stack[-1][0] != pairs[char]:
                    errors.append(f"{path.relative_to(ROOT)}:{line}: unmatched {char}")
                    break
                stack.pop()
        if stack:
            opener, line_no = stack[-1]
            errors.append(f"{path.relative_to(ROOT)}:{line_no}: unclosed {opener}")
    return errors


def check_project_yaml() -> list[str]:
    """Basic structural checks; full YAML parsing needs PyYAML/XcodeGen."""
    errors: list[str] = []
    path = ROOT / "project.yml"
    text = path.read_text(encoding="utf-8")
    required = [
        "name: TolaSIGN",
        "TolaSIGN:",
        "type: application",
        "INFOPLIST_FILE: TolaSIGN/Resources/Info.plist",
        "package: Zsign",
        "package: ZIPFoundation",
    ]
    for item in required:
        if item not in text:
            errors.append(f"project.yml: missing {item!r}")
    if "\t" in text:
        errors.append("project.yml: contains a tab character")
    return errors


def check_references() -> list[str]:
    errors: list[str] = []
    swift = "\n".join(
        p.read_text(encoding="utf-8") for p in (ROOT / "TolaSIGN").rglob("*.swift")
    )
    types = [
        "HomeView",
        "LibraryView",
        "CertificatesView",
        "SettingsView",
        "SignFlowView",
        "SignResultView",
        "SignedAppDetailView",
        "CertificateImportView",
        "CertificateDetailView",
        "InstallGuideView",
        "AppPickerView",
    ]
    for name in types:
        if f"struct {name}" not in swift:
            errors.append(f"missing view definition: {name}")
    return errors


def main() -> int:
    checks = [
        ("JSON", check_json),
        ("plists", check_plists),
        ("Swift bracket balance", check_swift_balance),
        ("project.yml", check_project_yaml),
        ("view references", check_references),
    ]
    failed = False
    for label, check in checks:
        errors = check()
        if errors:
            failed = True
            print(f"[FAIL] {label}")
            for error in errors:
                print(f"  - {error}")
        else:
            print(f"[ OK ] {label}")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
