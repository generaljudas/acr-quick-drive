# Christmas Rally · ACR Splits integration kit

[Shared task list](https://github.com/generaljudas/acr-quick-drive/blob/feature/christmas-rally/rally/TASKS.md) · [Practice record for both drivers](https://github.com/generaljudas/acr-quick-drive/blob/feature/christmas-rally/rally/PRACTICE.md)

**First request for the ACR Splits maintainer** — Can we enable El Habal – La Noria on a staging build and a private test board? We need to confirm one Free Practice finish with a penalty, then a slower second finish in the same car. Please tell us if your service can bind the first attempt to an event entry and return a validated result ID even when it is not a personal best. If you have an event API or an export format, a redacted example and the supported sign-in flow are enough. No production credentials, Discord sessions, saves or player traces are needed.

[Download the kit for Windows x64](https://contour-christmas-rally.cooldell8192.chatgpt.site/Christmas-Rally-Partner.zip) · [SHA-256](https://contour-christmas-rally.cooldell8192.chatgpt.site/Christmas-Rally-Partner.zip.sha256) · [Source](https://github.com/generaljudas/acr-quick-drive/tree/feature/christmas-rally/rally/acrsplits)

This is a proposed integration for the [Christmas Rally](https://contour-christmas-rally.cooldell8192.chatgpt.site/). The kit does not connect the two leaderboards. The existing Contour rally client and its provisional standings remain separate. The stage pack has no registration or scoring code. Use one scoring path per test.

## 1. Add the stages

[Catalog additions](catalog-additions.json) supplies the three rows for the client and website. Merge by exact game ID and check slug collisions. Keep other entries. On December 21, 2026 the [live site catalog](https://acrsplits.online/data/stages.json) had 37 rows and the [v0.8.12 client catalog](https://github.com/Faviogames/ACR-Splits/blob/v0.8.12/records/stages.json) had 35. Replacing one with the other could lose stages.

| SS | Forward stage | Game result ID | Edition | Start | Weather | Wetness |
|---|---|---|---:|---|---|---:|
| 1 | El Habal – La Noria | ContourLidar83d59aac2cc7FullForward | 7 | 08:05 | Clear | 0% |
| 2 | Pánuco – Copala | ContourLidar50fc9107d53dFullForward | 7 | 12:00 | Light rain | 50% |
| 3 | Castle Creek, Arizona | ContourLidarb757e67b50c8FullForward | 8 | 15:45 | Heavy clouds | 75% |

All use zero starting snow. The proposed flags follow the Sinaloa tribute names and Arizona. The first two roads use Welsh surveys. [Survey provenance](https://github.com/generaljudas/contour-track-painter/blob/47c456b081139315caed98c3c72d8994a056d434/app/sample-data/showcases/README.md).

The [client patch](client.patch) targets [public v0.8.12](https://github.com/Faviogames/ACR-Splits/releases/tag/v0.8.12), commit 481227ea27adce55993bd2b5671e9303705f44b0. It adds the three IDs to the catalog, local leaderboard selector and desktop stage link, plus the US translation. It leaves capture, result matching, authentication, publication and validation rules untouched. The owner builds and releases the client through their normal process. No modified third-party binaries are included.

In a clean client checkout on a review branch, extract the kit to a sibling folder named Christmas-Rally-Partner. From the client root run the following commands, stopping on an error.

```powershell
git apply --check ../Christmas-Rally-Partner/client.patch
git apply ../Christmas-Rally-Partner/client.patch
git diff --check
python -B ../Christmas-Rally-Partner/check_client.py .
python -B -m unittest records.test_chile_catalog
node records/test_language.cjs
```

For newer client source, review and regenerate with `python -B ../Christmas-Rally-Partner/client_patch.py . ../new-client.patch`. Use a new output path. Check both diffs before applying any change. The generator reads source and writes only a new diff. If the upstream selectors changed, port the three IDs manually.

**Owner-side work** — Add these rows to the website and the server’s supported stages, install the exact editions, build independent route references, and verify the client links open the corresponding stage pages. The public repository covers the Windows client. Website deployment and event rules need the owner.

## 2. Install and drive without creating a rally entry

1. Extract the kit. Open **Contour Stage Pack.exe** on Windows x64 with Steam Assetto Corsa Rally build 26756580 closed. The utility is unsigned. Keep Windows protections on and compare the ZIP digest before running.
2. Choose **Set up all stages**. It downloads [Quick Drive 0.2.3](https://github.com/generaljudas/acr-quick-drive/releases/tag/v0.2.3) and any missing [Contour installers](https://github.com/generaljudas/contour-track-painter/releases/tag/stages-2026.12.19) from the public projects. Allow up to 632 MB of downloads, about 7 GB installed and additional working space. Check each plan, then close each installer after completion. Complete Quick Drive add-on setup if prompted. Different or overlapping editions stop setup. Keep creator builds intact and use a clean test installation.
3. Start the owner's Contour-enabled **ACR LAPS ONLINE** build. The release button opens the upstream releases page. Version 0.8.12 alone does not list these stages. The kit never installs or signs into ACR Splits.
4. Choose the Subaru Impreza S3 and **Drive SS1**. The pack starts offline Free Practice Hot Lap and checks the service park. Wait for capture readiness before the clock moves. No prior timed lap is required by the pack. Upstream needs a readable game profile before capture, so test first-launch readiness too.
5. Drive once. Note the driving time, penalty and final total. Leave the result screen to let the game write its session result. Allow the client's save check to settle. Confirm the exact ID, car and penalty in the app. Use pilot-confirmed upload only on the owner's designated test service. Close the game between launches. Never use an official game leaderboard for mod stages.

**Route validation** — [event.json](event.json) gives stage-specific file hashes, editions, car IDs, settings, game mode and the four timing gates per road. To inspect the road geometry, download [Contour-Road-Data.zip](https://github.com/generaljudas/contour-track-painter/releases/download/stages-2026.12.19/Contour-Road-Data.zip) and run `python -B routes.py Contour-Road-Data.zip new-reference-folder`. The script verifies the archive and exports three CSVs with local centre points and interpolated gates. These use source-local metres. Check axis mapping, offset, direction and scale against the installed spline, actual race sensors and a captured trace before enabling route validation. Pánuco starts at station 310 m. El Habal and Castle Creek start at 40 m. The outlines are for display only. No game packages or third-party loading photos are included.

## 3. Agree on event scoring

**Preferred split of responsibilities** — Contour verifies editions and requests the start conditions. ACR Splits owns Discord identity, session capture, validation and pilot consent. If the service supports event standings, send drivers directly there. Otherwise expose an owner-approved, read-only result export for the Contour board. Do not import a best-times table or use display names to link accounts.

The [published upload code](https://github.com/Faviogames/ACR-Splits/blob/v0.8.12/records/online.py) supplies stage, car, run evidence, raw time, penalty and a compact trace. It does not by itself establish an event start, stage edition, fixed clock, weather or road state. [Upstream also documents the conditions limitation](https://github.com/Faviogames/ACR-Splits/releases/tag/v0.8.11). Keep ordinary personal records and rally attempts separate.

- **Before green** — Agree on one stable pilot ID, an event revision and a server-issued attempt ID. Lock car and division. Bind the ordered SS, matching stage ID and edition, Free Practice mode and condition report. Record the start even if the driver later abandons or withholds the upload. Agree on start expiry, crash recovery and whether the service park or first clock movement commits the attempt.
- **At finish** — Keep pilot confirmation. A validated result needs a unique result ID, linked attempt and pilot IDs, stage, car, driving milliseconds, penalty milliseconds, total, validation state and server receipt time. Count penalties once. Ignore duplicate deliveries and historical records. Record retirements separately. A later personal best cannot replace the event time.
- **Overall** — Sum only accepted times for all required stages in order. Rank ties equally. Filter by Open or Advanced and the two proposed power-to-weight groups in event.json. Validate a slower-than-personal-best result, reconnect, duplicate, wrong edition, restart, late upload and two distinct pilots before scoring publicly.
- **Dates** — The existing draft uses December 21–27 Pacific, closing at 08:00 UTC December 28. That window has already started. A new full seven-day event needs a newly agreed window and a separate event ID. Freeze editions before the first scored start. Any additional stage needs its own verified release, gates and ID.

No official API or account link is assumed. If first-attempt enforcement is unavailable, label any alternative scoring format clearly and agree with the organizer before changing the competition.

## Rights and evidence

The public client source and local test fixtures were used for compatibility checks. Recognition is distinct from a successful live upload. The scripts send no test runs to the service. No raw player data should be sent with this kit.

Road guides © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/). The corresponding [public road archive](https://github.com/generaljudas/contour-track-painter/releases/tag/stages-2026.12.19) includes the survey notices. Welsh Government National LiDAR Survey via DataMapWales, [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/). Arizona terrain from USGS 3DEP. Keep the notices with derived road data. The Contour and Quick Drive licenses accompany the kit. Upstream ACR Splits retains its own rights.
