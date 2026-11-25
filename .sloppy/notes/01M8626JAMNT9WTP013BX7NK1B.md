---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAMNT9WTP013BX7NK1B
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1i
tags:
  - architecture
  - tests
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAAB3JDFZZ7N6EQ0Z5Z
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356QRWBYCASZRX4WCZGM3
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAAB3JDFZZ7N6EQ0Z5Z
    label: reads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356QRWBYCASZRX4WCZGM3
    label: reads
    direction: to
title: "tests/: headless checks, research vectors and cost gates that scripts/test.sh runs"
created: 2026-11-24T05:59:28.852Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  mark_radius: large
  preview: 01M86368J80D0XWSP7SZN091P8
---

<!-- block 01M8626JAMHA0YTFHY41AZT5S6 -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAN5GH1GHP0DKB950AC -->

## The folder

[tests](code:tests): one `*_test.gd` per area, each a headless script that exits non-zero on failure, with synthetic and recorded fixtures in `tests/fixtures/`. They hold the library to independent readings, the ports to the mods' vectors, the frame to no allocation, and the avatar to anatomical limits. Source: [docs/ARCHITECTURE.md § Tests](code:docs/ARCHITECTURE.md#L799-L934).

<!-- block 01M8902FD0EH54QKJ6AAHVFY70 -->

## What it talks to

- reads **addons/lucide** — The Lucide icon set, data only. `tests/ui_test.gd:169` reads `res://addons/lucide/LICENSE`; `tests/ui_test.gd:170` reads `res://addons/lucide/icons/LICENSE`
- reads **assets/music** — Three CC0 and two CC BY 3.0 tracks. `tests/beatsaver_test.gd:662` reads `res://assets/music/observing_the_star.ogg`; `tests/beatsaver_test.gd:952` reads `res://assets/music/observing_the_star.ogg`
- used by [scripts/test.sh](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VWZB620MMS5HF60V5V). `scripts/test.sh:29` `for test in tests/*.gd; do`
