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
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
    label: feeds the lights it registers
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

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:969` § Chroma (`maps/chroma.gd`, `game/env/`, `game/chroma/`, `game/heck/`); `docs/ARCHITECTURE.md:1008` § Chroma lights, event boxes and object colours (`game/env/`, `game/chroma_tint.gd`)
- feeds the lights it registers to **game/env** — through game/world.gd, so the song's Chroma lighting drives them in its slot colours. `game/chroma/stage.gd:187` `func lights_wanted() -> Array:`; `game/world.gd:291` `_play_chroma(_stage.lights_wanted() ...)`; `game/world.gd:293` `_stage.light_source = _lights.slot_color`
- built by **game/world.gd**. `game/world.gd:289` `ChromaStage.start(self, beatmap, difficulty)`
