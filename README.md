# NEXT CITY — Android prototype

Godot 4.4.1 mobile prototype. Android graphics are optimized independently; the Windows/UE5 visual target is unchanged.

This early procedural prototype includes a dense blockout city, roads, bay, artificial-island/bridge silhouettes, a simple drivable vehicle, touch controls and speed HUD. It is not yet a finished open-world game.

Open with Godot 4.4.1. Android export requires matching export templates and Android SDK/JDK.

## 2 GB content edition

The 2 GB edition is being built as verified, downloadable district/content packs rather than a bloated APK. The content manager now reads `content/2gb/manifest.json`, downloads only packs with published URLs and SHA-256 hashes, verifies archives, rejects unsafe ZIP paths, and installs into the app's writable storage. Packs remain unavailable until real licensed assets are published; no dummy files are used to claim the target size.

See [the 2 GB content plan](docs/2GB_CONTENT_EDITION.md) and [pack manifest](content/2gb/manifest.json).
