# Racing

A circuit race in the arena vehicles, alone against computer drivers or in a room. Menu: RACING under SINGLEPLAYER or MULTIPLAYER. First track: the PARK LOOP round Jurassic Island (2.9 km, about 80 to 90 s a lap).

## Where it lives

| File | What it holds | Needs a scene? |
|---|---|---|
| `racing/track.gd` | A closed line measured in metres: position, direction, bends, speed profile | No |
| `racing/state.gd` | Checkpoints, laps, times, places, recovery points | No |
| `racing/driver.gd` | The computer drivers and the difficulty levels | A vehicle only |
| `racing/jurassic_circuit.gd` | Which island roads make the lap, the corners and two detours | Terrain only |
| `racing/dressing.gd` | Tarmac, kerbs, boards, gantry, checkpoint lamps, kicker, barriers | Yes |
| `racing/director.gd` | Runs a race: grid, countdown, rules, recovery, pickups, weapons, room sync | Yes |
| `racing/hud.gd` | The race HUD | Yes |

Another track, or a race in the open world, needs a new circuit file and a way to pick it. The director currently assumes Jurassic Island (`game._start_match`, the setup page).

## Rules

- Checkpoints every 150 m, in order. A gate counts only when driven through, so cutting across earns nothing.
- Places are laps, then checkpoints, then distance along the lap.
- First finisher starts a 45 s clock for everyone else.
- **Flight is off** (`arena_vehicles.gd`, `no_flight`, enforced inside `drive()`). Drifting, boost and jumps are unchanged.
- The use key puts you back on the road: a 2 s wait, from the last checkpoint you took, never further on. Wrecked cars come back the same way after 3.5 s. Nobody is eliminated.
- Island pickups, traffic and weapons are put away, and animals near the road are hidden, until the race ends.

## Street and combat

Street race: boost cells only. Combat race adds a nose cannon (fire), rockets (right click, three per pickup, six held), a 6 s shield and a repair. Computer racers use the same weapons.

## Rooms

The host runs the grid, clock, checkpoints, recoveries, pickups and damage; each machine drives its own car. Messages use the relay's existing `ia` and `ih` types with a `race` field, and the room's mode is `iv` = 2, so the server did not change. If the host leaves, the race restarts from the grid under the new one. Somebody joining mid-race waits for the next.

## Checks

- `tools/race_check.gd` (in `run_tests.sh`): rules, then a whole combat race with computer drivers, restart, cleanup, flight back on afterwards.
- `python tools/race_room_check.py`: two headless games through a local copy of the relay. Needs Python `websockets`, so it is not in `run_tests.sh`.
- `tools/race_shot.gd`: pictures, windowed (`--screen 1`), `-- <folder> car|bike`.

## Not done

- One track, and only the two existing hulls (car and bike).
- Never played over the real relay or between two real computers.
- Computer drivers follow the line with a lane each; they avoid cars ahead but do not block or defend.
