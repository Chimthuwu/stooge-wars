# Arena master audit

Operation Arena Renaissance, started 2026-12-25. All 18 maps in `MapCatalog.arenas()`. City to Moon and Journey are outside it.

**How it was looked at.** Six eye-height views a map, from standing points spread over its own walking graph, plus high views of the small maps (`tools/env_shot.gd`). Pickups were read out of the running game after swaps, fills and dropped ammo boxes (`tools/arena_check.gd`, `REPORT=file.json`). A view shows what is there; it does not show how a match plays. Nothing below is a claim about balance.

**Status** is at the end of this file and is updated batch by batch.

## Effective pickups at the baseline

Distance is from each spawn to the first gun: along the navigation graph plus the straight bit at each end. It is an approximation, not a walked route. "Off graph" counts pickups with no graph node within 12 m on their level: they need a jump, a hook or a ride, or bots simply never learn of them.

| Map | Guns | Kinds | Health | Power | Spawn to gun, median / worst | Sharing a spot | Stuck in solid | Off graph |
|---|---|---|---|---|---|---|---|---|
| 0 Bridgeworks | 15 | 12 | 2 | flak×2 portal×1 | 18 / 39 m | 0 | 0 | 13 |
| 1 Reactor Foundry | 14 | 11 | 2 | flak×2 portal×1 | 18 / 35 m | 0 | 0 | 16 |
| 2 Helix Station | 15 | 10 | 6 | flak×2 portal×1 | 22 / 65 m | 0 | 3 | 2 |
| 3 Salvage Yard | 15 | 13 | 8 | flak×2 portal×1 | 61 / 98 m | 1 | 1 | 10 |
| 4 Psychosis Basin | 14 | 11 | 3 | flak×2 portal×1 | 6 / 38 m | 0 | 1 | 3 |
| 5 Deck 16 | 15 | 12 | 19 | fury×1 leap×1 portal×1 | 24 / 55 m | 19 | 0 | 1 |
| 6 Stone Quarry | 29 | 16 | 18 | flak×4 fury×1 portal×1 | 72 / 166 m | 0 | 0 | 1 |
| 7 Dustbowl Divide | 32 | 16 | 21 | flak×4 fury×1 portal×1 | 37 / 86 m | 0 | 0 | 6 |
| 8 Lowline | 17 | 14 | 10 | flak×1 fury×1 portal×1 | 33 / 43 m | 1 | 0 | 4 |
| 9 Blackwater Lock | 24 | 14 | 9 | flak×2 fury×1 portal×1 | 24 / 48 m | 8 | 4 | 11 |
| 10 Vice District | 42 | 14 | 17 | flak×2 fury×1 portal×1 | 11 / 34 m | 0 | 0 | 12 |
| 11 Orbital Siege | 15 | 12 | 2 | portal×1 | 31 / 75 m | 0 | 0 | 9 |
| 12 Kickflip District | 24 | 14 | 15 | flak×1 fury×1 portal×1 | 32 / 59 m | 1 | 1 | 3 |
| 13 Neon Shores | 48 | 15 | 38 | flak×2 fury×1 portal×1 | 71 / 98 m | 0 | 0 | 3 |
| 14 Fogbound | 16 | 13 | 3 | flak×1 fury×1 portal×1 | 20 / 38 m | 0 | 0 | 4 |
| 15 Jurassic Island | 71 | 16 | 44 | flak×2 fury×1 portal×1 | 40 / 97 m | 6 | 11 | 0 |
| 16 Redline City | 71 | 15 | 33 | flak×2 fury×1 portal×1 | 60 / 140 m | 1 | 2 | 9 |
| 17 Midnight Interchange | 71 | 17 | 38 | flak×2 fury×1 portal×1 | 58 / 81 m | 1 | 4 | 0 |

The counts include the spread that `game.gd` adds (`_spread_guns`, `_spread_supplies`). That fill is another session's work in progress on this date, so counts will move.

## What the pickup pipeline does

