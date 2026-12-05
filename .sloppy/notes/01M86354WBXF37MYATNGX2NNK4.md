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

Arcs come from v2.6.0 `_sliders`, v3 `sliders` and v4 `arcs` and are guides: never scored, not in the spawner's id arrays, so the cutter and autoplay never see them. The path ([game/arc\_curve.gd](code:game/arc_curve.gd)) is ArcViewer's reconstruction (ArcManager.cs, AllPoland/ArcViewer@a7b2d984), because "the game's curve code is not public": a cubic Bézier whose control points lie 2.5 m × their multiplier along each end's direction, an end on an object starting 0.225 m from its centre, and a mid-anchor through a point 2.5 m out, lifted where it would dip into the ground (below). Every path is kept as two cubic halves, seven points, evaluated the same way in `arc_curve.gd` and `game/fx/arc.gdshader`.

<!-- block 01M92GZ3QDK1BVSXAAT0N1PVFN -->

## Kept above the ground

The game stands the player on a platform raised over open space, so its arcs swing down below the platform in view. Kenbu's ground lies at the player's feet ([game/world.gd](code:game/world.gd)) and cut those arcs off: in the headset they went under the floor. As the reconstruction builds them, 2,464 of the 6,370 arcs outside Noodle maps (39%) dip under y = 0, as far as 1.9 m (a down note on the bottom row pulls its control point 2.5 m below it). So `_keep_above` ([game/arc\_curve.gd](code:game/arc_curve.gd#_keep_above)) lifts a path whose spine would come within `FLOOR_CLEARANCE` (0.15 m, the ribbon's half width and a margin) of the ground: every point's height is drawn towards the straight line between the ends by the one share that brings the lowest sample there. Heights are linear in the points, so only the dip changes: ends, sideways course and depths stay, and the arc still leaves and enters its ends the same way. A Noodle map's paths are left as built, since it moves their frames. [tests/arcs\_test.gd](code:tests/arcs_test.gd#_check_floor) checks it, and every library arc clear of the ground.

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
