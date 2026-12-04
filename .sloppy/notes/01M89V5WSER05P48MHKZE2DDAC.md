---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WSER05P48MHKZE2DDAC
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07
address: 1b4b1
authors:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP
  - did:syr:z6MkofhdxKmE23ZUPQ65Lj7SynGSbLsL1ZNc81tgqQhg8h6X
tags:
  - cutting
  - gameplay
  - openloop
  - timing
title: "Flow: swing grace, from OpenLoop's latency file to a late swing that still cuts"
created: 2026-11-25T17:13:44.494Z
updated: 2026-11-26T04:02:10.861Z
---

<!-- block 01M89V5WSFEVHRJVJ1X4YYXW2Y -->

## Steps 1–3: where the grace comes from

```canvas
{
  "id": "01M89V5WRYA5FVGME56ZNG2799",
  "title": "Swing grace, steps 1–3",
  "nodes": [
    {"id":"nqpw7cs3k4v","type":"text","x":0,"y":0,"width":200,"height":104,"text":"1 · Setting: Automatic, or 0–150 ms","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG","seen":"095a69fc9c9c5740"}]},
    {"id":"n4c6vqxf8v1","type":"text","x":0,"y":144,"width":200,"height":96,"text":"Automatic?","shape":"decision"},
    {"id":"ncxf4m2tg7v","type":"text","x":248,"y":160,"width":200,"height":64,"text":"No: the value set by hand, on to 5","shape":"terminal"},
    {"id":"nj9y06nf9sf","type":"text","x":0,"y":280,"width":200,"height":80,"text":"2 · Grace = the rig's input lag","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nspsadfh2a7","type":"text","x":0,"y":400,"width":200,"height":104,"text":"3 · Ask stream_latency for the lag","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nfe424tjmcq","type":"text","x":0,"y":544,"width":200,"height":96,"text":"Runtime is OpenLoop?","shape":"decision"},
    {"id":"n58834smad4","type":"text","x":248,"y":552,"width":200,"height":80,"text":"No: grace 0, on to 5","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nc2htc4rpan","type":"text","x":0,"y":680,"width":200,"height":56,"text":"Yes: on to step 4","shape":"terminal"}
  ],
  "edges": [
    {"id":"n1ztr5y0vk5","fromNode":"n4c6vqxf8v1","fromSide":"right","toNode":"ncxf4m2tg7v","toSide":"left","toEnd":"arrow","label":"no"},
    {"id":"n3m72wr9wag","fromNode":"n4c6vqxf8v1","fromSide":"bottom","toNode":"nj9y06nf9sf","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"n3zcr9tcs1b","fromNode":"nspsadfh2a7","fromSide":"bottom","toNode":"nfe424tjmcq","toSide":"top","toEnd":"arrow"},
    {"id":"nhpmjmgvqa6","fromNode":"nqpw7cs3k4v","fromSide":"bottom","toNode":"n4c6vqxf8v1","toSide":"top","toEnd":"arrow"},
    {"id":"ntbdxe7px3t","fromNode":"nfe424tjmcq","fromSide":"bottom","toNode":"nc2htc4rpan","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"nvye58d7xyn","fromNode":"nj9y06nf9sf","fromSide":"bottom","toNode":"nspsadfh2a7","toSide":"top","toEnd":"arrow"},
    {"id":"nx0tb6cefr2","fromNode":"nfe424tjmcq","fromSide":"right","toNode":"n58834smad4","toSide":"left","toEnd":"arrow","label":"no"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZA1M1MVKZ22DHBZKA6 -->

## Step 4: reading OpenLoop's latency file

```canvas
{
  "id": "01M8AWXKZAX130KPWE2918QT65",
  "title": "Swing grace, step 4",
  "nodes": [
    {"id":"na1byx73zjh","type":"text","x":0,"y":16,"width":200,"height":64,"text":"4 · Read latency.json","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nxgpbs45zr7","type":"text","x":264,"y":0,"width":200,"height":96,"text":"Fresh v1 file, finite?","shape":"decision"},
    {"id":"nvdzz81zkvp","type":"text","x":528,"y":8,"width":200,"height":80,"text":"pose_lag_ms ÷ 1000, at most 0.15 s","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"ntbjpq6vsfq","type":"text","x":264,"y":136,"width":200,"height":80,"text":"Default: 0.056 s, measured on a Quest 3","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nbkjks5hvh7","type":"text","x":528,"y":148,"width":200,"height":56,"text":"On to 5","shape":"terminal"}
  ],
  "edges": [
    {"id":"ngd811vq7c1","fromNode":"nxgpbs45zr7","fromSide":"bottom","toNode":"ntbjpq6vsfq","toSide":"top","toEnd":"arrow","label":"no"},
    {"id":"njcwyam76q4","fromNode":"ntbjpq6vsfq","fromSide":"right","toNode":"nbkjks5hvh7","toSide":"left","toEnd":"arrow"},
    {"id":"nkxej46qmzq","fromNode":"nxgpbs45zr7","fromSide":"right","toNode":"nvdzz81zkvp","toSide":"left","toEnd":"arrow","label":"yes"},
    {"id":"nnyh6kmmn10","fromNode":"nvdzz81zkvp","fromSide":"bottom","toNode":"nbkjks5hvh7","toSide":"top","toEnd":"arrow"},
    {"id":"ny8ysa4qxwa","fromNode":"na1byx73zjh","fromSide":"right","toNode":"nxgpbs45zr7","toSide":"left","toEnd":"arrow"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZBENJ0YR2S3QRK920R -->

## Steps 5–7: a late swing tried on rewound copies

```canvas
{
  "id": "01M8AWXKZBSSWNT7X4C3F7CFKW",
  "title": "Swing grace, steps 5–7",
  "nodes": [
    {"id":"nv3m8hgawnf","type":"text","x":0,"y":0,"width":200,"height":104,"text":"5 · The cutter takes the grace, up to 0.15 s","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"nhfct5ypwdf","type":"text","x":0,"y":144,"width":200,"height":112,"text":"Grace above 0, and not a bomb?","shape":"decision"},
    {"id":"n65dxbymzjk","type":"text","x":248,"y":148,"width":200,"height":104,"text":"No: judged once, where the object is; on to steps 8–9","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"n9ndsqwj5n6","type":"text","x":0,"y":296,"width":200,"height":80,"text":"6 · Copies, each taken back in time","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"n2wc2jhjawz","type":"text","x":0,"y":416,"width":200,"height":80,"text":"7 · Try the cut on a rewound copy","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"n9sjsg5ny43","type":"text","x":0,"y":536,"width":200,"height":112,"text":"A good swing that missed this copy?","shape":"decision"},
    {"id":"nfp2d443wd2","type":"text","x":248,"y":560,"width":200,"height":64,"text":"Yes: the next copy back","shape":"terminal"},
    {"id":"nj4n1055ssv","type":"text","x":0,"y":688,"width":200,"height":80,"text":"No: stop trying copies; on to step 8","shape":"terminal"}
  ],
  "edges": [
    {"id":"n1y59pnajdd","fromNode":"nv3m8hgawnf","fromSide":"bottom","toNode":"nhfct5ypwdf","toSide":"top","toEnd":"arrow"},
    {"id":"n6xvsxksfx7","fromNode":"nhfct5ypwdf","fromSide":"bottom","toNode":"n9ndsqwj5n6","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"n8kvp8eggv1","fromNode":"nfp2d443wd2","fromSide":"top","toNode":"n2wc2jhjawz","toSide":"right","toEnd":"arrow","stroke":"dashed"},
    {"id":"n92vjr4yjh3","fromNode":"n9ndsqwj5n6","fromSide":"bottom","toNode":"n2wc2jhjawz","toSide":"top","toEnd":"arrow"},
    {"id":"ncwrvx11x9j","fromNode":"n2wc2jhjawz","fromSide":"bottom","toNode":"n9sjsg5ny43","toSide":"top","toEnd":"arrow"},
    {"id":"nf9mn51dbkv","fromNode":"n9sjsg5ny43","fromSide":"bottom","toNode":"nj4n1055ssv","toSide":"top","toEnd":"arrow","label":"no"},
    {"id":"nhsapfdg6ag","fromNode":"nhfct5ypwdf","fromSide":"right","toNode":"n65dxbymzjk","toSide":"left","toEnd":"arrow","label":"no"},
    {"id":"nmar07an4ff","fromNode":"n9sjsg5ny43","fromSide":"right","toNode":"nfp2d443wd2","toSide":"left","toEnd":"arrow","label":"yes"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZBSVMG654XKF2XMZAQ -->

## Steps 8–9: the cut and the miss

```canvas
{
  "id": "01M8AWXKZBQ1AXYDJZZ9SNJW2B",
  "title": "Swing grace, steps 8–9",
  "nodes": [
    {"id":"n51cnevk1ss","type":"text","x":0,"y":0,"width":200,"height":56,"text":"No, from step 7","shape":"terminal"},
    {"id":"nw1zs45c99p","type":"text","x":248,"y":0,"width":200,"height":56,"text":"No, from step 5","shape":"terminal"},
    {"id":"n2twb1gjh0b","type":"text","x":0,"y":96,"width":200,"height":80,"text":"8 · The cut: scored as usual","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"n69rs4p50rm","type":"text","x":248,"y":96,"width":200,"height":80,"text":"Judged once, where the object is","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"nyr8a1dp6fx","type":"text","x":124,"y":216,"width":200,"height":80,"text":"9 · A miss only after time + 0.15 s + grace","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]}
  ],
  "edges": [
    {"id":"n4bv5dj3ba5","fromNode":"n69rs4p50rm","fromSide":"bottom","toNode":"nyr8a1dp6fx","toSide":"right","toEnd":"arrow"},
    {"id":"ndjpf734r6z","fromNode":"nw1zs45c99p","fromSide":"bottom","toNode":"n69rs4p50rm","toSide":"top","toEnd":"arrow"},
    {"id":"ndx1das4ey6","fromNode":"n2twb1gjh0b","fromSide":"bottom","toNode":"nyr8a1dp6fx","toSide":"left","toEnd":"arrow"},
    {"id":"ntm5mz4mqdn","fromNode":"n51cnevk1ss","fromSide":"bottom","toNode":"n2twb1gjh0b","toSide":"top","toEnd":"arrow"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZBG34N1F8D22R32YZ9 -->

## Each step in the code

1. **The setting.** In [ui/settings.gd](code:ui/settings.gd) `swing_grace_ms` is Automatic (negative) or 0–150 ms; `game_options` ([ui/settings.gd#L336-L355](code:ui/settings.gd#L336-L355)) passes it on in seconds.
2. **Automatic.** [main.gd#\_start\_game](code:main.gd#L391-L393) sets `swing_grace = rig.input_lag()`.
3. **The lag.** [xr/rig.gd#input\_lag](code:xr/rig.gd#L108-L112) calls `StreamLatency.lag(XRRuntimeName, read(), now)`, which gives 0 unless the runtime's name begins “OpenLoop” ([xr/stream\_latency.gd#lag](code:xr/stream_latency.gd#L23-L27)): a runtime that renders where it tracks needs no grace.
4. **The file.** `read` ([xr/stream\_latency.gd#L64-L70](code:xr/stream_latency.gd#L64-L70)) opens `$OPENLOOP_LATENCY` or `default_path` ([L52-L60](code:xr/stream_latency.gd#L52-L60)): `~/Library/Application Support/OpenLoop/latency.json` on a Mac, `$XDG_STATE_HOME/openloop/latency.json` (by default under `~/.local/state`) on Linux; `parse` ([L33-L48](code:xr/stream_latency.gd#L33-L48)) takes it only as `openloop-latency` v1, written in the last 5 s, and finite. Then the lag is `pose_lag_ms / 1000`, at most `MAX_LAG` 0.15 s; otherwise `OPENLOOP_LAG`, 0.056 s, measured on a Quest 3.
5. **The cutter's grace.** [game/game.gd#start](code:game/game.gd#L172-L173) sets `cutter.grace = clamp(swing_grace, 0, MAX_GRACE)` unless autoplay is on, and the play runs `MISS_SECONDS + grace + SETTLE` past its last object ([L190](code:game/game.gd#L190-L190)). `_try_cut` ([game/cutter.gd#L480-L490](code:game/cutter.gd#L480-L490)) uses copies only when the grace is above 0 and the object is not a bomb.
6. **Copies.** `copies = ceil(grace · speed / GRACE_SPACING)`, with copies 0.25 m apart; copy k is taken back by `k · grace / copies`.
7. **Each copy.** `_cut_at` ([game/cutter.gd#L495-L557](code:game/cutter.gd#L495-L557)) runs on the rewound copy; a framed object is moved back along its flight axis ([\_enter\_frame](code:game/cutter.gd#L587-L611)). A result of WANTED, a good swing that missed this copy, tries the next copy back.
8. **The cut.** Scored as usual; the pieces fly from where the object is drawn (`_hit_origin` uses the depth at `tb`, [L514](code:game/cutter.gd#L514-L514)). A rewound copy never makes a bad cut ([L548](code:game/cutter.gd#L548-L548)).
9. **The miss.** `_judge_misses` ([game/cutter.gd#L989-L1007](code:game/cutter.gd#L989-L1007)) calls a miss only after time + 0.15 s + grace, and `head_in_wall` ([L292-L301](code:game/cutter.gd#L292-L301)) needs the head in the wall both now and a grace earlier.
