# Unreal Tournament arena recreations

Three arenas built in the style of the classic Unreal Tournament deathmatch maps, in original
Godot geometry: **Facing Worlds**, **Deck 16** and **Phobos**. They sit at the end of the arena
list (choices 7, 8 and 9) and use the same `arena_info` contract as every other arena, so map
selection, spawning, weapons, bots, hazards and multiplayer needed no new plumbing.

Everything here is original geometry, materials and lighting built from the project's own
`arena_builder.gd` / `texture_factory.gd` helpers. No UT assets, textures, sounds or map files
are used. What is borrowed is the *layout logic*: the routes, chokepoints, sightlines and
landmarks that made each map play the way it did.

## How they are wired in

| | Facing Worlds | Deck 16 | Phobos |
|---|---|---|---|
| Arena index | 7 | 8 | 9 |
| Build | `ut_levels.gd` → `UTLevels.build(7, root)` | `UTLevels.build(8, root)` | `UTLevels.build(9, root)` |
| Selection | `menu.gd` entry, `game.gd` dispatch (`arena_choice >= UTLevels.FIRST and < SKY`) | same | same |
| Bot nav | `nav_nodes` / `nav_edges` (28 nodes) | (17 nodes) | (23 nodes) |
| Spawns | 10 (5 per tower, FFA-usable) | 10 | 10 |
| Weapons | 12 spots / 19 pickups | 12 / 18 | 12 / 18 |
| Ramps | 4 | 4 | 6 |
| Jump pads | 2 | 2 | 3 |
| Hazard | the void below y −5 | the sump (`y < −2.6`) | the reactor well (`y < −6`) |
| Primitives | 89 bodies, 22.3k tris | 76 bodies, 26.2k tris | 113 bodies, 27.2k tris |

Hazards live in `lava.gd:contains()` (arena 8 sump, arena 9 reactor well) and use the existing
burn/damage path. The arena boundary is the `Fence` net, sized to contain each map
(half-extents: Facing Worlds 44 x 82, Deck 46 x 32, Phobos 45.5 x 41.5).

## Facing Worlds (choice 7)

Two opposing towers 92 m apart, joined by a long bridge at mid height, over a low causeway on
the floor. It is the map's silhouette that does the work: from either tower you can read the
other tower, the bridge and the drop in one look.

- **Towers** 40 x 24 x 26, hollow, with a wide arched entrance on the inner face, window slits
  above it and a rooftop gantry. Each tower's ground floor is an open hall; a hall ramp climbs
  to a mezzanine deck at 10 m, a second ramp climbs to the top deck at 20 m.
- **Balcony** at 20 m, jutting 6 m out of the tower over the void, braced back to the wall,
  railed on the front and outer edges with a 6 m gap in the middle to drop through. This is the
  long-range perch — the map's defining position.
- **Gallery** along the west wall from the balcony back to the top deck: the only walkable link
  between the overhang and the roof, so it is a genuine route and a genuine trap.
- **Bridge** at 10.7 m, 3.4 m wide, running the full gap between the two mezzanines, with a
  central platform (cover) and light strips. The primary line of contact.
- **Causeway** on the floor, narrow, no rails: the fast, exposed route underneath.
- **Weapons:** sniper/rail class on the top decks and balconies (long sightlines), mid guns on
  the mezzanines at the bridge feet, close-range on the floor and causeway. Two jump pads
  lift the floor route to the mezzanine without walking the ramp.
- **Grapple adaptation:** 140 m of rope reaches the opposite tower from the top deck, so the
  high ground is not a fortress — the tower tops are the most exposed positions on the map,
  which is the Facing Worlds deal. The balcony's railing gap is the deliberate way down.
- **Orientation:** every tower is mirrored, same layout, same weapon grade, so neither side
  owns a better spawn set; team modes read instantly because the two halves are identical.

## Deck 16 (choice 8)

The industrial multi-level one: a long hall with a sunken sump down the middle, catwalks
overhead, and end rooms that wrap around behind the catwalk.

- **Ground:** two long lanes either side of a 3.6 m deep, 60 x 16 sump. Sump ramps at both
  ends. Crossing the sump floor is the short route and the hazardous one.
- **Catwalk ring** at 6.5 m running the full perimeter, with gaps where its two ramps climb and
  rails on the drop side, broken at the bridge and the ramps.
- **Central bridge** at 6.5 m across the sump, the high-traffic crossing.
- **Upper level:** roof beams and a gantry at 13.6 m, with weapon spots on the gantry so the
  third tier is worth climbing.
- **End rooms:** a control pod east and a server room west at catwalk height, plus a pipe run
  down the north wall and extraction fan. Short, tight, close-range rooms off the ring, so
  engagements vary from sump-crawl to bridge-peek to corridor ambush.
- **Weapons:** heavy on the ground lanes and the end rooms, mid guns on the ring and control
  pod, sniper on the gantry and the two long sightlines down the hall.
- **Hazard:** the sump (`y < −2.6`, `|x| < 30`, `|z| < 8`) burns — the floor route has a real
  cost, which is what stops the map becoming a ring of flat circles.
- **Bots** get explicit ramp nodes (foot and head) for the two ground-to-ring ramps. Without
  them the router cut the corner from the floor to the ring and bots got wedged halfway up.

## Phobos (choice 9)

Space-station atrium around a reactor well, with an eight-metre catwalk ring and two modules
hanging off it. The vertical map: the floor, the ring and the roof oculus are all combat space.

