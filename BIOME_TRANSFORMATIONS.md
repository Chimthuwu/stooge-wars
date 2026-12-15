# Biome transformations: the city's contract

This is the authoritative description of what a biome platform does to City to Moon. Where another
document disagrees about the city's biomes, this one wins. The mode's own layout is in
`OPEN_WORLD_DESIGN.md`; the current state of everything is in `AGENTS.md`.

## The rule

**Landing on a platform transforms the entire environment, not the platform and not the view.**

A platform carries a biome in its `fate` metadata (`sky/base.gd::_settle`). Standing on it is the
only trigger. The world eases toward that biome's look (`sky/base.gd::_blend_air`), and every system
that draws the city reads the same four numbers:

- `look_mix` = `(jungle, rave, glitch, rain)`
- `look_mix2` = `(arcade, psychosis, snow, hellscape)`

Those eight numbers, plus `tint`, `Journey.SIGNATURE[biome]`, the fog colour, the ambient light, the
key light and the screen grade, are what "the biome" means. Nothing else is allowed to be a second
trigger system.

`Batch.set_look()` pushes the same numbers into every shared material, so:

| System | How it follows the biome |
|---|---|
| Near walls (`sky/tower_city.gd` → `Batch` `CITY_CODE`) | `mixes`/`mixes2` branches recolor every batched box: bark, neon panels, torn blocks, wet stone, ash joints, charred cracks |
| Trees (`GROW_CODE`, leaf cards) | scale up from nothing on `mixes.x`; hidden and skipped entirely in other biomes |
| Psychosis / Hellscape parts (`GEAR_CODE`) | scale up on `mixes2.y` and `mixes2.w`: the whole tower's body bends (`_bend_skin`) and the hall interiors are marked (`_room_marks`) |
| Distant skyline (`sky/far.gd`) | the far material's own `mixes`/`mixes2`, trunk-shaped tower mesh, crown profiles, ember specks |
| Platform decks (`sky/biomes.gd` `SKIN_SHADER`) | one batched plane per deck, shaped and colored by biome id |
| Sky, fog, light, grade (`sky/base.gd::_blend_air`) | lerped every frame from `Biomes.DATA[biome]` |
| Ambient traffic (`sky/highways.gd`) | cars become herds on `mixes.x` |
| Ambient life (`sky/city_life.gd`) | birds, nests and monkeys appear on `mixes.x` |
| Halls, railway, landmarks, highways | the same wall shader, so they change with the rest |

Newly streamed chunks inherit the active look because they are built from the shared materials and
`Batch` sets their visibility from the current state as they merge. Leaving a biome leaves nothing
behind: the numbers drain back to zero, the tree parts are hidden and their materials collapse, the
city's own walls return to concrete, and the life and the herds switch off.

## The biomes

| Id | Biome | Platform | The whole city becomes |
|---|---|---|---|
| 0 | Plain | bare deck, no glow | the abandoned vertical metropolis: concrete, lit windows, skybridges, neon rims |
| 1 | Jungle | green stripes | a forest: every tower a trunk with branches, leaf-card crowns, vines down the facades, layered canopy, a forest skyline, birds, nests, monkeys, and herds instead of traffic |
| 2 | Rave | magenta stripes | dark glassy panels with glowing seams, low gravity, neon air |
| 3 | Glitch | teal stripes | torn blocks, misfiring jumps, cold static light |
| 4 | Rain | blue stripes | wet stone, heavy fog, rain light |
| 5 | Snow | white stripes | frost, sliding, pale air |
| 6 | **Psychosis** | violet stripes | the same city, wrong: leaning slabs of its own facade, windows in the wrong places, doorways hung on nothing, fragments floating over roofs, eyes set in the walls, beneath bruised violet and sick green light |
| 7 | Arcade | green stripes | pixel blocks, snappy jumps |
| 8 | **Hellscape** | crimson stripes | the burnt ruin: charred stone, spikes through the roofs, fire only in the cracks, chains off the edges, dark crimson sky with an ash-red key light |

Psychosis and Hellscape are deliberately **never rolled** by `Biomes.at()`. They exist only on the
platforms built on purpose (see below), which is what makes them worth finding.

## The special platforms

`sky/city_world.gd::SPECIAL_SITES` is a fixed list of six blocks, in a fixed order:

| Biome | Blocks |
|---|---|
| Psychosis | (-3, 3), (4, -2) |
| Hellscape | (2, 5), (-5, -4) |
| Jungle | (5, 1), (-2, -5) |

Each is a plain tower rooftop between 150 m and 520 m: never a hall, a giant or a landmark; if the
listed block fails that test the builder steps to a plain neighbour, deterministically. The block
gives the tower, the tower gives the roof, and the roof gives the platform: a 20 m deck with a step
up, a rim of the biome's own colour, a ring in the middle, a beam 124 m tall and a label, so it is
visible from the next roof over. Its deck's `fate` is the biome.

The same seed produces the same towers on every machine, and the sites are constants, so every
client in a shared city runs the same transformation numbers for the same platform. There is one
world state per world, owned by the world that built it: clients agree because they agree about the
city, not because they talk about the biome.

## Per-biome requirements

Each biome has to answer all of these, and each is checked in the code or in the tests named here.

