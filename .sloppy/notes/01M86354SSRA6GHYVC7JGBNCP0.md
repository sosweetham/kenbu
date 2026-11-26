---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SSRA6GHYVC7JGBNCP0
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881
address: 1c5
aliases:
  - 1a7
tags:
  - chroma
  - decision
  - format
  - heck
  - maps
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C
    label: compiles points with
    direction: to
title: "Chroma and Heck data are read only where the mods would read them, and converted once at load"
created: 2026-11-24T06:16:10.809Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368S1K4YT3SCXADSY51ND
---

<!-- block 01M86354SSN02Z1ZG984NSPASZ -->

## The gate

Chroma data is read only from v2 and v3 files of a difficulty whose requirements or suggestions name `Chroma` or `Chroma Lighting Events` (`Difficulty.chroma`; Heck's FeaturesModule.cs), under a v2 info; the mods read no custom data from v4 files or infos (CustomJSONData README). Heck's part (tracks, point definitions, AnimateTrack, AssignPathAnimation, AssignTrackParent) is also read under Noodle Extensions; Chroma's own (colours, light ids, environment, materials, AnimateComponent, AssignFogTrack) only under Chroma. A map that requires Noodle and does not name Chroma (4a2b3 Lawless ExpertPlus) keeps its tracks and counts the rest as "Chroma data ignored". [maps/chroma.gd](code:maps/chroma.gd).

<!-- block 01M86354ST6DE169Y2K47TB5N7 -->

## Converted once, on the worker

Everything is converted when it loads: Unity `(x, y, z)` to Godot `(x, y, -z)`, v2 positions times 0.6 (lanes), Unity Euler angles to Godot quaternions (`Points.unity_euler`), beat durations to seconds at the event's tempo. Colours keep HDR values and alpha. A value Chroma cannot read drops the event's Chroma data, as ChromaEventData throws. A light with Chroma data is a `Beatmap.ChromaLightEvent` subclass, which keeps each of the library's 1.3 million plain events small to create.

Nothing in `game/` then reads a map file (one exception: [Lighting events: which types are lights, legacy Chroma colours in any map, and event boxes decoded only on request](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SCZCXYKYV8P1EKC16V)), so play never parses on the main thread.

<!-- block 01M86354STG6BTTC9SMZTZM5WH -->

## Why read it as the mods do

Kenbu plays Chroma "as the mod's own code does, at Heck `3bbcaf67` (MIT; files cite the classes they follow)" ([docs/ARCHITECTURE.md § Chroma](code:docs/ARCHITECTURE.md#L969-L1006)). A map is authored against what the mod does, gate and all; reading data the mod would ignore would change how a map looks from what its mapper saw. Measured over the whole library, the loader with all Chroma data takes 3 to 13% less time than before it read any, because its hot loops read fields inline ([docs/ARCHITECTURE.md § Chroma and Heck data](code:docs/ARCHITECTURE.md#L187-L190)).

<!-- block 01M8902FCXR8NTDJBJDPGA47QT -->

## What it talks to

- called by **maps/loader.gd**. `maps/loader.gd:263` `Chroma.create(beatmap, difficulty, form == 2, reader, top, beatmap.chroma, beatmap.noodle)`
- compiles points with **maps/points.gd** — every point definition and inline path it reads. `maps/chroma.gd:627` `Points.compile(_named_points[raw], kind, unit, _bases, problems, position)`; `maps/chroma.gd:631` `Points.compile(raw, kind, unit, _bases, problems, position)`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:144` § Chroma and Heck data (`maps/chroma.gd`, `maps/points.gd`, `maps/easing.gd`, `maps/event_boxes.gd`); `docs/ARCHITECTURE.md:969` § Chroma (`maps/chroma.gd`, `game/env/`, `game/chroma/`, `game/heck/`)
