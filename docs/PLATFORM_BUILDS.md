# NEXT CITY platform build notes

## Android

- Project: Godot 4.4.1 at repository root.
- Workflow: `.github/workflows/android-apk.yml`.
- Artifact: `NEXT_CITY-Android-debug.apk`.
- Android graphics/performance settings remain independent from desktop settings.

## Windows desktop (available CI path)

- Project: same Godot 4.4.1 project at repository root.
- Workflow: `.github/workflows/windows-build.yml`.
- Artifacts: `NEXT_CITY-Windows-x86_64.exe` and `NEXT_CITY-Windows-x86_64.pck`.
- This produces a Windows desktop build, but it is not UE5.

## Windows UE5.4 (separate high-end track)

- Project: NEXT_CITY UE5.4 C++ development project, v27.
- Required build environment: Windows, Unreal Engine 5.4, Visual Studio 2022 with the C++ game development workload and Windows SDK.
- The UE5 project is not yet part of this repository's tracked files, and no Unreal build has been confirmed. The UE5 build must not be reported as successful until UBT completes and a packaged Windows executable is verified.
- GTX 1060 compatibility settings use DX11/SM5; the configured 240 FPS value is a cap, not a performance guarantee.

## Why there are separate projects

The mobile Godot build and the high-end UE5 desktop target have different engines, asset pipelines, and build requirements. Keeping them separate avoids accidentally shipping mobile settings as the PC visual target or presenting a Godot build as a UE5 executable.
