# Third-party components and credits

## UE4SS runtime

Quick Drive loads its Lua session adapter through UE4SS. The public Windows ZIP includes the original archive below. Setup verifies the entire archive and the files it installs. The MIT license, copyright © 2022 Narknon, is at `ue4ss/LICENSE` inside the archive and accompanies the installed runtime. The pinned runtime DLLs are unsigned. [UE4SS source and license at this revision](https://github.com/UE4SS-RE/RE-UE4SS/tree/6f8dc3cc75a89410bba8841b5283794a2b9299e5)

| Archive | SHA-256 |
| --- | --- |
| `UE4SS_v3.0.1-1208-g6f8dc3cc.zip` | `899b6dbe84539c0b19d5ef08eb3a6e99e2195ebc0706baf24fe5799e3a6888f8` |

ACR Daily preserved this experimental build. Quick Drive uses the original archive at a fixed commit for reproducible setup. [Archive provenance](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/client/acr_daily/modinstall.py#L25-L37)

## Offline previews

The preview reader uses [oozextract](https://crates.io/crates/oozextract/0.5.7), [texture2ddecoder](https://crates.io/crates/texture2ddecoder/0.1.2) and [sha2](https://crates.io/crates/sha2/0.10.9). See [component notices](preview/NOTICES.txt) and the source tree's preview/Cargo.lock. No stock images or game decoder are distributed.

The three community thumbnails and route outlines come from the [Contour driver page](https://github.com/generaljudas/contour-track-painter/tree/af0dda9419f942966e6ce3415f6ab6794416e0ee/docs/images). Project owner photographs and Contour artwork. Road guides © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL 1.0. [Corresponding road databases and survey credits](https://github.com/generaljudas/contour-track-painter/releases/tag/stages-2026.12).

## Research credits

- **ACR Daily** documented how an initialized race event can reach the service park. Ngoc Khanh Nguyen’s research informed Quick Drive’s local Free Practice adapter. [In-game findings](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/docs/ingame-app.md#drive-without-restarting-the-game-built-20-nov-2026) · [ACR Daily license](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/LICENSE)
- **AssettoLauncher** documented Free Practice selections in the local player save. That research informed how Quick Drive chooses the picker defaults. [AssettoLauncher source and license](https://github.com/Zelbrad/AssettoLauncher/tree/f67433e8e2df4ce6f4ce9905fbc43cadefcda4ca)

## Offline menu process

The Windows ZIP includes the following components under `app/menu-runtime`. The menu worker ships in source form as `app/StandaloneMenu.py` under GPL-3.0-or-later.

- [CPython 3.12.10 for Windows x64](https://www.python.org/downloads/release/python-31210/) includes the PSF license and notices in `LICENSE.txt`.
- [ACR Remixer](https://github.com/generaljudas/contour-track-painter/tree/c33ab577f1717d331ee380a2dc86c6e23a8af4c3/app/engine/remixer) by hiro98 (vale981), iceone88 and contributors supplies the selected Stagegen source modules. See the individual SPDX headers, `LICENSE` and `LICENSES` for GPL and MIT terms.
- [kraken-decompressor 0.2.1](https://pypi.org/project/kraken-decompressor/0.2.1/) includes the native decoder, corresponding source archive and GPL license in `kraken_decompressor-0.2.1.dist-info/LICENSE`.

The optional integration with VictorLab75’s ACR Launcher uses the player's own installed tools. No launcher binaries, Steam assets or community stages are bundled.

## Contour and Assetto Corsa Rally

Quick Drive includes [Contour Stage Manager 1.0.0-preview.9](https://github.com/generaljudas/contour-track-painter/tree/487e815eebd00f70a24496bd8573a58b00869cc2) as a separate offline process. [Build instructions](docs/development.md#bundled-contour-stage-manager) cover the pinned service and menu modules and the [Contour 0.3.10 runtime and reader](https://github.com/generaljudas/contour-track-painter/releases/tag/v0.3.10).

The Windows package retains Contour’s LICENSE, docs/licensing.md, engine notices and ACR Remixer sources in `providers/contour`. Python, NumPy, SciPy, Pillow and Node.js retain their notices under `runtime` in that folder. The engine uses ooz-wasm 2.0.0. [Decoder source, build files and GPL license](https://github.com/generaljudas/contour-track-painter/releases/download/v0.3.0-beta.6/ooz-wasm-2.0.0-corresponding-source.zip)

Assetto Corsa Rally, its tracks and cars belong to their respective rights holders. Quick Drive uses stage and car identifiers to select resources in the player’s Steam installation.
