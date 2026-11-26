---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1b
tags:
  - architecture
  - cutting
  - gameplay
  - timing
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: preload each other
    direction: both
title: "game/: one play, from the audio clock to the judged cut"
created: 2026-11-24T05:59:28.848Z
updated: 2026-11-25T09:20:08.960Z
appearance:
  mark_radius: large
  preview: 01M86368EM0BBB2YRYTD2552XZ
---

<!-- block 01M8626JAHD86A1MSY4QCNVT8P -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAHTD2ZKSF9H3DDHJAF -->

## The folder

[game](code:game) is the play: `game.gd` (the root of a play: `start(song, difficulty, beatmap, audio, rig, options)`, `finished(result)`, `judged(id, kind, hand)`), the clock, the space, the jump, spawning and object views, blades, cutting, scoring, sounds, autoplay, the world and its lights, Chroma stages, Heck tracks and lane rotation. A play runs on a clock that follows the audio, places every object by a depth law that meets the hit plane on the beat, and judges cuts from the blades' motion against the boxes maps are made for. Source: [docs/ARCHITECTURE.md § Gameplay](code:docs/ARCHITECTURE.md#L415-L461).

<!-- block 01M8902FD0VJJP48R5KKWD33D6 -->

## What it talks to

Across folders, from the `preload`s and file reads between their components\:

- preloaded by [avatar/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK): `avatar/avatar.gd` → `game/autoplay.gd`, `avatar/avatar.gd` → `game/layers.gd`, `avatar/solver.gd` → `game/autoplay.gd`, `avatar:motion` → `game/autoplay.gd` and 3 more
- preloaded by [Chroma, Heck and Noodle Extensions](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881): `game/chroma` → `game/layers.gd`, `game/chroma` → `game/looks.gd`
- preloaded by [content/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E): `content/avatars` → `game/layers.gd`, `content/loader.gd` → `game/layers.gd`, `content/sabers` → `game/cutter.gd`, `content/sabers` → `game/layers.gd` and 2 more
- preloads [Chroma, Heck and Noodle Extensions](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881): `game/arcs.gd` → `game/chroma`, `game/arcs.gd` → `game/heck`, `game/autoplay.gd` → `game/heck`, `game/cutter.gd` → `game/heck` and 6 more
- preloads [content/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E): `game/blade.gd` → `content/loader.gd`, `game/blade.gd` → `content/sabers`, `game/looks.gd` → `content/notes`, `game/spawner.gd` → `content/loader.gd` and 1 more
- preloads [maps/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P): `game/arcs.gd` → `maps/points.gd`, `game/arcs.gd` → `maps:model`, `game/autoplay.gd` → `maps:model`, `game/cutter.gd` → `maps:model` and 8 more
- preloaded by [maps/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P): `maps/chroma.gd` → `game/looks.gd`, `maps/loader.gd` → `game/space.gd`, `maps/stats.gd` → `game/rules.gd`, `maps/stats.gd` → `game/space.gd`
- preloaded by [spectator/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ): `spectator` → `game/layers.gd`
- preloaded by [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `ui/menu.gd` → `game/looks.gd`, `ui/menu.gd` → `game/rules.gd`, `ui/settings.gd` → `game/looks.gd`
- preloaded by [xr/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG): `xr/panel.gd` → `game/layers.gd`, `xr/rig.gd` → `game/layers.gd`