1. The builder lists pickups in `arena_info.pickups`. `game._with_weapons` tops the list up from `weapon_spots`, then fills gaps.
2. `_spawn_pickups` drops every `ammo` entry in an arena. **Arena guns are unlimited and this is still the rule** (`tools/pickup_check.gd` tests it), so the 30-odd `ammo` entries in the older builders do nothing. They are left out of every count here. The rule was not changed.
3. Every entry without `fixed: true` goes through `extras.swap()`: a launcher, shotgun, sniper or laser has a **55% chance of becoming something else**, decided by its position. So a "sniper on the high perch" was often not a sniper. The brief's suspicion is confirmed for Bridgeworks, Foundry, Helix, Yard and Vice.
4. The first unfixed gun in a list that has no laser is **turned into the pulse rifle**, so a map's first named gun is the least reliable one. Marking it `fixed` avoids that.

## Findings that cross maps

- **Bridgeworks and Foundry are one arena in two colours**: same enclosure, same crates, same seven floating decks at the same places, same gun list.
- **The small maps are too dark to read at eye height.** Bridgeworks, Foundry, Helix and the Yard are close to black away from their lamps.
- **Guns hang on floating slabs** in Bridgeworks, Foundry and the Yard. The slabs belong to no building and are the reason the places do not look like places.
- **Deck 16 hands out two guns on one plate** in four spots, and a gun (`fred`) that no longer exists.
- Baked and runtime maps built since November (Neon, Redline, Midnight, Jurassic) are far ahead of the rest.

## Order of work

1. Bridgeworks, Reactor Foundry, Helix Station, Salvage Yard
2. Orbital Siege, Psychosis Basin, Fogbound, Deck 16
3. Blackwater Lock, Stone Quarry, Dustbowl Divide, Lowline
4. Vice District, Kickflip District, Neon Shores
5. Jurassic Island, Redline City, Midnight Interchange

This is the brief's own order with Orbital and Blackwater moved to the front of their batches: they look the least finished.

## The arenas

### 0 Bridgeworks

- **Built by:** `arena_builder.gd` `build_bridgeworks`, `_dress_bridgeworks`; hookable trusses via `add_grapple_box`
- **Identity:** A walled yard with a slab bridge in it. Nothing says bridge works
- **Landmarks:** The transit bridge, five trusses
- **Architecture and detail:** Good wall bays and plate textures; repeated on all four sides
- **Empty or weak:** The whole outer 20 m of floor; the bridge is held by six posts and spans nothing
- **Interiors:** None
- **Traversal and combat:** Three heights (0, 3.5, 7 to 9 m), two ramps, two pads, hooks. Sound
- **Weapons:** Sniper on the 28 m float is a sniper; the other authored guns are swapped. Same list as Foundry
- **Health and power:** Two health packs, both on the ground
- **Navigation and collision:** Graph covers floor and catwalks only
- **Interactions:** Jump pads, grapple trusses
- **Signature feature:** The trusses you can swing from
- **Room to grow:** A real suspension bridge overhead, with towers and anchorages in the four empty corners
- **Proposed:** Suspension towers and main cables with hangers over the bridge; anchorage blocks with an open room; a control cabin; cable drums and a girder on a travelling crane; daylight between structures; own gun list with fixed high-value pickups
- **Priority / size:** High / medium

### 1 Reactor Foundry

- **Built by:** `arena_builder.gd` `build_foundry`, `_dress_foundry`; `lava.gd` cuts the troughs and pours the slag
- **Identity:** Bridgeworks in orange, saved by the slag troughs
- **Landmarks:** A 3 m glowing drum on a table, called the reactor
- **Architecture and detail:** Same wall bays and crates as Bridgeworks
- **Empty or weak:** The core is invisible from most of the floor; outer bays are empty
- **Interiors:** None
- **Traversal and combat:** Ring at 4 m, core at 8 m, two ramps, two pads
- **Weapons:** Same list as Bridgeworks; one square of the plan has no gun
- **Health and power:** Two health packs
- **Navigation and collision:** Graph leaves out the ring and core
- **Interactions:** Slag surges (`lava.gd`)
- **Signature feature:** The slag surge
- **Room to grow:** A containment vessel that fills the middle of the map and can be seen from every corner
- **Proposed:** A tall containment vessel over the core with coolant risers, ladles over the troughs, blast furnaces against two walls, a cold coolant side against a hot casting side, a control room; own gun list
- **Priority / size:** High / medium

