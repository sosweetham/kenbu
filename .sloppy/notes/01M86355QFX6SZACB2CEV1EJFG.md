---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f5
tags:
  - avatar
  - content
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355ATDM27FWT330WZDMK0
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
    label: reads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
title: "Wearing a BeatMods avatar: its humanoid map, its eyes, its first-person layers and its events"
created: 2026-11-24T06:16:11.759Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369SAKNN65G2QFBFWHX4A
---

<!-- block 01M86355QGBVW1D5SX8RKHCRYM -->

## What it decides

[content/avatars/wear.gd](code:content/avatars/wear.gd) puts a converted `.avatar` on the player's body: its humanoid bones from the sidecar's humanoid map, its eyes (`eyes_of`: the "Head" object, else the eye bones, but not a head joint; [The avatar is sized only at set moments, to the player's standing eye height and arm span, within human proportions](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557VC430MB39PXMCQ9RV)), and the parts Unity kept for the wearer's own eyes on first-person-only. [content/avatars/events.gd](code:content/avatars/events.gd) runs the avatar's EventManager (set\_enabled, SetActive), which Dynamic Bones follow ([Dynamic Bone is ported faithfully from version 1.3 rather than mapped onto Godot's spring bones](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355ATDM27FWT330WZDMK0)). README § "Status": "Avatars can be used as your body, with known issues" ([Avatar known issues, deferred: real play misses hard gates, wrists past range, and no check on a real player yet](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559E2MTH00G9D5EF7KPC)); platforms download only.

<!-- block 01M8902FCSD1MS29TXE6YVMC6J -->

## What it talks to

- reads **the converted content folder, user://content** — A converted model: model.gltf, textures, sidecar.json, shaders.json. `content/avatars/avatars.gd:30` `return not md5.is_empty() and FileAccess.file_exists(dir_of(md5).path_join("sidecar.json"))`
- uses **avatar/avatar.gd** — The player's humanoid body: model, bones by role, per-avatar settings, the showroom beside the menu. `content/avatars/ik.gd:23` preloads `res://avatar/settings.gd`; `content/avatars/wear.gd:24` preloads `res://avatar/humanoid.gd`
- uses **avatar/solver.gd** — Kenbu's 3-point body solver: a whole rigid-boned body from the head and two hands. `content/avatars/dynamic_bones.gd:28` preloads `res://avatar/solver.gd`
- uses [content/dynamic\_bone.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355ATDM27FWT330WZDMK0) — One DynamicBone component, run as Dynamic Bone 1.3 computes it. `content/avatars/dynamic_bones.gd:26` preloads `res://content/dynamic_bone.gd`
- uses **content/loader.gd** — Runs kenbu-import/kenbu-shader on BeatMods bundles and loads the converted model in Unity's space. `content/avatars/avatars.gd:15` preloads `res://content/loader.gd`; `content/avatars/dynamic_bones.gd:25` preloads `res://content/model.gd`
- uses **content/sabers** — Custom sabers as CustomSabersLite 1.0.3 shows them: asset, events, trail, shader ports. `content/avatars/dynamic_bones.gd:27` preloads `res://content/sabers/dynamic_bone.gd`
- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `content/avatars/wear.gd:23` preloads `res://game/layers.gd`
- used by **avatar/avatar.gd**. `avatar/avatar.gd:23` preloads `res://content/avatars/wear.gd`; `avatar/showroom.gd:15` preloads `res://content/avatars/avatars.gd`
- used by **content/beatmods.gd**. `content/beatmods.gd:36` preloads `res://content/avatars/avatars.gd`
- used by **main.gd**. `main.gd:34` preloads `res://content/avatars/avatars.gd`
- used by **ui/menu.gd**. `ui/settings_screen.gd:23` preloads `res://content/avatars/avatars.gd`
