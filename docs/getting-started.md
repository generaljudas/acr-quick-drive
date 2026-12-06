# ACR Quick Drive

Pick a stage, car and local session. Press **Start Session**. Quick Drive opens Assetto Corsa Rally through Steam, skips the startup logos by default and brings you to the service park. You decide when to drive.

Quick Drive v0.1.1 runs from this folder. Double-click **Quick Drive.cmd**. If you downloaded Stage Workshop, keep its folder structure when extracting the archive.

## First launch

1. Close ACR and extract the launcher ZIP. Double-click **Quick Drive.cmd**. It uses the Windows PowerShell 5.1 and desktop controls included with Windows.
2. On a fresh installation, download the pinned runtime ZIP below and leave it **zipped** beside **Quick Drive.cmd**. Choose **Set up launcher…**, review the listed files, and approve. Players with the matching original project adapter can go straight to **Start Session**. [Download the pinned UE4SS runtime (8.35 MiB)](https://raw.githubusercontent.com/khanhonthetrack/acr-daily/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/mod/ue4ss/UE4SS_v3.0.1-1208-g6f8dc3cc.zip)
3. Select a stage, car, and **Hot Lap** or **Free Roam**. Click **Start Session** once. Engine initialization and stage loading still take place. At the service park, use ACR’s own Start Session control when you are ready to drive.

Supported configuration is the Windows Steam edition of **Assetto Corsa Rally**, build **26756580**. Setup checks the installed build and the runtime ZIP's SHA-256. Both ZIPs can be transferred to an offline machine with Steam and the game already set up for offline play. Quick Drive does its work locally. Steam manages its own connectivity. The release scripts are unsigned and subject to your Windows script policy.

## Local sessions

| Picker choice | In ACR |
| --- | --- |
| Hot Lap | Timed Free Practice on the selected stage |
| Free Roam | Free Practice with Free Drive enabled and timing disabled |

The adapter requires a standalone world and the native Free Practice event with time uploads disabled. It stops if these checks fail or a saved rally is active. Multiplayer, leaderboard Time Attack, and other event types are outside this release. These restrictions apply to requests from Quick Drive. ACR’s own menus and Steam settings remain under the player's control.

The picker includes 60 stock stage variants and 20 cars for the supported build. A custom stage must already be registered in ACR and available in a compatible local catalog. The launcher download contains no stages. Where possible the picker opens with the car and stage from your saved selection. [Adding custom stages](custom-stages.md)

**Stage Workshop...** opens the local Ajo cooking and installation window. Closing that window refreshes the stage picker. Quick Drive checks the Workshop descriptor against the installed menu provider before showing the Ajo entry. When using the stand-alone Quick Drive release, extract Stage Workshop first and select its folder when prompted. You can also open **Stage Workshop.cmd** directly, including before setting up Quick Drive.

## Setup and removal

Setup installs the pinned third-party UE4SS runtime and the local session adapter under the game's `acr\Binaries\Win64` directory. The runtime loads with the game. The adapter acts only on an unexpired local launch request. A different existing mod loader is left in place. **Remove adapter** removes an installation owned by this launcher with ACR closed. An adapter owned by the original project stays under that project's installer. [Runtime and research credits](../THIRD-PARTY.md)

## Command-line access

Run from the extracted launcher directory. `Catalog` returns the available IDs, and `Preview` resolves the selection without opening Steam. `Start` reports progress and completes when the stage, car, mode, world and service park match.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Catalog
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Preview -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\app\QuickDrive.ps1 -Action Start -Stage GreeceS3ElatiaCut2Forward -Car Peugeot306IIMaxiKitCar -Mode hotlap
```

Use `-Mode freedrive` for Free Roam or `-KeepLogos` for standard logo playback. `-Action Status` reads the current local request. `-Action Cancel -RequestId <id>` cancels a pending handoff. A stage load already dispatched to ACR can finish.

## What has been tested

The packaged Lua adapter is the exact revision that reached **Ajo Mountain Drive – Elatia Style (Forward)** with the **Citroën Xsara WRC** in timed Free Practice. The driver confirmed the selected track, car and service park. In that run ACR confirmed arrival in 30.28 seconds. That timing is specific to the test installation. Free Roam has simulated coverage and awaits a driver-confirmed run.
