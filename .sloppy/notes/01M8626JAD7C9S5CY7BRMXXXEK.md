---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1e
tags:
  - architecture
  - avatar
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
    label: preload each other
    direction: both
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
    label: preloads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
    label: preloads
    direction: to
title: "avatar/: a body that holds the blades exactly and moves like a person to reach them"
created: 2026-11-24T05:59:28.845Z
updated: 2026-11-25T09:20:08.839Z
appearance:
  mark_radius: large
  preview: 01M86368FV8Q2T9W53WZGV76YZ
---

<!-- block 01M8626JAEGK3BVM6BFQ43TAHD -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAEH17Q3VATGX8CBFVH -->

## The folder

[avatar](code:avatar): the player's body for the desktop window and the mirror beside the menu: the solver, sizing, the showroom, recorded motion and BeatLeader replays, and the metrics that gate it. The body is drawn for the window, never in the headset. "The rules below are what the code does about the avatar's requirements, and `tests/avatar_test.gd` holds the measured limits" ([docs/ARCHITECTURE.md § Avatar](code:docs/ARCHITECTURE.md#L1488-L1745)). Known issues are many and deliberate; read [Avatar known issues, deferred: real play misses hard gates, wrists past range, and no check on a real player yet](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559E2MTH00G9D5EF7KPC) before building on any of it.

<!-- block 01M8902FD0M9X294ADC1FVGGF8 -->

## What it talks to

Across folders, from the `preload`s and file reads between their components\:

- preloads [content/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E): `avatar/avatar.gd` → `content/avatars`, `avatar/avatar.gd` → `content/loader.gd`
- preloads [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `avatar/avatar.gd` → `game/autoplay.gd`, `avatar/avatar.gd` → `game/layers.gd`, `avatar/solver.gd` → `game/autoplay.gd`, `avatar:motion` → `game/autoplay.gd` and 3 more
- preloads [maps/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P): `avatar:motion` → `maps/tempo.gd`, `avatar:motion` → `maps:model`
- preloads [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `avatar/avatar.gd` → `ui/style.gd`
- preloads [xr/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG): `avatar/avatar.gd` → `xr/stature.gd`
- preloaded by [content/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E): `content/avatars` → `avatar/avatar.gd`, `content/avatars` → `avatar/solver.gd`
