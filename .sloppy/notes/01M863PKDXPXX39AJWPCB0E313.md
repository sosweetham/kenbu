---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKDXPXX39AJWPCB0E313
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
address: 1g9
tags:
  - invariant
  - performance
  - ui
title: "Menu work runs on WorkerThreadPool and never touches the scene tree; results come back on the main thread"
created: 2026-11-24T06:25:42.845Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863PWZJX80RS7VZEJ01H8TF
---

<!-- block 01M863PKDXQTTTFP0QC581037W -->

## The rule

[ui/jobs.gd](code:ui/jobs.gd) runs a job's work on `WorkerThreadPool` and hands its result to a callback on the main thread from `poll()`. The work must not touch the scene tree or create GPU resources such as textures; the callback does that. The file cites the Godot manual, "Thread-safe APIs", for the rule. Cover decoding is the same split: [Downloaded maps are untrusted: paths stay inside the song folder and files are sniffed, not trusted by extension](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354RTZCWWFBAX3RH6JKNR) records image decoding on a worker and `ImageTexture.create_from_image` on the main thread.

<!-- block 01M863PKDYV8HZE1AJR9KWF4X2 -->

## Foreground and background

Foreground jobs start at once at high priority; background ones wait for a free slot, oldest first, at most `MAX_BACKGROUND` (3) at once, "so a burst of cover decodes leaves workers free for the selection's own jobs" ([MAX\_BACKGROUND](code:ui/jobs.gd#MAX_BACKGROUND)). `ui/menu.gd` and `ui/art_loader.gd` use it.

<!-- block 01M8902FD0CZ9E6SCG4XFN1FBH -->

## What it talks to

- used by **ui/menu.gd**. `ui/menu.gd:33` preloads `res://ui/jobs.gd`; `ui/art_loader.gd:7` preloads `res://ui/jobs.gd`
