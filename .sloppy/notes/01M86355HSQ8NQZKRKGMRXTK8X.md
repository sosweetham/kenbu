---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881
address: 1c2
tags:
  - chroma
  - heck
  - lighting
  - pipeline
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
title: "The Chroma stage is built from the beatmap before the music starts and puts Kenbu's scenery back when the song ends"
created: 2026-11-24T06:16:11.577Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863697JXE3J5FEAS2RV4XHJ
---

<!-- block 01M86355HT0KZSF6ERG9BT8WMZ -->

## What it decides

A map with environment commands, materials or a fog track (`Stage.wanted`) gets a stage for the song: `world.begin_song` builds it from the loaded beatmap on the main thread before the music starts (33321: about 0.1 s), `_process` advances it after the lights each frame, and `end_song` ends it and Kenbu's scenery is back as it was ([game/chroma/stage.gd](code:game/chroma/stage.gd)).

- Geometry ([game/chroma/geometry.gd](code:game/chroma/geometry.gd)) is Unity's primitives at their real sizes and facing. Static geometry of one shape and material is one MultiMesh; geometry on a track, a light, or with `collision` is its own node.
- A material ([game/chroma/materials.gd](code:game/chroma/materials.gd)) maps each Chroma shader onto one of Kenbu's: `geo_lit`, `geo_glow`, `geo_light`, `geo_light_add`.
- Lights the map creates ([game/chroma/light\_rig.gd](code:game/chroma/light_rig.gd)) take Chroma light IDs by `RegisterIndex` and are coloured from the song's lighting through `stage.light_source`. Without a light source the map's lights stay dark.

<!-- block 01M86355HVA30EKQY06Y43RTYJ -->

## Before the music

docs/ARCHITECTURE.md § "Chroma": everything is built "from `world.begin_song(beatmap, difficulty, …)` on the main thread before the music starts", and the stage "builds in a few milliseconds". In play nothing may allocate ([Per-frame code never allocates, and the tests hold the heaviest maps' densest seconds to it, with their cost](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355WSB7K6DGQ3DMP3W0TF)): `tests/chroma_env_test.gd` advances 3833c 600 times without allocating. `tools/chroma_shot.gd` renders a map's environment at chosen song times.

<!-- block 01M8902FCW8DT4NTVPS3P2620G -->

## What it talks to

- uses **game/env** — A song's light show: basic, Chroma and event-box lighting on Kenbu's light slots, the auto show and the music spectrum. `game/chroma/light_rig.gd:7` preloads `res://game/env/light_ids.gd`
- uses **game/heck** — Heck tracks, Noodle object animation and the player's moving frames, as pure functions of song time. `game/chroma/stage.gd:19` preloads `res://game/heck/tracks.gd`
- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `game/chroma/stage.gd:21` preloads `res://game/layers.gd`
- uses **game/looks.gd** — Kenbu's palette and the procedural meshes and materials one play shares across its views. `game/chroma/geometry.gd:7` preloads `res://game/meshes.gd`; `game/chroma/proxies.gd:13` preloads `res://game/palette.gd`
- uses **maps/points.gd** — Compiled Heck point definitions and easings, sampled without allocation. `game/chroma/stage.gd:20` preloads `res://maps/points.gd`; `game/chroma_tint.gd:9` preloads `res://maps/easing.gd`
- uses **the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd** — The shared, version-normalised model of a song folder, its difficulties and their objects. `game/chroma/enhance.gd:8` preloads `res://maps/beatmap.gd`; `game/chroma/geometry.gd:6` preloads `res://maps/beatmap.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:969` § Chroma (`maps/chroma.gd`, `game/env/`, `game/chroma/`, `game/heck/`); `docs/ARCHITECTURE.md:1008` § Chroma lights, event boxes and object colours (`game/env/`, `game/chroma_tint.gd`)
- used by **game/arcs.gd**. `game/arcs.gd:21` preloads `res://game/chroma_tint.gd`
- used by **game/spawner.gd**. `game/spawner.gd:30` preloads `res://game/chroma_tint.gd`
- used by **game/world.gd**. `game/world.gd:19` preloads `res://game/chroma/stage.gd`
