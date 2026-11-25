---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WVX1RQD097AT5ESGFQV
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC
address: 1d2a
tags:
  - architecture
  - ui
  - xr
title: "Kenbu's scene states: main.gd's State machine, and game.gd's Phase inside it"
created: 2026-11-25T17:13:44.574Z
updated: 2026-11-25T17:13:44.574Z
---

<!-- block 01M89V5WVYP4ZAYP2XMTKWJEK7 -->

```canvas
{
  "id": "01M89V5WVGYTHK8MX24FY75ER5",
  "nodes": [
    {"id":"nyxv7b3mr3p","type":"group","x":80,"y":824,"width":544,"height":592,"label":"game/game.gd enum Phase { IDLE, READY, PLAYING, DONE } (L35)"},
    {"id":"nv5qrd00rna","type":"group","x":0,"y":0,"width":672,"height":752,"label":"main.gd enum State { BROWSE, LOADING, PLAYING, PAUSED, RESULTS } (L6), set only by _set_state L754-L769"},
    {"id":"n41vqgx2ck5","type":"file","x":328,"y":56,"width":240,"height":88,"file":"notes/01M863555HXD62E52EDZW1TXRC.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"},
    {"id":"nn1njf0rt02","type":"text","x":48,"y":48,"width":240,"height":104,"text":"Start: _ready L149-L225 builds the rig, world, menu and panels, then scan()","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"n2qqd4jx52v","type":"text","x":24,"y":216,"width":288,"height":80,"text":"BROWSE: song list; menu music plays","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"n9qhrg7c4j0","type":"text","x":96,"y":360,"width":288,"height":80,"text":"LOADING: beatmap + audio read on a worker","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nqz80r0adh5","type":"text","x":176,"y":504,"width":288,"height":80,"text":"PLAYING: the game runs; spectator follows play","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"n4epkyqgzbk","type":"text","x":48,"y":648,"width":288,"height":80,"text":"PAUSED: game.pause(); pause panel when focused","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nkghsp0tjjk","type":"text","x":360,"y":648,"width":288,"height":80,"text":"RESULTS: results panel; menu music plays","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nc58hp6m3d0","type":"file","x":104,"y":872,"width":240,"height":88,"file":"notes/01M8902DJPR9P0WY0J2YPYTD7B.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},
    {"id":"ny755gj4tg0","type":"text","x":384,"y":880,"width":176,"height":80,"text":"IDLE","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"nqnxhzrk7hp","type":"text","x":384,"y":1024,"width":176,"height":80,"text":"READY","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"nft4xbx509v","type":"text","x":344,"y":1168,"width":256,"height":80,"text":"PLAYING (runs _process)","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"nnss4rycwc7","type":"text","x":384,"y":1312,"width":176,"height":80,"text":"DONE","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]}
  ],
  "edges": [
    {"id":"n362nj6ajjx","fromNode":"n2qqd4jx52v","fromSide":"bottom","toNode":"n9qhrg7c4j0","toSide":"top","toEnd":"arrow","label":"play() L333-L344 (menu Play)"},
    {"id":"n4ga3414hcb","fromNode":"nqz80r0adh5","fromSide":"bottom","toNode":"nkghsp0tjjk","toSide":"top","toEnd":"arrow","label":"_on_finished L542-L556 (game.finished)"},
    {"id":"n9afq4y7k5g","fromNode":"n4epkyqgzbk","fromSide":"left","toNode":"n2qqd4jx52v","toSide":"left","toEnd":"arrow","label":"_on_quit L625-L628"},
    {"id":"ndnf5zkfmrb","fromNode":"nkghsp0tjjk","fromSide":"right","toNode":"n9qhrg7c4j0","toSide":"right","toEnd":"arrow","label":"_on_retry L631-L633"},
    {"id":"nfh1j4r9tks","fromNode":"n9qhrg7c4j0","fromSide":"bottom","toNode":"nqz80r0adh5","toSide":"top","toEnd":"arrow","label":"_start_game L389-L415"},
    {"id":"nh1z5487hn7","fromNode":"nqz80r0adh5","fromSide":"right","toNode":"nyxv7b3mr3p","toSide":"right","toEnd":"arrow","label":"the game inside PLAYING and PAUSED","stroke":"dotted"},
    {"id":"nhdb2bh2tep","fromNode":"nft4xbx509v","fromSide":"bottom","toNode":"nnss4rycwc7","toSide":"top","toEnd":"arrow","label":"_finish L333-L338: energy out or t ≥ end_time"},
    {"id":"njs5wdayx51","fromNode":"ny755gj4tg0","fromSide":"bottom","toNode":"nqnxhzrk7hp","toSide":"top","toEnd":"arrow","label":"start L105-L201"},
    {"id":"nnvzkm9vbh1","fromNode":"nkghsp0tjjk","fromSide":"right","toNode":"n2qqd4jx52v","toSide":"right","toEnd":"arrow","label":"_on_back L636-L638"},
    {"id":"nnyq4epb6a6","fromNode":"nqnxhzrk7hp","fromSide":"bottom","toNode":"nft4xbx509v","toSide":"top","toEnd":"arrow","label":"_begin L322-L330 once in the tree"},
    {"id":"nxtbh8ky4pv","fromNode":"n4epkyqgzbk","fromSide":"left","toNode":"nqz80r0adh5","toSide":"left","toEnd":"arrow","label":"resume() L348-L354, only once focused"},
    {"id":"ny982v9nyqm","fromNode":"nn1njf0rt02","fromSide":"bottom","toNode":"n2qqd4jx52v","toSide":"top","toEnd":"arrow","label":"scan() L274-L288, then _on_scan_done → _show_browse"},
    {"id":"nyddc8q6s7w","fromNode":"n9qhrg7c4j0","fromSide":"left","toNode":"n2qqd4jx52v","toSide":"left","toEnd":"arrow","label":"_on_load_done L375-L386: map or music failed"},
    {"id":"nyj0q98jzva","fromNode":"nqz80r0adh5","fromSide":"bottom","toNode":"n4epkyqgzbk","toSide":"top","toEnd":"arrow","label":"_on_menu_pressed L572-L577 or _on_focus_lost L592-L595 → _pause_game"},
    {"id":"nyvd3kjx9st","fromNode":"n4epkyqgzbk","fromSide":"left","toNode":"n9qhrg7c4j0","toSide":"left","toEnd":"arrow","label":"_on_restart L620-L622"}
  ],
  "ink": []
}
```
