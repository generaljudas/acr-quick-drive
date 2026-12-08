# Third-party components and credits

## UE4SS runtime

Quick Drive loads its Lua session adapter through UE4SS. The public Windows ZIP includes the original archive below. Setup verifies the entire archive and the files it installs. The MIT license, copyright © 2022 Narknon, is at `ue4ss/LICENSE` inside the archive and accompanies the installed runtime. The pinned runtime DLLs are unsigned. [UE4SS source and license at this revision](https://github.com/UE4SS-RE/RE-UE4SS/tree/6f8dc3cc75a89410bba8841b5283794a2b9299e5)

| Archive | SHA-256 |
| --- | --- |
| `UE4SS_v3.0.1-1208-g6f8dc3cc.zip` | `899b6dbe84539c0b19d5ef08eb3a6e99e2195ebc0706baf24fe5799e3a6888f8` |

ACR Daily preserved this experimental build. Quick Drive uses the original archive at a fixed commit for reproducible setup. [Archive provenance](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/client/acr_daily/modinstall.py#L25-L37)

## Research credits

- **ACR Daily** documented how an initialized race event can reach the service park. Ngoc Khanh Nguyen’s research informed Quick Drive’s local Free Practice adapter. [In-game findings](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/docs/ingame-app.md#drive-without-restarting-the-game-built-20-nov-2026) · [ACR Daily license](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/LICENSE)
- **AssettoLauncher** documented Free Practice selections in the local player save. That research informed how Quick Drive chooses the picker defaults. [AssettoLauncher source and license](https://github.com/Zelbrad/AssettoLauncher/tree/f67433e8e2df4ce6f4ce9905fbc43cadefcda4ca)

## Contour and Assetto Corsa Rally

The optional Contour stage-management service is distributed separately from the public Quick Drive ZIP and carries its own component notices. Quick Drive communicates with it through a versioned process interface.

Assetto Corsa Rally, its tracks and cars belong to their respective rights holders. Quick Drive uses stage and car identifiers to select resources in the player’s Steam installation.