### 2 Helix Station

- **Built by:** `extra_levels.gd` `build_station`, `_helix_nodes/_edges`
- **Identity:** Cathedral under the world. Strong idea
- **Landmarks:** Pit, four piers, ritual circle, great eyes
- **Architecture and detail:** Good masonry and vault
- **Empty or weak:** So dark that tiers cannot be told apart; the galleries are bare bands of floor
- **Interiors:** Four corner crypts with an altar each
- **Traversal and combat:** The best vertical layout of the small maps: pit, 0, 6, 10, 14 m, twelve ramps
- **Weapons:** Ten kinds, three nailers; `launcher`/`shotgun` pairs swapped
- **Health and power:** Six health packs, two of them **inside** the crypt altars
- **Navigation and collision:** Two health packs and an arc rifle stuck in solid
- **Interactions:** Pads, watching eyes
- **Signature feature:** The pit you can climb out of
- **Room to grow:** Machinery that explains the name Helix; a reason to walk each gallery
- **Proposed:** Light by tier (ember on the floor, violet at the ring, cold at the balcony, green in the pit); wall niches and tombs along the ring, an organ or winding gear on the gallery, a bell over the pit; a prize at the pit floor; unstick pickups
- **Priority / size:** High / medium

### 3 Salvage Yard

- **Built by:** `extra_levels.gd` `build_yard`, `Builder.dress_yard`
- **Identity:** Neon container lanes. No scrap anywhere
- **Landmarks:** Crane deck, two stone arches copied from Helix
- **Architecture and detail:** Containers good; ground is one tone; black puddles read as holes
- **Empty or weak:** Every lane between containers is bare; the floating decks are neon slabs
- **Interiors:** None
- **Traversal and combat:** Lanes, a crane deck, three high decks with good ramps
- **Weapons:** Three guns within 13 m on the north-east deck; two entries at one point; spawns up to 98 m from a gun
- **Health and power:** Eight health packs; one has no floor
- **Navigation and collision:** Several pickups hang in the air because the containers under them were left out
- **Interactions:** Five pads
- **Signature feature:** The crane
- **Room to grow:** Heaps of cars, a crusher, a workshop
- **Proposed:** Crushed-car stacks, scrap heaps with collision, a magnet crane, a car crusher, an open workshop shed, a watchman's cabin, oil and tyre stacks; remove the stone arches; rebuild the pickup list
- **Priority / size:** High / medium

### 4 Psychosis Basin

- **Built by:** `psychosis_basin.gd`
- **Identity:** Ruin in a violet lake, watched. Distinct
- **Landmarks:** The broken arch and its eye
- **Architecture and detail:** Stone reads well; symmetrical to a fault
- **Empty or weak:** Outer platforms are empty rectangles; under the galleries is bare
- **Interiors:** None
- **Traversal and combat:** Deck, galleries at 8 m, four outer decks, two pads
- **Weapons:** Eleven kinds, six of them round the middle
- **Health and power:** Three health packs for 140 m
- **Navigation and collision:** One arc rifle inside a pillar foot
- **Interactions:** Pads, eyes that follow
- **Signature feature:** The arch eye
- **Room to grow:** Hidden chambers, things that move when unwatched
- **Proposed:** Asymmetry: each outer deck becomes a different place (drowned colonnade, statue field, hanging stair, sealed chapel with a room in it); slow floating masonry; whispers
- **Priority / size:** High / medium

### 5 Deck 16

