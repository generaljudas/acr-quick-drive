# Set up and use Quick Drive

## Install the Windows beta

1. Download **ACR-Quick-Drive-v0.2.0-beta.1-windows.zip** under **Assets** and the adjacent `.sha256` file to verify the download. The Windows ZIP contains the desktop executable, launcher scripts and pinned UE4SS add-on. GitHub’s **Source code** archives are for building the launcher yourself. [Quick Drive v0.2.0-beta.1 release](https://github.com/generaljudas/acr-quick-drive/releases/tag/v0.2.0-beta.1)
2. In PowerShell, run the command below from the download folder. Compare the full digest with the one on the release page or in the checksum file.

   ```powershell
   Get-FileHash -LiteralPath .\ACR-Quick-Drive-v0.2.0-beta.1-windows.zip -Algorithm SHA256
   ```

3. Close ACR, choose **Extract All** in Explorer, and open **Quick Drive.exe** inside the extracted folder. Keep `app`, `mod` and `runtime` with the executable.
4. If Steam discovery needs help, click **Locate ACR…** and choose the ACR game folder inside `steamapps\common`. Quick Drive verifies the Steam install record and remembers the folder for next time.
5. Click **Set up launcher…**. Read the destination and file list, then select **Install add-on**. If you already see **Start Session**, the launcher recognized a compatible installation.

The public beta requires Windows x64 with Windows PowerShell 5.1 and ACR Steam build **26756580**. Setup checks the original UE4SS ZIP and installs nine files under the game’s `acr\Binaries\Win64` directory. Setup works offline once you have the download. Steam must already be set up for offline play if you want to drive offline.

## Start a session

Pick a stage and car, choose **Hot Lap** for timed Free Practice or **Free Roam** for untimed Free Practice, then click **Start Session** once. Quick Drive opens ACR through Steam. At the service park it confirms the stage, car and mode. Use ACR’s own start control to drive.

Quick Drive reads your last Free Practice selection when it recognizes the stage and car. Before starting, it backs up an existing player save. For a standard Quick Drive installation, backups are under `%LOCALAPPDATA%\CreatorRallyQuickDrive\backups`. The adapter stops if a rally is in progress, a saved race event exists, or the local session checks fail.

**Time of day** shows the starting clock for the selected stage. Morning and Evening light use its daylight window where known. On both Contour showcases these are 08:05 and 15:45. Noon is 12:00 and Night is 23:00. Quick Drive checks the selected clock at the service park. Game setting uses ACR’s Free Practice selection.

## Weather

The weather preview requires the new launcher and its matching add-on. The published v0.2.0-beta.1 download has the earlier time picker. If you have a previous add-on, follow the [update steps](#update-or-remove-quick-drive) first.

Select **Weather** beside **Time of day**. Try **Noon** with **Heavy rain** to see the rain in daylight. To change only the weather, leave the clock on **Game setting**. The controls work with both local modes and already installed Contour tracks. No rebuild is needed.

- **Game setting** leaves Free Practice weather as ACR supplies it. Choose **Clear** to request clear skies explicitly.
- Choose **Light rain**, **Heavy rain** or **Storm** for rain. **Light clouds**, **Heavy clouds**, **Light fog** and **Heavy fog** are also available.
- **Light snow**, **Heavy snow** and **Blizzard** appear on Contour LiDAR tracks and the stock tracks outside Greece. Switching to a stage without the selected preset resets Weather to **Game setting**.

Choosing a weather preset turns off random selection and dynamic weather for that request. Quick Drive checks the settings at the service park. A snow preset does not replace the stage scenery or guarantee snow cover.

### Starting road wetness

For a wet road without rain, choose **Clear**, **Noon** and **100% (fully wet)**. For an overcast start after a shower, try **Heavy clouds** and **50%**. The picker uses 5% steps. **Game setting** leaves ACR's starting wetness alone, while **0% (dry)** explicitly requests a dry start.

Light rain requires at least 20% wetness. Heavy rain and Storm require at least 25%. If you switch to a preset that rules out your selection, the wetness picker returns to **Game setting**. If the game's own weather conflicts with your choice, select an explicit preset such as **Clear**.

This sets the water present at the start. ACR can dry or wet the road as conditions change. Quick Drive leaves the separate grip and snow accumulation settings untouched.

## Troubleshooting

| What you see | What to do |
| --- | --- |
| Windows blocks an unsigned script | Verify the ZIP digest first. If you trust the download and Windows offers **Unblock** in the ZIP’s **Properties**, select it and extract again to a fresh folder. On a managed PC, follow the administrator’s script policy. |
| Unsupported ACR build | Compare the reported Steam build with the release notes. Setup and launch require a supported build. |
| Another add-on or runtime already exists | Use the original add-on’s instructions to manage it. Quick Drive refuses to replace another installation’s files. |
| Included add-on missing or damaged | Extract the complete Windows ZIP again. Alternatively, click **Get ZIP in browser**, then **Use a ZIP…** and select the original UE4SS ZIP while it is still compressed. Setup checks its SHA-256. |
| Setup interrupted | Close ACR and use **Remove adapter** to review the previous installation. Once removal succeeds, choose **Set up launcher…** again. If a changed file blocks removal, keep it and include the message in a bug report. |
| The session expires | Quick Drive waited five minutes for a matching service park. Check the message and ACR’s screen. **Cancel request** stops a pending handoff. A stage load already dispatched to ACR can finish. |
| A custom track is missing | Confirm it is installed for this game build and its catalog matches the current menu files. Reopen the launcher after installing or updating the track. [Custom stage catalogs](custom-stages.md) |

For a bug report, include the launcher version, Steam build, stage, car, mode and last status message. Remove account names and personal paths from any screenshots or logs. [Open a report](https://github.com/generaljudas/acr-quick-drive/issues/new/choose)

## Update or remove Quick Drive

Extract each new version to a fresh folder. If the launcher reports **Ready**, use it with the existing adapter. If an owned adapter needs replacement, close ACR, review **Remove adapter**, then run setup from the new folder. Keep the previous extracted folder if you want to return to that version. Check its supported game build first.

To uninstall, close ACR, choose **Remove adapter** and review the files. Quick Drive verifies ownership, archives recognized runtime outputs and removes its loader. You can then delete the extracted application folder. User catalogs and player-save backups live separately in Local AppData. An adapter installed by a different tool must be managed through its original installer.

## Installed stages and recovery

Open **Installed stages…** to see recognized custom tracks. A separate Contour stage-management service enables the following actions for supported LiDAR tracks with verified installation receipts. The public Quick Drive ZIP includes the launcher and UE4SS. You can launch installed stages without the Contour service. Download and verify the matching [Contour Stage Manager ZIP](https://github.com/generaljudas/contour-track-painter/releases), extract it to a permanent folder and run **Register with Quick Drive.cmd**.

- **Uninstall…** shows the stage, exact file changes and recovery location. Close ACR and review the plan. Stage Manager 1.0.0-preview.5 or newer removes the selected stage from both menus and takes superseded Contour menu archives out of the game folder. Saved projects and drafts remain available for rebuilding.
- **Recovery copies…** lists backups in the Contour workspace. **Restore track…** restores a completed removal. **Recover change…** handles an interrupted operation. Restore newer removals first when later menu changes block restoration.
- **Open folder** shows the recovery files. **Delete copy…** removes an eligible backup after confirmation. Keep the copy while you may need to restore the stage.
- **Add Contour workspace…** checks an older workspace’s installation receipts. For manually installed tracks and tracks with changed files, use the original installer.

## Command line

Run these examples from the extracted launcher folder. `Catalog` lists the available IDs. `Preview` resolves the selection without starting Steam. `Start` launches the session and reports progress as JSON.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Catalog
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Preview -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Start -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap
```

Use `-TimeOfDay morning`, `noon`, `evening` or `night` with Preview or Start. The default leaves the clock to ACR. Preview reports the resolved clock for an explicit choice.

Use `-Weather` with Preview or Start. Each stage in Catalog lists its supported IDs under `weather`. For example, preview an afternoon downpour with the following command.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Preview -Stage WelesS4HafrenSouthFullForward -Car SubaruImprezaS3 -TimeOfDay evening -Weather heavyrain
```

The common choices are `default`, `clear`, `lightclouds`, `heavyclouds`, `lightrain`, `heavyrain`, `storm`, `lightfog` and `heavyfog`. Snow-enabled stages also list `lightsnow`, `heavysnow` and `blizzard`.

Use `-Wetness` with a whole percentage from 0 to 100 or `default`. For example, use `-Weather clear -Wetness 100` to start on a wet road under clear skies. Preview reports `wetness_percent` as a number or null when ACR chooses. Catalog reports the wetness range and minimums by weather.

Use `-Mode freedrive` for Free Roam and `-KeepLogos` for standard logo playback. `-Action Status` reads the current request. `-Action Cancel -RequestId <id>` cancels a pending request with that ID.

`-Action InstalledStages` lists removal availability. With the Contour service, `-Action UninstallPlan -Stage <stage-id>` prepares a review and recovery copy. Read the plan before applying it with `-Action Uninstall -PlanId <id> -Approval <same-id>`. Use `-Action RecoverUninstall` with those same ID and approval arguments for an interrupted operation.
