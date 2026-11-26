---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f2
tags:
  - content
  - gameplay
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
    label: reads
    direction: to
title: "Custom sabers are drawn as CustomSabersLite 1.0.3 shows them, and never change how a cut is judged"
created: 2026-11-24T06:16:11.334Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369PFZTJM2NHB3MCGRWJH
---

<!-- block 01M86355A6TK3X1RSFS67BR2D5 -->

## What it decides

A `.saber` or `.whacker` is drawn the way CustomSabersLite 1.0.3 shows it; `saber_model` is empty unless one is picked, and Kenbu's blades stay the default. [content/sabers/asset.gd](code:content/sabers/asset.gd) reads what the mod reads from the prefab (the descriptor, LeftSaber and RightSaber, each CustomTrail, each EventManager with its filters, the colourable material slots, the DynamicBone components). [content/sabers/instance.gd](code:content/sabers/instance.gd) attaches a part to its blade on the BLADES layer; colours, SetActive and Renderer.enabled follow Unity's rules; events run through `unity_events.gd` (AssetBundleLoadingTools, MIT). [content/sabers/trail.gd](code:content/sabers/trail.gd) is the mod's trail: 120 Hz samples, 45 cross-sections on a Catmull-Rom curve, one mesh updated in place. [content/sabers/feed.gd](code:content/sabers/feed.gd) turns `game.gd`'s `judged` signal into the mod's events.

<!-- block 01M86355A6SDQ42CBCDP65E3X3 -->

## Why judging is untouched

`game/blade.gd` hides the rod while a custom saber is attached, but cutting is still judged from the rod's base and tip ([Blades are 1 m rods held 20° below the grip pose, and the angle is a setting because Touch Plus is unmeasured](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80)): a model is a look, not a different blade. `tests/sabers_test.gd` plays with a custom saber and requires it to be judged exactly as with Kenbu's blades.

<!-- block 01M86355A7YE9RAQBT28DJW95H -->

## Not yet

Animator clips, ParticleSystems and AudioSources (their event calls are logged hooks).

<!-- block 01M8902FCVA1X31XKYB94K57J4 -->

## What it talks to

- reads **the converted content folder, user://content** — A converted model: model.gltf, textures, sidecar.json, shaders.json. `content/sabers/library.gd:93` `var sidecar: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("sidecar.json")))`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:1345` § Sabers (`content/sabers/`)
- built by **game/blade.gd**. `game/blade.gd:260` `SaberInstance.new(asset)`