- **Built by:** `ut99_arena.gd` `build_deck16`, scene imported locally to `ut99_imported/` (not in the repository)
- **Identity:** The original, faithfully
- **Landmarks:** Slime vats, lifts, sniper ledge
- **Architecture and detail:** Original geometry; pink trim lines are ours
- **Empty or weak:** Nothing to add
- **Interiors:** As original
- **Traversal and combat:** As original
- **Weapons:** Authentic plates hold two guns each, because spot fills land on item spots; `fred` is not a gun
- **Health and power:** 19 health items (original vials); the portal module spawns at y -100
- **Navigation and collision:** None
- **Interactions:** Lifts, teleporter, slime
- **Signature feature:** The slime floor
- **Room to grow:** None wanted
- **Proposed:** Fix the doubled plates, the dead gun and the lost portal module. No layout change
- **Priority / size:** Medium / small

### 6 Stone Quarry

- **Built by:** `quarry_expanse.gd`, `quarry_works.gd` (`extra_levels.build_quarry` is only the stand-in when that file is missing)
- **Identity:** Dusk quarry; cliffs, crusher, tunnels
- **Landmarks:** Cliff eyes, crusher plant, pit bridge
- **Architecture and detail:** Strong strata; plant is good
- **Empty or weak:** Wide sand between places at the rim
- **Interiors:** Crusher house, sheds, tunnels
- **Traversal and combat:** Roads, terraces, tunnels, bridge
- **Weapons:** 29 guns of 16 kinds; worst spawn 166 m from a gun
- **Health and power:** 18 health
- **Navigation and collision:** Clean
- **Interactions:** Vehicles, conveyors
- **Signature feature:** The pit crossing
- **Room to grow:** Abandoned workings on foot
- **Proposed:** Guns at the far spawns; an abandoned survey camp and a dragline in the emptiest stretch
- **Priority / size:** Medium / medium

### 7 Dustbowl Divide

- **Built by:** `dustbowl_divide.gd`, `dustbowl_works.gd`, `dustbowl_sky.gd`
- **Identity:** Two bases across a riverbed
- **Landmarks:** Broken dam, mesas, wind pumps
- **Architecture and detail:** Good outdoors
- **Empty or weak:** Rooms are plain concrete boxes with one block in them; the same base twice
- **Interiors:** Base rooms, barns
- **Traversal and combat:** Long sight lines balanced by the riverbed
- **Weapons:** 32 guns of 16 kinds
- **Health and power:** 21 health
- **Navigation and collision:** Clean
- **Interactions:** Vehicles
- **Signature feature:** The broken dam
- **Room to grow:** Give the two sides different owners
- **Proposed:** Furnish the bunkers; mark the bases as two different forces
- **Priority / size:** Medium / medium

### 8 Lowline

- **Built by:** `lowline*.gd`
- **Identity:** Lived-in housing. Strong
- **Landmarks:** Viaduct, market, tenement
- **Architecture and detail:** Detailed
- **Empty or weak:** Motor pools
- **Interiors:** Many
- **Traversal and combat:** Streets, roofs, viaduct
- **Weapons:** 17 guns for a 300 m map, the thinnest of the large ones
- **Health and power:** 10 health
- **Navigation and collision:** One pack shares a spot with a railgun
- **Interactions:** Shuttle, weather, traffic lanes
- **Signature feature:** The climbable tenement
- **Room to grow:** Motor pools
- **Proposed:** More guns placed by street: tenement roof, laundrette, underpass; unshare the spot
- **Priority / size:** Medium / small

### 9 Blackwater Lock

- **Built by:** `blackwater_lock.gd`, `blackwater_works.gd`
- **Identity:** Flood control on paper; a car park in the dark in the pictures
- **Landmarks:** Gantry, crest road
- **Architecture and detail:** White streaked walls burn against black ground
- **Empty or weak:** The chamber floor; party lights and searchlights do not belong
- **Interiors:** Pump galleries
- **Traversal and combat:** Chamber, crest, galleries
- **Weapons:** 24 guns; five spots hold two or three things
- **Health and power:** 9 health
- **Navigation and collision:** Four pickups in solid
- **Interactions:** Vehicles
- **Signature feature:** The drained chamber
- **Room to grow:** The gates themselves
- **Proposed:** Bring walls down to wet concrete with tide marks; a great lock gate with leaks; pump sets; gauge boards and emergency lamps in place of party lights; repair pickups
- **Priority / size:** High / medium

