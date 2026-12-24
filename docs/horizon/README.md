# The world beyond the arenas: sky, horizon and distant scenery

`horizon/` gives every outdoor arena a sky of its own and a world that carries on past its walls: ranges, coasts, a metropolis or a works, haze between them, and a few things moving in the distance. It is decoration only. Nothing in it collides, is walkable, takes a shot or is seen by a bot.

## Files

| File | What it does |
|---|---|
| `horizon/profiles.gd` | One dictionary per map (`MAPS`, keyed by `MapCatalog`): sky keys, far-world layers, background life. The only file to touch for art direction. |
| `horizon/horizon.gd` | The director. `Horizon.attach(game, root, map)` is called by `sky/air.gd` one frame after an arena is built. It measures the arena, builds the layers into a few meshes, adopts or puts up the sky, and four times a second lights the far world from the arena's own key light and hazes it into the sky's horizon. |
| `horizon/scenery.gd` | Builders. Each takes `(bag, ctx, spec, salt)`. Builders: `ridge`, `plain`, `mesas`, `city`, `stacks`, `cooling`, `cranes`, `gantries`, `pylons`, `sheds`, `islands`, `spires`, `stations`, `viaduct`, `ribbon`. Bearings are degrees: 0 is north (-Z), 90 is east (+X). Distances are measured from the arena's built edge. |
| `horizon/bag.gd` | Pours a layer into one mesh. Vertex alpha says what a vertex is: ground, windowed wall, lamp, beacon, strobe or advertising panel. `sheet()` makes smooth ground from a grid. |
| `horizon/life.gd` | Aircraft with nav lights and strobes, helicopters with searchlights at night, ships on the sea arcs, trains on the far viaducts, flocks of birds, sweeping searchlights. Routes and timings are seeded from the map, so a room sees the same sky. |
| `horizon/sky.gdshader` | The one sky. It has the old weather sky's uniforms (`zenith`, `horizon`, `sun_dir`, `night`, `cloud`, `flash`, `skyline`), so `weather/district_weather.gd` and `dustbowl_sky.gd` drive it unchanged. The place keys add the rest: three cloud layers (cirrus, altocumulus, cumulus with a lit edge and self-shadow), cumulus towers on the horizon, a distant storm with lightning, crepuscular rays, dust, stars, a Milky Way, a phased moon, a planet with rings, meteors and satellites. |
| `horizon/far.gdshader` | The far world. It is unshaded and lit by hand from the key light. Haze rises with distance and near the ground; windows come on at random after dark; lamps stay a couple of pixels wide at any range; adverts cycle. |
| `horizon/sea.gdshader`, `plume.gdshader`, `beam.gdshader`, `traffic.gdshader`, `bird.gdshader` | The sea out to the horizon (sky reflection, sun road, a seam blend into the map's own water), smoke, steam, ash and rain shafts, searchlight beams, motorway light streams, wing flap. |

## How to change a map

1. Edit its entry in `horizon/profiles.gd`. A layer is `{"type": <builder>, ...}`. `out` is metres beyond the edge, `arcs` keeps a layer to some bearings (`[from, to, soft edge]`), and `group` splits a layer into its own mesh.
2. `clear` is how far one sees, in metres to two-thirds haze. It is the place's own value, not the arena's fog. When the weather thickens the arena's fog, the far world closes in by the same share. Set `clear` to 0 to haze the far world with the arena's fog (Fogbound).
3. `sky: "own"` makes a static sky from the profile's day keys (`zenith`, `horizon`, `sun_colour`, `night`, ...). A map whose own clock drives the sky (the weather districts, Dustbowl) is `driven`, and only gets the place keys.
4. Look at it with `tools/horizon_shot.gd`, always on screen 1:
   `godot --path . --screen 1 --resolution 1280x720 --script res://tools/horizon_shot.gd -- <out dir> <maps> [tag] [time 0-4] [weather 0-5]`.
   It takes twelve views per map: the four compass points at head height, up, high, edge, over, and level from well above the middle to each compass point.
5. Check it with `tools/horizon_check.gd` (in `run_tests.sh`).

## Which maps

The profiled maps are Bridgeworks, Reactor Foundry, Salvage Yard, Psychosis Basin, Stone Quarry, Dustbowl Divide, Lowline, Blackwater Lock, Vice District, Orbital Siege, Kickflip District, Neon Shores, Fogbound, Jurassic Island, Redline City and Midnight Interchange.

Some places are left out on purpose:

- Helix Station is underground.
- Deck 16 is the owner's local UT99 import.
- City to Moon and Journey keep their own sky and far layer (`sky/air.gd`, `sky/far.gd`).

**Jurassic Island** stays grounded. Its far world is a chain of volcanic islands with cumulus towers, rain shafts, seabirds and the park's helicopter. The watching eye's great sky eye is left off it (`watchers.gd`); the wall eyes are unchanged.

## Rules

- Deterministic: every random number comes from the map's seed and the layer's index.
- No collision, no navigation, no physics. The meshes cast no shadow and are one draw call per group.
- The far shader writes `POSITION` for every vertex. In Godot, writing it in one branch only leaves every other vertex at the origin, and nothing draws.
- The module never changes a map's own geometry, materials or lamps.
- On a map with a static sky, the module sets the sky, the sky's process mode and radiance, and the fog the far world is seen through. It hands back the sky, its process mode and radiance, and the fog's sky affect when it leaves. The next map's grade sets its own fog.
![Before and after](before-after.jpg)
