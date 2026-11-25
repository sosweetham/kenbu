---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a6
tags:
  - format
  - maps
  - timing
title: "Beats become seconds from the tempo source each map form really uses; editor BPM grids are ignored"
created: 2026-11-24T06:16:10.803Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368R8PTPDH1VPHYHG7BN6
---

<!-- block 01M86354SMYWHFH3JTP3XA1DX1 -->

## What it decides

| Map form | Tempo source |

|---|---|

| v2 info + v2 difficulty | info BPM, plus type-100 events (`_floatValue` = BPM, 2.5.0+) |

| v2 info + v3 difficulty | info BPM, plus `bpmEvents` (`b`, `m`) |

| v4 info + v4 difficulty | the audio-data file's `bpmData` regions; info BPM outside them |

Custom `_BPMChanges` are an editor grid only and are ignored, and event type 10 is a light, never a tempo change. [maps/tempo.gd](code:maps/tempo.gd) cites BeatSaver's bpmSchema.kt and ChroMapper's BaseDifficulty.cs for the segment rule. The table is [docs/ARCHITECTURE.md § Beats to seconds](code:docs/ARCHITECTURE.md#L267-L273).

<!-- block 01M86354SM4HT83G702D0ETA1B -->

## Held by

`tests/tempo_test.gd` checks conversions against hand-computed cases, and `tests/maps_test.gd` checks every library object's time against an independent timing implementation. The jump, by contrast, uses the info BPM for the whole map: [An object's jump uses the info BPM for the whole map, and reaches the hit plane exactly at its time](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V3GQZKMEEK11EQCEWK).

<!-- block 01M8902FCTT19FN78PEB7VCZ7F -->

## What it talks to

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:267` § Beats to seconds (`maps/tempo.gd`)
- used by **avatar:motion**. `avatar/synthetic.gd:17` preloads `res://maps/tempo.gd`
- used by **game/env**. `game/env/light_boxes.gd:17` preloads `res://maps/tempo.gd`; `game/env/lights.gd:17` preloads `res://maps/tempo.gd`
- used by **game/world.gd**. `game/world.gd:12` preloads `res://maps/tempo.gd`
- used by **maps/chroma.gd**. `maps/chroma.gd:21` preloads `res://maps/tempo.gd`
- used by [maps/event_boxes.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SCZCXYKYV8P1EKC16V). `maps/event_boxes.gd:15` preloads `res://maps/tempo.gd`
- used by **maps/loader.gd**. `maps/loader.gd:11` preloads `res://maps/tempo.gd`
- used by **maps/noodle.gd**. `maps/noodle.gd:18` preloads `res://maps/tempo.gd`
- used by **maps/stats.gd**. `maps/stats.gd:9` preloads `res://maps/tempo.gd`
- used by [the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P). `maps/beatmap.gd:13` preloads `res://maps/tempo.gd`
