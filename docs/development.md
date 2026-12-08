# Developing Quick Drive

This repository owns the launcher window, PowerShell session backend, Lua game adapter, catalog format, package recipe and fixture tests. Contour owns track authoring and cooking. Integration uses installed-stage descriptors; neither app imports the other's working checkout.

Use Windows PowerShell 5.1 for the supported UI and installer. To open Quick Drive from source, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File build/BuildLauncher.ps1` and then open the generated **Quick Drive.exe** in the repository root. This windowed executable hosts the PowerShell UI using the .NET Framework included with Windows.

From the repository root, run fixture checks without starting Steam or writing to a real game:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Game.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Catalog.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Test-Session.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Stages.Tests.ps1
```

The installer fixture also needs the separately obtained pinned UE4SS archive:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Install.Tests.ps1 -RuntimeZip '<pinned runtime ZIP>'
```

The Lua scenarios under `tests/` use the mock game API. Record runtime/version and which scenarios ran when reporting results; do not claim an unrun suite passed.

Build the portable source-based launcher ZIP:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File build/Package.ps1 -StageServicePath '<verified Contour stage-service artifact>' -RuntimeZip '<pinned UE4SS archive>'
```

The builder compiles the desktop executable, includes an explicit file allowlist and writes the ZIP and SHA-256 file to ignored `dist/`. It verifies and bundles the service manifest and its complete dependency/notice tree under `providers/contour`. It also hashes the original UE4SS archive before copying it into `runtime/ue4ss` with its license intact. Setup verifies the bundled archive again, and can also use a verified local ZIP. Independent clean-PC and in-game post-removal checks remain release gates.

The source launcher can also discover `%LOCALAPPDATA%/CreatorRallyQuickDrive/providers/contour.json` (`acr-stage-manager-location/1`, absolute `root`, pinned `manifest_sha256`). Contour's `build/PackageStageManager.py --base <verified preview> --output <new dist artifact> --register-local` creates this versioned artifact and pointer. It is a process/JSON integration, never a runtime source import from another checkout. The complete ZIP uses its bundled service instead. Quick Drive verifies service file hashes before each call, clears development environment overrides and passes the selected game root.

Stage removal uses a hash-bound plan, ACR-closed check, global transaction lock, private-package scope check, shared-menu snapshot, verified recovery copy and metadata rollback journal. Test the destructive path only in synthetic game fixtures. Do not infer real game behavior from fixture success. The **Recovery copies** window exposes completed restore, interrupted recovery, Explorer access and confirmed backup deletion; restore requires unchanged subsequent menu/installation/catalog state. Multiple removals can be restored in reverse order. The Installed stages window also exposes explicit workspace migration, and cancellation discards only a never-applied generated review.

Before release, inspect the package, run relevant fixtures, and validate clean-PC setup, a different stage/car, Free Roam, custom catalogs and recovery. The previous Ajo/Xsara service-park result is evidence for that specific revision and combination. Keep file verification, live game behavior and measured timing separate.

`SOURCE-PROVENANCE.json` records the source checkpoint and original subdirectory. Existing Stage Workshop/Stage Lab releases and their hashes are not rewritten by this extraction.

## Stage distances

The launcher packages `app/StockStageLengths.json`, keyed by the exact stock variant IDs for Steam build 26756580. `build/AuditStageLengths.py --stage-lab <prepared-stage-lab> --stock-output app/StockStageLengths.json` regenerates it from the installed game's stage variant table with the Stage Lab decoder. Reconcile IDs and run the catalog fixture after regenerating.

New Contour source installs export the timed distance in the existing descriptor. For local legacy entries, run the same audit with `--catalogs <Quick Drive catalogs directory> --custom-output <Quick Drive data directory>/stage-lengths.json`. Quick Drive uses a local audited value only for the matching provider SHA-256 and variant ID. The audit does not modify descriptors or install packages.
