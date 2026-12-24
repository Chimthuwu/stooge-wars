# Midnight Interchange: notes for placing it in a larger world

Nothing here is built. It records what a later open world has to know before it moves the district.

**Extent.** x -500 to 500, z -480 to 420, ground at y 0 in the lowlands, the summit at 56. City to the south (+z), mountain to the north (-z).

**Where roads can go on**

| Side | What reaches it | Leads towards |
|---|---|---|
| East and west, z -40 | The railway, deck y 8.5, already runs from edge to edge | Any district with a line |
| East, z -60; west, z -60 to -100 | Two stubs already in `Plan.STREETS`, stopping at the edge ("ways out, shut for now") | Redline City and the other urban districts |
| South, z 420 | Service area slip roads and the freight side | Industrial outskirts |
| North, z -480 | The valley and the stream; the pass turns back at the summit | Wilderness; a road would follow the stream up |

To open a side, leave out its wall in `midnight_city._far` (the mountain sides have three invisible `Boundary` bodies) and the skyline row behind it, then add the road to `Plan.STREETS`: ground, lots and rails follow from the plan.

**What assumes the map stands at the origin**

- `midnight_plan.height()`, `trail()`, `valley()`, `bridged()` and `tunnelled()` take map coordinates. Convert before asking.
- Roads, nav nodes, vehicle nodes, spawns, pickups, civil traffic lanes and `midnight_walkways.gd` are all map coordinates. A district offset has to be added to each when `arena_info` is read, not in the builders.
- `midnight_city_live.gd` moves the train in map coordinates along z -40.
- `weather/district_weather.gd` maps roof heights from the level's own collision and has one profile for the whole map; two districts at once need a blend.
- Banking comes from `Plan.bank`, used by both the road and `racing/track.gd`; the roads need nothing from a race. Race barriers and the flight ban are added by `racing/` and leave with it.
- `void_y` is one number for the map.
