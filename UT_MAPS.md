# Unreal Tournament arena reconstructions

Three arenas at the end of the arena list (choices 7, 8 and 9) rebuilt as recognisable,
navigable reconstructions of specific Unreal Tournament maps: **Facing Worlds**, **Deck 16**
and **Phobos**. They use the same `arena_info` contract as every other arena, so map selection,
spawning, weapons, bots, hazards and multiplayer needed no new plumbing.

Everything here is original Stooge Wars geometry, materials and lighting built from the
project's own `arena_builder.gd` / `texture_factory.gd` helpers. No UT assets, textures, sounds,
meshes or map packages are used or stored in the repository. What is borrowed is the *layout
logic*: the routes, chokepoints, sightlines and landmarks that made each map play the way it did.

## Reference editions

| Stooge Wars entry | Reference map | Game / edition | Author | Evidence |
|---|---|---|---|---|
| Facing Worlds | `CTF-Face` | UT99 retail (1999) | Cédric "Inoxx" Fiorentino | Source comment names `CTF-Face`; Liandri Archives / Unreal Archive UT99 `CTF-Face` entry; the two-tower asteroid, bridge, teleporters, Redeemer chamber, damage amplifier and Big Keg are the UT99 signature set. |
| Deck 16 | `DM-Deck16][` | UT99 GOTY | Elliot "Myscha" Cannon | Source comment names `DM-Deck16][`; Liandri Archives `DmDeck16`; the three-tier hall, slime pools, U-shaped corridor, flak isle, rocket alcove and shield-belt catwalk are the UT99 `][` layout. |
| Phobos | `DM-Phobos` | UT99 retail | Cédric "Inoxx" Fiorentino | Source comment names `DM-Phobos`; Liandri Archives `DM-Phobos`; the station core, interior/exterior split, low-gravity roof and sniper tower are the UT99 map's signature. |

The UT2003/UT2004 remakes (`CTF-Face][`, `DM-Deck16`, `DM-Phobos` remake) were deliberately
**not** merged in. Where a later edition adds a corridor or changes a route, the UT99 edition is
the one built here.

**Evidence limit, stated plainly:** the original `.unr` / `.ut2` packages were not present in
this repository and no BSP extraction was performed for this pass. The reconstructions are based
on the published layout descriptions, the map-identity checks in the brief, and the reference
pages above. Dimensions below are Stooge Wars units chosen to fit the existing player and bot
movement, not measurements taken from the original BSP. Anything that still needs confirmation
against the real map is listed under *Known remaining differences*.

## Facing Worlds (choice 7)

**Reference signature.** A symmetrical CTF map: two identical towers on a walkable asteroid,
joined by a long bridge over exposed ground, with a flag room in each tower, vertical sniper
positions, teleporters, a Redeemer chamber, a damage amplifier and the Big Keg o' Health at the
centre. The original mode is Capture the Flag.

**What is built.**

- **Asteroid:** a walkable 72 x 192 m rock slab (not a void), with ridges, field ledges, the keg
  dais at the exact centre and a perimeter fence.
- **Two mirrored towers** (40 x 28 m footprint, 20 m tall), each with:
  - a ground-floor hall and a flag dais with pole and banner at the back;
  - three teleporters on the lowest floor: one to the Redeemer chamber, one to the middle
    sniping nest, one to the tower top;
  - a hall ramp to the mezzanine (8 m), a nest ramp to the middle nest (15 m), and a rear
    terrace stair to the roof (20 m);
  - a mezzanine ring, a middle nest with side arms, a rear balcony, and a Redeemer chamber above
    the entrance;
  - a roof with parapets, reachable from the rear terrace.
- **Bridge:** two 4 m lanes at 15 m with a gap down the middle, running the full 112 m between
  the towers, with kerbs, ribs and pylons. The gap is a real fall, not decoration.
- **Middle nest:** the contested centre of the bridge, open to both towers.
- **Weapons:** arc, launcher, nailer, health and ammo in the tower halls; sniper/rail class on
  the mezzanines, nests and roofs; plasma and health in the Redeemer chamber; the keg at the
  centre. Placement follows the reference's item-control idea: long-range tools high, close-range
  tools low, the centre contested.
- **Hazard:** falling below y = −5 kills, as in the rest of the game. The asteroid itself is
  walkable, so the ground route is real.

