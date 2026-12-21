<img src="app/QuickDrive.png" alt="ACR Quick Drive icon" width="96" height="96">

# ACR Quick Drive

## Christmas Rally · ACR Splits

**[Start here · Claim a task on the Christmas Rally checklist](https://github.com/generaljudas/acr-quick-drive/blob/feature/christmas-rally/rally/TASKS.md)**. Both partners use the same list, even when working from forks.

Our next goal is a [practice rally on two PCs](rally/PRACTICE.md) with both drivers on one ACR Splits leaderboard. The [existing launcher and provisional standings](rally/README.md) run separately. The [ACR Splits kit](rally/acrsplits/README.md) contains the stage installer, proposed client patch and scoring requirements.

To contribute, [fork Quick Drive](https://github.com/generaljudas/acr-quick-drive/fork). Even if the fork contains only `main`, you can start from the rally branch. Replace `YOUR-ACCOUNT` with the fork owner and run these commands in a fresh directory.

```sh
git clone --branch feature/christmas-rally --origin upstream https://github.com/generaljudas/acr-quick-drive.git
cd acr-quick-drive
git remote add origin https://github.com/YOUR-ACCOUNT/acr-quick-drive.git
git switch -c acr-splits-integration
git push -u origin acr-splits-integration
```

Open contributions against **`generaljudas/acr-quick-drive` → `feature/christmas-rally`**. Keep the ACR Splits client changes in a separate checkout of [ACR Splits](https://github.com/Faviogames/ACR-Splits).

### Check a fresh checkout

Use Windows x64, Windows PowerShell 5.1 and Node.js 24 from the repository root. These checks use synthetic races and require no game installation, saves or service credentials.

```powershell
node --test "rally/*.test.mjs"
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/acrsplits/Build-Pack.ps1
Expand-Archive -LiteralPath dist/Christmas-Rally-Partner.zip -DestinationPath dist/Christmas-Rally-Partner
```

The extracted kit contains the stage setup tool and the patch. Follow its [client checks](rally/acrsplits/README.md#1-add-the-stages) in the ACR Splits checkout, substituting the path to the extracted folder. The kit does not publish scores or change the live website.

## Quick Drive for Windows

Pick a stage, car, time of day, weather, starting road wetness and starting snow cover for **Assetto Corsa Rally**. Quick Drive opens the game through Steam and takes you to the service park for local Free Practice.

**[Download Quick Drive v0.2.3 for Windows x64](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.3/ACR-Quick-Drive-v0.2.3-windows.zip)** · [SHA-256](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.3/ACR-Quick-Drive-v0.2.3-windows.zip.sha256) · [Release notes](https://github.com/generaljudas/acr-quick-drive/releases/tag/v0.2.3)

Requires **Windows x64**, Windows PowerShell 5.1 and **Steam ACR build 26756580**. Each game update needs a compatibility check.

**Stage Manager is included in 0.2.3.** Open **Installed stages…** to remove a verified Contour stage. Uninstall is permanent and creates no backup. Your saved Contour projects and drafts stay in place. [Stage removal and earlier backups](docs/getting-started.md#installed-stages-and-recovery)

**Windows blocked an unsigned script?** Quick Drive 0.2.3 bundles the launcher scripts inside **Quick Drive.exe**. Extract the full Windows ZIP to a fresh folder and open the EXE there. Leave Windows script policy unchanged.

**Coming from 0.2.0-beta.1?** Extract the new ZIP once, open **Quick Drive.exe** and choose **Update add-on…** if prompted. Future releases appear in the launcher. [Update guide](docs/getting-started.md#update-or-remove-quick-drive)

![Quick Drive showing the Citroën Xsara WRC preview, specifications and livery settings](docs/images/quick-drive.png)

## Car previews and liveries

Browse **Car** to see the factory image, power, torque, drivetrain, transmission and other specifications from ACR. Use the small gear in the upper right of the car panel to select **Game setting**, **Factory livery** or a matching installed design. Choose **Update add-on…** with ACR closed to enable livery requests on an older Quick Drive installation.

Custom livery selection is experimental. We tested the launch request with a simulated game. Check the actual paint in Free Practice. [Car controls and livery folders](docs/getting-started.md#previews-and-liveries)

## Stage previews

Browse **Stage** with the mouse or arrow keys to see the road photo, route, direction and distance. Press Esc to cancel browsing. Clear **Preview** for a compact window. Stock artwork is read offline from your own game. [Preview details](docs/stage-previews.md)

## First session

1. Close ACR. Extract the entire Windows ZIP to a writable local folder and open **Quick Drive.exe**.
2. If prompted, choose **Locate ACR…** and select the game folder under `steamapps\common`. Choose **Set up launcher…**, review the nine files it will add, then choose **Install add-on**. The included UE4SS add-on passes your selections to ACR and can be installed offline.
3. Pick a stage and car. Choose **Hot Lap** for a timed run or **Free Roam** to explore without timing. On snow-enabled stages, choose **Starting snow cover** in 5% steps. Set your conditions and click **Start Session** once.
4. Quick Drive confirms the session at the service park. Start driving with the game’s own controls. Sessions stay local with time uploads disabled.

Quick Drive lists 60 stock stage variants, 20 cars and compatible custom tracks you already have installed. It reads your last Free Practice selection when available. Clear **Skip startup logos** to keep the normal intro. [Setup, troubleshooting and removal](docs/getting-started.md)

## Custom tracks

Already using **ACR Launcher**? Install or enable your stages there, let it finish merging, then close it and open Quick Drive. Choose your route under **Stage**. No second install or Contour editor is needed. Keep managing those mods in ACR Launcher.

[Download El Habal, Pánuco or Castle Creek](https://generaljudas.github.io/contour-track-painter/). For a new install, pick **ACRLauncher Edition** if you use that launcher, or **Contour Setup** for direct installation. In Quick Drive look under **Contour Stages** for imports or **Local stages** for directly installed copies. Worldlaps and Sando Chile routes also work with a compatible merged menu.

Quick Drive checks the stage menu when it opens and when enabled stages change. Leave the main window open and close ACR, Contour and ACR Launcher when you finish installing or removing stages. The picker refreshes automatically. Quick Drive includes an offline builder and shares one menu with ACR Launcher if you use both. [Menu setup, automatic discovery and optional catalogs](docs/custom-stages.md)

## One-click updates

When a newer Windows build is available, click **Update to …**. Quick Drive downloads and checks the ZIP, replaces its packaged files, and reopens at the same shortcut with your session choices. If a release also changes the in-game script, **Update add-on…** shows the separate change for review with ACR closed.

## Project

- [Use the command line](docs/getting-started.md#command-line)
- [Build from source and run the tests](docs/development.md)
- [Report a problem](https://github.com/generaljudas/acr-quick-drive/issues/new/choose) · [Contribute](CONTRIBUTING.md)
- [MIT License](LICENSE) · [Component licensing](docs/licensing.md) · [Third-party credits](THIRD-PARTY.md)

Quick Drive is an independent community launcher. Assetto Corsa Rally and its content belong to their respective owners.
