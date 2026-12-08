# Third-party components and acknowledgements

**UE4SS** runs the Lua adapter inside ACR. Setup accepts the original `UE4SS_v3.0.1-1208-g6f8dc3cc.zip`, validates SHA-256 `899b6dbe84539c0b19d5ef08eb3a6e99e2195ebc0706baf24fe5799e3a6888f8`, and installs the required runtime files with their original license. The upstream project is MIT-licensed, copyright 2022 Narknon. The two runtime DLLs in this pinned archive are unsigned. ACR Daily preserved the archive from the experimental release. [Upstream source and license](https://github.com/UE4SS-RE/RE-UE4SS/tree/6f8dc3cc75a89410bba8841b5283794a2b9299e5) · [Archive provenance and hash](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/client/acr_daily/modinstall.py#L25-L37)

**ACR Daily** documented how an initialized ACR event can reach the service park. That research informed Quick Drive's local Free Practice adapter. The implementation here uses the game's Free Practice event and stops when the selected service park is visible. ACR Daily's client, ghosts, and server integrations are separate software. [Author's in-game findings](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/docs/ingame-app.md#drive-without-restarting-the-game-built-20-nov-2026) · [ACR Daily license](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/LICENSE)

**AssettoLauncher** documented the Free Practice selection in the local player save. Quick Drive uses the player’s saved selection as a picker default. [Format research and license](https://github.com/Zelbrad/AssettoLauncher/tree/f67433e8e2df4ce6f4ce9905fbc43cadefcda4ca)

The original **UE4SS** ZIP is bundled under `runtime/ue4ss` with its MIT license at `ue4ss/LICENSE` inside the ZIP. Quick Drive installs only its required runtime files and its own session adapter.

The packaged **Contour stage-management service** includes the pinned Contour native reader/writer engine, Python, Node, NumPy, SciPy and Pillow dependencies. Their licenses/notices and engine provenance travel inside `providers/contour`, including the runtime license files and `docs/licensing.md`. It is a separate versioned artifact verified during packaging.

Assetto Corsa Rally, its tracks and cars belong to their respective rights holders. Quick Drive is an independent, unofficial launcher. Stage and car identifiers in its catalog select installed content. Game art, sounds, cooked tracks and saves are not included in the launcher package.
