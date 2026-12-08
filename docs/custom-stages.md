# Custom stage selection

The picker includes 60 stock stage variants and 20 cars for Steam build `26756580`. It reads the last Free Practice choice from the player's local save if the selected stage and car are in the catalog.

An existing stage-creation project can provide a private catalog beside its bridge directory. Quick Drive accepts its extra stage rows when the Steam build and the filenames, sizes and modification times of all installed mod containers match that scan.

## Adding a stage from another mod

Stage authors can provide a small JSON descriptor with their mod. Install the stage through its own installer, then place the descriptor in `%LOCALAPPDATA%\CreatorRallyQuickDrive\catalogs\`. Reopen Quick Drive. The descriptor registers the picker entry against an installed menu package. The game still validates the variant before starting Free Practice.

Quick Drive v0.1.1 also checks `releases/ajo-quickdrive.json` in the local Stage Workshop folder when that descriptor is available. Open **Stage Workshop...** to select the folder if the two projects were extracted separately. With v0.1.0, copy the same descriptor to the catalogs directory above.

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

Catalog descriptors select tracks; they do not grant file-deletion ownership. **Installed stages...** removes only supported Contour LiDAR installations verified by their workspace receipts and file hashes. Unknown custom stages remain protected. The versioned `contour-stage-management/1` service removes the selected private world/paint containers, rebuilds all four active menu tables without the selected registration, and updates matching launcher rows and ownership records. It keeps older table-only menu providers beneath the replacement so other catalog hashes remain valid. Source projects and drafts are never deletion targets.

New Contour source installs register their receipts automatically. Older workspaces can be migrated explicitly with the packaged service's `register-workspace --workspace <folder>` command; it verifies existing receipts and hashes without changing game files. Quick Drive refreshes registered workspaces and the configured Contour workspace. Unregistered workspaces are not searched across arbitrary drives.

Descriptors may optionally provide a numeric `length_km` on each stage row, representing its timed distance in kilometers. The picker shows the distance in kilometers, or meters for stages shorter than 1 km. Older descriptors remain supported and can be backfilled from a local audit of the exact menu provider.
