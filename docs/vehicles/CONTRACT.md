# Arena vehicles and large maps — integration contract

Branch `arena/vehicles`, worktree `Z:\github\stooge-vehicles`. Godot 4.7, GDScript, Compatibility renderer.
This file is the agreement between the parallel workstreams. Change it only through the lead integrator.

## File ownership (exclusive)

| Stream | Owns | Must not edit |
|---|---|---|
| Lead integrator | `game.gd`, `mp.gd`, `bot.gd`, `hud.gd`, `menu.gd`, `settings.gd`, `map_catalog.gd`, `server/worker.js`, `tools/run_tests.sh`, `AGENTS.md`, `tools/match_rules_check.gd` | — |
| Vehicles | `arena_vehicles.gd`, `tools/vehicle_check.gd`, `tools/vehicle_shot.gd` | everything else |
| Quarry | `quarry_expanse.gd`, `tools/quarry_shot.gd` | everything else |
| Second map | `dustbowl_divide.gd`, `tools/dustbowl_shot.gd` | everything else |

Read anything. If you need a change in a file you do not own, write it down in your final report
(exact function and lines) — the lead applies it. Do not commit; the lead commits.

## Map contract (Quarry, Second map)

A map is one static builder: `static func build(root: Node3D) -> Dictionary` (preload the file, no
`class_name`). It returns the same `arena_info` keys the existing arenas return (see
`extra_levels.gd::build_quarry` and `build_yard` for the full set, and `AGENTS.md` "Per-arena metadata"):

- `player_spawn`, `bot_spawn`, `spawn_points` (≥ 12, spread so nobody spawns in sight of a vehicle lane exit
  or on top of another spawn), `gravity` 15, `jump` 7.6, `air_jump` 7.6, `dodge_*`, `jump_pads` (may be
  empty), `ramps` (every walkable flight, registered at the heights it is built at, ≤ 25°, `APRON`
  buried, see AGENTS.md "Ramp standards"), `pickups`, `weapon_spots` (≥ 16), `portal_spot`,
  `nav_nodes`, `nav_edges` (infantry graph, connected), `nav_reach`, `nav_replan`, `bot_speed`,
  `bot_strafe_speed`, `void_y` (below every playable surface).

Plus the vehicle keys:

- `vehicle_spawns`: `[{"kind": "car" | "bike", "pos": Vector3 (a point on the ground), "yaw": float}]`.
  Ground must be level (≤ 5°) and clear for 6 × 8 m round each car, 3 × 5 m round each bike.
- `vehicle_nodes`: `{String: Vector3}` and `vehicle_edges`: `[[a, b], …]` — the drivable lane graph,
  connected. Every edge: straight-line drivable, gradient ≤ 20°, ≥ 8 m clear width, ≥ 5 m headroom,
  no step higher than 0.35 m. Every vehicle spawn is within 12 m of a lane node.
- `vehicle_respawn`: seconds (default 20).
- `large`: `true` (tells bots and the HUD this is a vehicle map).

Scale: Stone Quarry about 350–450 m across; the second map 400–600 m. Not an enlarged floor: elevation,
pits, structures, tunnels, bridges, interior rooms, cover, grapple anchors (`ArenaBuilder.add_grapple_box`),
infantry shortcuts vehicles cannot follow, places infantry can fight vehicles from.

Performance budget (RX 6600 class, 1280×720): ≤ 450 draw calls from any spawn, ≤ 1500 collision
shapes. Merge static decoration (`ArenaBuilder.join_details`, `join_tiles`, or build ArrayMesh/
SurfaceTool batches per material). Terrain may be a `HeightMapShape3D` + one or a few meshes.
The watching eye (`watchers.gd`) is placed by the game; give it walls to watch from.

Never hard-code a map index. The lead adds the catalog entry and the dispatch line in `game.gd`.

## Vehicle contract (`arena_vehicles.gd`)

```gdscript
extends Node3D            # the manager; the lead adds it under arena_root when arena_info has vehicle_spawns
const CAR := "car"
const BIKE := "bike"

func setup(game, info: Dictionary) -> void      # reads info.vehicle_spawns, info.vehicle_respawn
func all() -> Array                              # every HoverVehicle (alive or wrecked)
func by_id(vid: int)                             # HoverVehicle or null; vid = index in vehicle_spawns, stable on every machine
func nearest_seat(at: Vector3, reach := 4.0) -> Dictionary   # {"vehicle": v, "seat": i} for the closest free seat of a live vehicle, {} if none
func seat_of(fighter: int) -> Array              # [vid, seat] or []
func occupy(vid: int, seat: int, fighter: int) -> bool   # false if taken, wrecked or out of range of seats
func vacate(fighter: int) -> void
func occupancy() -> Array                        # [[vid, seat, fighter], …] — the whole table, for the network
func set_occupancy(list: Array) -> void          # replaces the table (a client applying the host's)
func clear() -> void                             # empties every seat (restart, map change)
signal destroyed(vid: int, by: int, occupants: Array)   # occupants = fighter ids that were in it
signal respawned(vid: int)
```

