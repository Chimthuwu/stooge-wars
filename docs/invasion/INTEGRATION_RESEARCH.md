# Invasion integration research

Read from the working tree on 21 December 2026 (HEAD `16cc772` plus another agent's uncommitted changes to
`game.gd`, `map_catalog.gd` and `vault/`). Line numbers will drift; function names are the anchor. Statements about
behaviour come from reading the code. Nothing here was run or changed.

## The short answer

| Need | Take from | Do not take |
|---|---|---|
| Weapons hitting creatures on arena maps | the `civilian_hurt` duck type (`civilians.gd`, `mp.gd` `hurt`) | the civilians' replication (each machine keeps its own health) |
| Host-run enemies synced to clients | `sky/shared.gd` snapshot and event pattern | `sky/critters.gd` itself (built for the open world) |
| Navigation | `arena_navigation.gd` graphs | one Dijkstra per enemy |
| Wall crawling | `sky/hell_ai.gd` `_wall` / `_crawl` | |
| Waves in an arena, existing precedent | `hellhogs.gd` | its "every machine simulates its own hogs" model |
| Players as one team | `mp.teams_mode` with everyone on one team | Arena scoring and `_check_end` |

## Findings that change the plan

1. **Rifle hits on the creature layer only work in the open worlds.** `game.gd:3572` `_rifle_shot` sends layer-8
   hits to `sky_world.splash` only when `arena_choice >= SKY`. On an arena map a layer-8 body that is not otherwise
   an "enemy" gets an impact mark and no damage.
2. **The relay drops unknown message types.** `server/worker.js:8` `CLIENT_TYPES`, enforced at line 119. New
   Invasion messages need the list extended and the worker redeployed, or old relays silently eat them.
3. **The lobby only knows map and catalog version** (`server/worker.js:125` stores `{arena, cv}`). Filtering rooms
   by mode needs a mode field there too.
4. **There is no game-mode variable.** Mode is inferred from the map index (`arena_choice >= SKY` in `game.gd`,
   `mp.gd:377`, `mp.gd:665`). "Map" and "mode" must be separated before Invasion can use arena maps.
5. **Both kinds of fighter respawn instantly** (see below).
6. **No game code uses `AnimationPlayer` or imported skeletal models as enemies.** Fighters are animated
   procedurally (`fighter.gd:965` `animate`), Journey creatures by `sky/hell_beasts.gd` / `sky/hell_bugs.gd`
   `animate`. Imported creatures need a new, small visual adapter.
7. `AGENTS.md` is out of date on the map catalog: the source has `VERSION` 9, `CITY_TO_MOON` 15, `JOURNEY` 16
   (`map_catalog.gd:11-35`).

## Imported skeletal creatures and existing combat

- Every gun resolves hits with `intersect_ray` against all layers, then asks `game.gd:4342` `_is_enemy`, then calls
  `game.gd:4419` `_damage_enemy` -> `mp.gd:462` `hurt`.
- `_is_enemy` and `hurt` accept any body with a `civilian_hurt(amount, origin, head)` method and an `alive`
  property (`mp.gd:468-470`). That gives direct hits from hitscan weapons, flak pellets (`game.gd:4118`) and bot
  bolts (`game.gd:4315`) with no change to those paths. No score or frag is recorded.
- **Explosions are separate.** `game.gd:4239` `_resolve_rocket_impact` damages vehicles, nodes in group
  `civilians` (`splash(at, radius, damage)`) and `_enemies()` (fighters only). `extras.gd:672-675` does the same.
  `arena_riding.gd:85-115` also walks `crowd.people` for run-overs and vehicle blasts.
- Do **not** join group `civilians`: `mp.gd:862-863` and the `"civ"` handler (`mp.gd:1049`) number and replicate
  that group. Add an Invasion group and call it beside the civilians loop in the three places above.
