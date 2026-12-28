#!/usr/bin/env python3
"""Fetch every icon of BTRemote/Icon.swift as an Xcode imageset, with the licence texts the app ships.

Usage: python3 scripts/fetch_icons.py

To add an icon, add a case to the enum, run this script and commit the new imageset.
The sources are pinned to commits, so two runs produce the same files.
"""
import json
import re
import shutil
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ICON_SWIFT = ROOT / "BTRemote" / "Icon.swift"
ASSETS = ROOT / "BTRemote" / "Assets.xcassets"
LICENCES = ROOT / "BTRemote" / "Licences"

PIXELS = 20  # the natural size of every icon, in points
RAW = "https://raw.githubusercontent.com"
MATERIAL = f"{RAW}/google/material-design-icons/10ecc14790612ca8fd164e3f4ffe9c16fc50d5b7"  # 2026-10-23
NORDIC = f"{RAW}/NordicSemiconductor/bluetooth-numbers-database/5c795f597125b7be0d5033fb648e9b6f5e09d9c9"  # 2026-11-13

LICENCE_FILES = {
    "Material-Symbols-Apache-2.0.txt": f"{MATERIAL}/LICENSE",
    "Nordic-Bluetooth-Numbers-BSD-3-Clause.txt": f"{NORDIC}/LICENSE",
}


def icon_names():
    """The asset name of every case, one case per line."""
    source = ICON_SWIFT.read_text(encoding="utf-8")
    cases = re.findall(r'^\s*case (\w+)(?: = "([\w-]+)")?,?$', source, re.MULTILINE)
    if not cases:
        sys.exit(f"no case found in {ICON_SWIFT}")
    names = [explicit or case for case, explicit in cases]
    if len(set(names)) != len(names):
        sys.exit("two cases name the same asset")
    return names


def imageset(name):
    return json.dumps(
        {
            "images": [{"filename": f"{name}.svg", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"},
        },
        indent=2,
        separators=(",", " : "),
    ) + "\n"


def fetch(url):
    with urllib.request.urlopen(url, timeout=30) as response:
        return response.read()


def write(path, data):
    if path.exists() and path.read_bytes() == data:
        return False
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return True


def main():
    names = icon_names()
    written = 0
    for name in names:
        svg = f"{MATERIAL}/symbols/web/{name}/materialsymbolsrounded/{name}_{PIXELS}px.svg"
        folder = ASSETS / f"{name}.imageset"
        written += write(folder / f"{name}.svg", fetch(svg))
        written += write(folder / "Contents.json", imageset(name).encode())
    for filename, url in LICENCE_FILES.items():
        written += write(LICENCES / filename, fetch(url))
    written += write(LICENCES / "ThumbPad-AGPL-3.0.txt", (ROOT / "LICENSE").read_bytes())
    print(f"{len(names)} icons and {len(LICENCE_FILES) + 1} licence texts checked, {written} files written")


if __name__ == "__main__":
    main()
