# NEXT CITY — Android + Windows

NEXT CITY currently keeps the playable Godot 4.4.1 project as the shared cross-platform prototype. The same project has independent Android and Windows export pipelines.

## Build targets

| Target | Project | CI workflow | Output |
|---|---|---|---|
| Android | Godot 4.4.1 | `.github/workflows/android-apk.yml` | Debug APK artifact |
| Windows x86_64 | Godot 4.4.1 | `.github/workflows/windows-build.yml` | EXE + PCK artifact |
| Windows high-end UE5 | Separate UE5.4 C++ project (development package v27) | Not wired into this repository yet | Requires UE5.4 + Visual Studio 2022 on a Windows build machine |

The Android build is tuned independently from the Windows target. The Windows Godot build is a usable desktop export path; it is not an Unreal Engine build.

## How to build both available CI targets

1. Open the **Actions** tab.
2. Run **Build NEXT CITY Android APK** for the Android APK.
3. Run **Build NEXT CITY Windows x86_64** for the Windows desktop package.
4. Open the completed workflow run and download its artifact.

Both workflows also run automatically when changes are pushed to `main`.

## UE5 Windows project

The UE5.4 C++ project is a separate high-end Windows track, not a replacement for the Android/Godot project. Its current v27 development package is not yet committed into this repository, and it has not been verified by an actual Unreal compile. Do not treat the Godot Windows artifact as the UE5 executable.

See [platform build notes](docs/PLATFORM_BUILDS.md), [2 GB content plan](docs/2GB_CONTENT_EDITION.md), and [content pack manifest](content/2gb/manifest.json).
