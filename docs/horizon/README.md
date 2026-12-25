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
| `horizon/shafts.gd`, `shaft.gdshader` | Sunlight standing in the arena's air: soft additive blades along the line to the key light, brightest looking toward the sun, dimmed at night and under overcast. One MultiMesh, only on maps whose profile has `shafts` (`count`, `power`, `tint`). |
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

**Jurassic Island** stays grounded. Its far world is a chain of volcanic islands with cumulus towers, rain shafts, seabirds and the park's helicopter. The great sky eye is left off it, and its wall eyes are the park's own security cameras, which turn after you with a red light (`watchers.gd`, `grounded`). Every other map keeps its eyes; `horizon_check` holds both.

## Rules

- Deterministic: every random number comes from the map's seed and the layer's index.
- No collision, no navigation, no physics. The meshes cast no shadow and are one draw call per group.
- The far shader writes `POSITION` for every vertex. In Godot, writing it in one branch only leaves every other vertex at the origin, and nothing draws.
- The module never changes a map's own geometry, materials or lamps.
- On a map with a static sky, the module sets the sky, the sky's process mode and radiance, and the fog the far world is seen through. It hands back the sky, its process mode and radiance, and the fog's sky affect when it leaves. The next map's grade sets its own fog.

## The far city, close up

A far tower is one of four forms (setbacks of up to four tiers, a slab on a podium, twin towers on a shared podium, a round tower) with a crown: a pointed top with a mast, an aerial mast, or an ordinary roof's plant room, units, a timber water tank on legs and a cluster of aerials. The tallest carry red obstruction lights at the corners. Each building picks a facade (`bag.style`, read by `far.gdshader`): ribbon offices lit a floor at a time, punched flats lit a room at a time, curtain glass that gives back the sky by day, or the old grid. Ranges have ridged crests and spurs and gullies down their faces; islands have headlands and bays and are drawn out along an axis.

## Reflections

Every profiled map's environment takes reflections from its background, and the background is the horizon sky (radiance 64 px, updated incrementally), so lit glossy surfaces (puddles under `weather/wet.gdshader`, the city kit's glass, vehicle paint, metal) already show the new sky through the engine. Nothing's reflectivity was raised. What did not was the vault maps' own water (`vault/lake_surface.gdshader`, unshaded with a fixed colour: Neon Shores' harbour, Fogbound's lake). It now takes `sky_zenith`, `sky_horizon`, the sun and `sky_amount` from the horizon's tick (profile key `lake_sky`, default 0.55), with a Fresnel mix and a sun glint; with no horizon attached, `sky_amount` stays 0 and the water is as it was.

## At speed

`tools/horizon_traverse.gd` (diagnostic, `--screen 1`) moves the camera across eight maps at 70 m/s from inside to beyond the far edge, between eye height and 60 m, with a second of 200-degree-a-second turning in every four. It prints frame times and saves frames. The camera is moved directly, so it looks at the far world, not at vehicle or grapple physics. Found and fixed: the far ground's near ring on Neon Shores, Lowline and Kickflip was much darker than the arena's own ground, a dark step seen low at the edge. Also found and fixed: a sun shaft seen from out over Jurassic's sea stood against the open sky as a white streak; shafts now fade where they are seen against the sky. Not found: far-plane cuts (the camera reaches every profile's `far`), scenery dropping out, seams or exposed voids. The one-second frames in a first run were the tool's own screenshot saves.

Frame times, RX 6600 at 1280x720 (taken while other sessions ran headless tests on the same machine, so read them as upper bounds):

| Map | Mean | 95th | Worst | Over 80 ms |
|---|---|---|---|---|
| Bridgeworks | 8.2 ms | 11.7 ms | 20 ms | none |
| Lowline | 12.6 ms | 22.5 ms | 75 ms | none |
| Vice District | 13.0 ms | 31.3 ms | 50 ms | none |
| Kickflip District | 10.5 ms | 15.1 ms | 23 ms | none |
| Neon Shores | 20.8 ms | 33.2 ms | 96 ms | once |
| Jurassic Island | 23.1 ms | 39.8 ms | 300 ms | about 2 s of 80-140 ms frames out over the sea |
| Redline City | 11.0 ms | 16.8 ms | 152 ms | twice |
| Midnight Interchange | 27.3 ms | 59.8 ms | 148 ms | about 1.5 s of 80-125 ms frames over the rooftops in rain |

The slow stretches on Jurassic and Midnight were not traced to the horizon: they happened while other tests were running, and Midnight's was in rain over its own city.

## Pictures

- [refined.jpg](refined.jpg): ten maps from well above, first delivery against this refinement (building forms and crowns, facades, ridges, coasts, shafts). The great sky eye missing from the right-hand Bridgeworks and Salvage Yard frames is not lost: it was redrawn and rehung clear of the rooftops in `2ef0a76`, out of these views.
- [before-after-1.jpg](before-after-1.jpg), [before-after-2.jpg](before-after-2.jpg): all sixteen profiled maps, from high up and at the map's edge, before the horizon and after.
- [elevated-1.jpg](elevated-1.jpg), [elevated-2.jpg](elevated-2.jpg): from well above the middle, north and east, and straight up.
- [night.jpg](night.jpg): Lowline, Kickflip, Neon Shores, Redline and Midnight at night. [storm.jpg](storm.jpg): Kickflip, Neon Shores and Redline in a storm.
- [before-after.jpg](before-after.jpg): the first eight-map sheet.

The full set of captures (752 frames as JPEG, before, after, night, storm) is kept outside the repository in `Z:\GITHUB\_evidence\horizon-2026-12-25`, with the script that made these sheets in `Z:\GITHUB\_evidence\tools`.

## Limitations

- The far city is still boxes from close by: from a rooftop at the arena's edge, the nearest far blocks are 20-60 m away and read as plain blocks. There is no detail level between the far layer and the map.
- The shafts are blades, not volumetric fog: in Compatibility there is no volumetric fog, and they do not know what is in the way, so one can stand in front of a wall it should be behind. They are kept soft and few for that reason.
- Engine reflections use a 64 px radiance map, so clouds in puddles and glass are a blur; the sky's colours and brightness carry, its detail does not.
- Jurassic's wall placements are rare (the park has few flat walls in reach), so there are few cameras.

