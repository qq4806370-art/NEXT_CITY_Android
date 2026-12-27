#!/usr/bin/env python3
"""Package genuine NEXT CITY content assets with provenance and integrity checks.

Each source directory must contain asset_manifest.json:
{
  "pack_id": "coastal_core",
  "version": 1,
  "assets": [
    {
      "path": "models/tower_a.glb",
      "sha256": "<64 hex chars>",
      "license": "CC-BY-4.0",
      "source": "Original NEXT CITY project asset",
      "attribution": "NEXT CITY team",
      "kind": "model"
    }
  ]
}
The tool never creates filler. Every listed file is hashed, duplicate payloads
are rejected, and the installed byte count is measured from real files.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import sys
import zipfile

REQUIRED_FIELDS = ("path", "sha256", "license", "source", "attribution", "kind")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def fail(message: str) -> None:
    raise SystemExit(f"ERROR: {message}")


def build(source: Path, output: Path) -> dict:
    manifest_path = source / "asset_manifest.json"
    if not manifest_path.is_file():
        fail(f"missing {manifest_path}")
    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        fail(f"cannot read asset manifest: {exc}")

    pack_id = manifest.get("pack_id")
    assets = manifest.get("assets")
    if not isinstance(pack_id, str) or not pack_id or not isinstance(assets, list) or not assets:
        fail("manifest needs a non-empty pack_id and assets list")

    seen_paths: set[str] = set()
    seen_hashes: dict[str, str] = {}
    records = []
    total_bytes = 0
    for item in assets:
        if not isinstance(item, dict):
            fail("each asset entry must be an object")
        missing = [key for key in REQUIRED_FIELDS if not item.get(key)]
        if missing:
            fail(f"asset entry missing fields: {', '.join(missing)}")
        rel = PurePosixPath(str(item["path"]))
        if rel.is_absolute() or ".." in rel.parts or "\\" in str(item["path"]):
            fail(f"unsafe asset path: {rel}")
        rel_text = rel.as_posix()
        if rel_text in seen_paths:
            fail(f"duplicate manifest path: {rel_text}")
        seen_paths.add(rel_text)
        candidate = source / Path(*rel.parts)
        if candidate.is_symlink():
            fail(f"symlink asset rejected: {rel_text}")
        file_path = candidate.resolve()
        root = source.resolve()
        if root not in file_path.parents or not file_path.is_file():
            fail(f"missing, non-file, or escaped asset: {rel_text}")
        size = file_path.stat().st_size
        if size <= 0:
            fail(f"empty asset rejected: {rel_text}")
        actual_hash = sha256_file(file_path)
        expected_hash = str(item["sha256"]).lower()
        if len(expected_hash) != 64 or actual_hash != expected_hash:
            fail(f"SHA-256 mismatch: {rel_text}")
        if actual_hash in seen_hashes:
            fail(f"duplicate payload: {rel_text} duplicates {seen_hashes[actual_hash]}")
        seen_hashes[actual_hash] = rel_text
        total_bytes += size
        records.append({
            **{key: item[key] for key in REQUIRED_FIELDS},
            "path": rel_text,
            "sha256": actual_hash,
            "bytes": size,
        })

    output.parent.mkdir(parents=True, exist_ok=True)
    temporary = output.with_suffix(output.suffix + ".tmp")
    try:
        with zipfile.ZipFile(temporary, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
            for record in sorted(records, key=lambda row: row["path"]):
                archive.write(source / record["path"], record["path"])
            archive.writestr("asset_manifest.json", json.dumps({
                "pack_id": pack_id,
                "version": int(manifest.get("version", 1)),
                "assets": records,
                "installed_bytes": total_bytes,
                "asset_count": len(records),
            }, ensure_ascii=False, indent=2) + "\n")
        with zipfile.ZipFile(temporary, "r") as archive:
            bad_member = archive.testzip()
            if bad_member:
                fail(f"ZIP integrity test failed at {bad_member}")
        temporary.replace(output)
    finally:
        if temporary.exists():
            temporary.unlink()

    result = {
        "pack_id": pack_id,
        "asset_count": len(records),
        "installed_bytes": total_bytes,
        "archive_bytes": output.stat().st_size,
        "archive_sha256": sha256_file(output),
        "archive": str(output),
    }
    metadata_path = output.with_suffix(output.suffix + ".json")
    metadata_path.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    return result


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path, help="Directory containing real assets and asset_manifest.json")
    parser.add_argument("--output", required=True, type=Path, help="Output ZIP archive")
    args = parser.parse_args()
    result = build(args.source.resolve(), args.output.resolve())
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return 0


if __name__ == "__main__":
    sys.exit(main())
