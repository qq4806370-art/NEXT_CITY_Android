# NEXT CITY 2 GB Content Edition

## Goal
Build a genuine, installable content edition with approximately 2 GB of useful game assets. The target is the **installed content footprint**, not a padded APK or repeated dummy files.

## Packaging strategy
- Keep the Android APK small: engine, scripts, UI, input, and bootstrap only.
- Ship high-resolution world content as separately versioned asset packs.
- Download/install packs on demand, verify SHA-256, and retain a low-memory fallback.
- Never mark a pack as installed until its archive and manifest hashes pass verification.
- Do not commit large binary assets to Git; use release assets or object storage when available.

## Planned content budget (target, not yet produced)
| Pack | Target | Contents |
|---|---:|---|
| Coastal city core | 420 MB | Real building meshes, facade atlases, roads, sidewalks, props |
| Downtown landmark district | 360 MB | Signature towers, interiors visible from street, plaza assets |
| Waterfront & islands | 260 MB | Shoreline, marina, bridges, vegetation, waterfront props |
| Vehicles | 300 MB | Detailed vehicle meshes, materials, LODs, audio |
| People & animation | 220 MB | Character models, clothing, locomotion and ambient animations |
| Audio | 120 MB | Traffic, city ambience, vehicle and interaction audio |
| Missions & locations | 100 MB | Mission scenes, location art, UI and map data |
| High-resolution textures | 220 MB | PBR material sets and environment decals |
| **Total target** | **2,000 MB** | Useful content only |

## Quality and performance rules
- Use authored/licensed assets; record source, license, attribution and version for every external asset.
- Provide LODs, mipmaps, texture compression and collision proxies.
- Stream city districts by distance; do not instantiate the entire 2 GB world at startup.
- Keep Android renderer and memory budget separate from the future high-end PC build.
- Do not reduce the PC visual target to match Android.
- No placeholder files, duplicated assets, or random data to inflate size.

## Current baseline\nThe Android prototype now builds a debug APK above the separate 1,000,000,000-byte release gate. That APK size is not evidence that the planned 2 GB installed content library exists. The eight packs in the table remain production targets until real source assets are authored/licensed, packaged, published, downloaded, installed and exercised in-game. Never count APK size as installed pack progress.

## Asset pack production tool\nUse `tools/package_content_pack.py` to package a real source directory. Each pack source must include `asset_manifest.json` with a SHA-256 and provenance/license/attribution record for every file. The tool rejects empty files, duplicate payloads, unsafe paths, symlinks and hash mismatches; it reports both compressed archive bytes and the actual uncompressed installed bytes. Example:\n\n```bash\npython tools/package_content_pack.py --source content/source/coastal_core --output build/packs/coastal_core-v1.zip\n```\n\nThis tool creates no assets and does not mark a pack as built by itself.\n\n## Milestones\n1. Establish this content-pack contract and asset provenance manifest.
2. Build district streaming and a downloadable-pack bootstrap.
3. Replace blockout towers, vehicles, pedestrians and environment props with real optimized assets.
4. Add audio, mission/location packs and verify the installed content size.
5. Profile on target Android devices; validate download, hash verification, low-storage handling and crash recovery.