**Deathmatch adaptation (deliberate).** Stooge Wars has no CTF mode, so this is explicitly a
**Deathmatch adaptation**, not a CTF recreation. The flag room, dais, pole and banner are built
as the map's landmark; there are no flag pickups, captures, returns or team bases. The menu entry
says "Deathmatch adaptation" so the player is not misled. Implementing CTF would require new
match rules, team scoring and bot objective behaviour, which is outside this map rebuild.

**Gap audit.**

| Area | Previous implementation | Reference requirement | Change made |
|---|---|---|---|
| Footprint | Two towers with a central bridge/causeway over a void | Two towers on a walkable asteroid, exposed midfield | Walkable asteroid slab with ridges and field ledges |
| Towers | Hollow shells with a mezzanine and a top deck | Flag room, mezzanine, nest, balcony, roof, Redeemer chamber, DA ledge | Full six-level tower interior per side |
| Vertical routes | Two ramps and jump pads | Ramps, teleporters, terrace stair, roof | Hall ramp, nest ramp, roof stair, three teleporters per tower |
| Bridge | Single deck | Two-lane bridge with a central gap | Two lanes with a real gap and kerbs |
| Items | Scattered guns | Sniper high, close-range low, Redeemer contested | Map-specific placement by level and role |
| Game mode | FFA only, no flag | CTF or a documented DM adaptation | Documented DM adaptation with the flag room as landmark |
| Bots | No explicit ramp/teleporter links | Nav graph covering every level | 58 nav nodes, ramp foot/head pairs, teleporter pads as player-only shortcuts |

## Deck 16 (choice 8)

**Reference signature.** A multi-level industrial/refinery hall: a long main hall with slime
pools, three elevations joined by slopes, a U-shaped perimeter corridor, a flak cannon on a
northwest isle, a rocket launcher in a blue western alcove, a shield belt on a narrow catwalk,
and an elevator/Redeemer area at the south end.

**What is built.**

- **Three slime pools:** the main central pool (|x| < 12, |z| < 7, floor −4), the southeast pool
  (28..36, 16..24) with a flat bridge over it, and the northwest pool (−36..−30, −26..−22) with
  the flak isle. All three burn through `lava.gd`.
- **Three-tier hall:** ground floor at 0, mid level at 4.5, upper level at 9.2, joined by four
  slopes (west, north, east and the isle ramp). The slopes are the reference's angled
  connections, not generic stairs.
- **U-shaped corridor** around the hall, with the western blue rocket chamber, the eastern flak
  dead end, the northwest flak isle and the southeast bridge.
- **South elevator area** with the Redeemer chamber above it, and the shield-belt catwalk
  hanging under the mid level.
- **Upper ledges** around the hall with long sightlines down the main axis.
- **Weapons:** rocket launcher in the blue alcove, flak on the northwest isle and the east dead
  end, shield belt on the catwalk, Redeemer in the south chamber, arc/launcher/nailer on the
  ground and mid levels. The item-control shape is the reference's: the rocket and flak are in
  the side rooms, the belt is exposed, the Redeemer is the risky climb.
- **Hazard:** the three slime pools. The old single sump and the old reactor-well hazard are
  gone.

**Gap audit.**

| Area | Previous implementation | Reference requirement | Change made |
|---|---|---|---|
| Hall | One rectangular room with a sump and a catwalk | Three elevations, sloped connections, U-shaped perimeter | Three-tier hall with four slopes and a U corridor |
| Pools | One central sump | Main pool plus side pools, one bridged | Main, southeast and northwest pools |
| Side rooms | Generic end rooms | Blue rocket alcove, flak isle, flak dead end | Three distinct side spaces with their pickups |
| Vertical | Catwalk ring only | Mid and upper routes, elevator/Redeemer | Mid level, upper ledges, south elevator chamber |
| Items | Scattered | Rocket/flak/belt/Redeemer control | Map-specific placement by room and tier |
| Bots | Ramp nodes only | Full route graph | 34 nav nodes with ramp foot/head pairs and pad links |

## Phobos (choice 9)

**Reference signature.** A space-station/satellite arena with an interior core, a connected
multi-level route, exterior/roof spaces and low gravity, a sniper tower, and a thin Redeemer
ledge. The vertical fight and the change in gravity are the map's identity.

**What is built.**

