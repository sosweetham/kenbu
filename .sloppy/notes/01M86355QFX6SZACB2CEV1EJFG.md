---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f5
tags:
  - avatar
  - content
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
    label: reads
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
- called by **avatar/avatar.gd**. `avatar/avatar.gd:210` `Wear.put_on(self, loaded, dir)`
- called by **content/beatmods.gd** — it makes an installed avatar the one the player wears. `content/beatmods.gd:500` `kind == Avatars.KIND`; `content/beatmods.gd:501` `Avatars.use(_settings, md5)`
