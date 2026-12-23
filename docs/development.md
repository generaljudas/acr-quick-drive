# Develop and package Quick Drive

Use Windows x64 and **Windows PowerShell 5.1**. The desktop host compiles with the 64-bit .NET Framework compiler and hosts the PowerShell window in-process. Building the Windows package also requires a stable Rust toolchain with Cargo on PATH for the small offline preview reader. BuildLauncher compiles it with the checked-in lockfile. Git and the compilers are development tools. Players use the extracted Windows ZIP.

## Build the desktop launcher

From a PowerShell prompt in the repository root, run the following commands.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\build\BuildLauncher.ps1
& '.\Quick Drive.exe'
```

The original Quick Drive icon is embedded in the desktop executable and used by its windows. Its source artwork is `app/QuickDrive.png`; `app/QuickDrive.ico` contains nine sizes from 16 to 256 pixels. After changing the artwork, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\build\CreateIcon.ps1` before building the launcher. The artwork was generated with built-in ImageGen using the [saved prompt](../build/QuickDriveIcon.prompt.txt).

Starting in 0.2.2, BuildLauncher embeds an explicit list of PowerShell sources and compiles StageDiscovery into the EXE. The entry point and both background workers load those resources in memory. The parser uses the original file paths for diagnostics and relative data lookups. Script files on disk are for source runs only. Rebuild after editing them. The package verifier checks the embedded source bytes and rejects loose scripts.

The GUI and CLI share `app/QuickDrive.ps1`. Steam discovery and the setup receipt live in `Game.ps1` and `Install.ps1`. `Catalog.ps1` resolves stock and custom selections. `Session.ps1` writes short-lived local requests and reads progress from the game adapter in `mod/CreatorRallySession/Scripts/main.lua`. The adapter checks the world, Free Practice configuration, time-upload setting and final selection before confirming arrival. Quick Drive resolves morning and evening from the stage sky times audited for the supported Steam build. Explicit launches carry the selected minute of the day and confirm the clock at service park. Game setting leaves the Free Practice time as ACR supplies it.

## Shared stage menu

Run `python build/PrepareMenu.py` before using the standalone builder from a checkout. Packaging runs it automatically. Use Python 3.10 or newer at build time. The script fetches pinned interpreter, decoder and Stagegen files into the ignored `app/menu-runtime` directory. The package and verifier use the exact SHA-256 inventory in `build/menu-runtime.json`. Run `app\menu-runtime\python.exe -I -B tests/test_standalone_menu.py` for synthetic row, container and publication tests.

`app/StandaloneMenu.py` runs in isolation under the same menu mutex. It verifies the Steam index and individual compressed blocks before native decompression. It accepts raw mod tables with a compatible stock name prefix and rebases handles for installed worlds. It round-trips the generated container before a same-volume directory swap, retaining the old folder until the local receipt commits. Keep build-specific offsets, the Chile index and stock hashes together when auditing a new Steam build. Never use an existing merged package as a source.

`Window.ps1` samples the active package paths, sizes and write times every two seconds. Two matching samples trigger a background check after startup or a change. Only the interactive desktop starts polling. The main form suspends checks during sessions, dialogs and desktop installation. The worker checks for pending Contour operations before a write, compares the snapshot again and uses the existing merge command. The output is tracked separately to avoid rebuilding in response to our own changes.

`BuildLauncher.ps1` compiles the small x64 helper from `app/MenuMerge.cs`. Windows PowerShell starts it through the x64 .NET 10 host for compatible ACR Launcher installations. The helper pins the tested components, checks the reserved output directories, and uses the launcher's public scan, status and table generation methods. An `OwnPakLeft` result requires a separate archive operation under the same mutex and a fresh check before moving the menu. Recheck the signatures, pins, output scope and shared lock before supporting another version. Run `tests/MenuMerge.Tests.ps1` and the stage discovery and UI tests before packaging.

## Free Practice weather

