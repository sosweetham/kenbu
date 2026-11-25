---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f1
tags:
  - content
  - decision
  - licensing
  - pipeline
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
    label: reads and writes
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356492FJ2DHVBRV8G3X4Y
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355P36936EWGPB1E23VQ4
    label: uses
    direction: both
title: "Kenbu reads BeatMods' Unity bundles itself and converts them on the player's machine; it never redistributes them"
created: 2026-11-24T06:16:11.320Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369KCAAF65303VJRZ7YTJ
---

<!-- block 01M863559SSHSY0YXSBXK2QZKT -->

## What it decides

Models come from BeatMods (which absorbed ModelSaber): `.saber`, `.whacker`, `.bloq`, `.pixie`, `.plat`, `.avatar`, all Unity AssetBundles (UnityFS, LZMA/LZ4, type trees present, D3D11-only shaders). Kenbu reads them itself and rebuilds what each Beat Saber mod does with them. The pipeline: a download is checked against the catalogue's MD5, `kenbu-import` turns the bundle into glTF, textures and a JSON sidecar ([kenbu-import: what the Rust importer guarantees in the glTF and the sidecar](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV)), `kenbu-shader` translates its compiled shaders ([kenbu-shader translates the models' Direct3D 11 bytecode into Godot shaders, and marks what Godot cannot express](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356492FJ2DHVBRV8G3X4Y)), and [content/loader.gd](code:content/loader.gd) loads the result on a worker and builds Kenbu materials ([Materials are built in a fixed order: hand port, SDK family, translated program, and last a marked guess](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355P36936EWGPB1E23VQ4)).

<!-- block 01M863559SJCFNGRPKX183KKVH -->

## Why on the player's machine

README § "Content policy": "A model is converted on your machine, from your own copy, into files Godot can draw. Those files stay in your user data folder." and "Kenbu ships no one else's content." CONTRIBUTING.md: "Compiled shaders in a player's own models are translated on the player's machine by `tools/kenbu-shader`; the repository holds no translations of them." Kenbu's own blades, notes and walls stay the default ([docs/ARCHITECTURE.md § Custom content, spectator and avatar](code:docs/ARCHITECTURE.md#L1262-L1270)).

<!-- block 01M863559SACTJA2HZ3X66ZPXE -->

## Install layout

Installed content lives in `user://content/<type>/<md5>/`, keyed by the file's MD5 and stamped with the importer's version; a folder made by another version is converted again, installs run one at a time. A change to the translator's output must bump `tools/kenbu-shader/Cargo.toml`, because `Translated.is_current(dir)` compares the version ([kenbu-shader translates the models' Direct3D 11 bytecode into Godot shaders, and marks what Godot cannot express](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356492FJ2DHVBRV8G3X4Y)).

<!-- block 01M8902FCT7N4TR7JDFFS79E9M -->

## What it talks to

- reads and writes [the converted content folder, user://content](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV) — A converted model: model.gltf, textures, sidecar.json, shaders.json. `content/loader.gd:31` `static var content_dir: String = user://content`; `content/loader.gd:116` `push_error("not a kenbu-import folder (format %d): %s" % [SIDECAR_FORMAT, dir])`
- uses [content/materials.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355P36936EWGPB1E23VQ4) — Kenbu materials rebuilt from the sidecar: hand ports, SDK families, translated programs, marked guesses. `content/loader.gd:13` preloads `res://content/materials.gd`; `content/loader.gd:15` preloads `res://content/translated/translated.gd`
- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `content/model.gd:15` preloads `res://game/layers.gd`
- uses [tools/kenbu-import](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV) — Converts BeatMods Unity bundles to glTF plus a sidecar.json. `content/loader.gd:17` `const IMPORTER: String = res://tools/bin/kenbu-import`; `content/loader.gd:367` `var started := OS.execute_with_pipe(tool, args, false)`
- uses [tools/kenbu-shader](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356492FJ2DHVBRV8G3X4Y) — Translates the models' Direct3D 11 bytecode into Godot shaders with a shaders.json index. `content/loader.gd:338` `return {"ok": false, "error": "kenbu-shader is not built (tools/kenbu-shader/build.sh)"}`
- used by **avatar/avatar.gd**. `avatar/avatar.gd:21` preloads `res://content/loader.gd`; `avatar/avatar.gd:22` preloads `res://content/model.gd`
- used by **content/avatars**. `content/avatars/avatars.gd:15` preloads `res://content/loader.gd`; `content/avatars/dynamic_bones.gd:25` preloads `res://content/model.gd`
- used by **content/beatmods.gd**. `content/beatmods.gd:35` preloads `res://content/loader.gd`
- used by **content/dynamic\_bone.gd**. `content/dynamic_bone.gd:30` preloads `res://content/space.gd`
- used by [content/materials.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355P36936EWGPB1E23VQ4). `content/materials.gd:19` preloads `res://content/space.gd`
- used by **content/notes**. `content/notes/note_set.gd:31` preloads `res://content/loader.gd`; `content/notes/note_set.gd:33` preloads `res://content/model.gd`
- used by **content/sabers**. `content/sabers/asset.gd:20` preloads `res://content/model.gd`; `content/sabers/asset.gd:23` preloads `res://content/space.gd`
- used by **game/blade.gd**. `game/blade.gd:18` preloads `res://content/space.gd`
- used by **game/spawner.gd**. `game/wall_view.gd:9` preloads `res://content/space.gd`
- used by **ui/settings.gd**. `ui/settings.gd:18` preloads `res://content/loader.gd`
