---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V3GQZKMEEK11EQCEWK
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b2
tags:
  - format
  - gameplay
  - timing
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
    label: constrains
    direction: to
title: "An object's jump uses the info BPM for the whole map, and reaches the hit plane exactly at its time"
created: 2026-11-24T06:16:10.851Z
updated: 2026-11-25T09:20:07.786Z
appearance:
  preview: 01M86368WKPT6JDAER7BEGSJYZ
---

<!-- block 01M86354V3NDC433T95CDN4WY5 -->

## What it decides

An object appears a half jump duration before its time (`jump.half_jump_seconds(njs, song.bpm, start_offset)`), using **the info BPM for the whole map**, not the tempo at the object, and moves towards the player at the note jump speed. Its depth is `space.depth_at(object_time, now, njs)` = `HIT_Z - (object_time - now) * njs`: it reaches the hit plane `space.HIT_Z` (0.9 m in front of the player) exactly at its time and keeps going past. A note not cut by its time + 0.15 s is a miss (the game's `kMissedTimeOffset`), later by the play's swing grace. [game/jump.gd](code:game/jump.gd#half_jump_seconds), [game/space.gd](code:game/space.gd#depth_at).

Kenbu may add its own appear effect; the depth law is what keeps cuts in time with the music.

<!-- block 01M86354V3CDE67FMPRQYT9WZR -->

## Test values

From the timing research §10: 120 BPM, NJS 16, offset -0.5 gives HJD 1.5 beats, reaction time 750 ms, jump distance 24 m; 142 BPM, NJS 18, offset -0.5 gives 1.5 beats, 633.8 ms, 22.817 m ([docs/ARCHITECTURE.md § Jump](code:docs/ARCHITECTURE.md#L275-L298)).

<!-- block 01M86354V4W82PE6HF32Y6ZBY7 -->

## Noodle's own jumps

In a Noodle map an object with its own NJS or spawn offset has its own jump, the map's value filling the other, still at the info BPM (NoodleMovementDataProvider.cs `InitObject`). Objects spawn in spawn-time order however far ahead: Lagtrain's 150-beat offsets give 62 s half jumps, so its train car is in flight before the song starts. Such an object lives by its own path time `u` (0 as its jump starts, 0.5 at its time, 1 at its end). See [Objects in flight: one id space, poses only where a map asks, and pools sized at setup that never resize](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z).
