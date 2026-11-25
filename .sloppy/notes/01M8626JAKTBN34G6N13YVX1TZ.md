---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1h
tags:
  - architecture
  - spectator
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
    label: uses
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

- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `spectator/spectator.gd:11` preloads `res://game/layers.gd`
- uses **ui/settings.gd** — Player settings kept in one config file, read at once and saved on change. `spectator/spectator.gd:10` preloads `res://ui/settings.gd`
- uses **ui/style.gd** — The menu look shared by every screen (palette, type scale, font, minimum sizes) and Lucide icons. `spectator/spectator.gd:13` preloads `res://ui/style.gd`
- uses **xr/rig.gd** — The player's head and hands; the headset renders in its own SubViewport. `spectator/spectator.gd:9` preloads `res://xr/rig.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:1443` § Spectator (`spectator/`, `game/layers.gd`)
- used by **main.gd**. `main.gd:27` preloads `res://spectator/spectator.gd`; `main.gd:28` preloads `res://spectator/spring.gd`

### Across folders

- uses [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `spectator` → `game/layers.gd`
- uses [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `spectator` → `ui/settings.gd`, `spectator` → `ui/style.gd`
- uses [xr/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG): `spectator` → `xr/rig.gd`
