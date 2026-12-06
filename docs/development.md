# Developing Quick Drive

This repository owns the launcher window, PowerShell session backend, Lua game adapter, catalog format, package recipe and fixture tests. Contour owns track authoring and cooking. Integration uses installed-stage descriptors; neither app imports the other's working checkout.

Use Windows PowerShell 5.1 for the supported UI and installer. The existing code has no build-time compiler step. From the repository root, run fixture checks without starting Steam or writing to a real game:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Catalog.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Test-Session.ps1
```

The installer fixture also needs the separately obtained pinned UE4SS archive:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Install.Tests.ps1 -RuntimeZip '<pinned runtime ZIP>'
```

The Lua scenarios under `tests/` use the mock game API. Record runtime/version and which scenarios ran when reporting results; do not claim an unrun suite passed.

Build the portable source-based launcher ZIP:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File build/Package.ps1
```

The builder includes an explicit allowlist and writes the ZIP and SHA-256 file to ignored `dist/`. Keep user setup documentation and notices inside the artifact. The third-party runtime remains separate. Preserve the current release source version when reorganizing documentation; change version and release notes deliberately when behavior changes.

Before release, inspect the package, run relevant fixtures, and validate clean-PC setup, a different stage/car, Free Roam, custom catalogs and recovery. The previous Ajo/Xsara service-park result is evidence for that specific revision and combination. Keep file verification, live game behavior and measured timing separate.

`SOURCE-PROVENANCE.json` records the source checkpoint and original subdirectory. Existing Stage Workshop/Stage Lab releases and their hashes are not rewritten by this extraction.