- **Platform appearance** — a rim, a ring and a beam in `Journey.SIGNATURE[id]`; see above.
- **Near geometry** — the walls' shader branch, plus (Jungle) trunks, boughs, collars and vines of
  leaf cards, and (Psychosis/Hellscape) `_biome_gear` parts, the leaning body of every tower
  (`_bend_skin`) and the marks inside every hall room (`_room_marks`). All of it decoration: no
  collision is ever added for a biome.
- **Whole towers, not facades** — a dark city owns a tower, not a chunk of it (`mood` in
  `_biome_gear`). From a little under half its height the tower carries a sleeve of its own stone
  that steps sideways as it rises and a crown that leans with it, so the outline of the building
  bends; the plates skip the face a hall's way in is on, so the door stays visible and reachable.
- **Inside the halls** — every room of a hall is marked by both dark looks, built in every look and
  scaled on their own numbers: eyes in the walls, a doorway hung on nothing, a slab out of the
  ceiling and pieces left hanging (Psychosis); charred spurs from the floor and ceiling, fire only
  in wall cracks and a chain (Hellscape). No part of it is solid, so the rooms play the same.
- **Far geometry and skyline** — `sky/far.gd`, same numbers; the far towers are the same trunks and
  crowns in the jungle, and ember specked silhouettes in the Hellscape.
- **Highways and railway** — the wall shader does it; the railway's walls and the highways' walls are
  batched the same way. Ambient traffic becomes herd animals in the jungle (`herd` in
  `sky/highways.gd`). Drivable cars, the bay, hijacking and the train are untouched: only the
  instanced meshes change, and `take_near()` refuses while a herd is running.
- **Landmarks** — built in the same shared materials, so they turn with the city. Their own colours
  are never changed by a biome.
- **Sky and atmosphere** — `Biomes.DATA[id]`: fog, ambient, energy, key light, tint, grade and the
  sky's own colours (zenith, band, cloud, haze, ribbons, trips). Movement rules (`jump`, `gravity`)
  stay per-biome and are not part of the look.
- **Environmental life** — Jungle only: `sky/city_life.gd` draws birds in flocks, birds perched with
  nests and a troop of hopping monkeys, seeded from the cell of the city, visible within 0.25 of the
  jungle look and nothing at all outside it.
- **Performance** — see below.
- **Restoration** — all of the above drain back out; the tests check the numbers reach zero.

## Performance

The transformations are built to cost draws, not nodes:

- **Two materials for a chunk's whole tree** (bark, and one of four greens of leaf card chosen per
  chunk), so all its parts merge into two batches whatever the shape. Leaf clumps, the dark core of
  a clump and the vines are all cards; a ball or a second green would be a draw call of its own in
  every chunk, and the jungle is hundreds of chunks. `jungle_city_check` fails above three batches.
- Trees, gear and life scale out of existence rather than being spawned and freed at
  transformation time, so a transition never stalls on allocation.
- Far scenery is one batched layer.
- Measured with `tools/city_perf.gd` (1280x720, real window). Last run on this machine:

| View | Plain | Jungle | Psychosis | Hellscape |
|---|---|---|---|---|
| Start roof (fps / draws) | 74 / 592 | 84 / 572 | - | - |
| Dense core (fps / draws) | 108 / 487 | 115 / 415 | 98 / 515 | 106 / 515 |
| Hall interior (fps / draws) | 71 / 565 | 83 / 646 | - | - |
| Looking down (fps / draws) | 41 / 1088 | 41 / 1607 | - | - |

Looking straight down over the whole forest is the one view where the trees are all on screen at
once: 658 tree batches, about two per chunk. It was 2291 draw calls against the plain city's 960 in
the run recorded in `f367688`, when a chunk could carry six: merging the tree onto two materials cut
it to 1607 against 1088, and the frame rate in that view is now level with the plain city. A chunk
count that moves between runs moves the plain figure with it, so compare the two columns of one run.
The other views are level with or above the plain city. Dark-city draws barely move: the sleeve and
the room marks are a batch per chunk beside the existing gear.

## Tests

- `tools/jungle_city_check.gd` — the forest: trunks, roots and canopies on every kind of tower
  chunk, batch counts, deterministic rebuild, chunks streamed in while it is on, no extra nodes over
  three round trips, no collision on any tree part, the Tree Park gone.
- `tools/city_biome_check.gd` — this document, as tests: the six platforms exist on plain roofs
  inside the bounds, deterministically; the dark cities bend whole towers (a tower's top hangs more
  than a width off its own middle while its lower floors stay true) and mark every room inside a
  hall's walls; landing on a Psychosis platform turns the city to Psychosis and the far skyline with
  it; Hellscape takes over from it; Jungle grows the forest, its life and its herds; landing back on
  an ordinary roof restores the plain city and clears the life and herds.
- `tools/city_walk.gd`, `tools/highway_drive.gd`, `tools/city_probe.gd` — traversal, driving and the
  world's contents, which the extra geometry must not have broken.
- `tools/city_shot.gd` takes the same camera positions in plain, jungle, psychosis and hellscape, so
  the four cities can be compared directly.

## Not built

- No second trigger system, no per-biome scripting hooks: a biome is a set of numbers and the
  systems that read them.
- Nothing in a biome changes collision, gravity (except the movement rules already documented) or
  the player's reachable routes.
- The Depths and the Journey campaign are the lower reaches of this same city world (Journey
  is the same map entered at the bottom, not a second world); a city biome never touches them.
