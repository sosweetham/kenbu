---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1g
tags:
  - architecture
  - ui
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
    label: preload each other
    direction: both
title: "ui/: menus built in code for one canvas, shown on the desktop and on panels in the headset"
created: 2026-11-24T05:59:28.854Z
updated: 2026-11-25T09:20:09.098Z
appearance:
  mark_radius: large
  preview: 01M86368H1SKX3GNBBRBFEWAZQ
---

<!-- block 01M8626JAPAD20FXMZC5AFDYR7 -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAPH2TX99AF0FWWMVGZ -->

## The folder

[ui](code:ui): the menu (songs, BeatSaver, Models, settings and credits pages), results, pause, the on-panel keyboard, the body calibration screen, settings and scores, menu music, cover art and icons. Screens are built in code; the UI is told whether it is in a headset and never reads the viewport itself. Source: [docs/ARCHITECTURE.md § UI](code:docs/ARCHITECTURE.md#L642-L683).

<!-- block 01M8902FD1ZXM6Z336Q6Y80F3V -->

## What it talks to

Across folders, from the `preload`s and file reads between their components\:

- preloaded by [avatar/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK): `avatar/avatar.gd` → `ui/style.gd`
- preloaded by [content/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E): `content/beatmods.gd` → `ui/models_tab.gd`
- preloaded by [spectator/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ): `spectator` → `ui/settings.gd`, `spectator` → `ui/style.gd`
- preloads [content/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E): `ui/menu.gd` → `content/avatars`, `ui/models_tab.gd` → `content/beatmods.gd`, `ui/settings.gd` → `content/loader.gd`
- preloads [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `ui/menu.gd` → `game/looks.gd`, `ui/menu.gd` → `game/rules.gd`, `ui/settings.gd` → `game/looks.gd`
- preloads [maps/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P): `ui/beatsaver_tab.gd` → `maps/beatsaver.gd`, `ui/menu.gd` → `maps/loader.gd`, `ui/menu.gd` → `maps/media.gd`, `ui/menu.gd` → `maps/stats.gd` and 3 more
- preloads [xr/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG): `ui/calibration.gd` → `xr/stature.gd`
- preloaded by [xr/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG): `xr/panel.gd` → `ui/style.gd`
