# Custom stage selection

The picker includes 60 stock stage variants and 20 cars for Steam build `26756580`. It reads the last Free Practice choice from the player's local save if the selected stage and car are in the catalog.

An existing stage-creation project can provide a private catalog beside its bridge directory. This older format describes a flat installation. Quick Drive accepts its extra rows only when all indexes are at the top level and the Steam build, filenames, sizes and modification times match the scan.

Quick Drive scans `~mods` and its ordinary subfolders, including files directly in `Stages`, Contour Setup’s `Stages/Contour Community Stages` group and other authors’ folders. You can keep the game’s `~mods` junction to another drive. Quick Drive skips links below that mount. Keep each provider name unique across all folders and leave the `.utoc` beside its matching `.ucas`. The descriptor uses the filename alone. Duplicate provider names are ambiguous even if one copy matches the hash.

## Automatic discovery

Install the mod’s matching `.pak`, `.utoc` and `.ucas` files together. Keep the mod’s menu package if it ships separately. Reopen Quick Drive. A Worldlaps stage with its menu can appear directly in the picker. The shared menu only enables variants whose map is present.

Map-only mods such as Sando Chile need game menu entries. Check **Installed stages…** for maps marked **needs menu**. Both directions can appear when both maps and their variant rows are present.

On build `26756580`, Quick Drive reads indexed, unsigned, unencrypted single-part IoStore packages and uncompressed menu assets. The highest numeric patch suffix wins for each of the four supported tables. Equal priorities are ambiguous. Quick Drive checks the variant, track, location, level and map path together before offering a session. Unsupported layouts may still need a descriptor. The CLI’s `Catalog` output lists map-only candidates separately under `unregistered`.

## Merge the stage menu in Quick Drive

1. Finish installing or changing stages. Close ACR, ACR Launcher and Contour.
2. Choose **Installed stages… → Merge menu**. Wait for the result, then close the stages window to refresh the picker.
3. Choose the Sando Chile entry ending in `SandoChlBio` for forward or `SandoChlBioRev` for reverse.

This optional action runs VictorLab75’s installed ACR Launcher 0.1.0 menu libraries directly. It requires the default per-user installation, its matching build map, retoc and local Oodle runtime, plus x64 .NET 10. Quick Drive verifies the supported files before use. It does not start ACR Launcher or ACR, download tools, or enable disabled mods. Ordinary browsing and session previews remain read-only.

Both apps use the same **AcrLauncher Merged Tables** package and the same status and report under `%LOCALAPPDATA%\AcrLauncher`. Either app can refresh the menu. A current menu is reused. Run **Merge menu** after changing enabled mods. Resolve any interrupted Contour changes first. If another operation holds the shared lock, let it finish and retry.

Keep the game and active mods on the same drive when possible. For a local `~mods` junction to another drive, a changed menu needs temporary room on the mod drive for the stock packages plus 1 GB of headroom. Quick Drive removes that staging copy on completion or failure. A current menu needs no staging.

The command line supports `-Action MenuStatus` for a read-only check and `-Action MergeMenu` to update the shared menu.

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
