# Christmas Rally rehearsal

This developer preview has two separate experiences. The browser simulates a rally. The Windows timing tool reads actual saved results. Live registration, automatic installation and the public leaderboard are still in development.

From the repository root with Node 24, run `node rally/preview.mjs`. Open **dist/Christmas-Rally.html** locally. Pick a car and driver division, click **Join rally**, then simulate each stage. Filter the leaderboard by stage, car class or division. Reset to try another entry. The standalone page uses synthetic times and a simulated event clock. It keeps everything in memory.

## Check a real finish on Windows

With ACR closed and the Quick Drive add-on already installed, double-click **Timing Check.cmd** in this folder. It requires a readable local leaderboard, the supported build and one installed Forward **FENCING/CONES TEST** shorter than 100 m. This is a timing experiment, outside the rally. It discovers the stage through Quick Drive because copies can have different IDs.

1. The script builds **dist/Contour Timing.exe** if needed, opens the viewer, then starts a timed Free Practice session through Steam with the Subaru Impreza S3 at noon, clear and dry. Quick Drive backs up the save and checks the service park as usual.
2. Finish once and stay on the results screen until ACR saves. Compare the driving time, penalty and total with the new row. Select it for sectors. The script checks the pre-launch backup against the current save for up to 15 minutes. Only one fresh row matching stage, car and weather qualifies for the comparison.
3. Repeat with a penalty and then with a slower finish in the same car. Note any finish the game leaves out. If there is no new row, the test cannot establish a result. It never assigns a zero or a DNF.

