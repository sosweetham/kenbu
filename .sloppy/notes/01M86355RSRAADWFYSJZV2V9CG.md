---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
address: 1g2
tags:
  - timing
  - ui
title: "Settings: one config file, and the sign of the latency offset says which way notes move"
created: 2026-11-24T06:16:11.801Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369TWTBASMQ4K3HPXJ2B6
---

<!-- block 01M86355RTVG8YW5A1V57MX78Z -->

## What it decides

[ui/settings.gd](code:ui/settings.gd) keeps `user://settings.cfg`: `songs_dir`, `latency_offset_ms`, `player_height`, `blade_angle`, `no_fail`, `autoplay_desktop`, `reduce_flashing`, `music_volume` (default 0.6), `hit_volume` (default 0.8), `swing_grace_ms`, the last song and difficulty, `song_sort`, the comfort settings (`ride`, `ride_fade`, `turn_lanes`), `[models]`, `[spectator]` and `[avatar_height]`. `game_options(xr)` builds the game's options. `SONGS_DIR` in the environment overrides the songs folder for one run.

`latency_offset_ms` is added to song time: **a positive value makes notes arrive earlier** (for the stream's video delay in the headset), a negative one later (for wireless audio). It exists because Godot's output latency is always 0 on macOS ([Song time comes from the audio hardware clock, never from summed frame deltas](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN)). `swing_grace_ms` is `SWING_GRACE_AUTO` (-1) or 0 to 150, passed as seconds, negative for Automatic, which `main.gd` resolves ([Swing grace: over a streamed headset, a swing timed to what the player saw still cuts](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07)).

<!-- block 01M86355RTVWXFBHSDRYEM6X0K -->

## Hand edits

`avatar_heights`: a value that is no number reads as Automatic, one out of range is clamped, a key that is no MD5 is dropped ([docs/ARCHITECTURE.md § Menu music, credits and settings](code:docs/ARCHITECTURE.md#L1222-L1225)). Settings, scores, downloads and converted models live in Godot's user data folder for Kenbu; maps stay in the songs folder (README § "Where Kenbu keeps its data").

<!-- block 01M8902FCZMA5N46FT08TD9ZN6 -->

## What it talks to

- read and written by **main.gd**. `main.gd:160` `Settings.new(settings_path)`; `main.gd:513` `settings.save()`
- read and written by **spectator**. `spectator/spectator.gd:125` `_settings.save()`
- written by **ui/menu.gd**. `ui/menu.gd:1489` `_settings.avatar_preview = mode`; `ui/menu.gd:1490` `_settings.save()`; `ui/menu.gd:1614` `_settings.save()`
