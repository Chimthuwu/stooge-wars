# Ground, walls and floors (`surface/`)

Every arena's surfaces are given real materials after the map is built, without touching any map builder.

![before and after](before-after.jpg)

## How it works

- **The sets.** `art/surface/` holds 45 texture sets from [Poly Haven](https://polyhaven.com/textures), all CC0. Each set has three maps:
  - `<name>_a.jpg`: colour, 1K.
  - `<name>_n.jpg`: OpenGL normal, 1K.
  - `<name>_r.jpg`: AO, roughness and metal packed into red, green and blue, 512 px.

  `art/surface/CREDITS.txt` names every set, its author and the real width of one tile. `surface/sets.gd` holds each set's size, mean colour, roughness and metal; it is generated from the download.
- **The pass.** `surface/surface.gd` is attached by `sky/air.gd` one frame after the arena is built, the same way the horizon is.
  - It walks the map's own mesh instances and sorts each material into a family by what its builder said: metallic, a generated panel or tread, grey, pale, dark, brick-red, brown, green, a strong colour, or colour in the vertices. Photographed textures are listed by file name.
  - The map's profile in `surface/profiles.gd` gives each family a floor set and a wall set.
  - It swaps materials only on the instances (surface overrides). So nothing shared changes, no collision or navigation is touched, and the next build starts clean.
  - Props under 1.2 m, fighters, vehicles, pickups, creatures, lit signs, glass, hazard stripes, Deck 16 (Epic's textures, local only) and the maps' own special shaders are left alone. It looks again at 1.5 s and 5 s, for maps that finish building late.
- **The shader.** `surface/surface.gdshader` carries the builder's colour, with the set's own light and dark under it.
  - **Projection:** in world space, at the set's real size. Floors use the floor set; each wall face uses the wall set, unmirrored.
  - **Anti-tiling:** organic sets (asphalt, concrete, sand, rock) take a second sample, turned and shifted, blended in by a slow noise, so no tile repeats in sight. Regular sets (brick, tiles, plate, planks) keep their courses.
  - **Weathering on top:** colour that drifts at the scale of a building, grime in the cavities, a damp foot to every wall (from each piece's own bottom), rain runs down walls, and the place's moss, dust, salt and standing damp.
  - **Panels** for the stations: seams, and the odd lit strip.
- **The city shaders.** Three map families use their own shaders, and each now samples sets instead of greyscale tiles.
  - `arena_art.gd` (Lowline, Blackwater, Vice): asphalt and the district's own paving, concrete floor and wall, plate and sheet. Every slot keeps the old texture's mean brightness.
  - `vault/city_ground.gdshader`, `city_wall.gdshader` and `midnight_land.gdshader` (Redline, Neon Shores, Midnight): they draw exactly as before until the pass binds their sets (`sets_bound`), and `surface.gd` `BINDS` names the defaults.
- **Decals.** `surface/decals.gd` lays its marks in clusters round the map's nav nodes, spawns and gun spots, chosen by what each floor is made of:
  - On floors: oil, skids (more on the racing maps), cracks, repairs, manholes, grates, gum, scuffs and stains.
  - On walls: posters, stickers, warnings, rust runs and soot, by the kind of place (urban, industrial, tech, old, park).
  - Every decal is checked against the real collision at all four corners, so none hangs over an edge or across a step.
  - It is one mesh, one draw call. The atlas is drawn by `tools/make_surface_decals.py`, which is original work.
- **The modes** ([zombie | invasion](modes.jpg)). While a Zombie Apocalypse runs, every surface material and the city shader take `decay`: soot climbing the walls, dried blood on the floors and neglect, plus blood and soot decals. While an Invasion runs, they take `alien`: dark veins faintly lit over the ground and the foot of the walls, plus residue decals. Both fade in and out over two seconds. The city shader is cached between builds, so the pass resets it when the map goes.
- **Weather** is left to `weather/`, whose wetness overlay lies over these materials as before. A profile's `wet` is the place's standing damp, not rain.

## The Compatibility renderer works in the colours as written

A StandardMaterial3D with a 0.5 grey albedo draws 0.5, and a texture samples as stored. So the builders' colours go to the shader unconverted, and each set's mean is its stored mean.

## Tools

- **`tools/surface_check.gd`** (strict, in `run_tests.sh`). It checks that:
  - every named set ships with all three maps;
  - every profiled arena dresses surfaces, with a bounded number of materials, all with their sets bound;
  - the pass makes no collision and no decal corner is in the air;
  - the variants reach every material and the city shader, and are gone after leaving;
  - Deck 16 is untouched.
- **`tools/surface_shot.gd`**: matched pictures (ground, oblique, wall, high) from each map's own spawns. Run it as `godot --path . --screen 1 --resolution 1280x720 --script res://tools/surface_shot.gd -- <folder>`. Options:
  - `MAPS=0,10` picks the maps and `SPOTS=n` the number of spawns used.
  - `WET=1` and `NIGHT=1` set the weather and the time.
  - `SURFACE_OFF=1` gives the before picture (the maps as built, though the city shaders keep their new sets).
  - `SURFACE_MODE=zombie|invasion` shows a variant.
- **`tools/surface_perf.gd`**: frame time of two views per map, with and without the pass. Use `SURFACE_OFF=1` for the second run, and run it while no other Godot is running.
- **`tools/material_probe.gd`**: the share of each map's surface area by material, headless (`-- <maps> [top]`). It is how the leverage points were found.

## Per map

| Map | Surfaces |
|---|---|
| Bridgeworks | worn poured concrete, slab walls with formwork, diamond plate decks, rusted steel |
| Reactor Foundry | factory brick, rusted shutters and grating, soot |
| Helix Station | plate floors, facade tiles and blue plate, panel seams, the odd lit strip |
| Salvage Yard | gravel and mud, corrugated containers, rust, dust |
| Psychosis Basin | old stone floors, castle brick walls, black rock (its glowing floor is its own) |
| Stone Quarry | gravel benches, rock faces, dust (its generated ground keeps its colour) |
| Dustbowl Divide | cracked mud, red sand, dust on everything built (its sand shader is its own) |
| Lowline | estate slabs, asphalt with cracks and repairs, brick, plaster |
| Blackwater Lock | mossy concrete, slab walls, grating, rust, damp |
| Vice District | herringbone paving, asphalt, tiles, shutters, standing damp, posters |
| Orbital Siege | its photographed hull keeps its colour; the bare boxes are panelling |
| Kickflip District | skate concrete, pavement slabs, brick and sheds with relief |
| Neon Shores | resort paving, painted render, salt, decking |
| Fogbound | soaked concrete, mud, moss, its own photographed surfaces with relief |
| Jurassic Island | moss and mud on the park's structures (its ground shader is its own) |
| Redline City | worn asphalt, formwork walls, skids |
| Midnight Interchange | dark asphalt, forest litter and rock on the mountain |

## Not done

- Dustbowl's sand, Psychosis Basin's glowing floor, Jurassic's ground and water, and the sea are each their own shader and are unchanged.
- The open worlds (City to Moon, Journey) are outside this pass.
- Interiors share their map's families, so a club floor and a restaurant floor are told apart only by their builders' colours, not by purpose.
- There is no height or parallax mapping.
- Decals are placed round the walked graph, not along every street.