To observe any Contour Forward stage without starting a session, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Build-Timing.ps1` from the repository root and open **dist/Contour Timing.exe**. Close an older viewer before rebuilding. Leave the window open while driving. It reads the existing player save locally, treats the first complete leaderboard as history and compares subsequent stable reads. It writes no game files, uploads nothing and keeps no history after exit. A new player with an empty leaderboard needs one saved time to establish the baseline.

The [reader](LocalResults.cs) checks the build 26756580 save layout, reads the local leaderboard and limits display to Contour Forward rows. The stored total already includes penalties. It requires the sum of driving sectors plus the penalty to equal the total to the millisecond. Unexpected or incomplete data cannot produce a new result. Saved dates are local game values and carry no authority over the event deadline.

This is diagnostic evidence. ACR can replace an older row. A missing row, a restored save, a second attempt or a change to the settings after service park can make the observation misleading. The saved row alone cannot establish start time, wetness, edition, identity or attempt number. It never feeds the public standings.

## Draft format

The proposed window runs from midnight on Monday, December 21 through Sunday, December 27, 2026, Pacific time. It closes at 08:00 UTC on December 28. Every driver gets the same seven-day window. The [event file](christmas.json) holds UTC boundaries and local in-game start times. This draft uses the three public [Contour edition 6 Forward stages](https://github.com/generaljudas/contour-track-painter/releases/tag/stages-2026.12.1) on Steam build 26756580.

| Stage | Timed distance | Start | Weather | Starting wetness |
| --- | ---: | --- | --- | ---: |
| SS1 El Habal – La Noria | 6.20 km | 08:05 | Clear | 0% |
| SS2 Pánuco – Copala | 13.35 km | 12:00 | Light rain | 50% |
| SS3 Castle Creek, Arizona | 6.36 km | 15:45 | Heavy clouds | 75% |

SS4 is planned and SS5 is optional. Neither counts until a route is ready. Add each finished route to `stages` in the event file, including its exact world, distance, clock and conditions. Supply an optional `edition` when it differs from the event default. Add the six release filename and digest pairs under the same slug in the pins file. An SVG outline is optional. Rebuild the preview and viewer, verify the release hashes and use a fresh event ID for changed manifests. A matching display name cannot substitute for an exact stage ID.

One car for the rally. Choose Open or Advanced as a driver division. The car determines a separate class automatically. Classic RWD pairs the Alfa Romeo GTA 1300 with the Fiat 124 Abarth at 214.5–222.2 hp/t. WRC 4WD includes the Impreza S3, 206 WRC and Xsara WRC at 243.9–252.0 hp/t. The [vehicle data](https://github.com/generaljudas/acr-quick-drive/blob/948f365e5e3831cdf9b5c30c7b2719d02ada3177/app/CarSpecs.json) uses listed horsepower × 1,000 / kg. Compare real stage times before finalizing these groups.

Drive in order, with breaks between stages. The first timed start commits the attempt. Retiring ends the entry. The draft requires receipt before closing. Identical retries of an accepted result get an acknowledgement even after closing. Add each stage's driving time and game penalty once, in integer milliseconds. Equal totals share a position. A partial result stays visible without an overall rank. At closing, entries with no start become DNS, and unfinished starters become DNF.

## What works independently

- [Read-only stage check](Check-Rally.ps1) discovers the Steam build, checks all six private files per stage against [edition 6 hashes](edition-6.json), flags competing editions with the same stage key and resolves the exact Forward row through Quick Drive's catalog and Hot Lap selection. The shared menu varies by PC. Its provider is checked by Quick Drive separately. This check cannot prove ownership, rule out every overlay or certify what ACR mounted.
- [Scoring rules](rules.mjs) compare expected and supplied session fields at start and finish, including car, clock, fixed weather, wetness and disabled game uploads. They calculate stage and overall places and gaps. The [SQLite development store](timing.mjs) serializes writes, binds one entry to each driver and event, issues attempt IDs and rejects manifest drift. Keep databases in a private folder outside Git. The browser rehearsal uses the rules directly and never opens this store.
- The caller currently supplies identity, check status and session evidence. A fabricated report can pass. Do not expose this development module as a submission endpoint.

Run the checks with Node 24 and Windows PowerShell 5.1. The tests create temporary data.

```powershell
node --test rally/rally.test.mjs
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Timing.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Check-Rally.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Catalog.Tests.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tests/Test-Session.ps1
```

To inspect an installation, run `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File rally/Check-Rally.ps1`. The check reads about 6.86 GB on a complete installation. It prints the issues or the proposed selections as JSON and exits with a nonzero status on mismatch. It never launches Steam, edits a save or applies a plan.

## Before a live event

1. **Prove one finish first.** [ACR Daily's builder](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/server/src/leagues.js#L40-L58) limits eligible community tracks, and [checks the selected IDs](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/server/src/leagues.js#L332-L350). These Contour IDs were absent in that snapshot. Its [result reader](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/client/acr_daily/rallyweekend.py#L1-L5) relies on Rally Weekend. Contour targets offline Free Practice. Compare a clean El Habal Hot Lap and one with a penalty against the final results screen. Confirm the finish, splits, late penalties, restart and retirement signals. If the result is unavailable, evaluate offline Rally Weekend compatibility before promising automatic scoring. Service park confirmation alone cannot count as a result.
2. **Connect Join to Contour.** On a clean PC, resolve the pinned recipes and the launcher add-on. With ACR closed, show one review covering exact changes, total space and recovery. Reuse Contour's local reconstruction, conflict checks and plan approvals. Replan against the updated shared menu after each stage. Test interrupted installation and recovery with pre-existing stages. Register only after the final verification. The existing public installers run individually.
3. **Connect timing and registration.** Authenticate a stable driver once, keep attempts and deadlines on a hosted service and recheck the installed revision and session before green. Monitor resets and condition changes through the finish. Agree on allowed assists, setups, damage and crash recovery. Queue unsent evidence durably, show submission receipts, support review and publish a read-only timing sheet. Keep ACR's own time uploads disabled. Fixed starting options alone do not prove identical road evolution.
4. **Run a two-PC rehearsal.** Compare both service parks and the actual conditions. Finish all stages across a restart. Test a duplicate, a connection loss, a wrong edition, a retirement and the closing boundary. Verify the public totals against the two results screens and export a final backup before inviting drivers.

## Credits

Tie ranking adapts [ACR Daily's rankBy](https://github.com/khanhonthetrack/acr-daily/blob/c9dbd0a8dad0f732ccbc8e4f94543c5e8c17bbe0/server/src/leagues.js#L451-L453), [MIT licence](ACR-Daily-LICENSE.txt). No ACR Daily accounts, services or standings are connected.

The [Contour checksums](https://github.com/generaljudas/contour-track-painter/tree/4ec72ab0fd1e3ddf1fcc114f6fda5313bb001650/driver/checksums) use the edition 6 [release filename rule](https://github.com/generaljudas/contour-track-painter/blob/4ec72ab0fd1e3ddf1fcc114f6fda5313bb001650/driver/source_recipe.py#L66-L72) for the paint files. Route outlines come from [Contour](https://github.com/generaljudas/contour-track-painter/tree/4ec72ab0fd1e3ddf1fcc114f6fda5313bb001650/docs/images). [Project licence](Contour-LICENSE.txt) · [Stage credits and road data](https://github.com/generaljudas/contour-track-painter/blob/4ec72ab0fd1e3ddf1fcc114f6fda5313bb001650/driver/NOTICE.md)

Road guides © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). Terrain from USGS 3DEP and Welsh Government LiDAR via DataMapWales. Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/).
