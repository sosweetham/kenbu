---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b1
tags:
  - gameplay
  - invariant
  - timing
title: "Song time comes from the audio hardware clock, never from summed frame deltas"
created: 2026-11-24T06:16:10.844Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368W45B4VPMYKKJDJBF4Y
---

<!-- block 01M86354TWWEPVZCFGRXPZB0M7 -->

## The rule

`t = player.get_playback_position() + AudioServer.get_time_since_last_mix() - output_latency + user_offset`, clamped so it never decreases between frames ([game/clock.gd](code:game/clock.gd)). AI.md § "GDScript (required)" makes it a project rule: "Song time comes from the audio clock (see `docs/ARCHITECTURE.md`), never from summing frame deltas." The method is Godot's own documented one ("Sync the gameplay with audio and music", hardware-clock method).

<!-- block 01M86354TXWHP6NGT3PE189YQN -->

## Why the audio clock

It is the method Godot documents for keeping gameplay in sync with music, and the jump's depth law makes an object reach the hit plane exactly at its time: "the depth law above is what keeps cuts in time with the music" (docs/ARCHITECTURE.md § "Jump"; [An object's jump uses the info BPM for the whole map, and reaches the hit plane exactly at its time](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V3GQZKMEEK11EQCEWK)).

<!-- block 01M86354TXHRJK61TH75BMF84V -->

## Engine facts that shape it (Godot 4.7.2, measured on the maintainer's Mac)

- `AudioServer.get_output_latency()` is always 0 on macOS, so speaker, Bluetooth and OpenLoop video latency are uncompensated: the settings carry a calibration offset instead ([Settings: one config file, and the sign of the latency offset says which way notes move](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG)). How late the player's \*motion\* reaches the judging over a stream is a separate matter, swing grace ([Swing grace: over a streamed headset, a swing timed to what the player saw still cuts](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07)).
- `AudioStreamPlayer.seek()` does nothing while paused, so a seek is resumed with `play(t)`; `playing` reads false while paused; pausing the tree pauses the music unless the player keeps processing.
- Where the music cannot be the time source (a silent lead-in, after the stream ends, the Dummy driver `--headless` forces), a monotonic clock honouring `Engine.time_scale` stands in. Under Godot's movie writer it counts rendered frames (`Clock.frame_seconds` when set), so a recorded movie stays in step with its song however fast it renders.

Source: [docs/ARCHITECTURE.md § Song clock](code:docs/ARCHITECTURE.md#L246-L265).

<!-- block 01M8902FCWMGPRMH20DR8BN77P -->

## What it talks to

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:246` § Song clock (`game/clock.gd`)
- built by **game/game.gd**. `game/game.gd:185` `_clock = Clock.new(_player)`
