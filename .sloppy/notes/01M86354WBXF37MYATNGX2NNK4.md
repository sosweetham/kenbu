---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WBXF37MYATNGX2NNK4
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b8
tags:
  - gameplay
  - licensing
  - performance
title: "Arcs follow ArcViewer's reconstruction, are guides only and never scored"
created: 2026-11-24T06:16:10.891Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863692BEQTAR8467TANAE6B
---

<!-- block 01M86354WB2PMQ61AQX5G1WEJB -->

## What it decides

Arcs come from v2.6.0 `_sliders`, v3 `sliders` and v4 `arcs` and are guides: never scored, not in the spawner's id arrays, so the cutter and autoplay never see them. The path ([game/arc\_curve.gd](code:game/arc_curve.gd)) is ArcViewer's reconstruction (ArcManager.cs, AllPoland/ArcViewer@a7b2d984), because "the game's curve code is not public": a cubic Bézier whose control points lie 2.5 m × their multiplier along each end's direction, an end on an object starting 0.225 m from its centre, and a mid-anchor through a point 2.5 m out. Every path is kept as two cubic halves, seven points, evaluated the same way in `arc_curve.gd` and `game/fx/arc.gdshader`.

<!-- block 01M86354WBP80BEH51WN8K5BMA -->

## Drawing cost

One shared strip (2 × 48 segments) per play; per arc a pooled `MeshInstance3D` whose instance uniforms carry the seven points. The vertex shader bends the strip and faces the main camera. The pool is sized at setup to the most arcs ever in flight plus 4. At the densest library arc map (Paradise ExpertPlus, 1,267 arcs, up to 45 in flight) the arcs take 1.6 µs of CPU per 90 Hz frame ([docs/ARCHITECTURE.md § Arcs](code:docs/ARCHITECTURE.md#L548-L607)).

<!-- block 01M86354WC3VN1XXQTTFMXEH8Q -->

## Licence

ArcViewer is GPL-3.0. `game/arc_curve.gd` follows its arc code (`ArcManager.cs`, `ObjectManager.cs`) closely enough that THIRD\_PARTY\_NOTICES.md lists it as **not covered by Kenbu's MIT licence** ([The files Kenbu's MIT licence does not cover, and what each follows](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356NSGSJSA1B5P1VY590S)).

<!-- block 01M86354WC976XB47YCHJ9DE6H -->

## Not reproduced

The game's control-point length scaling with the notes' distance (its value is not public; ArcViewer's constant 2.5 m is used), the pull of an arc onto the blade, and the dip in brightness when the head is cut.

<!-- block 01M8902FCWPSE5Y197J3N7T4JP -->

## What it talks to

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:548` § Arcs (`game/arcs.gd`, `game/arc_curve.gd`, `game/fx/arc.gdshader`)
- built by **game/spawner.gd**. `game/spawner.gd:349` `arcs = Arcs.new()`
