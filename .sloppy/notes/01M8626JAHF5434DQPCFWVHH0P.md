---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1a
tags:
  - architecture
  - format
  - maps
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91
    label: uses
    direction: to
title: "maps/: every map form read into one model, on a worker, as leniently as the library demands"
created: 2026-11-24T05:59:28.849Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  mark_radius: large
  preview: 01M86368DQF6RYXK2EG4TS0BKR
---

<!-- block 01M8626JAJH542Y6YKM3YTNVXR -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAJKND1FPJHBC1V2PVQ -->

## The folder

[maps](code:maps) reads info and difficulty files (v2, v3, v4) into one model ([song.gd](code:maps/song.gd), [difficulty.gd](code:maps/difficulty.gd), [beatmap.gd](code:maps/beatmap.gd), [tempo.gd](code:maps/tempo.gd)), with Chroma, Heck and Noodle data, stats and the BeatSaver client. `loader.gd` is safe on a worker thread: `load_song(folder)` and `load_beatmap(song, difficulty, event_boxes)`; `library.gd` scans the songs folder on a worker; `media.gd` sniffs audio and images. The rules were drawn from the format research and checked against all 422 difficulties of a real library, so a quirk a real map has is a rule, not an error. Source: [docs/ARCHITECTURE.md § Map model](code:docs/ARCHITECTURE.md#L51-L142).

<!-- block 01M8902FCVPB9X78STY0JX7G3X -->

## What it talks to

- uses [maps/tempo.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91) — Piecewise-linear beat <-> seconds for one difficulty from the tempo source each form uses. `maps/beatmap.gd:13` preloads `res://maps/tempo.gd`
- used by **avatar\:motion**. `avatar/synthetic.gd:15` preloads `res://maps/beatmap.gd`; `avatar/synthetic.gd:16` preloads `res://maps/difficulty.gd`
- used by **game/arcs.gd**. `game/arcs.gd:16` preloads `res://maps/beatmap.gd`; `game/arc_curve.gd:20` preloads `res://maps/beatmap.gd`
- used by **game/autoplay.gd**. `game/autoplay.gd:38` preloads `res://maps/beatmap.gd`; `game/autoplay_frames.gd:12` preloads `res://maps/beatmap.gd`
- used by **game/chroma**. `game/chroma/enhance.gd:8` preloads `res://maps/beatmap.gd`; `game/chroma/geometry.gd:6` preloads `res://maps/beatmap.gd`
- used by **game/cutter.gd**. `game/cutter.gd:38` preloads `res://maps/beatmap.gd`
- used by **game/env**. `game/env/auto_show.gd:6` preloads `res://maps/beatmap.gd`; `game/env/chroma_lights.gd:22` preloads `res://maps/beatmap.gd`
- used by **game/game.gd**. `game/game.gd:8` preloads `res://maps/song.gd`; `game/game.gd:9` preloads `res://maps/difficulty.gd`
- used by **game/heck**. `game/heck/animation.gd:12` preloads `res://maps/beatmap.gd`; `game/heck/frames.gd:12` preloads `res://maps/beatmap.gd`
- used by **game/looks.gd**. `game/looks.gd:7` preloads `res://maps/difficulty.gd`; `game/palette.gd:5` preloads `res://maps/difficulty.gd`
- used by **game/play\_frame.gd**. `game/play_frame.gd:14` preloads `res://maps/beatmap.gd`
- used by **game/rules.gd**. `game/rules.gd:5` preloads `res://maps/beatmap.gd`
- used by **game/spawner.gd**. `game/spawner.gd:20` preloads `res://maps/beatmap.gd`; `game/spawner.gd:22` preloads `res://maps/difficulty.gd`
- used by **game/world.gd**. `game/world.gd:9` preloads `res://maps/beatmap.gd`; `game/world.gd:11` preloads `res://maps/difficulty.gd`
- used by **main.gd**. `main.gd:21` preloads `res://maps/song.gd`; `main.gd:22` preloads `res://maps/difficulty.gd`
- used by **maps/chroma.gd**. `maps/chroma.gd:16` preloads `res://maps/beatmap.gd`; `maps/chroma.gd:17` preloads `res://maps/difficulty.gd`
- used by [maps/event\_boxes.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SCZCXYKYV8P1EKC16V). `maps/event_boxes.gd:13` preloads `res://maps/beatmap.gd`
- used by [maps/library.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV). `maps/library.gd:4` preloads `res://maps/song.gd`
- used by [maps/loader.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5). `maps/loader.gd:8` preloads `res://maps/song.gd`; `maps/loader.gd:9` preloads `res://maps/difficulty.gd`
- used by **maps/noodle.gd**. `maps/noodle.gd:15` preloads `res://maps/beatmap.gd`
- used by [maps/stats.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354THB0BZ30GXJAB55SMB). `maps/stats.gd:6` preloads `res://maps/song.gd`; `maps/stats.gd:7` preloads `res://maps/difficulty.gd`
- used by **tools\:motion**. `tools/motion_autoplay.gd:19` preloads `res://maps/song.gd`; `tools/motion_autoplay.gd:20` preloads `res://maps/difficulty.gd`
- used by **ui/menu.gd**. `ui/menu.gd:23` preloads `res://maps/song.gd`; `ui/menu.gd:24` preloads `res://maps/difficulty.gd`
- used by **ui/scores.gd**. `ui/scores.gd:6` preloads `res://maps/song.gd`; `ui/scores.gd:7` preloads `res://maps/difficulty.gd`

### Across folders

- used by [avatar/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK): `avatar:motion` → `maps/tempo.gd`, `avatar:motion` → `maps:model`
- used by [Chroma, Heck and Noodle Extensions](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881): `game/chroma` → `maps/points.gd`, `game/chroma` → `maps:model`, `game/env` → `maps/event_boxes.gd`, `game/env` → `maps/loader.gd` and 5 more
- used by [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `game/arcs.gd` → `maps/points.gd`, `game/arcs.gd` → `maps:model`, `game/autoplay.gd` → `maps:model`, `game/cutter.gd` → `maps:model` and 8 more
- uses [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `maps/chroma.gd` → `game/looks.gd`, `maps/loader.gd` → `game/space.gd`, `maps/stats.gd` → `game/rules.gd`, `maps/stats.gd` → `game/space.gd`
- used by [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `ui/beatsaver_tab.gd` → `maps/beatsaver.gd`, `ui/menu.gd` → `maps/loader.gd`, `ui/menu.gd` → `maps/media.gd`, `ui/menu.gd` → `maps/stats.gd` and 3 more
