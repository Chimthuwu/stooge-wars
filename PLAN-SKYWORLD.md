> **Historical.** The open world plan below records earlier passes. For the current state read `AGENTS.md`; for the owner's open-world direction read `OPEN_WORLD_DESIGN.md`.

# Sky world: rebuilding SkyJump3D's best ideas in Godot

Status (12 December 2026, recovery on branch `city-recovery`): the City-to-Moon world is rebuilt on the Tower City generator. It replaces the compact 7x7 city (`sky/city_moon.gd`, now deleted), which had thrown away Tower City, the highways and the landmarks.

`sky/city_world.gd` extends `sky/tower_city.gd`, and the base scripts gained small hooks for it:

- `hall_share`, `keeps_shuttle`, `on_track`, `path_chance`.
- `Highways.configure(scale, bays)`, `Highways.take_near` and `Highways.near`.
- `Landmarks.place(sites)`.

City layout and travel:

- The city is bounded by rings of 44 m blocks around home:
  - Rings 0–3 are the core: every tower stands, and 60% of them are halls with interiors.
  - Rings 4–6 are the transition ring: 30% gaps, and towers that aren't halls are lowered.
  - Beyond ring 6 there is only the rail corridor and a 120-piece silhouette ring at 820–1500 m.
  - Probe count: 38 core towers, 17 of them halls.
- The highways are scaled to 0.6 of their old reach. The five landmarks moved in to 418–562 m from home.
- Paths are on at 0.16 density (was 0.82 in Tower City).
- The rail line at 492 m keeps its tunnel slot. Bridges, stones and signs no longer cross its line, which had been pushing riders to the back of the carriage.
- `sky/city_train.gd` runs on that line: stations at x = ±210, each with a lift to roof height.

Cars, people and pickups:

- The car bay sits beside loop 0, station 82:
  - The car and truck park in the inner lane; traffic is hidden while it overlaps a drivable vehicle.
  - A platform outside the barrier has a lift up to a landing at 600 m and a light beam.
- E beside a moving highway car takes it over at its speed (`Highways.take_near`).
- Lane traffic hits the player on foot only, never while the player is driving.
- Cars that hit a wall at an angle now slide along it instead of stopping.
- Crowd walkers use the home roof and the station platforms.
- Loot policy: curated loot is always placed. Guns appear in a deterministic 40% of 88 m districts, and only at 45% of spots there. Health and ammo appear at 50% of spots; other loot at 25%.

Unchanged: the descent pad, which is on the roof west of home and sends the player to platform 0 in the Depths; the direct climb; enemies off; the portal gun and the four new weapons.

Validation (12 December 2026):

- `tools/city_probe.gd`:
  - The climb is 203 steps and stays within 21.2 m of the axis below 1280 m.
  - The bay car pulls out and drives the loop: about 470–500 m in 15 s at 32 m/s.
  - Hijacking a passing highway car or truck keeps its speed, and the player gets out once it stops.
  - The train ride from west to east takes 33.2 s with 0.0 m of drift, and the player gets off on the platform.
  - The descent gate reaches platform 0; arriving at the moon sets `on_moon`.
- `tools/weapon_check.gd`: the four new guns do damage and all ten arenas build. The tool was fixed to make its bot through `mp.refresh()`; it had failed the same way on `main`.
- `tools/portal_gun_check.gd`: passes.
- `tools/city_shot.gd` (22 windowed shots, inspected): overview, start roof, street, three interiors, the five landmarks, highways from above and at road level, both stations, the rail through the towers, the climb, the moon, the descent pad and the Depths.
- `tools/city_perf.gd` at 1280x720 on an RX 6600: 42 fps average, minimum 28, 789 draw calls.
  - For comparison: 58 fps for the deleted compact city, 18.6 fps for plain Tower City.

Not yet tested or still open:

- A full human playthrough.
- The Depths screenshot is taken from a parked camera and doesn't show the platform. The descent was checked by the probe only.
- Frame rate in the dense core is below the compact city's.
- Highway traffic doesn't react to a player's car beyond vanishing where it overlaps.
- Multiplayer vehicles.

The sections below describe earlier passes and are kept for history.

Status (11 December 2026, City-to-Moon rebuild, superseded): the open-world selection was
`sky/city_moon.gd`: a compact 7x7-block city about 380 m across, with eight enterable buildings,
three landmarks, a central ascent tower and lift, an elevated ring road, a road tunnel, a
 two-station rideable train, two drivable vehicles (car and truck), 24 pedestrians, and a direct
