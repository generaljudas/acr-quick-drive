# Christmas Rally

**Organizers** · [Claim a task](https://github.com/generaljudas/acr-quick-drive/blob/feature/christmas-rally/rally/TASKS.md) · [Two-PC practice record](PRACTICE.md) · [ACR Splits integration kit](acrsplits/README.md)

The instructions below describe the current Contour launcher. It submits to its own board. For the joint practice, use the agreed ACR Splits test setup and keep its results separate.

[Open the Christmas Rally and leaderboard](https://contour-christmas-rally.cooldell8192.chatgpt.site/). The Christmas Rally uses the three released Contour routes. Standings are provisional pending live finish validation.

## Joining the Christmas Rally

1. Use Steam ACR build 26756580 on Windows x64. Close ACR. No previous lap or save file is needed.
2. Download and extract Christmas-Rally.zip from the event page. The unsigned Windows client runs separately from Quick Drive. Choose a car and division and click **Join rally**. It verifies the GitHub downloads, opens each missing stage’s Contour installer, and launches Quick Drive for add-on setup if needed. Review each plan before applying it. Close each setup window after it finishes. Mismatched editions stop setup. No automatic removal or replacement of creator builds.
3. Registration requires all six files per stage, the supported Steam build and a matching Quick Drive preview. Keep the same Windows profile. **Drive SS1** starts a local Free Practice Hot Lap with the prescribed settings. The attempt starts on service park confirmation. Finish once without changing settings or restarting, wait for the receipt and exit the game between stages. A pending result can be retried after reconnecting.
4. Look up the assigned driver number on the board. The service keeps a hashed device key, division, car, session times, stage times, sectors and penalties. Only race numbers and competition results are public. The device key, active timing baseline and pending result are protected with Windows DPAPI. No save file, Steam identity or Windows account name is submitted.

The launcher reads existing times only when starting a stage. It checks again at the service park so that Steam restores are counted as history. A missing profile or an empty leaderboard starts with no prior results. A new finish still requires a complete matching record. No driver needs to create or select a save.

## Build and validate

The separate [ACR Splits integration kit](acrsplits/README.md) includes an installation and launch tool with no registration or score submission code. From this repository, regenerate the proposed stage data with `node rally/acrsplits/prepare.mjs PATH_TO_PUBLIC_CONTOUR_CHECKOUT`. Add `--check` for verification only. Run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/acrsplits/Build-Pack.ps1` to build the partner ZIP. Build both ZIPs before running Build-Site.mjs. The player download and partner download have separate checksums.

Run **powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Build-Driver.ps1** to compile the .NET Framework client and produce **dist/Christmas-Rally.zip** with license notices. The client downloads the pinned Quick Drive 0.2.3 ZIP and stage installers at setup time. The installation check in the compiled client can be run without registering via **Christmas Rally.exe --inspect** followed by the full path to the extracted Quick Drive 0.2.3 executable.

The [hosted API](service.mjs) uses a separate D1 database, server UTC, revision-checked writes and at most 500 entries. The client holds the only credential for its entry. Reinstalling on another profile can create another driver. Reports can be forged. A service park confirmation and one fresh saved row do not establish identity, prove the absence of restarts or detect changes after launch. ACR may omit a slower result, which leaves an attempt open. Validate real finishes and review discrepancies before declaring official results.

The public Quick Drive branch is the source of record. [Stage-Site.ps1](Stage-Site.ps1) copies the build allowlist to an initialized deployment checkout. In that checkout build the client and run **node rally/Build-Site.mjs**. This embeds the ZIP, its checksum, route maps and credits into the worker and checks the download byte for byte. Apply the [schema migration](drizzle) through the host. Use a new rally ID for every changed event. Verify the client site URL matches the deployment. Keep the deployment checkout and build products outside source control.

## Offline simulation
From the repository root with Node 24, run `node rally/preview.mjs`. Open **dist/Christmas-Rally.html** locally. Pick a car and driver division, click **Join rally**, then simulate each stage. Filter the leaderboard by stage, car class or division. Reset to try another entry. The standalone page uses synthetic times and a simulated event clock. It keeps everything in memory.

## Check a real finish on Windows

With ACR closed and the Quick Drive add-on already installed, double-click **Timing Check.cmd** in this folder. It requires the supported build and one installed Forward **FENCING/CONES TEST** shorter than 100 m. This is a timing experiment, outside the rally. It discovers the stage through Quick Drive because copies can have different IDs.

1. The script builds **dist/Contour Timing.exe** if needed, opens the viewer, then starts a timed Free Practice session through Steam with the Subaru Impreza S3 at noon, clear and dry. Quick Drive backs up the save and checks the service park as usual.
2. Finish once and stay on the results screen until ACR saves. Compare the driving time, penalty and total with the new row. Select it for sectors. The script checks the pre-launch backup against the current save for up to 15 minutes. Only one fresh row matching stage, car and weather qualifies for the comparison.
3. Repeat with a penalty and then with a slower finish in the same car. Note any finish the game leaves out. If there is no new row, the test cannot establish a result. It never assigns a zero or a DNF.

To observe any Contour Forward stage without starting a session, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Build-Timing.ps1` from the repository root and open **dist/Contour Timing.exe**. Close an older viewer before rebuilding. Leave the window open while driving. It reads the existing player save locally, treats the first complete leaderboard as history and compares subsequent stable reads. It writes no game files, uploads nothing and keeps no history after exit. An empty leaderboard starts with no prior times.

The [reader](LocalResults.cs) checks the build 26756580 save layout, reads the local leaderboard and limits display to Contour Forward rows. The stored total already includes penalties. It requires the sum of driving sectors plus the penalty to equal the total to the millisecond. Unexpected or incomplete data cannot produce a new result. Saved dates are local game values and carry no authority over the event deadline.

This is diagnostic evidence. ACR can replace an older row. A missing row, a restored save, a second attempt or a change to the settings after service park can make the observation misleading. The saved row alone cannot establish start time, wetness, edition, identity or attempt number. The standalone timing viewer never submits times. Only the Christmas Rally launcher sends matching results.

## Draft format

The proposed window runs from midnight on Monday, December 21 through Sunday, December 27, 2026, Pacific time. It closes at 08:00 UTC on December 28. Every driver gets the same seven-day window. The [event file](christmas.json) holds UTC boundaries and local in-game start times. This draft uses the three public [Contour Forward stages, editions 7, 7 and 8](https://github.com/generaljudas/contour-track-painter/releases/tag/stages-2026.12.19) on Steam build 26756580.

| Stage | Timed distance | Start | Weather | Starting wetness |
| --- | ---: | --- | --- | ---: |
| SS1 El Habal – La Noria | 6.20 km | 08:05 | Clear | 0% |
| SS2 Pánuco – Copala | 13.35 km | 12:00 | Light rain | 50% |
| SS3 Castle Creek, Arizona | 6.70 km | 15:45 | Heavy clouds | 75% |

SS4 is planned and SS5 is optional. Neither counts until a route is ready. Add each finished route to `stages` in the event file, including its exact world, distance, clock and conditions. Include edition, snow, installer and the matching GitHub asset in downloads.json. Add the six release filename and digest pairs under the same slug in the pins file. An SVG outline is optional. Rebuild the preview and viewer, verify the release hashes and use a fresh event ID for changed manifests. A matching display name cannot substitute for an exact stage ID.

One car for the rally. Choose Open or Advanced as a driver division. The car determines a separate class automatically. Classic RWD pairs the Alfa Romeo GTA 1300 with the Fiat 124 Abarth at 214.5–222.2 hp/t. WRC 4WD includes the Impreza S3, 206 WRC and Xsara WRC at 243.9–252.0 hp/t. The [vehicle data](https://github.com/generaljudas/acr-quick-drive/blob/948f365e5e3831cdf9b5c30c7b2719d02ada3177/app/CarSpecs.json) uses listed horsepower × 1,000 / kg. Compare real stage times before finalizing these groups.

Drive in order, with breaks between stages. The first timed start commits the attempt. Retiring ends the entry. The draft requires receipt before closing. Identical retries of an accepted result get an acknowledgement even after closing. Add each stage's driving time and game penalty once, in integer milliseconds. Equal totals share a position. A partial result stays visible without an overall rank. At closing, entries with no start become DNS, and unfinished starters become DNF.

## What works independently

- [Read-only stage check](Check-Rally.ps1) discovers the Steam build, checks all six private files per stage against [release hashes](stage-files.json), flags competing editions with the same stage key and resolves the exact Forward row through Quick Drive's catalog and Hot Lap selection. The shared menu varies by PC. Its provider is checked by Quick Drive separately. This check cannot prove ownership, rule out every overlay or certify what ACR mounted.
- [Scoring rules](rules.mjs) compare expected and supplied session fields at start and finish, including car, clock, fixed weather, wetness and disabled game uploads. They calculate stage and overall places and gaps. The [SQLite development store](timing.mjs) serializes writes, binds one entry to each driver and event, issues attempt IDs and rejects manifest drift. Keep databases in a private folder outside Git. The browser rehearsal uses the rules directly and never opens this store.
- The caller currently supplies identity, check status and session evidence. A fabricated report can pass. Do not expose this development module as a submission endpoint.

Run the checks with Node 24 and Windows PowerShell 5.1. The [Windows integration test](driver.test.mjs) builds a disposable client, a fixture installer and a simulated Quick Drive in a temporary directory. It joins via a loopback HTTP service, drops the first successful result response, recovers the receipt with a new client and checks the full rally total in SQLite. It never launches ACR or writes to the public board. The other tests use synthetic data too.

```powershell
node --test rally/*.test.mjs
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Timing.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Check-Rally.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Catalog.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Test-Session.ps1
```

To inspect an installation, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Check-Rally.ps1`. The check reads about 6.97 GB on a complete installation. It prints the issues or the proposed selections as JSON and exits with a nonzero status on mismatch. It never launches Steam, edits a save or applies a plan.

## Before a live event

1. **Prove one finish first.** [ACR Daily's builder](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/server/src/leagues.js#L40-L58) limits eligible community tracks, and [checks the selected IDs](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/server/src/leagues.js#L332-L350). These Contour IDs were absent in that snapshot. Its [result reader](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/client/acr_daily/rallyweekend.py#L1-L5) relies on Rally Weekend. Contour targets offline Free Practice. Compare a clean El Habal Hot Lap and one with a penalty against the final results screen. Confirm the finish, splits, late penalties, restart and retirement signals. If the result is unavailable, evaluate offline Rally Weekend compatibility before promising automatic scoring. Service park confirmation alone cannot count as a result.
2. **Validate the existing setup flow and consolidate its reviews.** On a clean PC, resolve the pinned recipes and the launcher add-on. With ACR closed, show one review covering exact changes, total space and recovery. Reuse Contour's local reconstruction, conflict checks and plan approvals. Replan against the updated shared menu after each stage. Test interrupted installation and recovery with pre-existing stages. Register only after the final verification. The existing public installers run individually.
3. **Harden the timing service.** Authenticate a stable driver once and recheck the installed revision and session before green. Monitor resets and condition changes through the finish. Agree on allowed assists, setups, damage and crash recovery. Test receipt recovery after an outage and support organizer review. Keep ACR's own time uploads disabled. Fixed starting options alone do not prove identical road evolution.
4. **Run a two-PC rehearsal.** Compare both service parks and the actual conditions. Finish all stages across a restart. Test a duplicate, a connection loss, a wrong edition, a retirement and the closing boundary. Verify the public totals against the two results screens and export a final backup before inviting drivers.

## Contour branding

The web signature comes from the Contour Brand Kit 1.0 header template. Both pages use the [community stage page](https://generaljudas.github.io/contour-track-painter/) sizing and typography. The terrain linework is from the kit’s release template. The kit’s original transparent signature and Windows icon are embedded in both Windows tools. See [Contour license](Contour-LICENSE.txt). Keep the event title separate from the signature. Check the 1,280 px and 375 px layouts when changing the page.

## Credits

Tie ranking adapts [ACR Daily's rankBy](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/server/src/leagues.js#L451-L453), [MIT licence](ACR-Daily-LICENSE.txt). No ACR Daily accounts, services or standings are connected.

The [Contour checksums](https://github.com/generaljudas/contour-track-painter/tree/47c456b081139315caed98c3c72d8994a056d434/driver/checksums) use the [release filename rule](https://github.com/generaljudas/contour-track-painter/blob/47c456b081139315caed98c3c72d8994a056d434/driver/source_recipe.py#L66-L72) for the paint files. Route outlines come from [Contour](https://github.com/generaljudas/contour-track-painter/tree/47c456b081139315caed98c3c72d8994a056d434/docs/images). [Project licence](Contour-LICENSE.txt) · [Stage credits and road data](https://github.com/generaljudas/contour-track-painter/blob/47c456b081139315caed98c3c72d8994a056d434/driver/NOTICE.md)

Road guides © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Terrain from USGS 3DEP and Welsh Government LiDAR via DataMapWales. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