- Side finding, not tested: hellhogs are in none of those loops, so explosives appear not to damage them.
- A creature is therefore: `CharacterBody3D` (collision) + imported scene (visual) + `AnimationPlayer`, with
  `civilian_hurt` forwarding to the wave director. Keep collision shapes simple and static; do not build colliders
  from the skinned mesh.

## Hitboxes and weak points

- Headshots are purely height-based: `game.gd:4355` `head_line` takes the top of the body's `CapsuleShape3D` minus
  0.38 m, and `game.gd:4365` `_is_headshot` only considers fighters and `civilian_hurt` bodies.
- That is fine for upright humanoids and wrong for anything horizontal (spider, boar, raptor).
- For weak points: keep one movement capsule, and resolve the zone in the creature's `civilian_hurt` from `origin`
  (the hit point for hitscan) against a bone position (`Skeleton3D.get_bone_global_pose`) on the authority.
  `origin` is the blast centre for explosions, so treat those as body hits.
- Capsules must be sized per creature: the lab reports size as authored, and heights are in the manifest.

## Navigation and swarms

- `arena_navigation.gd`: `nearest_node` (16), `route` (29, undirected Dijkstra), `route_directed` (85),
  `reachable` (68); `BOT_SPEED` 5.6.
- Maps supply `arena_info.nav_nodes` / `nav_edges` (seen in `arena_builder.gd`, `extra_levels.gd`,
  `psychosis_basin.gd`, `ut99_arena.gd`, `quarry_expanse.gd`, `dustbowl_divide.gd`, `lowline.gd`, `arena_site.gd`).
  Check each map Invasion offers actually fills them; `bot.gd` has fallbacks (1214, 1226) when it does not.
- `route` scans a plain array for the cheapest node and walks every edge each step. That is fine for ten bots, not
  for dozens of creatures replanning twice a second.
- For swarms: once or twice a second run **one** Dijkstra from each living player's node and store the
  next-hop per node (a flow field). Each creature reads its next hop: cost grows with players (6), not creatures.
- Stagger thinking: update a slice of the creatures each physics tick; far ones less often (compare the distance
  detail levels in `mp.gd:686-689` and the 90 m animation cut in `sky/critters.gd:1294`).

## Walls and ceilings (from Journey)

- `sky/hell_ai.gd`: `CLIMBERS := ["skitter", "coil"]` (26); `_wall` (59) raycasts for a face with `|normal.y| <= 0.55`;
  `_crawl` (75) keeps `entry.grip` (the surface normal), moves along the face, presses into it, orients with
  `Basis.looking_at(along, normal)`, and lets go at the lip, when level with the player, or 6 m up. The trigger is
  at lines 605-611. `_walk` (32) refuses to step off edges.
- It is local, reactive movement and needs no nav data, so it transfers to arena walls. It does **not** cover
  ceilings as a planned surface: `_wall` rejects faces steeper than that normal limit, so ceiling crawling needs
  its own probe (upwards) and state.
- Imported walk clips will play correctly on a wall because the whole body is re-oriented; feet will not be
  individually planted.

## Multiplayer authority

- `mp.gd:91` `authority()`: offline, or `host_id == my_id`. The authority runs bots (`mp.gd:655` `_physics_process`)
  and sends `"bs"` positions (`mp.gd:714-720`); damage goes to whoever owns the victim (`mp.gd:462` `hurt`, message
  `"hit"`); deaths are announced by the owner (`mp.gd:493` `died`, message `"dead"`).
- Peers interpolate with a jitter buffer: `_move_peer` (781) and `_place_peer` (804).
- Co-op teams: `mp.gd:273` `hostile` returns false between two ids on the same team when `teams_mode` is on. Put all
  players on one team and friendly fire is off (your own explosives still hurt you, `game.gd:4270-4273`).
- Host migration: `sky/shared.gd` (header, lines 1-10) lets a new host carry on from what it was drawing. Copy that.

## Syncing enemy movement and animation

