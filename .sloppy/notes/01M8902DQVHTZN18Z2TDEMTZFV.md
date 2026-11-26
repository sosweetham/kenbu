---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a13
tags:
  - format
  - maps
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5
    label: calls
    direction: to
title: "maps/library.gd: the songs folder, one level per sub-folder with an info file"
created: 2026-11-25T09:19:59.227Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M8902DSD147GVBT6YC4B0MPC
---

<!-- block 01M8902DQVE62X5KCN0HSRVFGW -->

## What it is

[maps/library.gd](code:maps/library.gd) lists the songs folder: every sub-folder that has an info file becomes a song through [maps/loader.gd](code:maps/loader.gd) `load_song`, a folder without one is skipped, and the list is sorted by title case-insensitively, then by folder so equal titles keep a stable order ([maps/library.gd#scan](code:maps/library.gd#L8-L26)). It is safe on a worker thread, and [main.gd](code:main.gd) runs it on one (`_scan_folder`).

<!-- block 01M8902DQWAHEMQS3JCNFKYR0V -->

## The songs folder

The songs folder is the one place maps live, shared by several readers and one writer: the library lists it, the loader reads each level's info and difficulty files out of it, [maps/media.gd](code:maps/media.gd) loads each song's audio and cover from it, and [maps/beatsaver.gd](code:maps/beatsaver.gd) installs downloads into it (`set_songs_dir`). Its path is the `songs_dir` setting, overridden by `SONGS_DIR` in the environment ([main.gd#L272-L280](code:main.gd#L272-L280)); deleting a song only ever moves a folder that is inside it to the Trash.

<!-- block 01M8902FCYM8KVDFTEYYXKVPYA -->

## What it talks to

- calls **maps/loader.gd** — reads each sub-folder's info file into a song. `maps/library.gd:15` `Loader.load_song(songs_dir.path_join(folder_name))`
- read by **maps/loader.gd**. `maps/loader.gd:1758` `var bytes := FileAccess.get_file_as_bytes(path)`
- read by **maps/media.gd**. `maps/media.gd:10` `var bytes := FileAccess.get_file_as_bytes(path)`
- feeds the song list to **main.gd**. `main.gd:358` `out["songs"] = Library.scan(dir)`
- written by **maps/beatsaver.gd**. `maps/beatsaver.gd:276` `if _songs_dir.is_empty() or DirAccess.make_dir_recursive_absolute(_songs_dir) != OK:`; `maps/beatsaver.gd:567` `if message.is_empty() and DirAccess.rename_absolute(part, target) != OK:`
