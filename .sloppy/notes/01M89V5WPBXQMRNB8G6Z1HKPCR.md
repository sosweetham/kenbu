---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WPBXQMRNB8G6Z1HKPCR
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b16
tags:
  - architecture
  - gameplay
title: "The gameplay loop: one frame of game/game.gd _process"
created: 2026-11-25T17:13:44.395Z
updated: 2026-11-25T17:13:44.396Z
---

<!-- block 01M89V5WPCZNA2PBTB5FG3JT64 -->

```canvas
{
  "id": "01M89V5WNQMRECKV2PBZ187DG8",
  "nodes": [
    {"id":"n4jj50ygexq","type":"group","x":600,"y":0,"width":568,"height":160,"label":"Outside the play"},
    {"id":"nb0zar81f59","type":"group","x":0,"y":232,"width":1128,"height":920,"label":"game/game.gd _process L277-L319, every rendered frame while phase is PLAYING"},
    {"id":"n5m9xfbqgpt","type":"text","x":272,"y":1224,"width":320,"height":160,"text":"Energy at zero (score.failed) or t ≥ end_time? game.gd L318-L319","shape":"decision"},
    {"id":"nc58hp6m3d0","type":"file","x":64,"y":432,"width":240,"height":88,"file":"notes/01M8902DJPR9P0WY0J2YPYTD7B.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},
    {"id":"n2w2rar10pv","type":"file","x":64,"y":280,"width":240,"height":88,"file":"notes/01M86354TWWBXAXWWABKPG2WVN.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN","seen":"bda9d3cfa0207905"},
    {"id":"nb2ky47wn9b","type":"file","x":24,"y":584,"width":240,"height":88,"file":"notes/01M86354WTDR4E9V5GDMWD6QQY.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY","seen":"b040ea93e766090e"},
    {"id":"nhxse3qk853","type":"file","x":864,"y":584,"width":240,"height":88,"file":"notes/01M86354VQK5C07T049DQMEN80.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80","seen":"021ef188f7027243"},
    {"id":"n4hv6vr76he","type":"file","x":776,"y":432,"width":240,"height":88,"file":"notes/01M86354X1ZJM58KJJ1MHVN2VW.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW","seen":"93a5089ab971acad"},
    {"id":"n7c57ycrw59","type":"file","x":304,"y":584,"width":240,"height":88,"file":"notes/01M86354W4JJ2RY6JCA5EYJ53Z.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"},
    {"id":"n34qabxp063","type":"file","x":344,"y":432,"width":240,"height":88,"file":"notes/01M86355JXBE1V2X9SMC3WDWS8.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8","seen":"1bd502d8a7e9232b"},
    {"id":"nf5qrfyqdkf","type":"file","x":584,"y":736,"width":240,"height":88,"file":"notes/01M86354VFR9AXK4BPS7T5BY4C.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},
    {"id":"ntz26202k80","type":"file","x":584,"y":584,"width":240,"height":88,"file":"notes/01M8635530M3JB4N8GRHJ1CN07.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"},
    {"id":"nse77f8ccam","type":"file","x":392,"y":888,"width":240,"height":88,"file":"notes/01M86354VYND8FK099MAM2YTY5.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"},
    {"id":"njm7z23kz5n","type":"file","x":656,"y":888,"width":240,"height":88,"file":"notes/01M863552J7ATSPSGMDFWNP660.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863552J7ATSPSGMDFWNP660","seen":"5a86c5a2889c7729"},
    {"id":"nh8vjfjgb8r","type":"file","x":112,"y":888,"width":240,"height":88,"file":"notes/01M86354WKA372FQ50H8YZ747B.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B","seen":"344c42025d7064de"},
    {"id":"nxxreegvq59","type":"file","x":392,"y":1040,"width":240,"height":88,"file":"notes/01M8902DNFZVHQ4RHS99C37MK0.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DNFZVHQ4RHS99C37MK0","seen":"ef2467331b341745"},
    {"id":"nrvmbnrf4ky","type":"file","x":904,"y":48,"width":240,"height":88,"file":"notes/01M8635557FXZSN2EG71M5KSWJ.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},
    {"id":"n41vqgx2ck5","type":"file","x":624,"y":48,"width":240,"height":88,"file":"notes/01M863555HXD62E52EDZW1TXRC.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}
  ],
  "edges": [
    {"id":"n0hx1rsrrt3","fromNode":"nhxse3qk853","fromSide":"bottom","toNode":"nf5qrfyqdkf","toSide":"top","toEnd":"arrow","label":"5 · base / tip sweep"},
    {"id":"n1ew0nas71j","fromNode":"n7c57ycrw59","fromSide":"bottom","toNode":"nf5qrfyqdkf","toSide":"top","toEnd":"arrow","label":"5 · poses now and a frame before"},
    {"id":"n1zntnz97be","fromNode":"nxxreegvq59","fromSide":"bottom","toNode":"n5m9xfbqgpt","toSide":"top","toEnd":"arrow","label":"8"},
    {"id":"n4xq32c0jmg","fromNode":"n5m9xfbqgpt","fromSide":"bottom","toNode":"n2w2rar10pv","toSide":"top","toEnd":"arrow","label":"no · next frame","stroke":"dashed"},
    {"id":"n6vb8sfk13y","fromNode":"nc58hp6m3d0","fromSide":"bottom","toNode":"n7c57ycrw59","toSide":"top","toEnd":"arrow","label":"4 · spawn_due(t), place(t)"},
    {"id":"n8whja1za9q","fromNode":"n34qabxp063","fromSide":"bottom","toNode":"n7c57ycrw59","toSide":"top","toEnd":"arrow","label":"Heck track values at t"},
    {"id":"n98fq9hzdha","fromNode":"nf5qrfyqdkf","fromSide":"right","toNode":"nrvmbnrf4ky","toSide":"right","toEnd":"arrow","label":"haptics"},
    {"id":"nbwzzav6yen","fromNode":"nf5qrfyqdkf","fromSide":"bottom","toNode":"nh8vjfjgb8r","toSide":"top","toEnd":"arrow","label":"judgement sounds"},
    {"id":"nck34ad45sa","fromNode":"n2w2rar10pv","fromSide":"bottom","toNode":"nc58hp6m3d0","toSide":"top","toEnd":"arrow","label":"1 · now() → t (clock.gd L101-L115)"},
    {"id":"nh9ypwgtrbm","fromNode":"n5m9xfbqgpt","fromSide":"bottom","toNode":"n41vqgx2ck5","toSide":"top","toEnd":"arrow","label":"yes · _finish → finished(result)"},
    {"id":"nqbwq3twg0a","fromNode":"nf5qrfyqdkf","fromSide":"bottom","toNode":"nse77f8ccam","toSide":"top","toEnd":"arrow","label":"6 · good(points) / bad_cut / miss / bomb"},
    {"id":"nr97mzcv4w2","fromNode":"nc58hp6m3d0","fromSide":"bottom","toNode":"nb2ky47wn9b","toSide":"top","toEnd":"arrow","label":"2 · update(t), place the rig"},
    {"id":"nr9qvgzbfx1","fromNode":"n4hv6vr76he","fromSide":"bottom","toNode":"nhxse3qk853","toSide":"top","toEnd":"arrow","label":"3 · desktop: sample + place (exact poses)"},
    {"id":"ntkhjpp9zhm","fromNode":"nse77f8ccam","fromSide":"bottom","toNode":"nxxreegvq59","toSide":"top","toEnd":"arrow","label":"7 · show_state(score, combo, energy)"},
    {"id":"nwgckm0e1qz","fromNode":"ntz26202k80","fromSide":"bottom","toNode":"nf5qrfyqdkf","toSide":"top","toEnd":"arrow","label":"grace: rewound copies"},
    {"id":"nys6q4nbq5x","fromNode":"nrvmbnrf4ky","fromSide":"right","toNode":"nhxse3qk853","toSide":"right","toEnd":"arrow","label":"3 · grip poses: blade.follow (blade.gd L130-L136)"},
    {"id":"nz97e1ky6rd","fromNode":"nf5qrfyqdkf","fromSide":"bottom","toNode":"njm7z23kz5n","toSide":"top","toEnd":"arrow","label":"split / burst"}
  ],
  "ink": []
}
```
