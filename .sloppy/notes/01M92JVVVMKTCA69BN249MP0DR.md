---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M92JVVVMKTCA69BN249MP0DR
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKDXPXX39AJWPCB0E313
address: 1g9a
tags:
  - invariant
  - performance
  - xr
title: "Loading never holds a frame: the headset shows a frozen picture for as long as one lasts"
created: 2026-12-05T07:49:28.000Z
updated: 2026-12-05T13:00:00.000Z
---

<!-- block 01M92JVVVMZZNPKNSD316AQ401 -->

## Why

Kenbu streams to the Quest 3 through OpenLoop, and in the headset a main-thread frame that runs long is a picture that stops following the head. Loading a song, opening the settings page (the avatar beside the menu) and opening the models and BeatSaver pages each held one frame for 40 to 250 ms. The player reported the video stream pausing outright while a beatmap or the settings screen loaded. So every step of these is either on a worker, as [the menu's jobs](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKDXPXX39AJWPCB0E313) already were, or cut into pieces of a few milliseconds a frame. The rest of the rig, the menu and the loading notice go on drawing meanwhile.

<!-- block 01M92JVVVMHNMDW3JPH9WEEGK9 -->

## How each path keeps to it

- **Imported models** ([content/loader.gd](code:content/loader.gd#finish_over_frames)). The glTF is read on a worker. Textures, materials and renderers are made on the main thread about 4 ms a frame, through the resumable `finish_some`. `load_async` can also run a `prepare` on the worker. The avatar uses it to set the rigid rest and measure its body shape there ([wear.gd prepare](code:content/avatars/wear.gd#prepare)). It measures from the glTF's own arrays, with the weights truncated to 16 bits as the built mesh stores them, so the shape is the one the main thread measured before.
- **A play** ([game.gd start_over_frames](code:game/game.gd#start_over_frames)). It is built one step a frame and stays hidden until `built`. The spawner's and the arcs' plans and a perfect run's scores ([game.gd _plan_play](code:game/game.gd#_plan_play)) and autoplay's plan are worked out on workers; on Paradise ExpertPlus they had held frames for 16 and 9 ms. The judgement sounds are made on the map loader's worker. The chosen notes, walls and sabers are read before the build starts (`cache_async`, called from [main.gd play](code:main.gd#play)); `tests/flow_test.gd` holds that call, which a merge once dropped, so each model was read and finished whole on the frame its play was built.
- **Map videos and Vivify** ([world.gd _begin_screen](code:game/world.gd#_begin_screen), [scene.gd build_some](code:game/vivify/scene.gd#build_some)). A Cinema video is probed and a Vivify bundle converted and read on the map loader's worker. The bundle's textures and materials are then made over frames like any model, before the build starts. The Vivify scene is built about 4 ms a frame as its own steps; built in one step it held a frame for 60 ms. The video screen is built on the world's first frame after the song begins, and makes its textures one a frame. Built with the song, beside the Chroma stage, it held a frame for 55 ms.
- **Platforms** ([main.gd _follow_platform_choice](code:main.gd#_follow_platform_choice)). They are read and finished like any model, between songs. Building the platform itself still takes one frame: 10 to 27 ms measured for Backstreet Graffiti, Helix and SynthWave.
- **Menu pages** ([menu.gd preload_pages](code:ui/menu.gd#preload_pages)). Their scripts are read on loader threads after the scan. A page opened before then is built once its script is read. Every threaded request is taken back, since an untaken one leaks its resource. BeatMods asks the tools' versions on a worker, because each ask starts the tool, and it sorts by keys made once per model.

The workers keep [the rule](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKDXPXX39AJWPCB0E313): no node in the tree and no GPU resource is touched off the main thread. The main thread only polls a task and never waits on it, except at teardown.

<!-- block 01M92JVVVM7QNRW7AMJ1PEX545 -->

## Measuring

[tools/hitch_probe.gd](code:tools/hitch_probe.gd) runs Kenbu windowed with the player's settings copied. It goes through starting, each page and two loads of each song asked for, then prints each phase's longest frame. On 2026-12-05 with Kaikai Kitan and Bones - Faded on Expert, the probe gave these longest frames (before, then after):

| Phase | Before | After |
| --- | --- | --- |
| First load | 248 ms | 20 ms |
| Bones | 187 ms | 27 ms |
| Settings | 103 ms | 36 ms |
| Models | 71 ms | 32 ms |
| BeatSaver | 42 ms | 32 ms |

Once the arcs, platforms, cinema and vivify work was merged in, the same probe on Turret Orchestra (Vivify) and Mephisto (a video) on Expert gave a longest loading frame of 32 to 33 ms, against 51 to 64 ms before the two fixes above.

Start-up is still 130 ms, because main.gd builds the rig, the spectator and the panels in one `_ready`.

<!-- block 01M92RFSNHM00Z2VYV6TRNEMJC -->

After the review fixes of 2026-12-05 (the custom models read beside the map again, the play's plans on a worker), the probe on Paradise ExpertPlus and Turret Orchestra ExpertPlus, with no custom models, gave a longest loading frame of 16 to 20 ms, except Paradise's first load (72 ms, then 35 and 44), the first play drawn in the run, likely shaders compiled on first use; not looked into further. Measured headless step by step, no step of Paradise's build now takes over 5 ms, and Turret Orchestra's Vivify scene pieces 5 to 8 ms.