- **Three-level core:** ground floor, mid ring at 5 m and upper ring at 10 m around the central
  shaft, with a stair corridor and a flak corridor plus a secret.
- **Lift 1** in the southwest up to the sniper tower, and the tower itself at (−37, 9, 25).
- **Roof / Outer Space wings:** the roof at 10 m opens to the exterior wings, with the thin
  Redeemer ledge and the low-gravity volume above y = 9.5 (gravity scale 0.42).
- **Low gravity** is per-region through the existing `arena_info.gravity_at` Callable, so the
  interior stays normal and the exterior/roof feels like the reference's moon station.
- **Weapons:** arc, launcher and nailer around the core; sniper on the tower and the upper ring;
  Redeemer on the thin exterior ledge; health and ammo on the ring and roof.
- **Hazard:** the old reactor-well kill volume was removed; the void below y = −5 handles falls,
  and the core shaft is a route, not an instant death.

**Gap audit.**

| Area | Previous implementation | Reference requirement | Change made |
|---|---|---|---|
| Core | Atrium around a reactor well | Three connected levels around a central shaft | Three-level core with stair and flak corridors |
| Exterior | None | Roof/Outer Space wings and a thin ledge | Roof wings, Redeemer ledge, exterior route |
| Gravity | Uniform | Low gravity on the exterior | Per-region `gravity_at` at 0.42 above y 9.5 |
| Tower | None | Sniper tower reached by Lift 1 | Southwest lift and sniper tower |
| Hazard | Reactor well kill volume | Falls and the shaft, not an instant kill | Well hazard removed; void kill retained |
| Items | Scattered | Sniper high, Redeemer on the exposed ledge | Map-specific placement by level |
| Bots | No exterior links | Nav covering core, ring, roof and tower | 34 nav nodes, ramp/pad links, gravity-aware movement |

## Validation

All commands run from the repository root with the Godot 4.7 binary.

```
godot --headless --path . --script res://tools/ut_check.gd
godot --headless --path . --fixed-fps 120 --script res://tools/ut_play.gd
godot --headless --path . --fixed-fps 120 --script res://tools/ut_play.gd -- high
godot --path . --resolution 1280x720 --script res://tools/ut_shot.gd -- Z:/Temp/utshots
```

**Geometry / navigation validator (`ut_check.gd`): PROBLEMS: 0 on all three maps.**

| Arena | Bodies | Triangles | Nav nodes | Pads | Ramps | Spawns | Pickups | Spots |
|---|---|---|---|---|---|---|---|---|
| Facing Worlds | 102 | 14,752 | 58 | 0 | 6 | 10 | 37 | 24 |
| Deck 16 | 94 | 39,172 | 34 | 4 | 4 | 10 | 18 | 12 |
| Phobos | 69 | 13,528 | 34 | 2 | 4 | 10 | 20 | 12 |

The validator checks that every spawn, pickup, weapon spot, nav node, ramp foot/landing,
jump-pad target and the portal spot has floor within 1.2 m below and 1.5 m of headroom above;
that no two spawns are within 5 m horizontally and 3 m vertically; and that the nav graph is
fully connected.

**Bot match (`ut_play.gd`, 3 bots, skill 2, 30 s of fixed 120 fps simulation).**

| Arena | Travel (3 bots) | Height range | Worst stationary stretch | Kills observed |
|---|---|---|---|---|
| Facing Worlds | 586 m | 0 – 1.4 | 0.02 s | 2 |
| Deck 16 | 637 m | 0 – 1.4 | 0.02 s | 0 |
| Phobos | 588 m | 0 – 13.4 | 0.02 s | 1 |

Kills and travel vary between runs because bot routes and weapon pickups are random; runs in
this pass produced 0–4 kills per map. The important result is that all three maps run a full
match with no stalls over a second and no script errors.

The teleport probe prints `teleport probe: ok (at (8.0, 12.4, 60.0))`, confirming the Face
teleporter moves the player to its target.

**High-player stress test (`ut_play.gd -- high`, player parked on the highest nav node).**

| Arena | Travel | Height range reached by bots |
|---|---|---|
| Facing Worlds | 571 m | 0 – 2.4 |
| Deck 16 | 600 m | 0 – 8.5 |
| Phobos | 550 m | 0 – 13.4 |

