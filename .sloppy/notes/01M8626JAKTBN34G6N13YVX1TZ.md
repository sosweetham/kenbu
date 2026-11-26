---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1h
tags:
  - architecture
  - spectator
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG
    label: reads and writes
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
    label: preloads
    direction: to
title: "spectator/: the desktop window's own camera, modelled on Camera2"
created: 2026-11-24T05:59:28.851Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  mark_radius: large
  preview: 01M86368HK61WQ85X59HAJCG8X
---

<!-- block 01M8626JAMMPS22Q0W1FYR1J66 -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAMKXMQS7YF6AWKP2G5 -->

## The folder

[spectator](code:spectator): the window's camera and its views (`spectator.gd`) and the frame-rate-independent smoothing (`spring.gd`), with the visual layers in `game/layers.gd`. Modelled on the Camera2 mod (MIT). Source: [docs/ARCHITECTURE.md § Spectator](code:docs/ARCHITECTURE.md#L1443-L1486).

<!-- block 01M8902FCY7Z3EKAFMSNHQEF7Q -->

## What it talks to

- reads and writes **ui/settings.gd** — the view and camera settings, and the view picked. `spectator/spectator.gd:124` `_settings.spectator_view = key`; `spectator/spectator.gd:125` `_settings.save()`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:1443` § Spectator (`spectator/`, `game/layers.gd`)
- built by **main.gd**. `main.gd:170` `spectator = Spectator.new()`; `main.gd:171` `spectator.setup(rig, settings)`

### Across folders

- preloads [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `spectator` → `game/layers.gd`
- preloads [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `spectator` → `ui/settings.gd`, `spectator` → `ui/style.gd`
- preloads [xr/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG): `spectator` → `xr/rig.gd`
