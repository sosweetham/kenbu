---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M92HK2YCN57TVH73K1GD7A0E
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1p
title: "Map videos: the Cinema mod's config, downloaded with yt-dlp into Kenbu's cache, decoded by an ffmpeg process and drawn off the song clock"
tags:
  - architecture
  - cinema
  - maps
  - game
  - ui
created: 2026-12-05T07:27:11.000Z
updated: 2026-12-05T07:27:11.000Z
appearance:
  ring_weight: hairline
  ring_style: open
---

<!-- block 01M92HK2YC8SMAA0J5DEHYT1DH -->

## What it decides

A map with a `cinema-video.json` (the Cinema mod's config; 4 maps in the library, all of them as a suggestion) plays its music video on a curved screen in Kenbu's world, in time with the song. The design, the keys played and not played, and the measurements are in [docs/ARCHITECTURE.md § Map videos](code:docs/ARCHITECTURE.md#map-videos); the code is [maps/cinema.gd](code:maps/cinema.gd) (the config, where the video is, video time and fades), [maps/video_fetch.gd](code:maps/video_fetch.gd) (downloads), [game/cinema/decoder.gd](code:game/cinema/decoder.gd) and [game/cinema/screen.gd](code:game/cinema/screen.gd) (playing), and [ui/video_card.gd](code:ui/video_card.gd) (the song page). Cinema is no longer listed by `Difficulty.unsupported_requirements()`.

- The config is read as the mod's code reads it (VideoConfig.cs, Placement.cs, CurvedSurface.cs, PlaybackController.cs at github.com/Kevga/BeatSaberCinema). The mod is GPL-3.0, so it is read for behaviour only and nothing of it is adapted ([Where code may come from: MIT may be adapted with a citation, copyleft and closed code only read for behaviour, nothing decompiled](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356N2HJPCX3A0H0DFJ3J7)).
- Video time is song time × `playbackSpeed` + `offset`, computed from the song clock every frame, so pauses, seeks, a practice start and any song speed need no sync of their own ([Song time comes from the audio hardware clock, never from summed frame deltas](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN)).
- The config's changes to the game's own environment are reported and not played: Kenbu's world is its own ([Kenbu is its own game: it reads the map format for compatibility and copies nothing of Beat Saber](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356M6YXCHKG7X4C8XMJ3K)).
- Downloads go to `user://cinema/`, never into a songs folder; a video the mod downloaded beside the map is played first. Like models, the video stays with the player and is never redistributed ([Content stays out of the repository: no maps, songs, models, replays or pictures of them; downloads stay with the player](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356PDDXRD4E49J43FRDRQ)).

<!-- block 01M92HK2YCM8SKVDPDN9VS1TFC -->

## Why an ffmpeg process rather than Godot's video player

The brief for this work asked for yt-dlp downloads that never block the main thread, with progress and cancel, and for playback "transcoded with ffmpeg to a format Godot plays well, or a better approach if one exists", chosen "for quality and performance on the desktop and in VR through OpenLoop", synced precisely to the song clock. Godot 4.7 plays only Ogg Theora, decodes it on the main thread and seeks it slowly; a transcode would also keep a second copy of each video on disk. An ffmpeg process reading the downloaded H.264 decodes in hardware on a Mac (VideoToolbox) off the main thread, seeks to the frame, and hands raw YUV frames to a reading thread, so the main thread only picks the frame due by the song clock and uploads it: about 0.25 ms per 1080p frame, once per video frame, measured on the M3 Max with `tools/cinema_shot.gd` and a probe (docs/ARCHITECTURE.md § Map videos).

<!-- block 01M92HK2YC3F5C6510DC4M2WXX -->

## Held by

`tests/cinema_test.gd`: every config key with its default, range and conversion, the library's four maps, the sync and fade arithmetic, the screen's curve, where the video is found, the downloader against stand-in yt-dlp programs, and the decoder on a generated video whose frames carry their number (the frame due, pauses, seeks either way, the end). `tools/cinema_shot.gd` renders the screen with the frame due.

<!-- block 01M92HK2YC3F1A3GJMM7N2AQR2 -->

## Open

- Not yet tried in the headset through OpenLoop: the screen is a transparent mesh tens of metres away, and the decoder's cost was measured on the desktop only.
- How the mod's colour correction maps each value (its shader is in an asset bundle and was not read) is Kenbu's own reading of the README's names: contrast about mid-grey, gamma as a power of 1/gamma, exposure in linear light.
- Not done: the per-environment screen placements, the in-game offset editor and video search, playlists' `customData.cinema`, a video in the menu's song preview.