- `sky/shared.gd`: the host runs all creatures; each player gets a snapshot every `SEND_EVERY = 0.125` s (12),
  at most `MOST_SENT = 55` entries to stay under the relay's 4096 bytes (13; `server/worker.js:5`). Record:
  `[id, kind, x, y, z (dm), yaw*100, hp*10, full*10, size*100, form]` (`_snapshot`, 151). Events (`"ce"`) are
  batched; a client's hit is `"cd"` and only the host subtracts health (`sky/critters.gd:1563-1567`).
- Animation needs almost no bandwidth: a client picks idle/walk/run from how far the creature moved (the game
  already does this, `sky/critters.gd:1281` `_pose`), and the host sends events for attack, hit, death and spawn
  with the clip and a start time. Loop phase need not match between machines.
- Apply damage on the authority at the attack clip's impact moment (see ANIMATION_AUDIT.md), with a range check
  then, not when the clip starts.
- The relay allows 160 messages a second per connection (`server/worker.js:19`). A snapshot per client at 8 Hz is
  40 a second from a host with five clients, on top of player updates.
- `mp.gd:1013-1015` routes `cs/ce/cd/cr` only to the open world's critters; Invasion needs its own route (and see
  finding 2).

## More than ten enemies

Do not raise the bot limit. Bots are full fighters: `FIRST_BOT = 101`, `MAX_BOTS = 10` (`mp.gd:23-24`), ten fixed
names and team slots (25, 50), special-cased in `name_of` (279), `_record`, `_leave_headless` (507) and the `"bs"`
filter (995); each builds a `Fighter` rig and runs the whole of `bot.gd` `_update_bot`. Make creatures their own
registry with their own ids, as `sky/critters.gd` does (`MOST = 30` alive, line 21). Measure the cost of skinned
models before choosing a cap; none has been measured.

## Preventing immediate respawn

- Player: `game.gd:4445-4452` in `_player_damage` calls `_restore_player_spawn` (4459) and then `mp.died` in the
  same frame. Falling below `void_y` also goes through it (`game.gd:1138-1139`).
- Bot: `bot.gd:255-260` in `damage` respawns, then reports the death.
- Invasion needs a branch **before** the restore: downed (crawl, can be revived) or spectating until the wave ends.
  A void fall should skip downed and go straight to spectating. `mp.gd:420` `spawn_point` picks the point furthest
  from hostile fighters and will need to consider creatures.

## Keeping Invasion independent of Arena and Journey

- New files (for example `invasion/director.gd`, `invasion/creature.gd`, `invasion/net.gd`) owned by a node the game
  ticks, the way `hellhogs` is (`game.gd:430-432`, `942-943`).
- A `mode` value set by the menu and carried in the room, independent of the map index.
- Guard the Arena-only rules: `game.gd:4680` `_check_end` (frag limit), `mp.gd:219` `tick_match` (time limit),
  `mp.gd:559-563` (hellhogs on a kill streak), `mp.gd:376-381` (bots), pickups (`game.gd:2427-2439`
  `fighter_count`).
- Invasion variants of arena maps are a layer added after `_build_arena` (`game.gd:2292`) only in Invasion mode, so
  Arena geometry, nav data and `tools/arena_check.gd` stay untouched. An exclusive map (Area 69) needs a
  `MapCatalog` entry, a `VERSION` bump and save migration.

## Hellhogs, the closest precedent

`hellhogs.gd`: arena-only (`unleash`, 38), 90 health, layer 16, `set_meta("hellhog", true)`, spawned on
`game.walkable_floor` points (57-64), nearest-target chase with a weave (114-156), only the authority deals damage
(175-192). Its hogs are simulated separately on every machine and `hurt` (87) is applied wherever the hit
happened, so health can differ between players. Good for a short event, not for Invasion waves. They also steer
straight at the target without using the nav graph.

## Suggested order of work

1. Mode separate from map; setup page; room field (menu and relay).
2. One creature type offline: spawn, flow-field movement, `civilian_hurt`, attack, death. Test with `psx_drone`.
3. Wave director, downed/spectate, victory and defeat.
4. Replication on the shared.gd pattern; then more creature types; then performance and weak points.
