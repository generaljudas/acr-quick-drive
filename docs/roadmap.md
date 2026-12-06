# Quick Drive roadmap

The immediate goal is a reliable download-and-launch experience for ACR owners. The longer-term direction is a practical content manager for community tracks.

## First community preview

- [ ] Finalize first-party licensing and retain runtime/upstream notices.
- [ ] Complete guided setup, build detection, adapter conflict messages and clean removal.
- [ ] Make progress, service-park arrival and failure/recovery states obvious.
- [ ] Test a second PC, a different stage/car, Free Roam and custom-stage catalogs.
- [ ] Implement the requested time-of-day control through a verified local session interface.
- [ ] Define release versions, CI, checksums, compatibility notes and previous-version recovery.

## Track creation and management

- [ ] Refresh verified installed-stage descriptors after a Contour installation.
- [ ] Add an explicit drive-this-track handoff, with useful behavior if either app is absent.
- [ ] Show installed track versions, compatibility and dependency health.
- [ ] Add saved session presets and reversible content update/removal with shared metadata protected.

## Later community features

Investigate supported multiplayer/event interfaces, reproducible event manifests and result validation separately. The current launcher remains local and submits no leaderboard times. A file checksum alone does not validate a competitive run.

Changes to shared catalog schemas require compatibility review in both repositories. Do not add a cross-checkout source dependency as a shortcut.
