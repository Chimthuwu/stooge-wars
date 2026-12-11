# Stooge Wars

A Quake / Unreal Tournament style arena shooter and open-world grappling game made with Godot 4.7.

Play in a browser: https://stooge-wars.pages.dev (add `?room=name` to share a room). The published browser build can lag behind the source in this repository.

## Playing

The main menu has three choices:

- **Arena Match:** ten maps, free-for-all or neon green versus neon purple, up to eight bots, bot teams and four skill levels. Arena weapons have unlimited ammo.
- **Open World:** explore City to Moon: a dense Tower City core of enterable halls, two highway loops with traffic you can take over, five landmarks, a rideable train, a direct climb to the moon, and the Depths below. There are no arena bots and no hostile encounters.
- **Multiplayer:** browse or create a room, then choose an arena match.

In the open world, you start with the rifle. Find the launcher, shotgun, sniper and laser (key 5: a held beam, 55 m) in weapon pickups; these guns have limited ammo and pickups return after seven seconds. Health, energy, mayhem and weapon pickups are placed deliberately through the city, interiors, roofs and landmarks. The portal module is on the starting platform; it adds alternate right-click portal fire to the rifle. Press E beside a parked car or truck, or beside any car in the street traffic, to drive it; E again gets you out once you have slowed down. The portal gun is its own weapon (key V): left click places one portal, right click the other. Bounce platforms and hostile trap platforms are disabled in this world.

Use WASD to move, Space to jump and double-jump, hold jump after the second jump to glide, and hold Q to grapple (140 m range). Release the grapple or jump to fling yourself. Options include mouse sensitivity, volume and key bindings; settings are saved between sessions.

Sprinting and slide kicks use energy. Flak shards bounce and hurt you after they hit a wall.

## Open worlds

City to Moon is one world built on the Tower City generator (`sky/tower_city.gd`), bounded instead of endless. It has three parts:

- A dense core of about 260 m each way, where 60% of the towers are halls you can walk into.
- A thinner transition ring, with lower towers and gaps.
- A fixed skyline beyond.

The world also keeps the generator's best pieces:

- Two elevated highway loops at 548 m and 572 m, with timetabled traffic.
- The five landmarks (pyramid, tower, clock, needle and colosseum), 420–560 m out.
- A two-station railway at 492 m that runs through a slot cut in the towers. The train carries you.
- Sparse Paths at 16% density, the floating step routes between towers.

You start on the home roof at 600 m with the moon straight overhead. The direct climb starts on that roof. A yellow pad on the next roof west drops you into the Depths at platform 0.

A car bay on the first highway loop holds a car and a truck, parked in the inner lane. A lift with a light beam over it comes down to the bay from rooftop height. Press E beside a parked vehicle to drive it, or beside any moving highway car or truck to take it over.

The Depths are unchanged: platform 0, the milestone stations down to -1000, the Black Gate at -666 and Hell from -800. Falling into Hell's lava returns you to the upper world. The outer planets are deferred; the moon is the upper destination.

The open world has no hostile creatures; `sky/critters.gd` is kept for later. Pickups are local to each player:

- Starter pickups on the home roof.
- Guns only in a deterministic 40% of districts.
- Health and ammo in about half the usual spots.

Vehicles are disabled in connected rooms; the train runs locally.

The world's script is `sky/city_world.gd`, which extends `sky/tower_city.gd`. Transport and people are in `sky/highways.gd`, `sky/city_vehicles.gd`, `sky/city_train.gd` and `sky/city_crowd.gd`. The Great Tree script is on disk but not offered. To check the world and render its inspection screenshots:

    godot --headless --path . --script res://tools/city_probe.gd
    godot --path . --resolution 1280x720 --script res://tools/city_shot.gd -- <output folder>

More design and audit notes: `PLAN-SKYWORLD.md` and `to-do.md`.

## Audio

The soundtrack is the author's own and is not in this repository. Put `track01.mp3` and so on in `music/` before building.

## Building and publishing

    godot --headless --path . --export-release "Windows Desktop"
    godot --headless --path . --export-release "Web"
    node server/publish-web.js "../Arena PewPew builds/web"
    npx wrangler pages deploy "../Arena PewPew builds/web" --project-name stooge-wars --branch main

The room server is `server/worker.js` (deploy with `npx wrangler deploy` from `server/`).
