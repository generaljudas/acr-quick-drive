<img src="app/QuickDrive.png" alt="ACR Quick Drive icon" width="96" height="96">

# ACR Quick Drive

Choose a stage and a car on your desktop and start a local Free Practice session in Assetto Corsa Rally. Quick Drive opens ACR through Steam and confirms when your selection reaches the service park. You start driving with the game’s own controls.

**[Download Quick Drive v0.2.0-beta.1 for Windows x64](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.2.0-beta.1/ACR-Quick-Drive-v0.2.0-beta.1-windows.zip)** · [Release notes and SHA-256](https://github.com/generaljudas/acr-quick-drive/releases/tag/v0.2.0-beta.1)

Requires **Windows x64**, Windows PowerShell 5.1 and a Steam copy of Assetto Corsa Rally on build **26756580**. This is a Windows beta. Each game update needs a compatibility check.

## First session

1. Close ACR. Extract the entire Windows ZIP to its own folder and open **Quick Drive.exe**.
2. If prompted, choose **Locate ACR…** and select the game folder under `steamapps\common`. Choose **Set up launcher…**, review the nine files it will add, then choose **Install add-on**. The included UE4SS add-on passes your selections to ACR and can be installed offline.
3. Pick a stage, car and mode. **Hot Lap** starts timed Free Practice. **Free Roam** turns timing off. Choose **Time of day** and click **Start Session**. Wait for the service park.

**Weather preview** is available in this branch with the matching add-on. The published beta.1 predates this feature. For a wet road after rain, choose **Clear** and set **Starting road wetness** to **100%**. Choose time, weather and wetness independently or leave any control on **Game setting**. [Presets and stage support](docs/getting-started.md#weather)

Quick Drive lists 60 stock stage variants, 20 cars and compatible custom tracks you already have installed. It reads your last Free Practice selection when available. Clear **Skip startup logos** to keep the normal intro. [Setup, troubleshooting and removal](docs/getting-started.md)

## Custom tracks

Build **El Habal – La Noria (6.00 km)** or **Pánuco – Copala (13.35 km)** in [Contour](https://github.com/generaljudas/contour-track-painter/releases) under **New Track → Showcase stages**. After installation, reopen Quick Drive and select the stage for offline practice. The optional Stage Manager download is on the same Contour release page.

Stage authors can supply a small catalog entry that ties a track to its installed menu files. The launcher checks those files before adding the stage to the picker. **Installed stages…** lists recognized custom tracks. Uninstall and restore are available with a separately registered Contour stage-management service. [Catalog format and an example](docs/custom-stages.md)

> Online Uploads unsupported for now, tool was originally made for quickly testing custom tracks, feel free to implement the feature yourself, thank you!

## Project

- [Use the command line](docs/getting-started.md#command-line)
- [Build from source and run the tests](docs/development.md)
- [Report a problem](https://github.com/generaljudas/acr-quick-drive/issues/new/choose) · [Contribute](CONTRIBUTING.md)
- [MIT License](LICENSE) · [Component licensing](docs/licensing.md) · [Third-party credits](THIRD-PARTY.md)

Quick Drive is an independent community launcher. Assetto Corsa Rally and its content belong to their respective owners.
