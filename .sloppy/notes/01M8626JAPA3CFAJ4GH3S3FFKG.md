---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1d
tags:
  - architecture
  - openloop
  - xr
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
    label: preloads
    direction: to
title: "xr/: the rig, panels in the world, the player's measure, and the stream's latency"
created: 2026-11-24T05:59:28.854Z
updated: 2026-11-25T09:20:09.121Z
appearance:
  mark_radius: large
  preview: 01M86368F9CD9ZS64ADB67C6J2
---

<!-- block 01M8626JAQFG3G549VH54PWH5Z -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAQESRYXJ33VQY7SGQX -->

## The folder

[xr](code:xr): `rig.gd` (the headset's viewport or a desktop head, controllers, focus), `panel.gd` (a Control in the world with a laser pointer), `stature.gd` and `tpose.gd` (eye height and arm span), `stream_latency.gd` (how far a streaming runtime's poses lag the picture) and `notice.gd` (a message card between screens). Without OpenXR Kenbu runs on the desktop with the same code. Source: [docs/ARCHITECTURE.md § XR](code:docs/ARCHITECTURE.md#L736-L772).

<!-- block 01M8902FD15DG18TVECZXE171T -->

## What it talks to

Across folders, from the `preload`s and file reads between their components\:

- preloaded by [avatar/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK): `avatar/avatar.gd` → `xr/stature.gd`
- preloaded by [spectator/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ): `spectator` → `xr/rig.gd`
- preloaded by [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `ui/calibration.gd` → `xr/stature.gd`
- preloads [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `xr/panel.gd` → `game/layers.gd`, `xr/rig.gd` → `game/layers.gd`
- preloads [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `xr/panel.gd` → `ui/style.gd`
