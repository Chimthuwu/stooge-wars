# Stooge Wars

A Quake / Unreal Tournament style arena shooter and open-world grappling game made with Godot 4.7.

Windows download and website: https://stooge-wars.pages.dev — its button fetches the newest release (https://github.com/Chimthuwu/stooge-wars/releases/latest). There is no browser build; the desktop game updates itself.

## Playing

The main menu has four choices:

- **Singleplayer:** Journey (the same world as City to Moon, entered at the bottom — see below) or Arena Match against bots on six maps, free-for-all or neon green versus neon purple, up to eight bots, bot teams and four skill levels. Arena weapons have unlimited ammo.
- **Multiplayer:** browse or create a room, then play Arena Match or Free Roam (the City-to-Moon world) with other players and bots.
- **Options** (sound, graphics, controls), **Character** (your fighter) and **Exit**.

In the open world, you start with the rifle. Find the launcher, shotgun, sniper, laser (key 5: a held beam, 55 m) and the rest of the fifteen-gun arsenal (railgun, nailer, arc rifle, grenadier, plasma cannon, sawblade, sticky mines, glaive, thumper) in weapon pickups along routes, roofs and landmarks; these guns have limited ammo and pickups return after seven seconds. Health, energy, mayhem and weapon pickups are placed deliberately through the city, interiors, roofs and landmarks. The portal module is on the starting platform and unlocks the portal gun (key V): left click places one portal, right click (alternate fire) the other. Press E beside a parked car or truck, or beside any car in the street traffic, to drive it; E again gets you out once you have slowed down. Bounce platforms and hostile trap platforms are disabled in this world.

Use WASD to move, Space to jump and double-jump, hold jump after the second jump to glide, and hold Q to grapple (140 m range). Left mouse fires, right mouse is alternate fire (burst, charged shots, Glaive recall and more; see the HUD hint on switch), middle mouse toggles aim on and off (press it again to release), and the sniper also aims while right mouse is held, and the wheel cycles weapons. Release the grapple or jump to fling yourself. In a vehicle, Space is the handbrake: flick it with some lock to swing the tail out, hold throttle to keep drifting, and hold it with full lock and no throttle to spin round. Options include mouse sensitivity, volume and key bindings; settings are saved between sessions.

Sprinting and slide kicks use energy. Flak shards bounce and hurt you after they hit a wall.

## Open worlds

City to Moon is one world built on the Tower City generator (`sky/tower_city.gd`), bounded instead of endless. **Journey is that same world entered at the bottom:** you wake in the crypt around -1000 m under the Depths and climb the authored route (grapple locked until the hook) up to platform 0 and the city above — same map, same city, same moon climb; only the starting end and the mode rules differ (hostile encounters, pre-opened Depths, single-player). It has three parts:

- A dense core of about 260 m each way. Most blocks hold a tower (the generator still leaves a seeded share empty), and up to 60% of the towers that can be halls are halls you can walk into: 36 towers and 15 halls with the current seed.
- A thinner transition ring, with lower towers and gaps.
- A fixed skyline beyond.

The world also keeps the generator's best pieces:

- Two elevated highway loops at 548 m and 572 m, with timetabled traffic.
- The five landmarks (pyramid, tower, clock, needle and colosseum), 420–560 m out.
- A two-station railway at 492 m that runs through a slot cut in the towers. The train carries you.
- Sparse Paths at 16% density, the floating step routes between towers.
- The Jungle city: landing on a Jungle-biome platform turns the whole city into a forest, and leaving turns it back. Every tower gains a round bark trunk, buttress roots, boughs, leaf collars and a layered canopy (`sky/tower_city.gd`, `_forest_tower`), and the distant skyline becomes the same forest (`sky/far.gd`). The trees are decoration with no collision; they are batched and drawn only while Jungle is on.
- A Railgun and a health pack sit on the two tallest roofs east of the core.

You start on the home roof at 600 m with the moon straight overhead. The direct climb starts on that roof. A yellow pad on the next roof west drops you into the Depths at platform 0.

A car bay on the first highway loop holds a car and a truck, parked in the inner lane. A lift with a light beam over it comes down to the bay from rooftop height. Press E beside a parked vehicle to drive it, or beside any moving highway car or truck to take it over.

The Depths are unchanged: platform 0, the milestone stations down to -1000, the Black Gate at -666 and Hell from -800. Falling into Hell's lava returns you to the upper world. The outer planets are deferred; the moon is the upper destination.

City to Moon itself has no hostile creatures (`sky/critters.gd` is kept for later there); Journey, the same world from the bottom, does. Pickups are local to each player:

- Starter pickups on the home roof.
- Guns only in a deterministic 40% of districts.
- Health and ammo in about half the usual spots.

Open-world guns have limited rounds (the rifle never runs out). An ammo box tops up every limited gun you hold; when they are all full it stays where it is. Arena guns are unlimited, so arenas put out no ammo boxes.

Vehicles are disabled in connected rooms; the train runs locally.

The world's scripts are `sky/city_world.gd` (City to Moon, extending `sky/tower_city.gd`) and `sky/hell_world.gd` (Journey's campaign overlay on the same shared `sky/base.gd` world). Transport is in `sky/highways.gd`, `sky/city_vehicles.gd` and `sky/city_train.gd`. There are no pedestrians or NPCs. The Great Tree script is on disk but not offered.

Checks. Each prints `CHECK PASS` / `CHECK FAIL` lines and a `RESULT` line, and exits 1 if anything failed (run with `FORCE_FAIL=1` to see a failure exit):

    godot --headless --path . --script res://tools/city_probe.gd     # system probe: teleports to each system
    godot --headless --path . --script res://tools/city_walk.gd      # real input: skybridges both ways, plain and jungle, and a hall doorway
    godot --headless --path . --script res://tools/jungle_city_check.gd  # landing enters and leaves Jungle; towers become trees; deterministic, streamed, no collision
    godot --headless --path . --script res://tools/highway_drive.gd  # a full lap of each loop both ways (probe: drives the car directly)
    godot --headless --path . --script res://tools/pickup_check.gd   # every pickup kind's effect, ammo refills and caps

Map and screenshots:

    godot --headless --path . --script res://tools/city_map.gd -- map.json && python tools/city_map.py map.json map.png
    godot --path . --resolution 1280x720 --script res://tools/city_shot.gd -- <output folder>

Current state and rules for anyone (or any agent) working on this: `AGENTS.md`.

More design and audit notes: `PLAN-SKYWORLD.md` and `to-do.md`.

## Audio

The soundtrack is the author's own and is not in this repository. Put `track01.mp3` and so on in `music/` before building.

## Building and publishing

    godot --headless --path . --export-release "Windows Desktop"

Releases are published with `bash tools/release.sh "notes"`. The website is the static folder `site/`,
separate from the game build (see `tools/media/README.md` for its pictures, clips and release stamp):

    python tools/media/build.py --only release
    npx wrangler pages deploy site --project-name stooge-wars --branch main

The room server is `server/worker.js` (deploy with `npx wrangler deploy` from `server/`).