vertical climb to the moon at (0, 1480, 0). The old Tower City and Great Tree scripts remain on
disk but are no longer loaded; their streaming, climb, depths, traffic and landmark helpers were
salvaged. The Depths/Hell descent is preserved, with the city well handing the player to
platform 0.

Second pass (later on 11 December): the road tunnel is now a real underpass below the
z = -28 street (open ramps from x = +/-132 down to a lit 8 m-deep deck between x = +/-100; the
ground and road paint were rebuilt so nothing solid crosses the street grid). Street traffic is
16 lane cars and trucks that follow the road surface through the tunnel, keep their distance,
give way at crossings and stop for the player; press E beside one to hijack it. Driving uses a
chase camera, refuses to let you out above 9 m/s, and only lets you out where a standing
capsule fits on solid ground. Cars reach 32 m/s, trucks 17 m/s with slower steering.
Interiors have lit ceiling panels in each building's colour. The portal gun is its own weapon
(slot 15, key V): left click places one portal, right click the other.

Validated by tools in `tools/`: `city_probe.gd` (lifts, car enter/exit, the train carries the
player with zero drift at 14 m/s, the moon sets `on_moon`, the well reaches platform 0),
`city_drive_check.gd` (hijack, exit refused at speed, safe exit 2.45 m beside the car, car vs
truck acceleration, a car driven east-to-west through the whole tunnel, ambient traffic closest
pair 5.25 m over 20 s), `portal_gun_check.gd` and `weapon_check.gd` (all ten arenas still build).
`city_perf.gd` measured 59.8 fps average (min 58, vsync-capped) at 1280x720 with 364 draw calls,
6 353 nodes and 55 physics bodies, windowed on an RX 6600.

Not yet tested: a full human playthrough of every interior, every climb step with the real
controller, every road/tunnel junction, NPC traffic reactions beyond a basic yield, and
multiplayer vehicles. Vehicles are gated off in connected rooms; the train is local. The old
sections below describe the two-world era and are kept for history; they do not describe the
current open world.

## What was studied

The newest code, `Z:/GITHUB/_GAMES/SKYJUMP3D` (branch `live`, commit 7720ca9, same as GitHub): its
README, overview, the world rules in `todo.md`, and the world generator, biomes and grapple. Not every
line. The published site is older than this folder and does not have the Wildwood jungle world.

## Why new levels came out the same

The rule they were first built to is still written in the code: every new level must feel like the same
game as level 1, with the same hub network, moon, hell platforms and dungeon framework, changing only
the looks and dungeon themes. Three levels built that way were later cut as clones.

Wildwood replaced the towers with trees and has its own heights, bosses and dungeons, but it is still
laid out by the same shared network function with a different shape passed in.

## The fix: share the parts, never the layout

| Shared by all worlds | Owned by each world |
|---|---|
| Movement, grapple, glide, weapons | Where you start |
| Platform behaviours (moving, crumbling, bouncy) | How platforms are arranged, and its own code for it |
| Creature behaviours | Which layers exist above and below, in what order |
| Biome system, streaming, multiplayer | How you travel between them, and its landmarks |

A world is its own small script that answers one question: "what is in this chunk of space?" There is no
base layout to copy. A tower city can scatter rooftops; a great tree can wind branches around a trunk;
neither inherits from the other.

Guard rails:
- Build two very different worlds early (tower city and great tree), before adding content.
- A map tool draws each world from the side and from above. If two look alike, the new one is not done.
- No rule anywhere says a world must resemble another.

## World rules carried over from your SkyJump notes (31 October)

- Every world contains all the biomes.
- Underground caverns run down to platform -666. Fire and hell appear only below that.
- Psychosis is horror mixed with psychedelia: sickly violet, acid green and magenta, never fire.
- Every world has a moon, space planets and six dungeons. Where they are and how you reach them belongs
  to the world.
- Each world starts you at its own height and place, with its own landmark in view.
- Platforms vary in shape and size. A biome shows on a platform's underside and rim; plain platforms get
  a grey underside and hazard stripes. (Your notes list this as a proposal.)
- Reaching the lowest platform opens 14 to 112 more.
- Up to six players, with the host choosing co-op or free-for-all.

## What we keep

