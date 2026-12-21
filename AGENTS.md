# ACR Quick Drive

This is the authoritative launcher source repository. Read README.md, docs/development.md and docs/roadmap.md before changes. Contour is a separate repository; do not restore a manually maintained launcher copy inside another project.

Use synthetic Steam/game fixtures for tests. Discover installed builds at runtime. Keep stock archives read-only, preserve unrelated mods and review the exact file changes before any real game-directory write. Never kill ACR or interact with online game modes. Do not confuse simulated session tests with a driver-confirmed run.

Retain the existing local-mode, standalone-world and no-time-upload checks. Time-of-day selection uses the Free Practice starting time and checks the clock at the service park. Gold Hill has a cockpit check for both daylight presets. Keep runtime pins/notices and the package allowlist in sync with changes. Do not commit runtime binaries, saves, user paths, credentials or installed game content.

The source was extracted from the checkpoint recorded in SOURCE-PROVENANCE.json. Old repository history remains intact. Public ZIPs bundle the pinned UE4SS archive. Starting with 0.2.3 they also include the pinned Contour Stage Manager and its update inventory. Check docs/licensing.md for component terms and docs/roadmap.md for outstanding driver validation.