### 10 Vice District

- **Built by:** `vice_district.gd`, `vice_architecture.gd`, `vice_life.gd`, `vice_venues.gd`, `vice_sewer.gd`, `vice_subway.gd`
- **Identity:** Night strip. Strong
- **Landmarks:** Casino, subway, signs
- **Architecture and detail:** Dense
- **Empty or weak:** The bypass tunnel's long bare walls
- **Interiors:** Many
- **Traversal and combat:** Streets, roofs, sewer, subway
- **Weapons:** 42 guns; the curated entries are not `fixed`, so most lost their identity
- **Health and power:** 17 health
- **Navigation and collision:** Clean
- **Interactions:** Metro, venues, crowds
- **Signature feature:** The metro
- **Room to grow:** Tunnel
- **Proposed:** `fixed` on the curated guns; give the bypass wall niches, doors and pipes
- **Priority / size:** Medium / small

### 11 Orbital Siege

- **Built by:** `vault/orbital_siege.gd`, `vault/orbital_siege_live.gd` (baked by `bake_vault`)
- **Identity:** Blocks on a slab beside a planet
- **Landmarks:** The relay eye wheel
- **Architecture and detail:** Untextured slabs with white strips; brick used as metal
- **Empty or weak:** The deck between places; the fins have no meaning; no rooms at all
- **Interiors:** None
- **Traversal and combat:** Two concourses, a trench, a hall roof
- **Weapons:** 15 guns of 12 kinds
- **Health and power:** Two health, both in the trench
- **Navigation and collision:** Clean
- **Interactions:** Freight lift, launch pad
- **Signature feature:** The relay
- **Room to grow:** Hab and dock modules
- **Proposed:** Pressurised modules to walk through, a docking arm with a freighter, comms dishes, tanks and pipe runs, deck plating with markings; health on the upper routes
- **Priority / size:** High / large

### 12 Kickflip District

- **Built by:** `vault/kickflip_district.gd`, `kickflip_places.gd`, `kickflip_skate.gd`
- **Identity:** Skate quarter. Strong
- **Landmarks:** Drain, bowls, elevated line
- **Architecture and detail:** Large flat brick sides
- **Empty or weak:** Blank side walls of the hall and the indoor park
- **Interiors:** Park, hall, shops, garage
- **Traversal and combat:** Good lines through
- **Weapons:** 24 guns of 14 kinds
- **Health and power:** 15 health
- **Navigation and collision:** One health pack in solid, one spot shared
- **Interactions:** Railway, weather
- **Signature feature:** The drain under the eyes
- **Room to grow:** Side walls
- **Proposed:** Windows, pipes and a mural on the blank walls; repair two pickups
- **Priority / size:** Low / small

### 13 Neon Shores

- **Built by:** `vault/neon_*.gd`
- **Identity:** Coast resort. Strong, reworked today
- **Landmarks:** Undertow, pier, hotels
- **Architecture and detail:** Good
- **Empty or weak:** None major seen
- **Interiors:** Many
- **Traversal and combat:** Good
- **Weapons:** 48 guns; ring-road spawns 58 to 98 m from one
- **Health and power:** 38 health
- **Navigation and collision:** Clean
- **Interactions:** Monorail, opening hours, traffic
- **Signature feature:** Club Undertow
- **Room to grow:** None now
- **Proposed:** A gun near each ring-road spawn
- **Priority / size:** Low / small

### 14 Fogbound

