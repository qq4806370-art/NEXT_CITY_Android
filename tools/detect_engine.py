#!/usr/bin/env python3
"""Detect the game engine from repository markers without guessing."""
from pathlib import Path
import argparse
import sys

ROOT = Path(__file__).resolve().parents[1]

def detect(root: Path) -> str:
    found = []
    if (root / "project.godot").is_file():
        found.append("godot")
    if list(root.glob("*.uproject")) or any(root.glob("**/*.uproject")):
        found.append("unreal")
    if (root / "ProjectSettings" / "ProjectVersion.txt").is_file():
        found.append("unity")
    if len(found) != 1:
        raise ValueError("Expected exactly one engine marker; found: " + (", ".join(found) if found else "none"))
    return found[0]

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--root", type=Path, default=ROOT)
    args = parser.parse_args()
    try:
        print(detect(args.root.resolve()))
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(2)
