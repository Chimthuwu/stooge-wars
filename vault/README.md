# Nostalgia Vault

Choose Singleplayer, Arena, then Nostalgia Vault in Collection. The selector previews five arenas. Start Match commits the choice and builds the arena. Multiplayer hosts can browse while guests wait for the host to start. Catalog version 8 is required on every client.

| Arena | Route to try |
|---|---|
| Orbital Siege | Cross the trench, ride the freight lift or take the gallery to the broadcast hall. The service arm holds a sniper above a health pickup. |
| Polygon Kingdom | Walk the orchard switchback to the bells. Ring all three in one life and look behind the telescope. |
| Kickflip District | Take a bike into the pool, drive up the transition and aim the launch ramp at the stage. |
| Neon Shores | Follow the coastal road to the ferry jump or take the raised bypass. Explore the club behind the pink sign. |
| Fogbound | Find the shuttered arcade, motel and ferry hall. Compare the forecasts when the match clock crosses a 30-second boundary. |

Graphics options apply next match. Choose Modern, Soft 64, CRT or Low-Res 3D, then customize individual effects. Online play disables scenery displacement, UV distortion, coarse pixelation and extra fog, reduces screen effects and limits the additional resolution reduction. HUD and menus stay separate. Lo-fi sound lowers the pitch of the map loops.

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

The room check uses two local clients, Python websockets 16 and a loopback relay. It exercises lobby selection, commit, five switches, restart, late join and a v6 mismatch. It does not test production network latency or host migration. The visual check drives a car and bike on both road maps and writes flashlight and filter captures under .godot.

## Local performance sample

RX 6600, Compatibility, 1920 by 1080, three bots, 180 moving frames per visit, concurrent headless tests. Thirty selections caused zero builds. Median selection to draw took 26.4 ms, p95 40.5 ms and worst 149.3 ms. Every start built once. These are in-development measurements before the last Fogbound lighting and route adjustments. Static memory includes the engine and excludes GPU memory.

| Visit | Ready ms | Frame median / p95 ms | Static MB |
|---|---:|---:|---:|
| Orbital Siege | 836 | 16.64 / 17.27 | 130 |
| Polygon Kingdom | 353 | 16.65 / 17.27 | 130 |
| Kickflip District | 452 | 16.66 / 17.26 | 131 |
| Neon Shores | 359 | 16.64 / 17.17 | 131 |
| Fogbound | 417 | 16.66 / 17.21 | 132 |
| Orbital Siege again | 160 | 16.60 / 17.36 | 132 |
| Vice District | 102982 | 17.26 / 54.99 | 1060 |

The single return cycle does not establish leak freedom. Some headless runs report ObjectDB objects at shutdown. Vice District remains slow.

See the [creator guide](creator.md) and [credits](credits.md).
