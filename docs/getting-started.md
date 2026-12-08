# ACR Quick Drive

Pick a stage, car and local session. Press **Start Session**. Quick Drive opens Assetto Corsa Rally through Steam, skips the startup logos by default and brings you to the service park. You decide when to drive.

Quick Drive v0.1.6 runs from this folder. Double-click **Quick Drive.exe**. Keep the complete extracted folder, including `providers` and `runtime`, together. If you downloaded Stage Workshop, keep its folder structure when extracting the archive.

## First launch

1. Close ACR and extract the launcher ZIP. Double-click **Quick Drive.exe**. It uses the Windows PowerShell 5.1 and desktop controls included with Windows.
2. On first use, choose **Set up launcher…**. Quick Drive uses the included UE4SS add-on to tell ACR which stage and car you chose. Review the listed changes and choose **Install add-on**. If you already have the matching adapter installed, you can go straight to **Start Session**.
3. Select a stage, car, and **Hot Lap** or **Free Roam**. Click **Start Session** once. Engine initialization and stage loading still take place. At the service park, use ACR’s own Start Session control when you are ready to drive.

Supported configuration is the Windows Steam edition of **Assetto Corsa Rally**, build **26756580**. Setup checks the installed build and the included add-on ZIP. The Quick Drive ZIP can be transferred to an offline machine with Steam and the game already set up for offline play. Steam manages its own connectivity. The release scripts are unsigned and subject to your Windows script policy.

If Quick Drive cannot find the game, click **Locate ACR…** and choose the Assetto Corsa Rally game folder inside your Steam library's `steamapps/common` directory. Quick Drive checks the matching Steam install record and remembers the verified folder as a fallback. Steam still starts the game when you click **Start Session**.

If setup says the add-on is missing or damaged, extract the complete Quick Drive ZIP again. You can also choose **Get ZIP in browser** and then **Use a ZIP…** to select the original add-on ZIP. Keep that archive zipped. [Download the matching add-on ZIP](https://raw.githubusercontent.com/khanhonthetrack/acr-daily/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/mod/ue4ss/UE4SS_v3.0.1-1208-g6f8dc3cc.zip)

If the main window says setup was interrupted, close ACR and use **Remove adapter** to review and clean up the previous attempt. Then choose **Set up launcher…** again.

## Local sessions

| Picker choice | In ACR |
| --- | --- |
| Hot Lap | Timed Free Practice on the selected stage |
| Free Roam | Free Practice with Free Drive enabled and timing disabled |

The adapter requires a standalone world and the native Free Practice event with time uploads disabled. It stops if these checks fail or a saved rally is active. Multiplayer, leaderboard Time Attack, and other event types are outside this release. These restrictions apply to requests from Quick Drive. ACR’s own menus and Steam settings remain under the player's control.

The picker includes 60 stock stage variants and 20 cars for the supported build. A custom stage must already be registered in ACR and available in a compatible local catalog. The launcher download contains no stages. Where possible the picker opens with the car and stage from your saved selection. [Adding custom stages](custom-stages.md)

For a compatible Ajo installation, Quick Drive checks the Workshop descriptor against the installed menu provider before showing the stage. Launch **Stage Workshop.cmd** from the separate Workshop folder to manage that installation. [Adding custom stages](custom-stages.md)

## Setup and removal

UE4SS comes from an open-source project. It lets Quick Drive's adapter tell ACR which stage and car you chose, so you can skip picking them again in the game's menus. Quick Drive ships the verified ZIP with its MIT license in `runtime/ue4ss`. **Set up launcher…** uses that copy offline and shows what will change before you approve.

Setup installs the UE4SS files Quick Drive needs and its session adapter under the game's `acr\Binaries\Win64` directory. The adapter acts on an unexpired local launch request. **Remove adapter** reviews and removes the installation owned by Quick Drive with ACR closed. For an adapter installed by another tool, use that tool's setup or removal instructions. [Runtime and research credits](../THIRD-PARTY.md)

## Uninstalling tracks

Close ACR, choose **Installed stages...** above the stage picker, select a track, then choose **Uninstall...**. Review the track name and file changes, then press **Uninstall**. The stage disappears from ACR and the launcher. Your Contour projects, paintings and saved drafts stay in their workspace so you can build and install them again. Other tracks retain their shared menu entries.

This preview supports private Contour LiDAR stages with intact installation receipts. Stock tracks are protected; unknown or manually installed mods are shown as protected and need their original installer. Changed or incomplete files block removal. The complete launcher ZIP includes the required Contour service; the editor need not be open. A source checkout can use a registered service artifact as described in [development](development.md).

Quick Drive makes a recovery copy in the Contour workspace before removal, so uninstalling frees space in the game folder while retaining those backup bytes. Choose **Recovery copies...** to see each copy's track, date, size and status. **Restore track...** reinstalls its track files and previous menu/launcher entries; **Open folder** shows the copy in Explorer; **Delete copy...** frees its backup space after confirmation without changing installed tracks, projects or drafts. After deleting a copy, you can still rebuild from the saved Contour project.

An interrupted change is marked **Interrupted - recover** and offers **Recover change...** in the same window. Close ACR before restoring or recovering. Restore refuses to overwrite later stage/menu/catalog changes; restore newer removals first, or rebuild and install from Contour. Recovery copies remain visible after restore until you delete them. **Remove adapter** is separate and removes the launcher integration only.

If an older Contour track is protected because its workspace has not been registered, use **Add Contour workspace...** and choose the workspace containing its `builds` and `engine-state` folders. Quick Drive verifies the original receipts; manually installed or altered packages stay protected.

Cancelling the uninstall confirmation discards its temporary preview copy without changing the installed track.

## Command-line access

Run from the extracted launcher directory. `Catalog` returns the available IDs, and `Preview` resolves the selection without opening Steam. `Start` reports progress and completes when the stage, car, mode, world and service park match.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Catalog
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Preview -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Start -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap
```

Use `-Mode freedrive` for Free Roam or `-KeepLogos` for standard logo playback. `-Action Status` reads the current local request. `-Action Cancel -RequestId <id>` cancels a pending handoff. A stage load already dispatched to ACR can finish.

`-Action InstalledStages` lists removal availability. `-Action UninstallPlan -Stage lidar-<12 hex digits>` prepares a reviewable plan and recovery copy without changing the game. After reviewing it, `-Action Uninstall -PlanId <id> -Approval <same id>` applies exactly that plan with ACR closed. `-Action RecoverUninstall -PlanId <id> -Approval <same id>` recovers an interrupted operation. Plans are invalidated by changes to files, menu providers or relevant installation/catalog records.

## What has been tested

The packaged Lua adapter is the exact revision that reached **Ajo Mountain Drive – Elatia Style (Forward)** with the **Citroën Xsara WRC** in timed Free Practice. The driver confirmed the selected track, car and service park. In that run ACR confirmed arrival in 30.28 seconds. That timing is specific to the test installation. Free Roam has simulated coverage and awaits a driver-confirmed run.