- **Atrium** 60 x 60, 20 m to the ceiling, with four wide doorways (cupola north, pod south,
  cryo bay west, machine bay east) and a 60 m well in the middle.
- **Reactor well:** 24 x 24, ten metres deep, glowing coolant, cross-grate 2.7 m above the
  coolant, eight pipe columns and braces inside the shaft, hazard lips around the rim. Two
  omni lights inside the shaft so the glow spills up the walls and the drop reads from the rim.
  Falling in is a death; the four cross bridges over it are the contested ground.
- **Catwalk ring** at 8 m: four corner runs plus four side runs, chamfered corner wedges set
  into the wall (not across the walkway), rails broken at the doors, and two ramps down to the
  floor so the ring is not pad-only.
- **Cupola and pod:** 24 x 10 modules at ring height, open to the atrium through the doorway,
  with a ground room underneath each (the undercroft), so the modules are two-storey positions
  rather than dead-end balconies.
- **Spire** through the well up to the roof oculus, with a lit collar and a top platform.
- **Weapons:** close-range around the well rim, mid guns on the ring corners and in the
  modules, sniper on the spire collar and the ring's long sides.
- **Grapple adaptation:** the grapple reaches the roof beams and the spire, but the ring's
  rails and the ceiling ribs give the grapple something to catch on *and* something to be
  blocked by; the well is deep enough that a rope from the rim does not shortcut the level.
- **Fixed while testing:** the atrium shell was solid, so the cupola, pod and both bays were
  sealed boxes reachable only by accident; the corner wedges cut the catwalk corners off; and
  the well read as a shallow green basin from the floor. All three are fixed.

## Testing

Three harnesses, all in `tools/`, all runnable from the repo root with the Godot binary:

```
godot --headless --path . --script res://tools/ut_check.gd          # geometry + nav validator
godot --headless --path . --fixed-fps 120 --script res://tools/ut_play.gd   # bot match
godot --path . --resolution 1280x720 --script res://tools/ut_shot.gd -- Z:/Temp/utshots
```

`ut_check.gd` builds each arena and verifies: every spawn, weapon spot, pickup, nav node, ramp
foot/landing, jump-pad target and the portal spot has floor underneath it and headroom above;
no two spawns within 5 m horizontally and 3 m vertically; every nav node is reachable from the
rest of the graph (BFS over `nav_edges`). **Current result: 0 problems on all three maps.**

`ut_play.gd` instantiates `Main.tscn`, sets the arena, runs three bots at skill 2 for 15 s of
fixed 120 fps simulation and reports distance travelled, height range, worst stationary stretch
and shots in flight, with the position and route mode of any bot that stalls.

| Arena | Travel (3 bots) | Height range | Worst stall | Shots in flight |
|---|---|---|---|---|
| Facing Worlds | 82–358 m | 0 – 21.4 | 1.8 s typical, 30 s for one bot parked on the balcony | up to 6 |
| Deck 16 | 101–366 m | 0 – 7.9 | 0.02 – 5.3 s | up to 6 |
| Phobos | 123–405 m | −5 – 9.4 | 0.02 – 22 s (module corners) | up to 6 |
| Helix Station (control) | 128 m | 0 – 1.4 | 0.02 s | 4 |
| Salvage Yard (control) | 126 m | 0 – 1.4 | 0.02 s | 4 |

Last full pass: 358 / 238 / 334 m travel with worst stalls of 2.4 / 5.3 / 0.02 s. Stalls vary
between runs because the routes are random; the two outliers above are the only ones over 10 s.

Bots use the ground, the ramps, the catwalk ring and the tower tops, pick up the full weapon
range (kinds 0–8 seen in hand), and score kills in the same run — bot-vs-bot kills were
observed in Facing Worlds. The height ranges confirm the vertical routes actually get used: on
Facing Worlds bots reach both the mezzanine (10 m) and the top decks (20 m); on Phobos the
floor and the ring; on Deck the floor and the catwalk.

Screenshots reviewed at each iteration (`face_bridge`, `face_wide`, `face_low`, `face_balcony`,
`deck_sump`, `phobos_well`, `phobos_core`, `phobos_ring`, `phobos_wide`) — that is how the
off-wall signs, the pipes crossing the sump ramp, the zero-thickness wall through Deck 16, the
floating balcony rail and the grey-painted "coolant" were found.

## Outstanding

- Facing Worlds: about one run in three, a bot parks on the balcony for up to 30 s (route mode
  `direct`, no geometry blocking it, graph connected). Reads as a bot holding the perch, but it
  is longer than intended; worth a look if it shows in real matches. Phobos module corners can
  hold a bot for 20 s in a bad run.
- Phobos: bots can spend ~2 s in the corner of a module before finding the doorway. Harmless.
- Both space maps have supports that hang into the void on purpose (bridge pillars, tower
  gantries). If that ever reads as unfinished, they need a keel/hull under the deck.
- Not yet played with a human player against humans; the bot harness and the validator are the
  evidence so far. Multiplayer stores only the arena index on the server
  (`server/worker.js`), so the new maps need no server change.
- Liandri, Curse and Tempest were considered and not built. `ut_levels.gd` is structured to take
  them: one `build_*` returning the same `arena_info` dictionary, plus a `menu.gd` entry and
  `SKY`/`LAST_ARENA` bumped by one.
