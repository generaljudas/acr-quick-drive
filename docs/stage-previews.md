# Stage previews

Browse the stage list with the mouse or arrow keys. Press Escape to return to the selected stage. Clear **Preview** to collapse the panel. It starts collapsed on narrow screens. The photo illustrates the location. It does not predict weather or time of day.

Stock maps and photos are read from the player's Steam build 26756580. El Habal, Pánuco Forward and Castle Creek use their published showcase artwork. Other custom stages retain the name and distance when supplied. Unavailable artwork never prevents launch.

## Maintenance

The first and third texture handles in DT_TracksVariants resolve to the panorama and route through DT_TracksTextures. Use the exact variant ID. World names and texture filenames alone are ambiguous. Two pairs of variants share elevation references, so the panel omits elevation.

Regenerate the read ranges with a prepared Stage Lab and the supported game using `python -B build/IndexPreviews.py --stage-lab <prepared-stage-lab>`. It writes offsets, lengths, dimensions and checksums to preview/stock.txt. No texture bytes are stored there. Recheck this mapping before changing Steam builds.

The Rust helper reads only those ranges, checks SHA-256 before decompression and sends BGRA frames to the launcher. The window discards older requests while browsing. Build with build/BuildLauncher.ps1 and run build/TryStagePreviews.ps1 with -Verify, then repeat with -Light. These development checks require a supported Steam installation, use synthetic selections and save private form renders in .local. They do not start ACR.
