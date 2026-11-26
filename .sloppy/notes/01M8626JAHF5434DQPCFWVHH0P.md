---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1a
tags:
  - architecture
  - format
  - maps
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

### Across folders

- preloaded by [avatar/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK): `avatar:motion` → `maps/tempo.gd`, `avatar:motion` → `maps:model`
- preloaded by [Chroma, Heck and Noodle Extensions](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881): `game/chroma` → `maps/points.gd`, `game/chroma` → `maps:model`, `game/env` → `maps/event_boxes.gd`, `game/env` → `maps/loader.gd` and 5 more
- preloaded by [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `game/arcs.gd` → `maps/points.gd`, `game/arcs.gd` → `maps:model`, `game/autoplay.gd` → `maps:model`, `game/cutter.gd` → `maps:model` and 8 more
- preloads [game/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG): `maps/chroma.gd` → `game/looks.gd`, `maps/loader.gd` → `game/space.gd`, `maps/stats.gd` → `game/rules.gd`, `maps/stats.gd` → `game/space.gd`
- preloaded by [ui/](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM): `ui/beatsaver_tab.gd` → `maps/beatsaver.gd`, `ui/menu.gd` → `maps/loader.gd`, `ui/menu.gd` → `maps/media.gd`, `ui/menu.gd` → `maps/stats.gd` and 3 more
