# Rideable railways (`rail/`)

A train here is a real, walk-through object on a schedule, not a prop on a timer. Two kinds exist:

- **`rail/train.gd`** (new): a rigid three-car consist as ONE `AnimatableBody3D` on a straight X line. Used by Neon Shores (Bayside line) and Kickflip District (Canal Line).
- **`transit.gd`** (older shuttle): Vice's metro and Lowline's cellar shuttle. They keep their own schedule, doors and commuters; Lowline's carriage is brought up to standard by `rail/fitout.gd`.

## How a train runs

- **The schedule is a pure function of `game.mp.match_clock`.** Every machine in a room runs the same train with nothing sent. Out-and-back: turnaround, stops (rest `dwell`), turnaround, back. Each leg is a trapezoid of constant acceleration (`accel`) up to `vmax` and back down; the rest at a stop is exact (the train stops on its platform mark to 0.0000 m).
- Doors open about 1 s after arrival and the closing chime plays about 3.6 s before departure; they are shut at least 2 s before it moves. Only the platform side opens (`stops[i].side`).
- **Riders are carried by hand.** The player has `platform_floor_layers = 0`, so each machine shifts the bodies it owns (player, bots) that are inside the carriage by the train's step each tick. No sliding, no jitter (measured: 0.000 m over a full ride).
- `body.sync_to_physics = false`, so position and collision update on the same tick.

## Sitting (`rail/seating.gd`)

Shared by both kinds. The use key beside a free seat sits you; the body is held on the seat every tick, crouched, with collision off. Jump, crouch, use, or moving stands you up. If anything else moves you off the seat (a respawn, a teleport, a car) you are simply let go where you are. Dying seated is covered by `rail_check`.

## Files

| File | What |
|---|---|
| `train.gd` | timetable, state(t), carry, doors, boards, announcements, audio |
| `car.gd` | one carriage and its interior; seats, straps, route map, displays, ads, cab, gangways, nose |
| `station.gd` | track and buffers; platform fit-out (edge, safety line, canopy, benches, ticket machines, live NEXT TRAIN, timetable, route map, ads, vending, gates, optional maintenance room) |
| `lines.gd` | per-map line config (`NEON`, `KICKFLIP`) and `install()` |
| `sound.gd` | synthesized motor, track, chime, jingle, squeal. No files. |
| `seating.gd` | sitting |
| `fitout.gd` | brings a `transit.gd` carriage up to standard |

## Lines

- **Neon Shores, BAYSIDE** (`LINES.neon`): the coastal monorail on the seafront viaduct, y 25, z -157.3, turnarounds at ±238. Stops at the existing Bayside platform (served by its stair tower). White, teal and pink.
- **Kickflip District, CANAL LINE** (`LINES.kickflip`): the elevated commuter line, y 23, z 134, tower portal to tower portal. Stops at KICKFLIP, x 20, with no way up on foot (the 52 m flight and the guns on the platform were removed at the owner's request; `_station` keeps only the back wall). Warm cream and orange, worn.
- **Lowline cellar shuttle**: the older `transit.gd` carriage, now with straps, adverts, route strip, displays, emergency kit, grime, 8 seats and sound.
- **Vice metro**: unchanged (already fitted out by `vice_subway.gd`, with chimes and boards).
- **Not built**: Redline City commuter line, Midnight Interchange regional railway (its decorative convoy still runs; `vault/midnight_city.gd` was being rewritten by another agent), Jurassic Island monorail. A map needs a straight X corridor with a platform strip beside the track; add a config to `lines.gd`, a platform and an entrance, and call `Rail.install(self, game, key)` from the map's live script.

## Adding a line

1. Add a config to `lines.gd` (`y`, `z`, `turn`, optional `track` extents, `stops`, `style`, `station`).
2. Build the platform's solid floor and a way up on the map; the `station` spec only decorates. Canopy posts are placed between the doors (a car's doors are at ±4.8, ±11.2, ±20.8 of the stop mark).
3. `Rail.install(self, game, "key")` in the live script and remove any decorative convoy on that track.
4. Add the line to `rail_check.gd`'s `LINES`.

## Checks

`tools/rail_check.gd` (strict; runs every line, or `LINE=neon|kickflip|lowline`): timetable continuity, acceleration bound, exact stops, doors only at rest, repeat, track limits, structure (cars, doors, seats, displays, shapes), boarding through an open door, a full out-and-back ride without sliding, sitting and standing at speed, a closed door keeps you out, the far side stays shut, death while seated, freed with its map. 87 checks.
The Kickflip station has no stairs (owner's call: the Canal Line is scenery); its platform is only reachable by grapple or flight. `tools/lowline_transit_check.gd` and `tools/commute_check.gd` still pass.