- **Built by:** `vault/fogbound.gd`, `fogbound_live.gd`, `fogbound_people.gd` (baked)
- **Identity:** Fog town. Good air
- **Landmarks:** Water tower, ferry, motel
- **Architecture and detail:** Same concrete on every building; everything one blue
- **Empty or weak:** The road and the yard behind the motel
- **Interiors:** Motel room, signal room, hall
- **Traversal and combat:** Small and clear
- **Weapons:** 16 guns of 13 kinds
- **Health and power:** Three health
- **Navigation and collision:** Clean
- **Interactions:** The late ferry
- **Signature feature:** The last ferry
- **Room to grow:** Clues
- **Proposed:** Weathered timber houses, a boat yard, practical lamps in windows, traces of who left; more health
- **Priority / size:** Medium / medium

### 15 Jurassic Island

- **Built by:** `jurassic/` (path in `game.LARGE_MAPS`)
- **Identity:** Dinosaur park. Strong
- **Landmarks:** Visitor centre, falls, East Dock
- **Architecture and detail:** Good
- **Empty or weak:** Long road stretches, which suit it
- **Interiors:** Several
- **Traversal and combat:** Very large
- **Weapons:** 71 guns of 16 kinds; eight spots shared with health
- **Health and power:** 44 health
- **Navigation and collision:** Five pickups sunk in ground or walls
- **Interactions:** Dinosaurs, fences
- **Signature feature:** The herd
- **Room to grow:** None needed
- **Proposed:** Repair shared and sunken pickups; the grapple default and the bare sky stay as they are
- **Priority / size:** Low / small

### 16 Redline City

- **Built by:** `vault/redline_*.gd`, `city_kit.gd`
- **Identity:** Street racing. Strong, reworked this week
- **Landmarks:** Tachometer, car park, meet
- **Architecture and detail:** Good; loading boards show as blank white from behind
- **Empty or weak:** Plain side walls on corner shops
- **Interiors:** Many
- **Traversal and combat:** Good
- **Weapons:** 71 guns of 15 kinds; one spawn 140 m from a gun
- **Health and power:** 33 health
- **Navigation and collision:** Two pickups in solid; the laser shares a spot with the portal gun
- **Interactions:** Races, traffic
- **Signature feature:** The tachometer
- **Room to grow:** None now
- **Proposed:** Repair three pickups; a gun by the far spawn
- **Priority / size:** Low / small

### 17 Midnight Interchange

- **Built by:** `vault/midnight_*.gd`, `city_kit.gd`
- **Identity:** Pass and expressway. Strong, finished today
- **Landmarks:** Shrine, stack, service area
- **Architecture and detail:** Good
- **Empty or weak:** None major seen
- **Interiors:** Many
- **Traversal and combat:** Good
- **Weapons:** 71 guns of 17 kinds
- **Health and power:** 38 health
- **Navigation and collision:** Four pickups in solid; the glaive shares a spot with the portal gun
- **Interactions:** Races, traffic
- **Signature feature:** The pass
- **Room to grow:** None now
- **Proposed:** Repair five pickups
- **Priority / size:** Low / small

## Status

### Batch 1: Bridgeworks, Reactor Foundry, Helix Station, Salvage Yard (2026-12-25)

- **Bridgeworks** (`bridgeworks_works.gd`): suspension towers, main cables and hangers; two anchorages with a room inside and a ramp over the roof to the bridge, so the bridge can now be walked to; an erection gantry that carries the high platforms; crane, cable yard, a girder to run through, a control cabin.
- **Reactor Foundry** (`foundry_works.gd`): a containment vessel over the core, crane runways with ladles, blast furnaces and ingots to the east, coolant tanks and the control room to the west.
- **Helix Station** (`helix_works.gd`): the double helix, a use and a light for each storey, the pit's ossuary with Fury in the middle of it, three pickups taken out of solid stone.
- **Salvage Yard** (`yard_works.gd`): pressed cars, scrap heaps, a working crusher, a magnet crane, the breakers' shed. The church arches and most of the neon are gone, as are the three guns on one deck.
- All four have their own gun list, placed and `fixed`.
- Checked: `arena_check`, `ramp_check` (102 walks) and `arena_play` on the four, and by eye.

