# Set up and use Quick Drive

## Install Quick Drive on Windows

Already installed 0.2.0-beta.1 or an earlier preview? [Move to the new updater](#update-or-remove-quick-drive).

**Windows blocked a launcher script?** Quick Drive 0.2.3 bundles the scripts inside **Quick Drive.exe**. If an older version cannot open, extract the new ZIP to a fresh folder and update your shortcut. Leave Windows script policy unchanged.

1. Download [ACR-Quick-Drive-v0.2.3-windows.zip](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.3/ACR-Quick-Drive-v0.2.3-windows.zip) and its [SHA-256 checksum](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.3/ACR-Quick-Drive-v0.2.3-windows.zip.sha256). The Windows ZIP contains the desktop launcher, Contour Stage Manager, updater, guides and pinned UE4SS add-on. GitHub’s **Source code** archives are for developers.
2. In PowerShell, run the command below from the download folder. Compare the full digest with the one on the release page or in the checksum file.

   ```powershell
   Get-FileHash -LiteralPath .\ACR-Quick-Drive-v0.2.3-windows.zip -Algorithm SHA256
   ```

3. Close ACR, choose **Extract All** in Explorer and open **Quick Drive.exe** inside the extracted folder. Use a writable local folder. Keep all the files together, including `AppUpdater.exe` and `PACKAGE-MANIFEST.json`.
4. If Steam discovery needs help, click **Locate ACR…** and choose the ACR game folder inside `steamapps\common`. Quick Drive verifies the Steam install record and remembers the folder for next time.
5. Click **Set up launcher…**. Read the destination and file list, then select **Install add-on**. If you already see **Start Session**, the launcher recognized a compatible installation.

Quick Drive requires Windows x64 with Windows PowerShell 5.1 and ACR Steam build **26756580**. Setup checks the original UE4SS ZIP and installs nine files under the game’s `acr\Binaries\Win64` directory. Setup works offline once you have the download. Steam must already be set up for offline play if you want to drive offline.

## Previews and liveries

Turn on **Preview** and open **Stage** or **Car**. Move the mouse over a row or use the arrow keys to preview it. Escape restores the previous selection. The stage view shows the photo and route. The car view shows ACR’s specifications, including output, gearing and driven wheels. These are game values for build 26756580.

Click the **gear** in the top right of the car preview. **Game setting** keeps ACR’s preference. **Factory livery** requests the original design. Eligible installed designs appear below those options. Quick Drive keeps your choices per car while the window is open. ACR may remember your choice when it saves your profile.

ACR stores designs in your Windows Documents folder under `My Games\acr\Liveries\<car ID>\<design>\livery.json`. Use the folders created by the game. Avoid names beginning with an underscore. Reopen the gear menu after adding a design. A local **preview.png** or **preview.jpg** beside the JSON can supply a screenshot up to 6 MB and 4096 pixels per side. Without one, the panel shows the factory car and names the requested design. It does not render DDS textures on a model.

On an older Quick Drive installation, close ACR and choose **Update add-on…** to review and apply the matching session script. An older externally managed Stage Lab script supports **Game setting** only until its owner updates it. Quick Drive leaves that script alone.

The livery option is experimental. The adapter checks the selected car’s livery preference before travel and at the service park. Check the painted vehicle in Free Practice. If ACR does not register the design, choose **Game setting** or another design. [Official livery templates and guide](https://support.505games.com/hc/en/assetto-corsa-rally/articles/assetto-corsa-rally-0-6-update-steam-6)

## Dark mode

Check the box at the top right of the launcher or press **Alt+D**. Use the same control to switch back. Quick Drive starts in light mode and remembers your choice for this Windows account. Windows High Contrast takes priority.

The theme also applies to setup, installed stages and recovery. It leaves your driving conditions alone. To drive at night, choose **Night** under **Time of day**.

## Start a session

Pick a stage and car, choose **Hot Lap** for timed Free Practice or **Free Roam** for untimed Free Practice, then click **Start Session** once. Quick Drive opens ACR through Steam. At the service park it confirms the stage, car and mode. Use ACR’s own start control to drive.

Quick Drive reads your last Free Practice selection when it recognizes the stage and car. Before starting, it backs up an existing player save. For a standard Quick Drive installation, backups are under `%LOCALAPPDATA%\CreatorRallyQuickDrive\backups`. The adapter stops if a rally is in progress, a saved race event exists, or the local session checks fail.

**Time of day** shows the starting clock for the selected stage. Morning and Evening light use its daylight window where known. On both Contour showcases these are 08:05 and 15:45. Noon is 12:00 and Night is 23:00. Quick Drive checks the selected clock at the service park. Game setting uses ACR’s Free Practice selection.

## Weather

![Quick Drive configured for a sunny session with a fully wet road](images/quick-drive.png)

Select **Weather** beside **Time of day**. Try **Noon** with **Heavy rain** to see the rain in daylight. To change only the weather, leave the clock on **Game setting**. The controls work with both local modes and already installed Contour tracks. No rebuild is needed.

- **Game setting** leaves Free Practice weather as ACR supplies it. Choose **Clear** to request clear skies explicitly.
- Choose **Light rain**, **Heavy rain** or **Storm** for rain. **Light clouds**, **Heavy clouds**, **Light fog** and **Heavy fog** are also available.
- **Light snow**, **Heavy snow** and **Blizzard** appear on Contour LiDAR tracks and the stock tracks outside Greece. Switching to a stage without the selected preset resets Weather to **Game setting**.

Choosing a weather preset turns off random selection and dynamic weather for that request. Quick Drive checks the settings at the service park. A snow preset does not replace the stage scenery or guarantee snow cover.

### Starting road wetness

For a wet road without rain, choose **Clear**, **Noon** and **100% (fully wet)**. For an overcast start after a shower, try **Heavy clouds** and **50%**. The picker uses 5% steps. **Game setting** leaves ACR's starting wetness alone, while **0% (dry)** explicitly requests a dry start.

Light rain requires at least 20% wetness. Heavy rain and Storm require at least 25%. If you switch to a preset that rules out your selection, the wetness picker returns to **Game setting**. If the game's own weather conflicts with your choice, select an explicit preset such as **Clear**.

This sets the water present at the start. ACR can dry or wet the road as conditions change. ACR manages the separate grip setting.

### Starting snow cover

Choose **Starting snow cover** on a snow-enabled stage to set the initial accumulation in 5% steps. For falling snow with buildup already requested at the start, choose **Blizzard** and **100%**. Choose **0%** for a bare start, or **Game setting** to use ACR’s initial value. You can also request existing snow under clear skies. The service park confirmation reports the starting setting. Visible coverage depends on the stage’s materials.

## Troubleshooting

| What you see | What to do |
| --- | --- |
| Windows blocks an unsigned .ps1 file | Check that your shortcut opens **Quick Drive.exe** from the new folder. Versions through 0.2.1 load separate scripts. For an older version, verify the ZIP checksum first. If you trust the download and Windows offers **Unblock** in the ZIP’s **Properties**, select it and extract again to a fresh folder. On a managed PC, follow the administrator’s script policy. |
| Unsupported ACR build | Compare the reported Steam build with the release notes. Setup and launch require a supported build. |
| Another add-on or runtime already exists | Use the original add-on’s instructions to manage it. Quick Drive refuses to replace another installation’s files. |
| Included add-on missing or damaged | Extract the complete Windows ZIP again. Alternatively, click **Get ZIP in browser**, then **Use a ZIP…** and select the original UE4SS ZIP while it is still compressed. Setup checks its SHA-256. |
| Setup interrupted | Close ACR and use **Remove adapter** to review the previous installation. Once removal succeeds, choose **Set up launcher…** again. If a changed file blocks removal, keep it and include the message in a bug report. |
| An update fails | Close other copies, check your connection and use **Retry update**. If a local file conflicts, keep your edits and extract the complete release to a fresh writable folder. |
| No update button | The button appears when a newer compatible release is found and a session launch is idle. Open the desktop executable with an internet connection or use the [release page](https://github.com/generaljudas/acr-quick-drive/releases). |
| The session expires | Quick Drive waited five minutes for a matching service park. Check the message and ACR’s screen. **Cancel request** stops a pending handoff. A stage load already dispatched to ACR can finish. |
| A custom track is missing | Confirm it is installed for this game build and its catalog matches the current menu files. Reopen the launcher after installing or updating the track. [Custom stage catalogs](custom-stages.md) |

For a bug report, include the launcher version, Steam build, stage, car, mode and last status message. Remove account names and personal paths from any screenshots or logs. [Open a report](https://github.com/generaljudas/acr-quick-drive/issues/new/choose)

## Update or remove Quick Drive

### From 0.2.0-beta.1 or an older preview

1. Close ACR and the old launcher. Download and extract the [Windows ZIP](#install-quick-drive-on-windows) into a new writable folder. Keep your previous folder until the upgrade works.
2. Open the new **Quick Drive.exe** and point your shortcut to it once.
3. If you see **Update add-on…**, review the file path and backup location, then choose **Yes**. This replaces the session script for a verified Quick Drive installation and saves the previous script under `%LOCALAPPDATA%\CreatorRallyQuickDrive\adapter-backups`. UE4SS, stages and unrelated mods stay in place.
4. If you see **Start Session**, the add-on already matches. If you see **Set up launcher…**, follow the first-install instructions. For an externally managed add-on, use its original installer.

### From 0.2.0-beta.2 onward

The desktop launcher checks GitHub in the background. A beta can pick up newer betas and stable releases. When **Update to …** appears next to **Start Session**, click it once. Quick Drive checks the download against GitHub’s SHA-256, updates the packaged app files and restarts at the same path. It restores the stage, car, mode, time, weather, wetness, starting snow cover, livery and logo preference when those choices are available. Files you added, custom stages and Stage Manager registration stay in place.

Let any session launch finish before updating. If a release includes a new session script, close ACR and use **Update add-on…** as described above. A background update check never changes the game directory.

### Remove Quick Drive

To uninstall, close ACR, choose **Remove adapter** and review the files. Quick Drive verifies ownership, archives recognized runtime outputs and removes its loader. You can then delete the extracted application folder. User catalogs and player-save backups live separately in Local AppData. An adapter installed by a different tool must be managed through its original installer.

## Installed stages and recovery

Open **Installed stages…** to see recognized custom tracks. Quick Drive includes **Contour Stage Manager 1.0.0-preview.9**. It works immediately after extraction or an in-app update, even if you previously registered an older copy. You do not need to install Contour or register a separate service. Use ACR Launcher for tracks it manages.

- **Uninstall…** shows the exact file changes for one stage or the selected list and combined size for a batch. Close ACR first. Use Ctrl+click for individual stages or Shift+click for a range. Deselect any protected rows. Confirm the batch once. Quick Drive checks each plan and runs the queue unattended. **Stop queue** finishes any removal already underway and keeps the remaining stages. Earlier removals stay in effect. Confirming removes the stage and updates the menus without creating a backup. You can rebuild it from a saved Contour project. Projects and drafts stay in place.
- **Previous backups…** appears if you have backups from earlier removals. Restore newer removals first if later menu changes block restoration. **Delete copy…** removes a selected backup after confirmation.
- **Recover change…** appears after an interruption. It restores the originals if the menu update did not finish. If the menu update succeeded, choose **Finish uninstall…** to delete any remaining temporary files.
- **Add Contour workspace…** checks an older workspace’s installation receipts. For manually installed tracks and tracks with changed files, use the original installer.

## Command line

For **0.2.3**, run these examples in PowerShell from the extracted launcher folder. Pipe the output to `Out-Host` to wait for the Windows application and display its JSON, or to `ConvertFrom-Json` to work with the results. `Catalog` lists the available IDs. `Preview` resolves the selection without starting Steam. `Start` launches the session and reports progress as JSON.

```powershell
& '.\Quick Drive.exe' -Action Catalog | Out-Host
& '.\Quick Drive.exe' -Action Preview -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap | Out-Host
& '.\Quick Drive.exe' -Action Start -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap | Out-Host
```

For **0.2.1 and earlier**, replace `& '.\Quick Drive.exe'` with `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1`.

Pass `-Snow 75` to Preview or Start to request 75% initial snow on a snow-enabled stage. The CLI accepts whole percentages from 0 to 100.

Use `-TimeOfDay morning`, `noon`, `evening` or `night` with Preview or Start. The default leaves the clock to ACR. Preview reports the resolved clock for an explicit choice.

Use `-Weather` with Preview or Start. Each stage in Catalog lists its supported IDs under `weather`. For example, preview an afternoon downpour with the following command.

```powershell
& '.\Quick Drive.exe' -Action Preview -Stage WelesS4HafrenSouthFullForward -Car SubaruImprezaS3 -TimeOfDay evening -Weather heavyrain | Out-Host
```

The common choices are `default`, `clear`, `lightclouds`, `heavyclouds`, `lightrain`, `heavyrain`, `storm`, `lightfog` and `heavyfog`. Snow-enabled stages also list `lightsnow`, `heavysnow` and `blizzard`.

Use `-Wetness` with a whole percentage from 0 to 100 or `default`. For example, use `-Weather clear -Wetness 100` to start on a wet road under clear skies. Preview reports `wetness_percent` as a number or null when ACR chooses. Catalog reports the wetness range and minimums by weather.

Use `-Mode freedrive` for Free Roam and `-KeepLogos` for standard logo playback. `-Action Status` reads the current request. `-Action Cancel -RequestId <id>` cancels a pending request with that ID.

`-Action InstalledStages` lists removal availability. With the Contour service, `-Action UninstallPlan -Stage <stage-id>` prepares a permanent removal review without a recovery copy. Read the plan before applying it with `-Action Uninstall -PlanId <id> -Approval <same-id>`. Use `-Action RecoverUninstall` with those same ID and approval arguments for an interrupted operation.
