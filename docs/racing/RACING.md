# Racing

A circuit race in the arena vehicles, alone against computer drivers or in a room. Menu: RACING under SINGLEPLAYER or MULTIPLAYER, then pick a TRACK (the host picks in a room).

| Track | Map | Lap | Character |
|---|---|---|---|
| METROPOLITAN | Redline City | 2.5 km | South boulevard, avenue, centre, north streets |
| EXPRESSWAY | Redline City | 2.8 km | Elevated road round three sides, down through the tunnel |
| TECHNICAL | Redline City | 1.6 km | Hairpins, chicane, overpass |
| PARK LOOP | Jurassic Island | 2.9 km | Main straight, rock gallery, bridge, dock, power station |
| WANGAN | Midnight Interchange | 2.3 km | Night expressway: two long straights, the east S, the Kaze tunnel |
| TOUGE | Midnight Interchange | 2.6 km | Hairpins up the pass, the Yama summit tunnel, down past the village |
| MIDNIGHT GRAND | Midnight Interchange | 3.6 km | Mountain, depot, ramp, expressway and tunnel in one lap |

`tools/midnight_check.gd` covers the Midnight Interchange circuits; the map's plan is `vault/midnight_plan.gd` (see AGENTS.md).

## Where it lives

| File | What it holds | Needs a scene? |
|---|---|---|
| `racing/track.gd` | A closed line measured in metres: position, direction, bends, speed profile | No |
| `racing/state.gd` | Checkpoints, laps, times, places, recovery points | No |
| `racing/driver.gd` | The computer drivers and the difficulty levels | A vehicle only |
| `racing/circuits.gd` | The list of tracks: map, name, racing line and the side roads a race closes | No |
| `racing/jurassic_circuit.gd` | Which island roads make the lap, the corners and two detours | Terrain only |
| `vault/redline_plan.gd` | Redline City's roads as data: the district is poured from them and the circuits drive the same points | No |
| `racing/dressing.gd` | Tarmac, kerbs, boards, gantry, checkpoint lamps, kicker, barriers | Yes |
| `racing/director.gd` | Runs a race: grid, countdown, rules, recovery, pickups, weapons, room sync | Yes |
| `racing/hud.gd` | The race HUD | Yes |

Another track is an entry in `racing/circuits.gd`: a map index and a way to make its line (`Track.build_path` takes any closed line with heights).

## Redline City

`vault/redline_city.gd`, built as it loads. The three circuits share one road network; a street a race does not use is barred at its mouth, and the three alleys in `Plan.SHORTCUTS` are left open. Three stub roads end in shut gates at the district's edge, for joining to whatever comes next. As an arena it has its own cars, flight, guns, people and ambient traffic. Its weather profile (`weather/forecast.gd`) sets a coarser roof map so it covers the whole district.

## Rules

- Checkpoints every 150 m, in order. A gate counts only when driven through, so cutting across earns nothing.
- Places are laps, then checkpoints, then distance along the lap.
- First finisher starts a 45 s clock for everyone else.
- **Flight is off** (`arena_vehicles.gd`, `no_flight`, enforced inside `drive()`). Drifting, boost and jumps are unchanged.
- The use key puts you back on the road: a 2 s wait, from the last checkpoint you took, never further on. Wrecked cars come back the same way after 3.5 s. Nobody is eliminated.
- Island pickups, traffic and weapons are put away until the race ends. Animals stay where they are and can be run down; they do not hunt racers.

## Combat racing

Every race is a combat race: a nose cannon (fire), rockets (right click, three per pickup, six held), boost cells, a 6 s shield and a repair. Computer racers use the same weapons. There is no unarmed rule set. A vehicle drives, collides, rams and runs people over exactly as it does in an arena; the race only holds it on the grid and keeps it off the air.

## Rooms

The host runs the grid, clock, checkpoints, recoveries, pickups and damage; each machine drives its own car. Messages use the relay's existing `ia` and `ih` types with a `race` field, and the room's mode is `iv` = 2, so the server did not change. If the host leaves, the race restarts from the grid under the new one. Somebody joining mid-race waits for the next.

## Checks

- `tools/race_check.gd` (in `run_tests.sh`): rules, then a whole combat race with computer drivers, restart, cleanup, flight back on afterwards.
- `python tools/race_room_check.py`: two headless games through a local copy of the relay. Needs Python `websockets`, so it is not in `run_tests.sh`.
- `tools/redline_check.gd` (in `run_tests.sh`): the three circuits are clear and whole, computer drivers finish each, the shortcuts are open, the landmarks can be walked into, and arena play has nothing of the race in it.
- `TRACK=1 python tools/race_room_check.py` runs the two-player check on a Redline track (0 to 3; default 3, the park).
- `tools/redline_shot.gd`: Redline City pictures, windowed (`--screen 1`).
- `tools/race_shot.gd`: pictures, windowed (`--screen 1`), `-- <folder> car|bike`.

## Not done

- Only the two existing hulls (car and bike).
- The Redline circuits have been driven by computer drivers, not by a person.
- Most Redline rooftops are reached by grapple or flight; only the car park, the tower plinth and the expressway have a way up on foot or by road.
- Never played over the real relay or between two real computers.
- Computer drivers follow the line with a lane each; they avoid cars ahead but do not block or defend.
