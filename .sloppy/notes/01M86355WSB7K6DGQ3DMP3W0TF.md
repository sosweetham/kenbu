---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355WSB7K6DGQ3DMP3W0TF
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAMNT9WTP013BX7NK1B
address: 1i3
tags:
  - conventions
  - invariant
  - performance
  - test-gate
  - tests
title: "Per-frame code never allocates, and the tests hold the heaviest maps' densest seconds to it, with their cost"
created: 2026-11-24T06:16:11.929Z
updated: 2026-11-24T06:16:48.954Z
appearance:
  preview: 01M8636A1SS9Z58S7V4CZK7Y01
---

<!-- block 01M86355WT9HQA4Y74QNN1Y2YM -->

## The rule

AI.md § "GDScript (required)": "Per-frame code (`_process`, `_physics_process`) never allocates in hot paths: objects are pooled, arrays are reused." It shapes the spawner's pools ([Objects in flight: one id space, poses only where a map asks, and pools sized at setup that never resize](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z)), the arcs' strip ([Arcs follow ArcViewer's reconstruction, are guides only and never scored](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WBXF37MYATNGX2NNK4)), the sound voices ([Judgement sounds are synthesised in the game, so nothing is sampled and there is no licence to record](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B)), compiled point definitions ([Heck's easings and point definitions compile once at load, and sampling them allocates nothing](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C)) and Heck tracks ([Heck tracks are pure functions of song time in packed arrays, so seeking replays and advancing allocates nothing](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8)).

<!-- block 01M86355WTW5SYXHXSFHCR7AJD -->

## The cost gates

- [tests/noodle\_spawn\_test.gd](code:tests/noodle_spawn_test.gd): Lagtrain's densest second (281 objects in flight) without allocating, with its cost.
- `tests/chroma_lights_test.gd`: 600 frames of 33321's densest second without allocating, with their cost.
- `tests/chroma_env_test.gd`: 600 advances of 3833c without allocating.
- `tests/noodle_heck_test.gd`: 600 frames of 300 animated objects.
- `tests/noodle_cut_test.gd`: every rotated and Noodle library map autoplayed at 90 Hz, and on a second play nothing allocated.
- `tests/arcs_test.gd`: a pool that never grows and the arcs' cost per frame at the densest map.

<!-- block 01M86355WTQN6QKFVKKTZGZQ7C -->

## Candidates

The repository states the rule without a reason beyond "objects are pooled, arrays are reused". The measurements it records are per 90 Hz frame ([Objects in flight: one id space, poses only where a map asks, and pools sized at setup that never resize](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z), [Arcs follow ArcViewer's reconstruction, are guides only and never scored](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WBXF37MYATNGX2NNK4)), which suggests the frame budget is what is being protected; that reading is not written down anywhere.