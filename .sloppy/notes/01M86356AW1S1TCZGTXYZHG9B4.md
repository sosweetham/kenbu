---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356AW1S1TCZGTXYZHG9B4
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAF75ZJCXRQM7DQXR4M
address: 1k2
tags:
  - conventions
title: "Comments say only what the code cannot: a format quirk with its source, an engine bug, an invariant"
created: 2026-11-24T06:16:12.380Z
updated: 2026-11-24T06:16:49.071Z
appearance:
  preview: 01M8636A5EVMN5Q4MBQ0GC2NHS
---

<!-- block 01M86356AWP2BZG5WZ1J82WQEH -->

## The rule

AI.md § "Comments & Self-Documenting Code (required)" ([CONVENTIONS.md](code:CONVENTIONS.md) and the other rule files are links to it): "The code says what it does; a comment says only what the code cannot." Never restate the next line; "A comment describes the code, never its history. The diff owns the history." A comment is right for "a format quirk and the spec page it comes from, an engine bug and its workaround, an invariant the caller must uphold. Keep them short and cite the source."

<!-- block 01M86356AWR6A687947040H2MA -->

## What that means for these notes

Kenbu's code headers already cite their sources (Heck classes, ArcViewer files, OpenXR spec pages), and docs/ARCHITECTURE.md carries the measurements. These notes point at both rather than repeat them; history stays in commits.
