# Multi-engine build system

This repository currently contains a **Godot 4.4 project** (project.godot).
The multi-engine workflow adds a common entry point; it does not convert this
project into Unreal or Unity.

## Run a build

Open Actions -> Multi-engine Windows build -> Run workflow.

- engine=auto detects exactly one engine marker:
  - project.godot -> Godot
  - *.uproject -> Unreal Engine
  - ProjectSettings/ProjectVersion.txt -> Unity
- Or select an engine explicitly.
- This workflow builds Windows x64. Android and Web remain on the existing
  dedicated Godot workflows.

## Runner requirements

### Godot
Uses GitHub-hosted windows-latest, downloads pinned Godot 4.4.1 and export
templates, imports the project, then exports the Windows Desktop preset.
The repository must contain a valid Windows export preset.

### Unreal Engine
Requires a self-hosted Windows x64 runner labelled
self-hosted, windows, x64, unreal, with a licensed Unreal Engine installation
and Visual Studio C++ toolchain. Set UE_ROOT to the engine installation
directory containing Engine/Build/BatchFiles/RunUAT.bat. A real .uproject
must be present. The workflow uses UAT BuildCookRun to package Win64.

GitHub-hosted runners do not include Unreal Engine. This repository currently
has no .uproject, so an Unreal build stops with a clear diagnostic until the
actual Unreal project and runner are supplied.

### Unity
Requires a self-hosted Windows x64 runner labelled
self-hosted, windows, x64, unity, with Unity Editor and a valid license.
Set UNITY_EDITOR_PATH to the full path of Unity.exe. A real Unity project
must contain ProjectSettings/ProjectVersion.txt. The workflow invokes the
editor in batch mode and writes a Windows x64 player build.

## Safety checks

The detector rejects missing or ambiguous engine markers. Engine-specific jobs
verify the project and toolchain before building. A job is not successful
merely because a placeholder executable exists: the native build command must
exit successfully and produce non-empty output.

Existing Godot Android, Web, and Windows workflows are left unchanged.
