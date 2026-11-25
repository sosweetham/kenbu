---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAAB3JDFZZ7N6EQ0Z5Z
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JACREJ33JG9R95F0179
address: 1m1
tags:
  - assets
  - licensing
  - ui
title: "addons/lucide: the Lucide icon set, data only, under ISC and MIT"
created: 2026-11-24T05:59:28.842Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368MDE6AW4G6HAEA5G7N7
---

<!-- block 01M8626JABTAMP2V9GJCHKN0YS -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JACSS65RRNMBH7QGVPV -->

## The folder

[addons](code:addons) holds `lucide/`: Lucide 1.73.0 icons (ISC; icons derived from Feather, MIT) in the layout of Lucide Icons for Godot 1.1.0 (MIT), with both licence files. It is "data only, no plugin code": `ui/icons.gd` reads the SVGs at runtime ([UI icons are Lucide SVGs rasterised at runtime, so no editor import is needed and headless runs work](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355TJQTX6014BMYG5KHR6)). The addon declares global classes, so `scripts/test.sh` does not parse-check `addons/`. These notes' marks wear Lucide icons from here too.

<!-- block 01M8902FD0VK12X6PKA0SN005F -->

## What it talks to

- read by **tests**. `tests/ui_test.gd:169` reads `res://addons/lucide/LICENSE`; `tests/ui_test.gd:170` reads `res://addons/lucide/icons/LICENSE`
- read by **ui/style.gd**. `ui/icons.gd:9` reads `res://addons/lucide/icons/`