### Batch 2: Orbital Siege, Psychosis Basin, Fogbound, Deck 16 (2026-12-25)

- **Orbital Siege** (`vault/orbital_siege_works.gd`): crew quarters and a greenhouse to walk through, a docking arm over the drop with a freighter's hold at the end, dishes, tanks, deck plating, light from the planet. Panels no longer burn white.
- **Psychosis Basin** (`psychosis_works.gd`): the four outer decks are four places: a chapel with its pews on the ceiling, statues that turn when nobody looks, a broken stair in the air with the sniper on top, a colonnade going into the lake. Ribs over the causeway; whispers.
- **Fogbound** (`vault/fogbound_works.gd`): four timber houses to go into, a boat yard behind the motel, and what people left on the way to the lake.
- **Deck 16**: layout untouched. The extra guns the game adds now go to the emptiest places instead of on top of the original items; the pickup nobody could take is a Glaive.
- Checked: `arena_check`, `ramp_check`, `arena_play` (and `deck16_play`), and by eye.

### Batch 3: Blackwater Lock, Stone Quarry, Dustbowl Divide, Lowline (2026-12-25)

- **Blackwater Lock** (`blackwater_lock._bank`, `blackwater_works.gd`): a drainage gallery cut into each bank, two ways in and a shaft to the sky. Number 1 is working (pumps, a watch desk, the river's level on the wall); number 2 was flooded and left. The north gate leaks. Walls are wet concrete instead of white, and the party lights and searchlights are gone.
- **Stone Quarry** (`quarry_old.gd`): a dragline to climb into on the south rim, its bucket big enough to stand in; the Old Cut, the ruined hamlet of the first quarrymen, in the empty north-east. Guns on the pit floor.
- **Dustbowl Divide** (`dustbowl_bases.gd`): the two identical forts are now two sides, the Basin Water Company (west) and the Saltmen (east), with their halls and armouries furnished and a gun list each.
- **Lowline** (`lowline_more._lift`): a lift bay in each motor pool; one gun to a street and something at the end of every climb.
- `lowline_walk_check` keeps its walker alive: the sparring bot found the new guns and shot it on the stairs.
- Checked: `arena_check`, `arena_play`, `arena_life_check` and `ramp_check` on the four, the two Lowline walks, and by eye.

### Batches 4 and 5: Vice, Kickflip, Neon, Jurassic, Redline, Midnight (2026-12-25)

- **Vice District** (`vice_undercity.gd`): eight stretches of the sewer belong to somebody now: a camp, a noodle bar, a mushroom farm, left luggage, a burst main, a wall of eyes with candles, a card table and Under Street with its front doors. The other bays carry bricked arches, storm drains, doors, rungs and cabinets. The east-west tunnels were a metre wider each side than their own rails and pipes, which hung off the wall; they are lined. Curated guns are `fixed`.
- **Kickflip District** (`kickflip_places.brickwork`): the hall's and the indoor park's long blank sides have a plinth, piers, steel windows, bricked-up ones and rainwater pipes. The station's back wall (`rail/station.gd`, Neon's too) is tiled and ribbed instead of blank white.
- **Neon Shores**: a gun by each far ring-road spawn; the drive-in footpath goes round a parked car it used to run through.
- **Jurassic Island**: the falls' cliff stood across the west road, the substation in the lane of the south one and Flight Ops on the edge of a third. All three stand beside the road now, on footings.
- **Redline City**: guns by the far spawns; the "blank boards" were washing on a line, and look like it.
- **Midnight Interchange**: guns by the far spawns, nothing inside a counter.
- **Every map** (`game.gd`): guns no longer land on the portal gun, on a health pack or inside a wall, and power packs and beams really do keep away from spawns (the key was misspelt).
- **Bots** (`arena_riding.gd`): one that cannot reach the vehicle it is walking to gives up after 3 s. It used to push against the wall for the rest of the match, which is why Redline's bot never arrived.
- **Zombie pace test** (`tools/zombie_maps_check.gd`): finds itself a clear run and keeps its player alive; a building from batch 1 stood in its old one.
- Pictures: [batch 3](renaissance-batch3.jpg), [batches 4 and 5](renaissance-batch45.jpg).
- Checked on all 18: `arena_check` 352 passed, 0 failed.

