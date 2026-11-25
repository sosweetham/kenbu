---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355NM4DFYMEGVXA1KZE2M
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
address: 1f1b
tags:
  - content
  - invariant
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
    label: constrains
    direction: to
title: "A converted model's renderer draws exactly when Unity would draw it; code never toggles Node3D.visible"
created: 2026-11-24T06:16:11.700Z
updated: 2026-11-25T09:20:08.233Z
appearance:
  preview: 01M86369MCP8HSN68KGBGK98NK
---

<!-- block 01M86355NNJN819QP5MEK056P5 -->

## The rule

[content/model.gd](code:content/model.gd): `set_active(i, bool)` is GameObject.SetActive, `set_renderer_enabled`, `active_in_hierarchy(i)`, `draws(i)`; `set_behaviour_enabled` keeps a Dynamic Bone's or collider's Behaviour.enabled as the events set it. A renderer that does not draw has its mesh taken off and no Node3D is hidden. "Code that toggles content uses these, never `Node3D.visible`."

<!-- block 01M86355NNRKZ6MQSBG3WQNJWC -->

## Why

"because Godot hangs a Skeleton3D (with other GameObjects' skinned meshes) under its root bone's parent" (docs/ARCHITECTURE.md § "Content"): hiding a node would hide meshes that belong to other GameObjects. `apply_layers(base)` maps Unity layers 3 and 6 to third-person-only and first-person-only ([Visual layers are one bit each, and the headset's camera never draws the player's own avatar](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ)).
