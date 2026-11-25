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
updated: 2026-11-25T18:12:52.663Z
---

<!-- block 01M89V5WSFEVHRJVJ1X4YYXW2Y -->

```canvas
{
  "id": "01M89V5WRYA5FVGME56ZNG2799",
  "nodes": [
    {"id":"nndewtb71b0","type":"group","x":0,"y":1624,"width":1128,"height":1448,"label":"game/game.gd and game/cutter.gd"},
    {"id":"nrgtmcn3swq","type":"group","x":256,"y":648,"width":960,"height":944,"label":"xr/rig.gd and xr/stream_latency.gd"},
    {"id":"nb2h540nbnb","type":"group","x":136,"y":0,"width":888,"height":528,"label":"ui/settings.gd and main.gd"},
    {"id":"nzmsq1tjvb5","type":"file","x":480,"y":80,"width":240,"height":88,"file":"notes/01M86355RSRAADWFYSJZV2V9CG.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG","seen":"095a69fc9c9c5740"},
    {"id":"n41vqgx2ck5","type":"file","x":760,"y":80,"width":240,"height":88,"file":"notes/01M863555HXD62E52EDZW1TXRC.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"},
    {"id":"nca6kpenq1g","type":"text","x":200,"y":48,"width":240,"height":144,"text":"1 · settings.gd: swing_grace_ms is Automatic (negative) or 0–150 ms; game_options L336-L355 passes it in seconds","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG","seen":"095a69fc9c9c5740"}]},
    {"id":"nxp8axtx97r","type":"text","x":160,"y":256,"width":320,"height":96,"text":"swing_grace < 0 (Automatic)?","shape":"decision"},
    {"id":"nyp0xcz3yxz","type":"text","x":280,"y":416,"width":240,"height":88,"text":"2 · main.gd _start_game L391-L393: swing_grace = rig.input_lag()","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nrvmbnrf4ky","type":"file","x":280,"y":704,"width":240,"height":88,"file":"notes/01M8635557FXZSN2EG71M5KSWJ.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},
    {"id":"ndktb69x2x3","type":"file","x":560,"y":704,"width":240,"height":88,"file":"notes/01M863556RQHNXKYYNFA57QGJ2.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"},
    {"id":"n3rsgm3jcnz","type":"text","x":840,"y":696,"width":240,"height":104,"text":"3 · rig.gd input_lag L108-L112: StreamLatency.lag(XRRuntimeName, read(), now)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nhr0daahwms","type":"text","x":800,"y":864,"width":320,"height":160,"text":"Runtime name begins 'OpenLoop'? (stream_latency.gd lag L23-L27)","shape":"decision"},
    {"id":"ncwqx3hxs50","type":"text","x":536,"y":1120,"width":240,"height":64,"text":"Grace 0: a runtime that renders where it tracks","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nex8874jvrk","type":"text","x":896,"y":1088,"width":240,"height":128,"text":"4 · read L50-L56: $OPENLOOP_LATENCY or ~/Library/Application Support/OpenLoop/latency.json","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"ncnk0weyjk3","type":"text","x":856,"y":1280,"width":320,"height":160,"text":"parse L31-L46: openloop-latency v1, written in the last 5 s, finite?","shape":"decision"},
    {"id":"n89rbhc23s9","type":"text","x":944,"y":1504,"width":240,"height":64,"text":"pose_lag_ms / 1000, at most MAX_LAG 0.15 s","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nkpnh2kdwds","type":"text","x":664,"y":1504,"width":240,"height":64,"text":"OPENLOOP_LAG 0.056 s, measured on a Quest 3","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}]},
    {"id":"nc58hp6m3d0","type":"file","x":24,"y":1720,"width":240,"height":88,"file":"notes/01M8902DJPR9P0WY0J2YPYTD7B.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},
    {"id":"nf5qrfyqdkf","type":"file","x":864,"y":1720,"width":240,"height":88,"file":"notes/01M86354VFR9AXK4BPS7T5BY4C.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},
    {"id":"ntz26202k80","type":"file","x":304,"y":1720,"width":240,"height":88,"file":"notes/01M8635530M3JB4N8GRHJ1CN07.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"},
    {"id":"ne5xwcxc3wh","type":"text","x":584,"y":1672,"width":240,"height":184,"text":"5 · game.gd start L172-L173: cutter.grace = clamp(swing_grace, 0, MAX_GRACE) unless autoplay; the play runs MISS_SECONDS + grace + SETTLE past its last object (L190)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"nkrmqqvt9b7","type":"text","x":544,"y":1920,"width":320,"height":120,"text":"_try_cut L474-L484: grace > 0 and not a bomb?","shape":"decision"},
    {"id":"nxajgjxkdzc","type":"text","x":528,"y":2328,"width":240,"height":64,"text":"Judged once, where the object is","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"nzey9fvyycw","type":"text","x":808,"y":2104,"width":240,"height":128,"text":"6 · copies = ceil(grace·speed / GRACE_SPACING 0.25 m); copy k is taken back by k·grace/copies","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"nrcmspx38x7","type":"text","x":808,"y":2296,"width":240,"height":128,"text":"7 · _cut_at L489-L551 on the rewound copy (a framed one moved back along its flight axis, _enter_frame L581-L605)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"nfafxc90jx5","type":"text","x":784,"y":2488,"width":320,"height":120,"text":"Result WANTED (a good swing that missed this copy)?","shape":"decision"},
    {"id":"n2f7qqr2yk5","type":"text","x":824,"y":2672,"width":240,"height":168,"text":"8 · Cut: scored as usual; pieces fly from where the object is drawn (_hit_origin uses depth at tb, L508). A rewound copy never makes a bad cut (L542).","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"nye3139hphm","type":"text","x":568,"y":2904,"width":240,"height":144,"text":"9 · _judge_misses L975-L993: a miss only after time + 0.15 s + grace; head_in_wall L286-L295 needs both now and grace earlier","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]}
  ],
  "edges": [
    {"id":"n0vym3v81mv","fromNode":"ncnk0weyjk3","fromSide":"bottom","toNode":"nkpnh2kdwds","toSide":"top","toEnd":"arrow","label":"no"},
    {"id":"n1yx5m81e76","fromNode":"nyp0xcz3yxz","fromSide":"bottom","toNode":"n3rsgm3jcnz","toSide":"top","toEnd":"arrow"},
    {"id":"n293c3hygkd","fromNode":"nxp8axtx97r","fromSide":"bottom","toNode":"nyp0xcz3yxz","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"n49bcjv02qq","fromNode":"ncnk0weyjk3","fromSide":"bottom","toNode":"n89rbhc23s9","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"n6nmjwnkr18","fromNode":"nkpnh2kdwds","fromSide":"bottom","toNode":"ne5xwcxc3wh","toSide":"top","toEnd":"arrow"},
    {"id":"na5bsp2j4vr","fromNode":"ne5xwcxc3wh","fromSide":"bottom","toNode":"nkrmqqvt9b7","toSide":"top","toEnd":"arrow"},
    {"id":"nahzwe4rvds","fromNode":"nxajgjxkdzc","fromSide":"bottom","toNode":"nye3139hphm","toSide":"top","toEnd":"arrow"},
    {"id":"nbynw4d9qgg","fromNode":"ncwqx3hxs50","fromSide":"bottom","toNode":"ne5xwcxc3wh","toSide":"left","toEnd":"arrow"},
    {"id":"nc5ycttmy4p","fromNode":"nfafxc90jx5","fromSide":"right","toNode":"nrcmspx38x7","toSide":"right","toEnd":"arrow","label":"yes · next copy back","stroke":"dashed"},
    {"id":"nd6e97tmm3g","fromNode":"n3rsgm3jcnz","fromSide":"bottom","toNode":"nhr0daahwms","toSide":"top","toEnd":"arrow"},
    {"id":"ndyeksthvcq","fromNode":"n89rbhc23s9","fromSide":"bottom","toNode":"ne5xwcxc3wh","toSide":"top","toEnd":"arrow"},
    {"id":"ngjt9j5pq5e","fromNode":"nxp8axtx97r","fromSide":"bottom","toNode":"ne5xwcxc3wh","toSide":"top","toEnd":"arrow","label":"no · the value set by hand"},
    {"id":"ngx7zvnz15j","fromNode":"nca6kpenq1g","fromSide":"bottom","toNode":"nxp8axtx97r","toSide":"top","toEnd":"arrow"},
    {"id":"nmpzhh6vcaj","fromNode":"nzey9fvyycw","fromSide":"bottom","toNode":"nrcmspx38x7","toSide":"top","toEnd":"arrow"},
    {"id":"nn1ftv7rn39","fromNode":"nkrmqqvt9b7","fromSide":"bottom","toNode":"nxajgjxkdzc","toSide":"top","toEnd":"arrow","label":"no"},
    {"id":"npbjdgnb74h","fromNode":"nhr0daahwms","fromSide":"bottom","toNode":"ncwqx3hxs50","toSide":"top","toEnd":"arrow","label":"no"},
    {"id":"nrydvdbtqtn","fromNode":"nfafxc90jx5","fromSide":"bottom","toNode":"n2f7qqr2yk5","toSide":"top","toEnd":"arrow","label":"no · cut"},
    {"id":"nt888k9a6nc","fromNode":"nex8874jvrk","fromSide":"bottom","toNode":"ncnk0weyjk3","toSide":"top","toEnd":"arrow"},
    {"id":"nvceze2xr9h","fromNode":"nhr0daahwms","fromSide":"bottom","toNode":"nex8874jvrk","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"nxrbj3kk3fv","fromNode":"nrcmspx38x7","fromSide":"bottom","toNode":"nfafxc90jx5","toSide":"top","toEnd":"arrow"},
    {"id":"nyhtpqje3tk","fromNode":"nkrmqqvt9b7","fromSide":"bottom","toNode":"nzey9fvyycw","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"nz0bvdc712t","fromNode":"n2f7qqr2yk5","fromSide":"bottom","toNode":"nye3139hphm","toSide":"top","toEnd":"arrow"}
  ],
  "ink": []
}
```
