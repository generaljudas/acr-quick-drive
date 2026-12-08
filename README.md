# ACR Quick Drive

Choose a stage and a car on your desktop and start a local Free Practice session in Assetto Corsa Rally. Quick Drive opens ACR through Steam and confirms when your selection reaches the service park. You start driving with the game’s own controls.

**[Download Quick Drive v0.1.7 for Windows x64](https://github.com/generaljudas/acr-quick-drive/releases/download/v0.1.7/ACR-Quick-Drive-v0.1.7-windows.zip)** · [Release notes and SHA-256](https://github.com/generaljudas/acr-quick-drive/releases/tag/v0.1.7)

Requires **Windows x64**, Windows PowerShell 5.1 and a Steam copy of Assetto Corsa Rally on build **26756580**. This is a public preview. Each game update needs a compatibility check.

## First session

1. Close ACR. Extract the entire Windows ZIP to its own folder and open **Quick Drive.exe**.
2. If prompted, choose **Locate ACR…** and select the game folder under `steamapps\common`. Choose **Set up launcher…**, review the nine files it will add, then choose **Install add-on**. The included UE4SS add-on passes your selections to ACR and can be installed offline.
3. Pick a stage, car and mode. **Hot Lap** starts timed Free Practice. **Free Roam** turns timing off. Click **Start Session** and wait for the service park.

Quick Drive lists 60 stock stage variants, 20 cars and compatible custom tracks you already have installed. It reads your last Free Practice selection when available. Clear **Skip startup logos** to keep the normal intro. [Setup, troubleshooting and removal](docs/getting-started.md)

## Custom tracks

Stage authors can supply a small catalog entry that ties a track to its installed menu files. The launcher checks those files before adding the stage to the picker. **Installed stages…** lists recognized custom tracks. Uninstall and restore are available with a separately registered Contour stage-management service. [Catalog format and an example](docs/custom-stages.md)

## Preview coverage

A driver confirmed the Ajo Mountain Drive stage and Citroën Xsara WRC at the service park in Hot Lap using the included adapter revision. Free Roam has automated coverage. A first-time driver walkthrough on another PC, in-game Free Roam confirmation and post-removal driving checks are still open. All launcher sessions use local Free Practice with time uploads disabled. [Roadmap](docs/roadmap.md)

## Project

- [Use the command line](docs/getting-started.md#command-line)
- [Build from source and run the tests](docs/development.md)
- [Report a problem](https://github.com/generaljudas/acr-quick-drive/issues/new/choose) · [Contribute](CONTRIBUTING.md)
- [MIT License](LICENSE) · [Component licensing](docs/licensing.md) · [Third-party credits](THIRD-PARTY.md)

Quick Drive is an independent community launcher. Assetto Corsa Rally and its content belong to their respective owners.