On Steam build 26756580, `DT_WeatherTypes` maps the eleven preset rows to `EWeatherType`. Check `DT_Tracks.WeatherTypesDistribution`, `DT_TracksVariants.WeatherConfig` and each location's `bSnowAllowed` when adding a build. Contour LiDAR stages use Wales for both references. Greece omits the snow rows. Keep snow off for unrecognized worlds.

With default road wetness, an explicit preset uses `ACRQ4` with the usual request fields through the world, followed by the time ID, start minute and weather ID. The pair `default -` keeps ACR's clock. With no preset or wetness override the launcher continues to send `ACRQ1` or `ACRQ3`. The adapter also accepts legacy `ACRQ2`. For explicit weather, set `WeatherOptions.Preset.WeatherType`, clear `Preset.bRandom` and `bDynamicWeather`, and check all three before travel and again at the service park. The weather ID follows any clock proof.

`ACRQ5` carries the same fields as `ACRQ4` plus a whole wetness percentage from 0 to 100. Weather ID `default` leaves the preset and random and dynamic settings alone. The adapter sets `WeatherOptions.StartingWetness` to the percentage divided by 100. It checks the single-precision value within 0.000001 before travel and at service park, then appends `wetness=100%` or the requested percentage to the confirmation. Check the starting option independently of the evolving surface. Leave grip, seed and time speed alone.

An explicit starting snow percentage uses `ACRQ8`. Its fields follow `ACRQ5` with an additional whole snow percentage. The wetness token may be `-` to keep the game setting. The adapter sets the native float `WeatherOptions.StartingAccumulatedSnow` to the percentage divided by 100 and checks it before travel and at the service park. The confirmation ends with `snow=75%` for a 75% request. The launcher offers this control on the same worlds that allow snow weather. On build 26756580, the stock `DT_FixedChallenges` row `Bollene_Full_F_Snow` stores 0.30 starting accumulated snow alongside 0.20 starting wetness.

The supported build's `DA_OptionHandlersConfigurationDataAsset` stores `OptionHandlerStartingTrackWetness.PerWeatherTypeMin` as fractions of 0.20 for Light rain and 0.25 for Heavy rain and Storm. The stock fixed challenges include full wetness at 1.0. Recheck these values and the native field type with each build.

For a live check, use the matching adapter, a local Free Practice stage and a car with a visible windscreen. Compare the requested clock and weather with the service park, then inspect the sky, windscreen, road and spray separately. The settings check alone cannot establish how the stage renders or drives.

## Vehicle previews and livery verification

Regenerate app/CarSpecs.json and preview/cars.txt with build/IndexCars.py using the same --stage-lab argument as [the stage audit](stage-previews.md). The source is DT_Cars, its steering, class and texture references. Power per tonne uses the listed mass. Rebuild the locked Rust helper when an image index changes. Review the dependency notices when Cargo.lock changes.

The default livery keeps the existing ACRQ1–5 requests. ACRQ7 carries the ACRQ5 fields with a dash for unchanged wetness and one final token, either factory or user- followed by the hex-encoded UTF-8 folder name. The launcher rechecks the car directory before launch. The add-on resolves the active game instance’s LiveryCustomizationSubsystem and requires one matching registered entry for the selected car. It sets the actual FName in PlayerProfile.PlayerData.CarsLivery. The adapter checks that preference before travel and at service park. Confirmation includes the request token. No save is edited directly.

Run tests/Test-Session.ps1 and tests/Session.lua for request and mock-game coverage. The development form checks also exercise the gear menu with a synthetic design. Verify the registered name, visible paint and persistence with real custom liveries in offline Free Practice before claiming in-game acceptance.

## Fixtures

