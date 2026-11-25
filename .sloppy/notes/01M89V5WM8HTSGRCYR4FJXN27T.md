---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WM8HTSGRCYR4FJXN27T
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1o
tags:
  - architecture
  - overview
title: "System map: Kenbu's folders and what flows between them"
created: 2026-11-25T17:13:44.328Z
updated: 2026-11-25T17:13:44.331Z
---

<!-- block 01M89V5WMA90V10JQFQVAXXD6K -->

```canvas
{
  "id": "01M89V5WF8G1ARGKH9CDDMRNCJ",
  "nodes": [
    {"id":"n3deyadfcyq","type":"group","x":152,"y":704,"width":288,"height":160,"label":"spectator/"},
    {"id":"netfyax3qkt","type":"group","x":280,"y":1344,"width":568,"height":464,"label":"content/"},
    {"id":"nvdx8fc22xc","type":"group","x":600,"y":2032,"width":288,"height":312,"label":"avatar/"},
    {"id":"nebg2n301gj","type":"group","x":1024,"y":944,"width":288,"height":160,"label":"game/chroma, game/heck"},
    {"id":"nharz64wbxs","type":"group","x":1064,"y":1192,"width":568,"height":768,"label":"game/: one play"},
    {"id":"n7pfahq8pm6","type":"group","x":464,"y":696,"width":1128,"height":160,"label":"maps/ (read on a worker thread)"},
    {"id":"nyyrvdvac43","type":"group","x":0,"y":928,"width":848,"height":192,"label":"ui/"},
    {"id":"nvfcrbwh6ap","type":"group","x":328,"y":472,"width":288,"height":160,"label":"Scene flow: main.gd"},
    {"id":"nwns0t2vv4j","type":"group","x":128,"y":232,"width":568,"height":160,"label":"xr/"},
    {"id":"nbh0fvt77gf","type":"group","x":408,"y":0,"width":288,"height":160,"label":"Outside Kenbu: the OpenXR runtime"},
    {"id":"nsvk8smcq1q","type":"file","x":432,"y":48,"width":240,"height":88,"file":"notes/01M863556RQHNXKYYNFA57QGJ2.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"},
    {"id":"nrvmbnrf4ky","type":"file","x":432,"y":280,"width":240,"height":88,"file":"notes/01M8635557FXZSN2EG71M5KSWJ.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},
    {"id":"n7q3n2dfa67","type":"file","x":152,"y":280,"width":240,"height":88,"file":"notes/01M863555YXXEQKHKK7TZQ71VM.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555YXXEQKHKK7TZQ71VM","seen":"7cfd8155d683f03e"},
    {"id":"n41vqgx2ck5","type":"file","x":352,"y":520,"width":240,"height":88,"file":"notes/01M863555HXD62E52EDZW1TXRC.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"},
    {"id":"nyntcfret0r","type":"file","x":304,"y":1008,"width":240,"height":88,"file":"notes/01M86355RC8CMAYE0Z8YFP487Q.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"},
    {"id":"nzmsq1tjvb5","type":"file","x":584,"y":1008,"width":240,"height":88,"file":"notes/01M86355RSRAADWFYSJZV2V9CG.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG","seen":"095a69fc9c9c5740"},
    {"id":"nfqcje496vt","type":"file","x":24,"y":1008,"width":240,"height":88,"file":"notes/01M863PKCDHQ7Y9F11YY7AHTVB.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"},
    {"id":"nxbamhk22q0","type":"file","x":768,"y":744,"width":240,"height":88,"file":"notes/01M8902DQVHTZN18Z2TDEMTZFV.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV","seen":"5d30f3d5058d4856"},
    {"id":"nn11s5dh3g3","type":"file","x":1048,"y":744,"width":240,"height":88,"file":"notes/01M8626JAHF5434DQPCFWVHH0P.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"},
    {"id":"n3t9c0cchyy","type":"file","x":1328,"y":744,"width":240,"height":88,"file":"notes/01M8902DT62EQW0C4SFXMA075F.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F","seen":"1d2f542fa76e5e04"},
    {"id":"nxyy4e2rq0n","type":"file","x":488,"y":744,"width":240,"height":88,"file":"notes/01M86354TPBMM9GCXHQ6HFAM0H.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TPBMM9GCXHQ6HFAM0H","seen":"d5194aaadf1759ee"},
    {"id":"nc58hp6m3d0","type":"file","x":1328,"y":1392,"width":240,"height":88,"file":"notes/01M8902DJPR9P0WY0J2YPYTD7B.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},
    {"id":"n2w2rar10pv","type":"file","x":1200,"y":1240,"width":240,"height":88,"file":"notes/01M86354TWWBXAXWWABKPG2WVN.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN","seen":"bda9d3cfa0207905"},
    {"id":"n7c57ycrw59","type":"file","x":1368,"y":1544,"width":240,"height":88,"file":"notes/01M86354W4JJ2RY6JCA5EYJ53Z.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"},
    {"id":"nf5qrfyqdkf","type":"file","x":1368,"y":1696,"width":240,"height":88,"file":"notes/01M86354VFR9AXK4BPS7T5BY4C.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},
    {"id":"nse77f8ccam","type":"file","x":1368,"y":1848,"width":240,"height":88,"file":"notes/01M86354VYND8FK099MAM2YTY5.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"},
    {"id":"nn751n335ck","type":"file","x":1088,"y":1544,"width":240,"height":88,"file":"notes/01M86354XAH4DSG66QXRAR0H5N.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XAH4DSG66QXRAR0H5N","seen":"72b2a9e7a375afab"},
    {"id":"nxsgtxf1vgs","type":"file","x":1048,"y":992,"width":240,"height":88,"file":"notes/01M863554X92FN22N8HNM10881.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881","seen":"99c4303ace7fc2ee"},
    {"id":"ndxqp4znmhj","type":"file","x":624,"y":2080,"width":240,"height":88,"file":"notes/01M863558EBWD46ZHRWDDV4EQG.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG","seen":"eb34a71c67a93929"},
    {"id":"nv1qggq68qs","type":"file","x":624,"y":2232,"width":240,"height":88,"file":"notes/01M863557HBZ06BT6EDZ7GNJYA.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA","seen":"0005b742764d716a"},
    {"id":"naa1900zz97","type":"file","x":344,"y":1392,"width":240,"height":88,"file":"notes/01M86355QW0XQX5RGWKBBPCH84.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QW0XQX5RGWKBBPCH84","seen":"8d8189ceb4bc7a0c"},
    {"id":"nqkvbq5wjga","type":"file","x":344,"y":1544,"width":240,"height":88,"file":"notes/01M863559RS95GHV6AEFK3HDKX.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX","seen":"1feb3bebb25cefde"},
    {"id":"nax9800emj8","type":"file","x":584,"y":1696,"width":240,"height":88,"file":"notes/01M86355QFX6SZACB2CEV1EJFG.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG","seen":"a54011a90b0d8d9d"},
    {"id":"n8ed32knc9q","type":"file","x":304,"y":1696,"width":240,"height":88,"file":"notes/01M86355A6ZRJEBR1J7SA89PKH.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH","seen":"6ce1b6a4ce64fd26"},
    {"id":"nkvtr8qn481","type":"file","x":176,"y":752,"width":240,"height":88,"file":"notes/01M86355VENQH3K4E6VRR9DZH1.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VENQH3K4E6VRR9DZH1","seen":"4caf3648d37bca37"}
  ],
  "edges": [
    {"id":"n11q1fet9gj","fromNode":"nn11s5dh3g3","fromSide":"bottom","toNode":"nxsgtxf1vgs","toSide":"top","toEnd":"arrow","label":"Chroma / Heck / Noodle data"},
    {"id":"n1kp6rj84dk","fromNode":"n41vqgx2ck5","fromSide":"right","toNode":"nc58hp6m3d0","toSide":"bottom","toEnd":"arrow","label":"start(…) ⇄ finished(result)"},
    {"id":"n1q0phj7cqh","fromNode":"n7q3n2dfa67","fromSide":"bottom","toNode":"nyntcfret0r","toSide":"top","toEnd":"arrow","label":"laser input (push_input)"},
    {"id":"n25168qyrc5","fromNode":"n41vqgx2ck5","fromSide":"bottom","toNode":"nkvtr8qn481","toSide":"top","toEnd":"arrow","label":"set_playing(state)"},
    {"id":"n2602myrwfk","fromNode":"n2w2rar10pv","fromSide":"bottom","toNode":"nc58hp6m3d0","toSide":"top","toEnd":"arrow","label":"song time t"},
    {"id":"n30y7x9abp3","fromNode":"nf5qrfyqdkf","fromSide":"bottom","toNode":"nse77f8ccam","toSide":"top","toEnd":"arrow","label":"good / bad / miss / bomb"},
    {"id":"n3nv62bex4w","fromNode":"nsvk8smcq1q","fromSide":"bottom","toNode":"nrvmbnrf4ky","toSide":"top","toEnd":"arrow","label":"poses, focus, latency.json ⇄ eye images"},
    {"id":"n4t55df63fm","fromNode":"nxsgtxf1vgs","fromSide":"left","toNode":"nn751n335ck","toSide":"left","toEnd":"arrow","label":"lights, tracks, scenery"},
    {"id":"n4t9wewyj7e","fromNode":"nyntcfret0r","fromSide":"bottom","toNode":"naa1900zz97","toSide":"top","toEnd":"arrow","label":"catalogue, downloads"},
    {"id":"n6s52h998k2","fromNode":"nqkvbq5wjga","fromSide":"bottom","toNode":"nax9800emj8","toSide":"top","toEnd":"arrow","label":"converted avatar"},
    {"id":"n78qqq9xnj4","fromNode":"n7c57ycrw59","fromSide":"bottom","toNode":"nf5qrfyqdkf","toSide":"top","toEnd":"arrow","label":"object poses"},
    {"id":"ncd683sr722","fromNode":"nqkvbq5wjga","fromSide":"bottom","toNode":"n8ed32knc9q","toSide":"top","toEnd":"arrow","label":"converted saber"},
    {"id":"nd8mrz5h3f2","fromNode":"nc58hp6m3d0","fromSide":"bottom","toNode":"n7c57ycrw59","toSide":"top","toEnd":"arrow","label":"spawn_due / place (t)"},
    {"id":"nhym82cmg4f","fromNode":"nyntcfret0r","fromSide":"top","toNode":"n41vqgx2ck5","toSide":"bottom","toEnd":"arrow","label":"play_requested(song, difficulty)"},
    {"id":"njjaa42hzpt","fromNode":"n41vqgx2ck5","fromSide":"bottom","toNode":"n7pfahq8pm6","toSide":"top","toEnd":"arrow","label":"on a worker: scan → songs; load_beatmap, load_audio"},
    {"id":"nkjad3sq2de","fromNode":"n41vqgx2ck5","fromSide":"bottom","toNode":"nzmsq1tjvb5","toSide":"right","toEnd":"arrow","label":"game_options()"},
    {"id":"nm6gbsczk42","fromNode":"nc58hp6m3d0","fromSide":"bottom","toNode":"nn751n335ck","toSide":"top","toEnd":"arrow","label":"song begins / ends"},
    {"id":"nmas2n8trrr","fromNode":"ndxqp4znmhj","fromSide":"bottom","toNode":"nv1qggq68qs","toSide":"top","toEnd":"arrow","label":"targets"},
    {"id":"nmv283tev0m","fromNode":"n41vqgx2ck5","fromSide":"bottom","toNode":"ndxqp4znmhj","toSide":"top","toEnd":"arrow","label":"drive(head, left, right)"},
    {"id":"nn1f6r9myse","fromNode":"n41vqgx2ck5","fromSide":"left","toNode":"nfqcje496vt","toSide":"top","toEnd":"arrow","label":"Scores.record(result)"},
    {"id":"nqh5fez2h9s","fromNode":"nxyy4e2rq0n","fromSide":"bottom","toNode":"nyntcfret0r","toSide":"top","toEnd":"arrow","label":"downloaded song folder"},
    {"id":"nsf2psprmg5","fromNode":"naa1900zz97","fromSide":"bottom","toNode":"nqkvbq5wjga","toSide":"top","toEnd":"arrow","label":"Unity bundle → kenbu-import"},
    {"id":"nth8tx1acs9","fromNode":"nrvmbnrf4ky","fromSide":"right","toNode":"nc58hp6m3d0","toSide":"right","toEnd":"arrow","label":"grip poses → blades"},
    {"id":"nw20ycv7c31","fromNode":"nrvmbnrf4ky","fromSide":"bottom","toNode":"n41vqgx2ck5","toSide":"top","toEnd":"arrow","label":"menu_pressed, focus_lost / gained"},
    {"id":"nwrmgysk16m","fromNode":"nax9800emj8","fromSide":"bottom","toNode":"ndxqp4znmhj","toSide":"top","toEnd":"arrow","label":"model + Dynamic Bones"}
  ],
  "ink": []
}
```