### Not done, and known

- Astra was not available in this session; the design work was done here.
- The bypass road under Vice was already painted and signed along its length, so it was left alone.
- Frame rate was measured for Vice only, with other work running on the machine (1280x720): 42 to 105 fps in the tunnels with the undercity and 41 to 101 without, up to 116 more draw calls. The other maps' new pieces were not measured.
- `tools/jurassic_check.gd` presses a menu button that no longer exists and cannot finish. It is not in `run_tests.sh`.
- Balance is not proved by any of these checks: only that a gun is near, reachable and stands free.

### Pickups at run time, before and after

Measured by `arena_check` (`REPORT=`) on the built map. The distance is a straight line from the worst-placed spawn to its nearest gun, not a walked route.

| Map | Guns | Kinds | Health | Power | Farthest spawn from a gun | In solid | Shared |
|---|---|---|---|---|---|---|---|
| 0 Bridgeworks | 15 | 12 → 13 | 2 → 4 | 2 | 29 → 29 m | 0 → 0 | 0 → 0 |
| 1 Reactor Foundry | 14 → 15 | 11 → 13 | 2 → 5 | 2 | 32 → 24 m | 0 → 0 | 0 → 0 |
| 2 Helix Station | 15 | 10 → 14 | 6 → 8 | 2 → 3 | 24 → 27 m | 3 → 0 | 0 → 0 |
| 3 Salvage Yard | 15 | 13 → 15 | 8 → 7 | 2 | 27 → 30 m | 1 → 0 | 1 → 0 |
| 4 Psychosis Basin | 14 | 11 | 3 → 5 | 2 | 11 → 17 m | 1 → 0 | 0 → 0 |
| 5 Deck 16 | 15 → 14 | 12 → 10 | 19 | 1 | 29 → 23 m | 0 → 0 | 19 → 0 |
| 6 Stone Quarry | 29 → 32 | 16 → 13 | 18 → 19 | 5 | 49 → 45 m | 0 → 0 | 0 → 0 |
| 7 Dustbowl Divide | 32 → 37 | 16 → 15 | 21 | 5 | 57 → 42 m | 0 → 0 | 0 → 0 |
| 8 Lowline | 17 → 18 | 14 → 16 | 10 → 8 | 2 | 38 → 28 m | 0 → 0 | 1 → 0 |
| 9 Blackwater Lock | 24 | 14 | 9 → 11 | 3 → 5 | 48 → 50 m | 4 → 0 | 8 → 0 |
| 10 Vice District | 42 → 48 | 14 | 17 | 3 | 34 → 34 m | 0 → 0 | 0 → 0 |
| 11 Orbital Siege | 15 | 12 → 13 | 2 → 6 | 0 → 2 | 36 → 30 m | 0 → 0 | 0 → 0 |
| 12 Kickflip District | 24 | 14 → 15 | 15 | 2 | 46 → 46 m | 1 → 0 | 1 → 0 |
| 13 Neon Shores | 48 → 51 | 15 | 38 | 3 | 51 → 38 m | 0 → 0 | 0 → 0 |
| 14 Fogbound | 16 → 17 | 13 → 12 | 3 → 8 | 2 → 3 | 35 → 45 m | 0 → 0 | 0 → 0 |
| 15 Jurassic Island | 71 | 16 | 44 → 43 | 3 | 97 → 86 m | 11 → 0 | 6 → 0 |
| 16 Redline City | 71 | 15 → 17 | 33 | 3 | 73 → 53 m | 2 → 0 | 1 → 0 |
| 17 Midnight Interchange | 71 | 17 → 18 | 38 → 36 | 3 | 76 → 55 m | 4 → 0 | 1 → 0 |