Run each command from the repository root. PowerShell fixtures create disposable game and profile data. The Lua tests exercise the adapter against a mock game.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Game.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Catalog.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Test-Session.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Stages.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\build\TestDesktopUpdate.ps1
lua tests/Session.lua
lua tests/Logos.lua
```

The Lua scenarios require Lua 5.3 or newer. The installer fixture also needs the original UE4SS ZIP. Download the archive at the pinned revision, then verify its hash. The following commands use the release installer’s pin. Run this block in Windows PowerShell 5.1. If the default policy restricts local scripts, open a session with `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned` for these commands.

```powershell
. .\app\Install.ps1
. .\app\RuntimeArchive.ps1
$runtime = Join-Path $env:TEMP $QuickDriveZipName
Invoke-WebRequest -UseBasicParsing -Uri $QuickDriveZipUri -OutFile $runtime
if ((Get-FileHash -LiteralPath $runtime).Hash -ine $QuickDriveZipHash) { throw 'UE4SS checksum mismatch' }
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\Install.Tests.ps1 -RuntimeZip $runtime
```

## Build and verify the public ZIP

Use a clean checkout of the intended tag and the verified runtime from the previous step.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\build\Package.ps1 -RuntimeZip $runtime
python .\tests\verify_package.py .\dist\ACR-Quick-Drive-v0.2.3-windows.zip
```

The packager compiles the desktop executable and places the launcher, guides and original UE4SS archive in `dist/`, alongside a SHA-256 file. The verifier uses Python 3.8+ and its standard library. It checks the public archive inventory, checkout files, executable format, runtime pin, license and archive integrity. Compare the downloaded release asset with the uploaded digest as a separate final check.

The in-app updater reads the public GitHub release list and verifies the ZIP against the asset's SHA-256 digest. Keep the release tag, package version, Windows ZIP name and update inventory aligned. Beta installs can pick up newer betas and stable releases. Stable installs check for stable releases.

The desktop host passes a session selection to the new process after a verified update. Resume the stage before the time and weather fields, then apply the wetness limit for the restored weather. Test the case where the prior process supplied only a time selection. The app update affects the extracted application folder. When the separate in-game Lua needs an update, the launcher verifies ownership and every installed file, reviews a plan tied to both Lua digests, saves the previous file and replaces only that script with ACR closed. The receipt temporarily records both digests to recognize either side of an interrupted replacement. Exercise both cases with the installer fixture.