Deck and Phobos bots climb to the mid/upper levels and the roof. **Facing Worlds bots do not
summit in this test**; they fight on the ground and the lower ramps. This is a bot-AI limitation,
not a geometry one: a bot-sized capsule walks the hall ramp cleanly in a standalone probe, and the
nav graph routes to the roof. The remaining cause is the bot's ramp-route state machine, which
still aborts or re-targets on the long climb. It is listed under *Known remaining differences*.

**Screenshots.** 18 views rendered at 1280x720 into `Z:/Temp/utshots` (not committed; the
harness is `tools/ut_shot.gd`):

`face_low`, `face_bridge`, `face_balcony`, `face_flag`, `face_roof`, `face_wide`,
`deck_sump`, `deck_bridge`, `deck_gantry`, `deck_rocket`, `deck_pool`, `deck_wide`,
`phobos_well`, `phobos_core`, `phobos_ring`, `phobos_tower`, `phobos_roof`, `phobos_wide`.

The views were inspected during this pass. They show the two-lane Face bridge and flag dais, the
Deck slime pools and catwalk ring, and the Phobos core, roof and tower. The `deck_rocket` view is
an alcove interior rather than a pickup shot because the screenshot harness builds geometry only
and does not spawn pickups.

## Known remaining differences

- **Facing Worlds is a Deathmatch adaptation, not CTF.** No flags, captures, returns or team
  bases. The flag room is a landmark. This is deliberate and labelled in the menu.
- **The damage amplifier is not implemented.** The reference has one; Stooge Wars has no
  matching pickup kind, so the ledge and pickup were left out rather than faked. The Redeemer
  chamber and the keg are the contested centrepieces instead.
- **Facing Worlds bots do not reach the roof** in the high-player test. They use the ground and
  the lower ramps; the teleporters are player-only shortcuts. The long climb is not reliable for
  the bot route state machine. The geometry and nav graph are valid; this is AI work, not map work.
- **Reference measurements are inferred.** No original map packages were available in the
  repository and no BSP extraction was run. Proportions and item positions follow the published
  layout descriptions; they are not claimed to be exact UT dimensions.
- **Deck 16's exact corridor turns** are simplified to the U-shaped route and three side rooms.
  The UT99 edition's smaller connector details are not reproduced one-for-one.
- **Phobos' exterior** is a roof/wing reconstruction with low gravity, not a full recreation of
  every exterior platform in the original. The sniper tower and thin Redeemer ledge are present.
- **No human playtest and no multiplayer test** were run in this pass. The bot harness and the
  validator are the evidence. Multiplayer stores only the arena index on the server
  (`server/worker.js`), so the new maps need no server change.
- **Audio** is the existing Stooge Wars cue set; no UT sounds or announcer lines are used.

## Files changed

- `ut_levels.gd` — all three builders rewritten; shared helpers (`_slab`, `_ramp`, `_teleport`,
  `_kerb`, `_fence`, `_pad`) and the `grade()` palette retained.
- `game.gd` — teleport support: `teleports`, `teleport_cooldown`, `_check_teleports(delta)` after
  `move_and_slide`, assignment in `_build_arena`.
- `lava.gd` — Deck hazard bounds moved to the three slime pools; Phobos reactor-well hazard
  removed.
- `bot.gd` — gravity scaling through `game.gravity_scale()`; nav waypoints are now actually used
  for steering (the movement code previously steered at the player's raw position); ramp routes
  only start within 28 m of the foot; the "knocked off ramp" guard no longer fires on the first
  step; a no-pad fallback routes to the nearest ramp.
- `tools/ut_check.gd`, `tools/ut_play.gd`, `tools/ut_shot.gd` — validator, bot harness (with
  `high` mode and teleport probe) and screenshot cameras updated for the new layouts.
- `menu.gd` — the three descriptions now match the rebuilt layouts.
- `README.md` — arena count corrected from five to ten.

## Regression checks

- The seven original arenas (Bridgeworks, Reactor Foundry, Orbital Scaffold, SkyRig, Deadhall,
  Helix Station, Salvage Yard) were not edited. `ut_check` still builds only the three UT maps;
  the original arenas were not re-tested in this pass.
- `arena_info` keeps its existing keys; the only new key is `teleports`, read by `game.gd` and
  defaulted to an empty array for every other arena.
- Tower City, Great Tree and the open-world systems were not touched.
- The normal match flow (menu → arena → spawn → pickups → bots → score) runs in `ut_play.gd`
  without script errors.
