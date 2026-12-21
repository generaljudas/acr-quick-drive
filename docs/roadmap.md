# Quick Drive roadmap

## Windows release

Version 0.2.3 supports Steam build **26756580**. Guided setup verifies the bundled UE4SS archive, shows its install plan and checks ownership on removal. The stage picker, CLI, optional logo skip and local session status are available. Custom catalogs work independently of the bundled Contour Stage Manager.

| Area | Evidence | Next check |
| --- | --- | --- |
| Hot Lap | A driver confirmed Ajo Mountain Drive – Elatia Style (Forward), Citroën Xsara WRC and service-park arrival with the current Lua adapter. | Repeat on a different stock stage and car on another PC. |
| Weather and road water | A Castle Creek driver confirmed sunshine with a very wet road at Noon, Clear and 100% starting wetness. Heavy rain and Storm differed in intensity. The driver saw lightning in Storm. | Test fog and snow on Contour and stock stages. Measure drying time and compare handling separately. |
| Free Roam | Mock game scenarios cover free-drive selection, standalone play and disabled time uploads. | Have a driver confirm untimed Free Practice in ACR. |
| Setup and updates | Fixtures cover Steam discovery, installation, one-click app updates, restored selections, add-on upgrades, conflicts, interrupted updates and removal. | Walk through the downloaded ZIP, first install, update and removal on an independent Windows gaming PC. |
| Custom stages | The mixed ACR Launcher 0.1.0 fixture listed six Worldlaps routes, both Sando Chile directions and all three Contour imports. Catalog fixtures check matching providers and protect unknown stages. The Contour integration supports permanent removal and recovery of interrupted operations. | Drive a retained track after removal and a restored track after recovery on another installation. |

## Planned features

- Repeat the Gold Hill cockpit checks for Morning (08:05) and Evening light (15:45) on the two showcases and on different game skies.
- Improve the handoff from Contour so creators can open a freshly installed stage in Quick Drive.
- Show installed track versions and dependency health, and add saved session presets.
- Assess each new Steam build before adding it to the supported list.

The [Christmas rally rehearsal](../rally/README.md) explores fixed conditions, stage checks and cumulative standings with simulated results. The separate [timing viewer](../rally/README.md#check-a-real-finish-on-windows) reads local Contour results for comparison with the game. The current launcher starts local Free Practice sessions.