`HoverVehicle` (inner class or second preloaded script, the vehicle stream decides) — a `CharacterBody3D`
in group `"arena_vehicle"`, collision layer 1, mask 1:

```gdscript
var vid: int
var kind: String
var seats: Array          # [{"local": Vector3, "driver": bool, "occupant": int}] car: 3 (0 = driver), bike: 1
var health: float
var max_health: float     # car 450, bike 200
var alive: bool
var local_control: bool   # true on the machine simulating it (its driver's, or the host's when empty)

func drive(delta: float, input: Vector2, boost: bool, brake: bool) -> void   # driver input; input = Input.get_vector(left, right, forward, back)
func coast(delta: float) -> void                  # no driver: settle and slow down
func speed() -> float                             # signed forward speed, m/s
func seat_transform(seat: int) -> Transform3D     # global; where the occupant's feet/hips go
func eye(seat: int) -> Vector3                    # global camera point for first person in that seat
func chase_point(seat: int) -> Vector3            # global third-person camera point (behind, above)
func safe_exit(seat: int) -> Vector3              # global standing point (feet) or Vector3.INF
func damage(amount: float, by: int, at: Vector3) -> void   # local health; the lead routes network authority
func wreck(by: int) -> void                       # explode now (health to 0), emits manager.destroyed
func revive(at: Transform3D) -> void              # back to full health at a transform
func recover() -> void                            # upright and lifted clear when overturned or stuck
func net_state() -> Array                         # compact snapshot: [pos(3), quat(4), vel(3), health]
func apply_net_state(state: Array, stamp_s: float) -> void   # remote copy: buffer + interpolate, never simulate
static func pose_seated(parts: Dictionary, bike: bool) -> void   # puts a Fighter rig (fighter.gd parts) in a seated/riding pose
```

Physics rules: runs only in `_physics_process` (fixed step), never reads frame time. Hover is ground
following, not flight: several downward probes find the ground under the hull; a spring–damper holds
ride height (car ≈ 0.7 m, bike ≈ 0.55 m); the hull aligns to the averaged ground normal; banking on
turns; with no ground under the probes it falls under gravity (no thrust upward, ever). Arcade
steering, acceleration, braking, reverse, boost (limited, recharging), collision response that loses
speed on square hits and slides on glancing ones (see `sky/city_vehicles.gd::Drive._roll`). Car: heavier,
max ≈ 34 m/s, boost ≈ 44. Bike: max ≈ 40 m/s, boost ≈ 50, much tighter turn, leans. Climbs 20° lanes at
speed. Overturned (up·Y < 0.3) for 2 s or stuck (throttle held, < 1 m/s, 3 s) → `recover()`.

Looks: original designs. Car: retro-1980s wedge sports car — brushed stainless panels, angled flat
facets, gull-wing door lines, louvred rear window, glowing hover pads under the four corners, a rear
thrust light bar. Bike: narrow futuristic hover bike — long nose, a single forward and rear hover
pad with animated glow, handlebars, exposed rider. Damage feedback: sparks/smoke at < 50 %, fire at
< 25 %, an explosion and a burnt wreck on destruction (wreck stays a few seconds, then hides until
respawn). Built from a handful of merged meshes per vehicle (≤ 6 draw calls each).

Occupants: the lead places fighter bodies at `seat_transform()` and calls `pose_seated()`. Car
occupants are protected (their bodies leave collision; shots hit the car). The bike rider is exposed.
Car seat 0 = driver, 1 = front passenger, 2 = rear gunner (both passengers keep their weapons).

## Network contract (lead implements in `mp.gd`)

Host-authoritative occupancy and health; the driver simulates its vehicle (as each player simulates
themselves). Messages: `ve` enter request `{v, s}` → host → `vo` occupancy table `{l}` broadcast; `vl`
leave request; `vt` transform `{v, st, ms}` from the simulating machine at 20 Hz; `vh` hit `{v, d, by}`
→ host; `vd` health `{v, h}`; `vx` destroyed `{v, by, o}`; `vr` respawned `{v}`; late joiners get `vsync`.
Every message carries the map index `a` and catalog `cv`, and is dropped when they do not match.
