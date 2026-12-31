# Up and Down kit

45 pieces of *Up and Down Forever* (Stooge Wars) for ACID RAPTOR, or any other Godot 4.7+ project. Plain scenes,
their pictures and a few small GDScripts. Nothing in here needs Stooge Wars.

## Putting it in

Copy the folder `up_down_kit` into the project, next to `acid/`, so that it is `res://up_down_kit/`. It has to have
that name: the scenes look for their pictures there. Open the project once so Godot imports the pictures.
Then run `up_down_kit/demo.tscn` (F6) to look at everything: N goes to the next piece.

## Using it

```gdscript
const Kit := preload("res://up_down_kit/scripts/kit.gd")

var wheel := Kit.make("great_wheel")     # already turning
wheel.position = Vector3(80, 300, 0)
add_child(wheel)
```

Use `Kit.make` instead of dragging a `.scn` in: it puts the script that moves a piece on it. Pieces with no script
can be dragged in like any scene.

| Piece | What it is |
|---|---|
| `planet_1` to `planet_5` | Planets 60 m across, three with rings. The origin is the top, where one stands |
| `small_moon_1` to `3` | Moons 5 to 7 m across |
| `cloud` | One soft cloud. Nothing to stand on |
| `cloud_terrace_banquet`, `_door`, `_turnstiles` | Heaven: pillared terraces on cloud |
| `great_wheel` | A ferris wheel, 52 m, eight cars to ride. The origin is the hub |
| `islet_1` to `islet_10` | Floating islets, 9 m. `scripts/islet_belt.gd` on an empty Node3D makes a ring of them go round it |
| `hive`, `altar` | Two boss arenas with a turning outer ring |
| `clockwork_town_1` to `6` | 36 blocks of street in three storeys that weave past each other every 24 s. Its `turning` signal is for a bell |
| `lotus_city_1` to `6` | Whole cities, 350 m across |
| `garden_1` to `4`, `endless_stair`, `giant_desk`, `sky_pyramid`, `sky_house` | Set pieces |

`pieces.json` has the same list with sizes. `scripts/throw.gd` works out a jump that lands on a place, or on
something that moves, such as an islet.

## Good to know

- Everything solid is on collision layer 1. What moves is an `AnimatableBody3D` and carries a `CharacterBody3D`.
  The raptor is taken along by what moves inside the world's `tick`, which is what `step(now)` is for.
- Set `by_itself = false` on a moving piece and call its `step(now)` to run it from your own clock, as `acid/wonders.gd` does.
- What moves goes by the clock on the wall, so it is in the same place for everybody in a room whose clocks agree.
- Load the cities one or two at a time. All six at once broke the drawing in Forward+ on the machine this was made on.
- Not in here: the enemies, the portals and the floors that open. ACID RAPTOR has portals of its own.
- The pictures are the ones Stooge Wars uses (see its `art/surface/CREDITS.txt`, copied here as `CREDITS.txt`).

Made by `tools/dream_kit.gd` in Stooge Wars; run that again to make a newer one.
