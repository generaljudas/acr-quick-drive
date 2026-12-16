<img src="app/QuickDrive.png" alt="ACR Quick Drive icon" width="96" height="96">

# ACR Quick Drive

Pick a stage, car, time of day, weather and starting road wetness for **Assetto Corsa Rally**. Quick Drive opens the game through Steam and takes you to the service park for local Free Practice.

**[Download Quick Drive v0.2.0-beta.2 for Windows x64](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.0-beta.2/ACR-Quick-Drive-v0.2.0-beta.2-windows.zip)** · [SHA-256](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.0-beta.2/ACR-Quick-Drive-v0.2.0-beta.2-windows.zip.sha256) · [Release notes](https://github.com/generaljudas/acr-quick-drive/releases/tag/v0.2.0-beta.2)

Requires **Windows x64**, Windows PowerShell 5.1 and **Steam ACR build 26756580**. Each game update needs a compatibility check.

**Coming from beta.1?** Extract the new ZIP once, open **Quick Drive.exe** and choose **Update add-on…** if prompted. Future releases appear in the launcher. [Update guide](docs/getting-started.md#update-or-remove-quick-drive)

## Online Time Attack preview

This branch adds **Online Time Attack** for [ACR's leaderboard mode](https://store.steampowered.com/app/3917090/). The linked beta.2 download still provides local Free Practice only. The preview needs the matching in-game add-on and has been tested with a simulated game.

Choose a stock stage and leave time, weather and starting road wetness on **Game setting**. Check **Online Time Attack** to let ACR manage conditions and leaderboard submissions. Uncheck it to use custom tracks or change conditions. [How the preview works](docs/getting-started.md#online-time-attack-preview)

## Try the same stage in different conditions

![Quick Drive with a Subaru Impreza S3 on Afon Bidno to Severn at noon, with clear skies and 100% road wetness](docs/images/quick-drive.png)

| Try this | Time of day | Weather | Starting road wetness |
| --- | --- | --- | --- |
| Dry reference run | Noon | Clear | 0% |
| Sunshine after rain | Noon | Clear | 100% |
| Fog at first light | Morning | Light fog | 50% |
| Downpour in daylight | Evening light | Heavy rain | 75% |
| Night storm | Night | Storm | Game setting |

Choose up to **11 weather presets** and set wetness in **5% steps**. Leave any control on **Game setting** to use ACR’s choice. The game evolves the road as you drive. A Castle Creek driver confirmed sunshine on a very wet road, different rainfall in Heavy rain and Storm, and lightning during Storm. [Weather options and limits](docs/getting-started.md#weather)

## First session

1. Close ACR. Extract the entire Windows ZIP to a writable local folder and open **Quick Drive.exe**.
2. If prompted, choose **Locate ACR…** and select the game folder under `steamapps\common`. Choose **Set up launcher…**, review the nine files it will add, then choose **Install add-on**. The included UE4SS add-on passes your selections to ACR and can be installed offline.
3. Pick a stage and car. Choose **Hot Lap** for a timed run or **Free Roam** to explore without timing. Set your conditions and click **Start Session** once.
4. Quick Drive confirms the session at the service park. Start driving with the game’s own controls. Both Free Practice modes keep time uploads disabled.

Quick Drive lists 60 stock stage variants, 20 cars and compatible custom tracks you already have installed. It reads your last Free Practice selection when available. Clear **Skip startup logos** to keep the normal intro. [Setup, troubleshooting and removal](docs/getting-started.md)

## Custom tracks

Build **El Habal – La Noria (6.00 km)** or **Pánuco – Copala (13.35 km)** in [Contour](https://github.com/generaljudas/contour-track-painter/releases) under **New Track → Showcase stages**. After installation, reopen Quick Drive and select the stage under **Local stages**. You can change the weather on an existing track without rebuilding it.

Stage authors can supply a small catalog entry that ties a track to its installed menu files. The launcher checks those files before adding the stage to the picker. **Installed stages…** lists recognized custom tracks. Uninstall and restore are available with a separately registered Contour stage-management service. [Catalog format and an example](docs/custom-stages.md)

## One-click updates

When a newer Windows build is available, click **Update to …**. Quick Drive downloads and checks the ZIP, replaces its packaged files, and reopens at the same shortcut with your session choices. If a release also changes the in-game script, **Update add-on…** shows the separate change for review with ACR closed.

## Project

- [Use the command line](docs/getting-started.md#command-line)
- [Build from source and run the tests](docs/development.md)
- [Report a problem](https://github.com/generaljudas/acr-quick-drive/issues/new/choose) · [Contribute](CONTRIBUTING.md)
- [MIT License](LICENSE) · [Component licensing](docs/licensing.md) · [Third-party credits](THIRD-PARTY.md)

Quick Drive is an independent community launcher. Assetto Corsa Rally and its content belong to their respective owners.
