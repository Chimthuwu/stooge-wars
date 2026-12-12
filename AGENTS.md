# Working on Stooge Wars: current state and rules

This is the source of truth for the current state. Where an older document disagrees, this one wins:

- `PLAN-SKYWORLD.md` and `to-do.md` are largely history.
- `OPEN_WORLD_DESIGN.md` is the owner's direction for the open world.

## Where the work is

- **Branches:** `main` and `city-recovery` are at the same commit. The old hand-built city (`sky/city_moon.gd`) is gone from both.
  - Check `git status` before editing. Never reset, clean, stash or overwrite someone's uncommitted changes.
  - Don't merge, rebase, push to `main`, publish or deploy unless the owner asks.
- **Engine:** Godot 4.7, GDScript, Compatibility renderer. Entry point: `Main.tscn` → `game.gd`.

## The two modes

### Arena Match

- Ten maps: `arena_builder.gd`, `deadhall_level.gd`, `extra_levels.gd` and `ut_levels.gd`.
- Guns are unlimited. Arenas put out no ammo boxes.
- Keep arena work separate from the open world.
- **The three UT-inspired arenas are original maps.** Don't rebuild them as copies of the Unreal Tournament levels: no copying their floor plans or item tables.

### Open World: City to Moon (the only open world)

- `sky/city_world.gd` extends `sky/tower_city.gd`: the bounded Tower City generator.
- Layout:
  - A dense core (rings 0–3).
  - A transition ring (to ring 6). Only railway-corridor blocks keep towers past it.
  - A skyline silhouette beyond.
- Halls: up to 60% of eligible core towers. Current seed: 36 core towers, 15 halls.
- Transport:
  - Two highway loops at 548 m and 572 m (`sky/highways.gd`), with traffic you can take over.
  - A car bay on loop 1.
  - A two-station train at 492 m (`sky/city_train.gd`).
- Five landmarks: Giza, Eiffel, Big Ben, Needle, Colosseum.
- **Tree Park** (`park_*` in `city_world.gd`):
  - 2×2 blocks at `PARK = (3, -1)`. The trunk rises from 380 m to 700 m.
  - A 169-tread spiral, boughs and leaves.
  - Radial bridges from neighbouring roofs onto landing rings, which are left open where the spiral passes through.
  - Railgun on the crown, health halfway up.
- Paths are on at 16% (`path_chance() == 0.16`).
- Not present:
  - No hostiles (`hostile() == false`); `sky/critters.gd` is kept for later.
  - No NPCs or crowd: `city_crowd.gd` was deleted.
  - No space chapter (`uses_space() == false`).
- Kept from before:
  - The direct moon climb from the home roof (600 m).
  - The Depths: platform 0, the Black Gate at −666, Hell from −800.
- Pickups:
  - Open-world guns have limited ammo. The rifle never runs out.
  - `ammo` tops up every limited gun you hold, and stays put when they're all full.
  - `energy` is its own pickup kind.
  - An unknown kind logs a warning and isn't taken.

## Rules

- World generation stays deterministic: seed every random number generator from position or IDs.
- Don't turn on enemies across the whole city. Combat goes in deliberate challenge spaces first (see `OPEN_WORLD_DESIGN.md`).
- Don't raise path density without measuring first.
- Only one person or agent at a time edits `game.gd`, `sky/base.gd`, `sky/tower_city.gd`, `sky/city_world.gd` or `sky/paths.gd`. They form connected runtime contracts.
- Don't recreate other games' levels, characters, art or music. SkyJump3D is the owner's own project and is fine to follow.

## Tests: what they prove

Run them all with `bash tools/run_tests.sh`: it exits 1 if any strict test fails.

**Strict tests.** Each prints `CHECK PASS` / `CHECK FAIL`, then `RESULT <name> passed=N failed=M`. Each exits **1** on a failed check, a failed prerequisite, a timeout or when nothing ran. `FORCE_FAIL=1` adds a deliberate failure, to prove the exit code (proved for all of them).

| Script | Kind | What it proves |
|---|---|---|
| `tools/park_climb.gd` | natural input | For every roof bridge: start on the roof and walk in onto the landing. Walk round the lowest landing, climb the spiral tread by tread to the crown, get onto the crown. Walk out from every landing onto its roof. The player is only ever placed on a roof (way in) or a landing (way out). |
| `tools/city_probe.gd` | system probe (teleports) | World composition, ring bounds, moon climb, landmarks, highway traffic. Bay car drive, hijack, train ride between stations, descent pad, moon. It does **not** prove a player can reach these things. |
| `tools/highway_drive.gd` | probe (drives the car directly) | A full lap of each loop with and against the traffic, within 150 s. |
| `tools/pickup_check.gd` | logic | Every pickup kind's effect. Ammo refill amount and cap for every limited gun. Unknown kinds. No ammo boxes in arenas. |
| `tools/weapon_check.gd` | logic | Every gun damages a bot; every arena puts out guns. |
| `tools/portal_gun_check.gd` | logic | Portal gun pickup, left and right placement, replacement, reset. |
| `tools/fred_check.gd` | logic | Fred's launcher is offered somewhere, fires, and the grenade bounces past 90 times and goes off before 300 s. |
| `tools/ut_check.gd` | static | UT-inspired arena geometry: support, headroom, nav graph. It only sees box collision shapes, and a connected nav graph doesn't prove every edge is walkable. |
| `tools/ut_play.gd` | bots in arenas | Bots spawn, each moves at least 5 m and is never still for 20 s; the teleport pad reaches its target. The pad probe teleports the player. Pass `-- high` for a diagnostic run with no movement gates. |

**Diagnostics (no pass/fail):** `city_perf` (start-area FPS only), `city_shot`, `gun_shot`, `ut_shot`, `map`, `city_map`, `train_probe` (teleports into a carriage).

Run one: `godot --headless --path . --script res://tools/<name>.gd`. A test that builds an arena sets `arena_choice` itself: the settings file remembers the last mode played.

**Car tests run in `_physics_process`.** Called from `_process`, `move_and_slide()` uses the frame time instead of the physics step, so distances depend on machine load. Never drive vehicles from `_process` in a test.

### Not yet tested by natural input

- Walking from the home roof to the Tree Park or a hall.
- Going through a hall's floors.
- Boarding the train through its doors.
- Entering the car bay on foot.
- Reaching the descent pad.
- The moon climb.

There's no multi-scene performance baseline yet. The only measurement is `tools/city_perf.gd`'s short start-area run: 42 fps on the desktop build, and the web build hasn't been measured.

## Publishing (only when the owner asks)

1. Build from a clean worktree of the commit, with `music/` copied in.
2. Windows:
   - Export to `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe`. The desktop shortcut `Stooge Wars.lnk` points there.
   - Zip the exe as `StoogeWars/StoogeWars.exe` into `StoogeWars-windows.zip`.
   - Run `gh release create build-<sha> <zip> --target <full sha> --latest`. That release feeds the stooj-wars download page.
3. Web:
   - Export to `<builds>/web`.
   - Run `node server/publish-web.js <builds>/web`.
   - Run `npx wrangler@4 pages deploy <builds>/web --project-name stooge-wars --branch main`.
