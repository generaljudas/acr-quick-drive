# Stage preview investigation

## Recommendation

Show the selected variant's road photo, direction, region, distance and route beside the stage picker. Keep this area visible while the list is open. Follow the highlighted row, restore the original on Escape, and leave session settings alone while browsing. The photo illustrates the location. It does not predict the selected time or weather.

The study uses a 952 × 493 client area and keeps the existing controls in place. For smaller work areas or high DPI, let the driver collapse the preview and retain the 550 × 493 layout. Check available space after scaling before enabling the wider layout.

## Findings on Steam build 26756580

The launcher has 60 stock variants in 11 worlds. Use the exact variant key from the catalog, including the existing spelling exceptions. A world name can represent several different roads and directions.

The stock `DT_TracksVariants` rows each contain four handles into `DT_TracksTextures`. The first refers to a panoramic photo, the second to a small lobby thumbnail, the third to a route map and the fourth to an elevation profile. The read-only audit found 60 distinct photo references, 60 distinct map references and 58 distinct profile references. The two Livigno directions share a profile. Both Vargasen Cut 3 directions refer to the forward profile. Leave elevation out until those cases can be verified.

The experiment decoded all 60 photo/map pairs and wrote 120 local PNGs totaling 30,823,708 bytes in 16.7 seconds on the development PC. That time includes launching a decoder per asset. It is a development measurement. Image accuracy and direction still need a visual comparison with ACR.

## Shipping approach

- Build an optional offline cache from the player's supported installation. Prioritize the current stage, work in the background and key results by Steam build, variant and cache version. Discard late results after another selection. Keep setup and launch available even if decoding fails.
- Keep game artwork and generated thumbnails out of Git and releases. The development reader needs Stage Lab, Python, Pillow and Node. A player build needs a separate decision on a distributable decoder, dependency licensing, package size and permission for local asset processing. The standard Quick Drive package has no such reader today.
- For custom stages, let the creator or Contour installer supply an optional small photo and route outline alongside its catalog. Bind them to the verified provider digest and exact variant. Validate dimensions, size and content, use fixed filenames under the cache root and ignore arbitrary paths and URLs. Keep old descriptors working. Never infer art from a reused stock world.
- For missing art, show the available information and clear the previous stage immediately. The study includes a deliberately missing example. Its three Contour examples use the published website artwork and synthetic rows. No descriptor or installer changes are included.

## Reproduce the local study

From the repository root, use a prepared Stage Lab, Node and a Python environment with Pillow and Stage Lab's reader dependencies. The optional Contour argument points at its public source checkout.

```powershell
python -B build/AuditStagePreviews.py --stage-lab <prepared-stage-lab>
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File build/TryStagePreviews.ps1 -Contour <contour-checkout> -Verify
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File build/TryStagePreviews.ps1 -Light -Verify
& '.\build\Stage Preview Demo.cmd'
```

The demo uses the real launcher form with fixture data, disables launch and management, and keeps theme changes in memory. Verification exercises mouse highlighting, Escape, keyboard selection and every row. It saves local form renders under `.local/stage-previews/26756580`. The normal launcher has no preview enabled. No driving test or release is part of this investigation.
