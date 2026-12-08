# ACR Quick Drive

**Pick a track and car, press Start Session, and arrive at the service park.** Quick Drive is an independent Windows launcher for owners of Assetto Corsa Rally. It makes repeated track testing easier by handling local session setup and skipping startup logos by default.

**Status: early preview, v0.1.6 source.** The launcher has a Windows ZIP build and a driver-confirmed Ajo/Xsara session. Broader game-build and clean-PC testing is still needed. Supported ACR Steam build: **26756580**.

## Get started

1. Close ACR and open **Quick Drive.exe** from the extracted launcher ZIP. From source, [build the desktop launcher](docs/development.md).
2. If Quick Drive cannot find ACR, click **Locate ACR…** and select its Steam game folder. On first use, choose **Set up launcher…**. Quick Drive checks the included add-on, then shows the files it will add. Choose **Install add-on** to finish.
3. Choose a track, car and **Hot Lap** or **Free Roam**, then press **Start Session**.

At the service park, start driving through ACR's own controls. Normal engine initialization and stage loading still happen. [Full setup and removal guide](docs/getting-started.md)

UE4SS is a third-party add-on that lets Quick Drive pass your stage and car choices to ACR. The release ZIP includes the verified copy, so the one-time setup can run offline. [Add-on source and license](THIRD-PARTY.md)

## What it does

- Launches local timed Free Practice (**Hot Lap**) or untimed Free Practice (**Free Roam**).
- Offers stock tracks/cars and compatible installed custom-stage catalogs.
- Remembers the saved selection where possible and makes logo skipping optional.
- Provides a command-line interface using the same session logic as the window.
- **Installed stages...** lists custom tracks and uninstalls supported Contour LiDAR stages after confirmation, keeping projects, drafts and other tracks.
- **Recovery copies...** restores removed stages, recovers interrupted changes, opens backup folders and deletes unneeded copies through the UI.

Contour creates and paints tracks; Quick Drive launches installed tracks. They are separate apps with separate releases. [Contour Track Painter](https://github.com/generaljudas/contour-track-painter)

## Current limits

Windows Steam edition only. Multiplayer, ranked/online Time Attack and leaderboard submission are outside this preview. **Time-of-day selection is planned, not implemented.** Free Roam has fixture coverage and still needs a driver-confirmed coverage run. Existing adapters or unsupported game builds can block setup.

The launcher ZIP includes the pinned UE4SS add-on and a versioned Contour stage-management service with its runtimes. Stock resources come from the owner's ACR installation. Source-code licensing is being finalized before a public open-source release; existing dependency notices remain in force.

## How it works

A PowerShell desktop window writes a short-lived local request. A game-side Lua adapter checks the selected stage, car and supported local mode, then hands the request to ACR and reports arrival at the service park. It uses the pinned UE4SS runtime supplied during setup.

Setup and removal track their owned files and require review with ACR closed. Custom stages must already be installed and registered; a catalog entry does not install a track.

## Learn more or contribute

- [Setup, CLI and tested behavior](docs/getting-started.md)
- [Custom track catalogs](docs/custom-stages.md)
- [Development and checks](docs/development.md)
- [Roadmap](docs/roadmap.md)
- [Contributing](CONTRIBUTING.md) · [Licensing status](docs/licensing.md) · [Third-party credits](THIRD-PARTY.md)

Quick Drive is unofficial and is not affiliated with the ACR developers. The game and its content belong to their respective rights holders.
