# Nostalgia Vault

Choose Singleplayer, Arena, then Nostalgia Vault in Collection. The selector previews four arenas. Start Match commits the choice and builds the arena. Multiplayer hosts can browse while guests wait for the host to start. Catalog version 9 is required on every client.

| Arena | Route to try |
|---|---|
| Orbital Siege | Cross the trench, ride the freight lift or take the gallery to the broadcast hall. The service arm holds a sniper above a health pickup. |
| Kickflip District | Drop into the drained pool under the freight line, launch over the stage and take the second garage approach. Look back at the outfalls. |
| Neon Shores | Follow the evacuation signs through the port checkpoint. Climb from the club to the aquarium crossing between the hotels. |
| Fogbound | Cross the motel through the connecting doors or take the roof. Follow the signal room ramp to the ferry terminal. At 30 seconds, compare the forecasts and look out over the lake. |

The ferry and trains are scenery outside the main routes. The ferry crosses every minute on the match clock. The passenger appears between seconds 30 and 50.

Regenerate the three panoramas with `godot --headless --path . --script res://tools/vault_skies.gd`, then run `godot --headless --path . --import`.

Press F8 during play to cycle Modern, Soft 64, CRT and Low-Res 3D on any arena. The choice takes effect immediately and is saved. Rebind Cycle Retro Profile in Controls. Graphics options let you customize individual effects. Scenery warping and lo-fi ambience use the Vault maps? imported surfaces and sounds. Online play disables scenery displacement, UV distortion, coarse pixelation and extra fog, reduces screen effects and limits the additional resolution reduction. HUD and menus stay separate. Lo-fi sound lowers the pitch of the map loops.

## Repeatable checks

Use a disposable APPDATA profile. Run from the project root with Godot 4.7.2.

```sh
godot --headless --fixed-fps 60 --path . --script res://tools/vault_check.gd
godot --headless --fixed-fps 60 --path . --script res://tools/arena_check.gd -- vault
godot --headless --fixed-fps 60 --path . --script res://tools/ramp_check.gd -- vault
godot --windowed --path . --script res://tools/vault_visual.gd
godot --windowed --resolution 1920x1080 --path . --script res://tools/vault_perf.gd -- vault
python tools/vault_room_check.py
```

The room check uses two local clients, Python websockets 16 and a loopback relay. It exercises lobby selection, commit, four switches, restart, late join and a v6 mismatch. It does not test production network latency or host migration. The visual check drives a car and bike on both road maps and writes flashlight and filter captures under .godot.

## Current v9 performance sample

RX 6600, Compatibility, 1920 by 1080, three bots, 180 moving frames per visit. This run includes the Fogbound relighting and the Kickflip/Neon street dressing. Static memory includes the engine and excludes GPU memory. Selection-to-draw percentiles are median / p95 / p99 / worst; frame columns use the same ordering.

Thirty selections caused **zero gameplay builds**: 27.5 / 47.8 / 224.9 / 224.9 ms (p95 under the 100 ms target). A separate instrumented match-load trace confirmed **one committed arena build per load**, including a return to Orbital Siege. The five Vault visits below grew static memory by about 1 MB before the later Vice visit; that is not enough to establish leak freedom.

| Visit | Ready / first draw ms | Frame median / p95 / p99 / worst ms | Draw calls | Static MB |
|---|---:|---:|---:|---:|
| Orbital Siege | 803 / 18 | 16.65 / 18.91 / 19.49 / 19.72 | 119 | 134 |
| Kickflip District | 563 / 2 | 16.66 / 17.82 / 18.61 / 19.24 | 217 | 137 |
| Neon Shores | 432 / 3 | 16.64 / 19.16 / 20.11 / 20.48 | 267 | 137 |
| Fogbound | 326 / 4 | 16.68 / 18.05 / 18.63 / 160.34 | 223 | 138 |
| Orbital Siege again | 183 / 4 | 16.72 / 17.71 / 18.35 / 19.11 | 141 | 135 |
| Vice District | 109386 / 11 | 30.01 / 60.05 / 129.98 / 201.15 | 567 | 1063 |

The Vault maps sit near 60 fps but their p95 frame time is above the strict 16.7 ms target. Fogbound had one 160 ms outlier; Vice District remains a separate, severe loading and runtime problem. A rendered vehicle/flashlight pass moved both car and bike on Kickflip and Neon, and measured 2.93 ms first flashlight, 3.50 ms off and 5.04 ms repeat activation. Checks: 52 arena checks, 57 ramp checks, 16 bot checks, 35 Vault integration checks, 129 menu checks, 71 weapons-overhaul checks, 55 expanded-weapon checks, 78 vehicle checks, 52 ride checks and the two-client room sweep all passed.

## Historical v8 performance sample

RX 6600, Compatibility, 1920 by 1080, three bots, 180 moving frames per visit, concurrent headless tests. Thirty selections caused zero builds. Median selection to draw took 26.4 ms, p95 40.5 ms and worst 149.3 ms. Every start built once. These are in-development measurements before the last Fogbound lighting and route adjustments. Static memory includes the engine and excludes GPU memory.

| Visit | Ready ms | Frame median / p95 ms | Static MB |
|---|---:|---:|---:|
| Orbital Siege | 836 | 16.64 / 17.27 | 130 |
| Kickflip District | 452 | 16.66 / 17.26 | 131 |
| Neon Shores | 359 | 16.64 / 17.17 | 131 |
| Fogbound | 417 | 16.66 / 17.21 | 132 |
| Orbital Siege again | 160 | 16.60 / 17.36 | 132 |
| Vice District | 102982 | 17.26 / 54.99 | 1060 |

The single return cycle does not establish leak freedom. Some headless runs report ObjectDB objects at shutdown. Vice District remains slow.

See the [creator guide](creator.md) and [credits](credits.md).
