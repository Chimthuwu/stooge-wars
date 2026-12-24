# Vehicle liveries

Paint, graphics and underglow for the hover vehicles. **Cosmetic only**: a look is data about colour. Nothing in
handling, collision, health or weapons reads it (`tools/livery_check.gd` drives the same course in every livery
and gets the same end point to 0.00000 m).

## Where it lives

| File | What |
|---|---|
| `livery/livery.gd` | The catalogue (`LIVERIES`), `PALETTE`, `FINISHES`, per-hull data (`HULLS`), validation (`clean`), the paint material, saving, and how looks are handed out (`for_arena`, `for_racers`). |
| `livery/livery.gdshader` | One shader for every hull: reads the mesh's face colours as zones, repaints only the panels, adds the graphics, stickers, finishes, wetness. |
| `livery/garage.gd` | The race page's controls and the turning vehicle (drag to turn, wheel to zoom). |
| `art/liveries/decals.png` | Sticker atlas, 16 cells of 512 x 256. Original: drawn by `tools/make_livery_art.py` with its own stroked alphabet (no fonts, no outside art). |
| `arena_vehicles.gd` | Hooks only: `HoverVehicle.set_look()`, `paint_mat`, `pad_colour`, the paint put back after a wreck, wetness. |
| `racing/director.gd` | The grid's looks (`_give_looks`) and what travels in a room. |
| `menu.gd` | Two lines on the race page (`Garage.rows`, `Garage.panel`). |

## A look

`[livery id, finish, primary, secondary, accent, underglow]`

The id is a string from `LIVERIES` (stable; the list is append-only). The rest are integers: a finish index
(`FINISHES`) or a `PALETTE` index, `-1` meaning "the livery's own". `Livery.clean(kind, anything)` turns any
data (missing, wrong shape, out of range, floats from JSON, an unknown id) into a valid look; the factory
finish `["stock", -1, -1, -1, -1, -1]` is the fallback. The stock look is the hull's own material, unchanged.

## Catalogue (37)

- **Factory**: Factory Steel (stock), Midnight Black, Arctic White, Gunmetal Grey, Cherry Red, Electric Blue, British Racing Green, Burnt Orange, Metallic Purple, Champagne Gold.
- **Street**: Tuner Sweep, Two-Tone, Racing Stripes, Kaze Drift Team, Nova Sponsored, Retro Racer, Asymmetric, Hot Rod Flames, Street Tag.
- **Futuristic**: Cyberpunk Neon, Circuitry, Synthwave, Holographic, Industrial Hazard, Stealth Matte, Iridescent, Zero-1 Factory Team.
- **Stooge Edition** (each its own colours, graphic and sticker): Stooge, Chimi Special, Hellman Hot Lap, Greedo Green, Dixon Motors, Gooch Slime, Gleegack, Slooma, Doz After Dark, Peta Byte.

Sponsor names on stickers (NOVA OIL, VOLT, KAIJU TIRES, ZENITH, APEX 86, KAZE, ZERO-1) are invented.

## Finishes

GLOSS, MATTE, SATIN, METALLIC (flake), PEARL (colour travels with the view angle), CARBON (the secondary
panels become a carbon-fibre weave). Holographic and Iridescent add `shimmer`. Emissive accents are
per-livery (`glow`), only on the graphic lines.

## Zones and what is not customised

The hulls are procedural meshes with one flat colour per face. The shader matches those colours:

- primary: `STEEL` (the Interceptor's body), `GRAPHITE` (the Wraith's body)
- secondary: `STEEL_LOW` (intakes, louvres, lower panels), `SPINE` (the Wraith's spine and fins)
- everything else (black strips, interior, seats, trim, glass, lights, pads) is left alone, so headlights,
  brake lights, running lights and the hover pads behave as before.

**Wheels and rims do not exist**: both vehicles hover. The brief's wheel and rim colours are covered by the
pad glow, which is the UNDERGLOW colour (it also colours the light under the vehicle).

If you change a colour in `arena_vehicles.gd`'s `Looks` constants, the zone matching in the shader's
`fragment()` has to follow.

## Where looks come from

- **Race grid**: you wear what you saved for that vehicle; a computer racer wears a livery that follows its id
  (the same one every race) and no two racers on a grid match. Every machine works the computer racers out
  itself; only the people's looks travel (`ih`/`pick` carries `lv`, the host's `st` message carries `lv`). A
  client cleans every look it receives.
- **Arena and everywhere else**: a vehicle's livery follows the map and its place in `vehicle_spawns`
  (`Livery.for_arena`), so every machine paints the same without any message.
- **Ambient civilian traffic** (`civil_traffic.gd`) has its own models and is not painted.
- **Saved**: `user://liveries.cfg`, one look per vehicle kind. The settings file is not touched.

## Adding a hull

Give the hull's `kind` an entry in `Livery.HULLS` (its `class`, the normalising `centre`/`half` size, the sticker
box and its stock colours) and make its body face colours match the zones above. Designs written for a class
of vehicle can be kept in `BIKE_GRAPHIC`-style tables. A livery that should not fit a class lists it in `only`.

## Checks

`tools/livery_check.gd` (catalogue, cleaning, variety, materials, saving, handling unchanged, paint through a
wreck and respawn, weather), `tools/livery_menu_check.gd` (the garage on the real race page, mouse, saving),
`tools/race_check.gd` (the grid's paint and the client's path). Pictures: `tools/livery_shot.gd`
(`--screen 1`; `KINDS`, `SET`, `IDS`, `VIEWS`, `SKY`) and `tools/garage_shot.gd`.

Captures: `lineup_cars.jpg`, `lineup_bikes.jpg`, `lineup_bikes_stooge.jpg`, `lineup_night.jpg`,
`lineup_sunset.jpg`, `lineup_rain.jpg`, `garage_page.jpg`.