On Windows, extract the finished ZIP and run `& '.\Quick Drive.exe' -CheckForm | Out-Host` inside its application folder to construct the window and report its state as JSON. On a PC without ACR, expect **Locate ACR...**. On a supported installation, `-Action Catalog` and `-Action Preview` exercise discovery and selection without launching Steam. For the download regression test, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tests\PackagedLauncher.Tests.ps1 -Root "<extracted ACR-Quick-Drive folder>"` from the checkout with a disposable extraction on NTFS. This checks both workers, marks the extracted files as downloaded and checks form construction under RemoteSigned and Restricted. A full driver test starts with the downloaded ZIP and ends at the selected service park.

## Bundled Contour Stage Manager

The Windows packager runs `python build/PrepareStageManager.py` to assemble the service in `.work/StageManager`. It verifies the public Contour 0.3.10 Windows ZIP and the Stage Manager module from [Contour PR 95](https://github.com/generaljudas/contour-track-painter/pull/95). The service uses the original engine, Python modules and runtimes without the editor, sample projects or registration tools. Python dependencies sit directly beside the interpreter to shorten Windows update paths.

For repeat builds use `python build/PrepareStageManager.py --inputs <cache-directory>` with an existing directory, then pass `-StageServicePath .work/StageManager` to Package.ps1. Both builds require the exact manifest hash in `build/stage-manager.sha256`. Review the input sources, notices and inventory before changing that pin. The desktop manifest covers every service file so the 0.2.2 updater can verify and install the full package.

Quick Drive prefers `providers/contour` over any earlier per-user registration. It verifies the service files and passes the selected game root through the `contour-stage-management/1` process interface. Run the packaged launcher test with an isolated profile to check service discovery and imports.

Stage removal requires a hash-bound plan, a transaction lock and a closed game. Quick Drive checks for `permanent_uninstall` in the Stage Manager manifest before requesting `plan --permanent`. Version 1.0.0-preview.8 adds this capability and supports Contour background tables. Older services remain usable for previous backups. Use disposable fixtures for changes to game files. [Removal and recovery](getting-started.md#installed-stages-and-recovery)

## Catalog maintenance

`app/StockStageLengths.json` contains distances keyed by exact stage variant ID for Steam build 26756580. Run `build/AuditStageLengths.py --stage-lab <prepared-stage-lab> --stock-output app/StockStageLengths.json` to regenerate them with a prepared Stage Lab decoder and the owner’s installed game. Run the catalog fixture after changing the table.

Custom-stage descriptors can supply their timed distance. For legacy entries the same tool accepts `--catalogs <catalog-directory> --custom-output <data-directory>/stage-lengths.json`. Quick Drive uses an audited value only when the menu provider digest and variant ID match. [Descriptor format](custom-stages.md)

## Native Contour Rally Weekend trial

The development CLI supports one offline, one-day calendar of 2 to 12 installed Contour variants on build 26756580. Check Preview for `native_weekend` and use the matching session add-on. For example, in PowerShell with the game closed and the local Gold Hill test stage installed, the following starts an actual event.

```powershell
$id = 'ContourLidar8c25e502748dFullForward'
$calendar = "${id}:morning:clear:0:0,${id}:evening:lightrain:50:0"
& '.\Quick Drive.exe' -Action Weekend -Stage $id -Car SkodaFabiaRSRally2 -Mode hotlap -TimeOfDay morning -Weather clear -Wetness 0 -Snow 0 -Calendar $calendar
```

Each row gives variant ID, time preset, weather, wetness percent and snow percent. The host resolves every row from the local catalog. The first row must agree with the launch arguments. The ACRQ9 request includes the ordered calendar with minutes after midnight. The adapter uses ACR's DefaultRally configuration and the Wales calendar inherited by Contour, a single AI opponent and automatic tyre allocation. Day zero has one service park at the beginning. Later stages use NoZone. The adapter checks every row and the selected car before reporting the park. ACR owns Next Stage and Rally Result. The launcher never issues RallyNext in this mode. Stage index traces are diagnostics, not timing receipts.

Two local Gold Hill events completed with both weather orders, one game process per event. Repeated roads worked. Additional roads, longer calendars, surface transitions and different cars need live validation. Retain the existing Free Practice mode as a fallback. Native runs use the game's own saves and can leave an unfinished event if abandoned. Existing saves are never cleared by the launcher.

The API investigation used [ACR Daily's public Rally Weekend work](https://github.com/khanhonthetrack/acr-daily/blob/cfa6db9e019b0c53eaeebdd3033001b78ccb6d9e/mod/ACRDailyGhosts/Scripts/drive.lua). No ACR Daily software is installed or shipped by this trial.

## Continuous Free Practice stages

This branch adds three CLI actions for an external rally controller. The public 0.2.3 installer predates them. Use the matching session add-on. Preview must return both `adapter_ready` and `rally_continuation` true. Each stage needs hotlap mode, the same car and explicit time of day, weather, wetness and snow.

1. With ACR closed, use `RallyStart` with the usual Start arguments. Save the confirmed park request ID.
2. After a verified finish and the driver's return to Service Park, use `RallyReady -RequestId <id>`. The adapter answers a fresh challenge only at the matching offline service park. This check cannot prove a race result. The controller must check the saved finish separately.
3. Use `RallyNext -RequestId <id>` with the next selection. It verifies the park again, takes the game's normal exit path, waits for the internal menu and loads the next park without starting Steam. Keep the new request ID. Each park listens for up to two hours. Normal Start stays single-use. A missing or changed park fails closed.

The Gold Hill in-game check chained rainy 15:45 and dry 08:05 sessions in one process. Test different roads and world changes before public release.

`SOURCE-PROVENANCE.json` identifies the original Stage Workshop checkpoint. [Third-party components](../THIRD-PARTY.md) · [Remaining driver checks](roadmap.md)
