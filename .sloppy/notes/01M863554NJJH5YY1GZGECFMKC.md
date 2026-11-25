---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554NJJH5YY1GZGECFMKC
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XAH4DSG66QXRAR0H5N
address: 1b12a
tags:
  - audio
  - lighting
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
    label: constrains
    direction: to
title: "The world listens to the Music bus, and judgement sounds play on their own bus so the world never hears the hits"
created: 2026-11-24T06:16:11.157Z
updated: 2026-11-25T09:20:08.022Z
appearance:
  preview: 01M863695HSCZW172FHH0996Z6
---

<!-- block 01M863554N1WP15QBX0PHE024E -->

## What it decides

[game/env/spectrum.gd](code:game/env/spectrum.gd) creates the `Music` bus with an `AudioEffectSpectrumAnalyzer` when missing. The song, the menu music and both previews play on it, so the look follows whatever plays: bass swells the moon's corona and its path on the floor, mids open the fans, treble drives the stars and motes. The judgement sounds play on `SFX` instead ([Judgement sounds are synthesised in the game, so nothing is sampled and there is no licence to record](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B)), so a cut never flares the world.
