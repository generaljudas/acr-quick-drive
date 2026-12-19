# Custom stage selection

The picker includes 60 stock stage variants and 20 cars for Steam build `26756580`. It reads the last Free Practice choice from the player's local save if the selected stage and car are in the catalog.

An existing stage-creation project can provide a private catalog beside its bridge directory. This older format describes a flat installation. Quick Drive accepts its extra rows only when all indexes are at the top level and the Steam build, filenames, sizes and modification times match the scan.

Quick Drive scans `~mods` and its ordinary subfolders, including files directly in `Stages`, Contour Setup’s `Stages/Contour Community Stages` group and other authors’ folders. You can keep the game’s `~mods` junction to another drive. Quick Drive skips links below that mount. Keep each provider name unique across all folders and leave the `.utoc` beside its matching `.ucas`. The descriptor uses the filename alone. Duplicate provider names are ambiguous even if one copy matches the hash.

## Automatic discovery

Quick Drive 0.2.1 reads ACR Launcher’s active menu and verifies that each stage map is present. ACRLauncher Edition exports work without a separate catalog. Each priority-1 Contour ZIP contributes its own menu. Direct installations continue to use their verified catalog names and distances. Keep one copy per stage and use its original installer for removal.

After changing mods in ACR Launcher, let it finish and close it. In Quick Drive check **Stage** for **Contour Stages**, **Worldlaps** and **Mod Stages**. If a route is missing, check that it is enabled and that ACR Launcher finished merging. A disabled stage or missing map cannot be inferred from a menu row alone.

Install the mod’s matching `.pak`, `.utoc` and `.ucas` files together. Keep the mod’s menu package if it ships separately. A Worldlaps stage with its menu can appear directly in the picker. The shared menu only enables variants whose map is present.

Map-only mods such as Sando Chile need game menu entries. Check **Installed stages…** for maps marked **needs menu**. Both directions can appear when both maps and their variant rows are present.

On build `26756580`, Quick Drive reads indexed, unsigned, unencrypted single-part IoStore packages and uncompressed menu assets. The highest numeric patch suffix wins for each of the four supported tables. Equal priorities are ambiguous. Quick Drive checks the variant, track, location, level and map path together before offering a session. Unsupported layouts may still need a descriptor. The CLI’s `Catalog` output lists map-only candidates separately under `unregistered`.

## Automatic menu updates

1. Install, remove, enable or disable stages. Close ACR, ACR Launcher and Contour when finished.
2. Open Quick Drive or return to its main window. Give the files a few seconds to settle. Quick Drive checks whether the menu is current, updates it if needed and refreshes the picker. It keeps your selection if the stage is still available.
3. Pick **Sando Chile - Bio Bio Forward** or **Reverse**. The shared ACR Launcher menu uses the suffixes `SandoChlBio` and `SandoChlBioRev` respectively.

The Windows ZIP includes the offline menu builder. No ACR Launcher, Contour, Python installation or .NET 10 installation is required. Quick Drive reads your own Steam tables and enabled mods. It combines compatible Contour and Worldlaps menus and adds Free Practice entries for both directions of the supported Sando Chile Bio Bio release. It uses stock artwork for Chile. Unrecognized map-only mods still need menu entries from their author.

If an update pauses, check for incomplete packages and interrupted installations. Use **Installed stages… → Merge menu** to retry manually. The picker checks again after you close that window.

Both builders use a single **AcrLauncher Merged Tables** folder under `~mods`. The standalone builder records its output hashes in `%LOCALAPPDATA%\CreatorRallyQuickDrive`. It replaces or removes only its own verified output. An existing shared menu with matching routes can stay in place. If a previous installation left a stale menu, close the game and move just that generated folder outside `~mods` before retrying. Keep original stage and menu packages installed.

When ACR Launcher reports that the generated menu is no longer needed, Quick Drive moves the verified three-file menu outside the mod mount. Look for `QuickDrive-previous-menu-…` in the game root or beside the mod folder on another drive. This preserves the previous menu while restoring the original game tables.

When the tested per-user ACR Launcher 0.1.0 tools, map and x64 .NET 10 are available, Quick Drive automatically uses their shared builder, status and report. Neither app needs to start the other. Only this integration needs space for temporary stock copies plus 1 GB if your `~mods` junction points to another drive. The standalone builder reads stock data in place. Browsing and session previews stay read-only.

The command line supports `-Action MenuStatus` for a read-only check and `-Action MergeMenu` to update the shared menu.

Quick Drive also recognizes an enabled `CreatorRallySession` alongside `AcrLauncherExtras` in the UE4SS mod list. Quick Drive leaves that shared list untouched. Adapter updates and removal still require the original Quick Drive file list.

## Optional descriptors

Stage authors can provide a small JSON descriptor with their mod. Install the stage through its own installer, then place the descriptor in `%LOCALAPPDATA%\CreatorRallyQuickDrive\catalogs\`. Reopen Quick Drive. The descriptor registers the picker entry against an installed menu package. The game still validates the variant before starting Free Practice.

Quick Drive also checks `releases/ajo-quickdrive.json` in a recognized local Stage Workshop folder. If Quick Drive cannot find the separately extracted Workshop folder, copy that descriptor to the catalogs directory above and reopen Quick Drive.

For example, this template describes a fictitious stage. Replace the example IDs with the actual variant row and world object name. Use the file name and SHA-256 of the installed menu provider's `.utoc` file. PowerShell's `Get-FileHash -LiteralPath <path> -Algorithm SHA256` prints the digest.

```json
{
  "schema": 1,
  "build": "26756580",
  "provider": "ExampleStageMenu.utoc",
  "sha256": "REPLACE_WITH_THE_64_HEX_DIGIT_UTOC_SHA256",
  "stages": [
    {
      "id": "ExampleRoadFullForward",
      "world": "ExampleRoad",
      "name": "Example Road (Forward)",
      "region": "Local stages"
    }
  ]
}
```

Quick Drive checks the provider under `acr\Content\Paks\~mods`, its companion `.ucas` and the matching digest. Updating the provider requires an updated descriptor. Descriptors can supply stage choices only. Session modes and eligible cars are defined by the launcher.

## Managed removal

Automatic discovery and descriptors grant no file-deletion rights. **Installed stages…** lists recognized custom tracks. Removal requires the optional Contour service, a supported LiDAR installation and verified workspace receipts and file hashes. Unknown custom stages remain protected. With a separately registered Contour service, the `contour-stage-management/1` interface removes the selected private world/paint containers, rebuilds all four active menu tables without the selected registration, and updates matching launcher rows and ownership records. With Contour Stage Manager 1.0.0-preview.5 or newer, removal takes superseded Contour menu archives out of the game and points surviving descriptors to the replacement. Loading photos for retained stages and the authoring workspace are preserved. Recovery restores the previous files and descriptor references.

New Contour source installs register their receipts automatically. With the service registered, choose **Add Contour workspace…** in **Installed stages…** for older workspaces. It verifies existing receipts and hashes before offering removal. [Optional service setup](development.md#optional-contour-service) Quick Drive refreshes registered workspaces and the configured Contour workspace. Unregistered workspaces are not searched across arbitrary drives.

Descriptors may optionally provide a numeric `length_km` on each stage row, representing its timed distance in kilometers. The picker shows the distance in kilometers, or meters for stages shorter than 1 km. Older descriptors remain supported and can be backfilled from a local audit of the exact menu provider.
