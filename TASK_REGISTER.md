# Gameplay expansion register

Baseline `7565d11` was synced from main before this work. Work branch `gameplay-expansion-vice`. The original `checktodo.md` was absent. Handoff audit separated accepted Scrap Runs from pending, rejected and superseded proposals. The private imported Deck 16 scene exists on this machine.

| Task | Status | Main files | Verification |
|---|---|---|---|
| Standalone Zombie Apocalypse | Complete locally | `game.gd`, `menu.gd`, `mp.gd`, `zombie_director.gd` | `zombie_vice_check` passes without arming Arena or Invasion |
| Vice District outbreak | Complete locally | `vice_zombie_provider.gd`, `zombie_actor.gd`, `vice_district.gd` | Continuous 60 s pressure, three entry sides, noise, civilian and player infection, bite, cap, cleanup pass |
| Room infection | Complete locally | `mp.gd`, `tools/local_room_check.py`, `tools/zombie_room_check.gd`, `server/worker.js` | Two clients on a loopback relay agree player 2 is infected. Production Worker is not deployed |
| Other catalogue providers | Experimental, not exposed | `zombie_provider.gd`, `zombie_routes.gd`, `tools/zombie_map_check.gd` | Local probes ran but selection integration was reverted after a multiplayer script parse failure. No map is advertised as enabled |
| Shops and drones | Complete locally on Vice | `district_damage.gd`, `vice_life.gd` | `living_vice_check` breaks both end drone IDs and a shop, checks collision and restoration |
| Dynamic event | Complete locally on Vice | `district_damage.gd` | Checkpoint divider toggles and restores independently |
| Persistent gore | Complete locally | `gore.gd`, `civilians.gd` | More than six civilian deaths and 9,600 stains without overwrite. Gore clears between matches |
| Living traffic and theft | Complete locally on Vice, road graphs elsewhere | `traffic_director.gd`, `arena_riding.gd` | NPC car motion, theft and driver panic verified. Vehicle checks pass 78 and 52 assertions |
| Scrap Runs | Complete locally | `wrecks.gd`, `arena_riding.gd`, `game.gd` | Solid persistent wrecks grow as cover, grant a weapon, support bot pickup and clear on reset |
| Jurassic overhaul | Complete locally for standard Arena | `jurassic/park.gd`, `jurassic/containment.gd`, `jurassic/director.gd`, `jurassic/herds.gd` | Dinosaur gate 44 checks, survival gate 35 checks, 59 animals and eight physical shutters. Local room confirms breach and death replication |
| Jurassic spawn footing | Fixed | `jurassic/terrain.gd` | Integer division in `Terrain.y()` sampled the wrong heightmap cell for negative off-grid coordinates (floating valley dinosaurs). All 59 spawn footings pass; rendered valley and herd captures show grounded feet |
| Arena and Invasion regression | Passed on final revision | Core arena and Invasion code | `arena_play` 56/56, `invasion_check` 22/22, `invasion_net_check` 22/22, `menu_check` 131/131. Some Godot harnesses emit shutdown resource warnings |
| Final strict suite | 45 of 48 checks pass | `tools/run_tests.sh` (4 shards) | `journey_check`, `hell_play` and `bot_check` each fail one assertion identically on the `d01614a` baseline and on the final tree (pre-existing, timing-sensitive), so they are not regressions from this work |

The source tree does not retain the experimental map probes. The validated multiplayer implementation is limited to Vice District. Phase 3 remains outstanding. Nothing was pushed, published or deployed in this pass: the production relay still runs the previous Worker and the released Windows build is unchanged.