- **Open exploration in every direction.** Down to numbered platform 1 and below into negative numbers,
  underground and hell. Up to clouds, the moon and other planets.
- **Fall forever.** Miss everything and you drop back in from the top of the sky.
- **Biomes that change the whole world** when you land: sky, light, platform skin, props, weather,
  music, creatures and one rule (jungle weakens jumps, ice slides). Neighbouring platforms at a similar
  height share a biome.
- **Creatures that change with the biome.** One monkey: shoves you in the jungle, dances with glow
  sticks at the rave, stutters and teleports in the glitch.
- **Movement:** grapple, double jump, glide, then hoverboard, wall climbing, ground pound, rail grinding
  and vehicles.

Starting movement values: gravity 30, jump 11.5, second jump 10, run 9, glide fall 3 for 8 seconds,
grapple range 110, pull 85, top speed 46.

The six dungeons built for the unused level "The Between" are a ready stock of ideas.

## What we change

- **Streaming world.** Build only the chunks near the player, from a shared seed. This is what makes
  "no limits" affordable. Space is reached by travelling, with the world re-centred so distant physics
  stays accurate.
- **Dungeons as their own scenes.** A huge landmark on the horizon; step through its door and the inside
  loads separately. Rooms are hand-made pieces, then a boss, then a rare gun.
- **Small files.** One job each, in a `sky/` folder. The arena shooter stays as its own menu choice, and
  the 3,600-line `game.gd` does not grow.
- **Performance from day one.** Repeated platforms and props drawn in batches; the web build is measured
  at each step.
- **Multiplayer.** The game is still client-trusted. Creatures and bosses can be shared with a host
  running them; hit decisions remain client-side.

## Steps (each one ends in something you can play)

1. **Movement playground — implemented.** Movement supports double jump, glide and grapple; tuning
   still needs hand-play.
2. **Endless sky — implemented.** Streamed platforms, numbering and fall-and-loop are in place.
3. **Two worlds — implemented.** Tower City and Great Tree have separate layouts and a map tool.
4. **Biomes — first pass implemented.** Landings change the sky, fog, light, platform tint, grade,
   weather and nearby creatures. Shape changes to platforms and the distant backdrop remain next.
5. **The ends — implemented first cut.** Moon routes, depths and planets exist; hazards and balance
   still need play.
6. **Co-op — first pass implemented.** Creatures and bosses share through the host; test full
   multiplayer traversal and encounter behavior.
7. **First dungeon — not built.** Halloween house, boss and rare gun remain a future feature.
8. **Vehicles, planets, more worlds and dungeons — partly built / future.** The five planets exist;
   vehicles and further worlds/dungeons do not.

## Decided on 8 December

- Look: trippy, mixed with the arena shooter's grit, and much darker. Parts of it become a horror game.
- No building or mining.
- Co-op and two teams (neon green, neon purple), plus bots with several difficulty levels, in both the
  arenas and the open world. The arenas have this now.
- Arena weapons have unlimited ammo. In the open worlds, the rifle is the starting weapon and other
  guns use limited ammo from pickups; pickups also provide health and energy.
- Sprint uses an energy bar that refills.

## Still open

- Which extras matter: the home base guide and missions, gore, enemy voices, score?

## Built: depths, planets, pathways, enemies

Layout (metres, +y up): platform n >= 0 is at y = 6n, n < 0 at y = 3n. Code, all in `sky/`:

- `layer.gd`: what the world asks of a layer.
- `depths.gd`: platform 0 gates the descent, then milestone stations lead through -666 into Hell
  at -800 and the Furnace Throne at -1000. Hellfire returns the player to the upper world.
- `space.gd`: Mars, Jupiter, Saturn, The Rot, Osis, past the moon.
- `paths.gd`: scattered routes between y 18 and the build top.
- `enemy_kinds.gd`, `critters.gd`, `enemy_bar.gd`: swarmers, fodder, fighters, elites, bosses.

Checked by script with the game's movement: every step of the city descent (0 to -1000), the first 79 steps of
the tree's, and the city's stepping rocks to all five planets.

Still open:

- No hand play: balance, hazards and boss fights are untuned.
- Not tried: grapple routes, pathway jumps, the tree's planet route, multiplayer, running the web build.
- Creature/boss sharing is in place, but multiplayer traversal, traps and pickups still need a
  coordinated playtest. Pickups remain local to each player.
- Bosses pass through rock. The slide kick does not hit creatures.
