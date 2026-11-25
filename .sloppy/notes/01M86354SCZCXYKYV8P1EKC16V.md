---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SCZCXYKYV8P1EKC16V
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a5
tags:
  - chroma
  - format
  - lighting
  - maps
  - performance
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5
    label: uses
    direction: both
title: "Lighting events: which types are lights, legacy Chroma colours in any map, and event boxes decoded only on request"
created: 2026-11-24T06:16:10.796Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368QRE05A3K2VQJMW5TTN
---

<!-- block 01M86354SC31YV6Y07VP7EPJJ1 -->

## What it decides

- v2 `_events`, v3 `basicBeatmapEvents` and v4 lightshow `basicEvents` of types 0-4, 6-13 and 16-19 become `Beatmap.lights`. Type 10 was a BPM change before game 1.18.0 and is a light since; it is never a tempo change ([Beats become seconds from the tempo source each map form really uses; editor BPM grids are ignored](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91)).
- Type 5, v3 `colorBoostBeatmapEvents` and v4 `colorBoostEvents` become `boosts`.
- Brightness is `_floatValue` (1 before 2.5.0) or `f` (0 when omitted), times the alpha of a Chroma colour, read only when the difficulty declares Chroma. Chroma legacy RGB values (>= 2000000000) colour later events of their type **in any map**, because Chroma before game 1.37.1 switched itself on for them.
- Event boxes (`Beatmap.boxes`, one packed array per field, v3 and v4 alike, [maps/event\_boxes.gd](code:maps/event_boxes.gd#read_v3)) are decoded only when `load_beatmap` is asked to. Their groups always count in `light_event_count`.

<!-- block 01M86354SD4J4DASGZ5NFRZTQ2 -->

## Why event boxes wait to be asked

Nothing but the event-box lights needs them, and decoding the library's 310,000 box events costs about 1.1 s a full pass ([docs/ARCHITECTURE.md § Chroma and Heck data](code:docs/ARCHITECTURE.md#L180-L183)). When the loader skipped them, `game/env/light_boxes.gd` reads them from the file on a worker at song start instead ([Event-box lighting follows ChroMapper's reconstruction; the strobe and random orders are guesses](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635636VFSN46TYBZ2491RJ)). It is the one place in `game/` that reads a map file.

<!-- block 01M8902FCXMHXYMMRWRNND1QMR -->

## What it talks to

- uses **maps/loader.gd** — Reads info and difficulty files of every format version into the map model, field by field with format defaults. `maps/event_boxes.gd:14` preloads `res://maps/reader.gd`
- uses [maps/tempo.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91) — Piecewise-linear beat <-> seconds for one difficulty from the tempo source each form uses. `maps/event_boxes.gd:15` preloads `res://maps/tempo.gd`
- uses [the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P) — The shared, version-normalised model of a song folder, its difficulties and their objects. `maps/event_boxes.gd:13` preloads `res://maps/beatmap.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:144` § Chroma and Heck data (`maps/chroma.gd`, `maps/points.gd`, `maps/easing.gd`, `maps/event_boxes.gd`)
- used by **game/env**. `game/env/light_boxes.gd:19` preloads `res://maps/event_boxes.gd`
- used by **maps/loader.gd**. `maps/loader.gd:16` preloads `res://maps/event_boxes.gd`
