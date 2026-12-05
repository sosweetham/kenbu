---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M92J2F9HVEJV69G87WKV86AX
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f7
tags:
  - content
  - lighting
title: "BeatMods platforms are shown as CustomPlatforms shows them, on Kenbu's light groups, in place of Kenbu's stand"
created: 2026-12-05T07:35:35.000Z
updated: 2026-12-05T07:35:35.000Z
---

<!-- block 01M92J2F9VWZ6435TN1HYAA4CS -->

## What it decides

- [content/platforms/platform.gd](code:content/platforms/platform.gd) builds a `.plat` as CustomPlatforms (affederaffe/CustomPlatforms, GPL-3.0, read for behaviour only) shows it: the prefab at Kenbu's origin turned to face the player's way, its y = 0 the player's feet ([The player stands on a raised stand 3 m above the ground](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M92J2F9E70YS24G3C0PERK68)).
- Its lights follow Kenbu's light groups: a TubeLight with ID n shows the colour [game/world.gd](code:game/world.gd) shows for event type n - 1, so the menus' idle look, a map's lights, Chroma colours and Kenbu's automatic show all drive it, and the platform needs no light system of its own.
- The hide flags hide the parts of Kenbu's world that play the same role (`World.PLATFORM_HIDES`); `hideSmallRings` has no Kenbu part.
- Rings, spectrograms, rotation effects, song event handlers and the EventManager run as the mod runs them; their persistent calls go through the avatars' [content/avatars/events.gd](code:content/avatars/events.gd), shared rather than written twice. Random draws are a hash of the event's place, so a song looks the same each time.
- Not played: animations, particle systems, Unity lights, cameras, audio, mirrors, PairRotationEventEffect, text, terrain; map-requested platforms and Cinema's request for the default platform.
- The choice is `platform_model` in [ui/settings.gd](code:ui/settings.gd), followed by [main.gd](code:main.gd#_follow_platform_choice) between songs only, loaded on a worker.

<!-- block 01M92J2F9XWVFMRBAS71JWA7Z1 -->

## Held by

`tests/platforms_test.gd`, on Timbaland V2, SynthWave, Helix, Backstreet Graffiti and LiveStar Alpha from the local mirror; `tools/platforms_shot.gd` renders a platform at chosen song times. docs/ARCHITECTURE.md § Platforms holds the full list.
