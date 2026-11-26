---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XAH4DSG66QXRAR0H5N
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b12
tags:
  - decision
  - gameplay
  - lighting
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
    label: builds
    direction: to
title: "Kenbu's world: a night runway lit by each map's light show, with an automatic show for maps that have none"
created: 2026-11-24T06:16:10.923Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863694ZTYXT0K2D06M88RMG
---

<!-- block 01M86354XBHZ420WD4S3Z13ZAY -->

## What it decides

[game/world.gd](code:game/world.gd) is Kenbu's own world: a night runway under an eclipsed moon, fans of light, halo arcs, standing blades, crystal shards and an aurora, with an idle menu look and a song look. Map lighting data drives Kenbu's own lights; nothing copies another game's environments ([Kenbu is its own game: it reads the map format for compatibility and copies nothing of Beat Saber](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356M6YXCHKG7X4C8XMJ3K)).

Light groups ([game/env/lights.gd](code:game/env/lights.gd)): types 0 fans, 1 halo arcs, 2 / 3 blades left / right, 4 floor and horizon glow, 6 / 7 shards, 10 / 11 aurora; 8 kicks the arcs' spin, 9 toggles their zoom, 12 / 13 set the blades' sway. Colours come from the difficulty's environment colours, else its note colours, else the Kenbu palette. Groups a map never lights follow a related group at 60%.

<!-- block 01M86354XBA4XSZ5QDF7CT3MRA -->

## The automatic show

A map with fewer than 24 basic light events (`FEWEST_EVENTS`) or fewer than 2 lit groups gets Kenbu's auto show ([game/env/auto\_show.gd](code:game/env/auto_show.gd)), built from its notes, walls and beats, unless its event boxes light Kenbu's lights. README: "Maps without lighting get an automatic show." ([docs/ARCHITECTURE.md § Environment](code:docs/ARCHITECTURE.md#L936-L967)).

<!-- block 01M86354XBYM5TP1PZZCRQS9EZ -->

## reduce\_flashing

The accessibility setting: no flash overshoot, slower fades, brightness capped at 0.7 and its changes rate-limited, and beat pulses, spin kicks and music-driven brightness at 35%. Arcs stop the light flowing along their ribbons and sparks are fewer and softer. Chroma's lighting honours it too ([Chroma lighting is a port of Chroma's own light classes, checked light by light against an independent port](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S)).

<!-- block 01M8902FCX3A6HMZESY1MNEWMV -->

## What it talks to

- builds **game/chroma** — a map's Chroma stage, before the music. `game/world.gd:289` `ChromaStage.start(self, beatmap, difficulty)`
- builds **game/env** — the light show on Kenbu's light slots, or the automatic one. `game/world.gd:267` `_lights = Lights.new()`; `game/world.gd:276` `_lights.setup(AutoShow.events(beatmap, length), ...)`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:936` § Environment (`game/world.gd`, `game/env/`)
- built by **main.gd**. `main.gd:167` `world = World.new()`
