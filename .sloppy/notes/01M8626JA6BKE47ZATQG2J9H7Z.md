---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1
tags:
  - architecture
  - licensing
title: "Kenbu: an open VR rhythm game that plays the community's BeatSaver maps"
created: 2026-11-24T05:59:28.838Z
updated: 2026-11-24T06:16:04.001Z
appearance:
  mark_radius: large
  preview: 01M8629KTB317KC6FXG6HYPPPT
---

<!-- block 01M8626JA9HPSXKXN3EGD8EE9N -->

## Start here

Kenbu is an open-source VR rhythm game in Godot 4.7 (GDScript only, plus two Rust tools for custom models): blocks fly at the player to the music and are cut with two blades. It plays community maps in the Beat Saber custom-level format, from a songs folder or its own BeatSaver browser, including Chroma and Noodle Extensions maps, and draws custom sabers, notes, walls and avatars from BeatMods. It runs on a Meta Quest 3 through OpenLoop, a macOS OpenXR runtime developed alongside it, and on the desktop, where any map previews itself with autoplay.

- [README.md](code:README.md): what it is, status, setup, content policy.
- [docs/ARCHITECTURE.md](code:docs/ARCHITECTURE.md): the contract between the folders, with every measurement and source.
- [AI.md](code:AI.md): the rules every change follows. [CONTRIBUTING.md](code:CONTRIBUTING.md): how people and agents work here.
- [THIRD\_PARTY\_NOTICES.md](code:THIRD_PARTY_NOTICES.md): licences and provenance.

![Kenbu's icon: two crossed blades, ember and tide](media/01M8629KTB317KC6FXG6HYPPPT.png)

<!-- block 01M8633ZF3PSHK8MMCA3SHNFTJ -->

## The rules that hold everywhere

- Kenbu is its own game and copies nothing of Beat Saber: [Kenbu is its own game: it reads the map format for compatibility and copies nothing of Beat Saber](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356M6YXCHKG7X4C8XMJ3K).
- Song time comes from the audio clock: [Song time comes from the audio hardware clock, never from summed frame deltas](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN).
- Per-frame code never allocates: [Per-frame code never allocates, and the tests hold the heaviest maps' densest seconds to it, with their cost](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355WSB7K6DGQ3DMP3W0TF).
- No `class_name`; every script checkable headless: [No class\_name: scripts preload each other, so every script is checkable headless and can be worked on in parallel](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356A7BKZ6J3DTTRBATXHS).
- `scripts/test.sh` before anything is called done: [scripts/test.sh is the definition of done: every script parsed headless, every test run under a time limit](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VWZB620MMS5HF60V5V).
- Content stays out of the repository: [Content stays out of the repository: no maps, songs, models, replays or pictures of them; downloads stay with the player](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356PDDXRD4E49J43FRDRQ). Code comes only from sources that allow it: [Where code may come from: MIT may be adapted with a citation, copyleft and closed code only read for behaviour, nothing decompiled](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356N2HJPCX3A0H0DFJ3J7).
- The human author owns every commit; AI is never attributed: [The human author owns every commit, and AI is never attributed](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356BZMM7M213HBT1PRTE9).

<!-- block 01M8633ZF42B1HABCVBEHV8GA6 -->

## The branches

- Reading maps: [maps/: every map form read into one model, on a worker, as leniently as the library demands](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P)
- A play: [game/: one play, from the audio clock to the judged cut](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG)
- Chroma, Heck and Noodle Extensions: [Chroma, Heck and Noodle Extensions: played as the mods' own code does at Heck 3bbcaf67, on Kenbu's own world](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881)
- The headset and OpenLoop: [xr/: the rig, panels in the world, the player's measure, and the stream's latency](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG)
- The player's body: [avatar/: a body that holds the blades exactly and moves like a person to reach them](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK)
- Custom models from BeatMods: [content/: BeatMods models converted locally and drawn the way each mod draws them](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E)
- Menus and settings: [ui/: menus built in code for one canvas, shown on the desktop and on panels in the headset](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM)
- The desktop window's camera: [spectator/: the desktop window's own camera, modelled on Camera2](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ)
- Tests and their gates: [tests/: headless checks, research vectors and cost gates that scripts/test.sh runs](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAMNT9WTP013BX7NK1B)
- Capture and build tools: [tools/: captures and movies for looking at a change, and the two Rust model tools](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JANBFCYZC1S11XG0C0R)
- The architecture document and the code conventions: [docs/ARCHITECTURE.md is the contract between the folders, and the code conventions every change follows](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAF75ZJCXRQM7DQXR4M)
- Licences and provenance: [Licences and provenance: Kenbu's code is MIT except files that follow other people's code too closely](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356CF62H3RF19K2HBNDW6)
- Assets and credits: [assets/: Kenbu's own icon, and credited third-party music, avatar and typeface](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JACREJ33JG9R95F0179)
- Run scripts and platforms: [scripts/: how Kenbu is run on the desktop and in VR, tested and built](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAJW2NHM2C96ZJNDZM2)

<!-- block 01M8633ZF4G4XWQ1VCRT15X7B8 -->

## Why Kenbu exists

README § "Why Kenbu exists": the community's library of maps, mods and models plays on the platforms one game supports; Kenbu is "an open client for it, meant to run wherever Godot and OpenXR run". It began as a way to play BeatSaver maps from a Mac on a Quest 3. Mod features are built in rather than patched on, in readable GDScript with tests and cited sources, and creators keep their work: Kenbu never redistributes maps or models.
