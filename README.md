# Stooge Wars

A Quake / Unreal Tournament style arena shooter and open-world grappling game made with Godot 4.7.

Play in a browser: https://stooge-wars.pages.dev (add `?room=name` to share a room). The published browser build can lag behind the source in this repository.

## Playing

The main menu has three choices:

- **Arena Match:** ten maps, free-for-all or neon green versus neon purple, up to eight bots, bot teams and four skill levels. Arena weapons have unlimited ammo.
- **Open World:** explore City to Moon: one compact psychedelic city of enterable buildings, a rideable train, drivable cars and trucks, a direct climb to the moon, and the Depths below. There are no arena bots and no hostile encounters in this pass.
- **Multiplayer:** browse or create a room, then choose an arena match.

In the open world, you start with the rifle. Find the launcher, shotgun, sniper and laser (key 5: a held beam, 55 m) in weapon pickups; these guns have limited ammo and pickups return after seven seconds. Health, energy, mayhem and weapon pickups are placed deliberately through the city, interiors, roofs and landmarks. The portal module is on the starting platform; it adds alternate right-click portal fire to the rifle. Press E beside a parked car or truck, or beside any car in the street traffic, to drive it; E again gets you out once you have slowed down. The portal gun is its own weapon (key V): left click places one portal, right click the other. Bounce platforms and hostile trap platforms are disabled in this world.

Use WASD to move, Space to jump and double-jump, hold jump after the second jump to glide, and hold Q to grapple (140 m range). Release the grapple or jump to fling yourself. Options include mouse sensitivity, volume and key bindings; settings are saved between sessions.

Sprinting and slide kicks use energy. Flak shards bounce and hurt you after they hit a wall.

## Open worlds

City to Moon is one designed world. The compact city is a 7x7 block grid about 380 m across, with eight enterable buildings (apartment, shop, office, club, terminal, industrial and two more), three landmarks (the needle, the pyramid and the clock), a central ascent tower with a lift, an elevated ring road with ramps, an east-west underpass that takes street traffic under the central plaza, and a two-station railway. The moon hangs directly over the tower at 1 480 m; the climb spirals tightly around the centre and opens onto the moon's rim without a sideways orbit.

The Depths are unchanged: platform 0 sits under the city well, and the milestone stations run through -50, -100, -200, -400, -600, -666, -800 and -1000. The atmosphere grows more hostile toward the Black Gate at -666; Hell begins at -800. Falling into its lava kills you and returns you to the upper world. The outer planets are deferred in this pass; the moon is the upper destination.

The city has its own vivid night palette: a purple-and-cyan sky, neon signage, lit windows, street trees, 24 pedestrians and ambient traffic. The Depths keep their zones. A full human playthrough of every interior, roof, road and tunnel is still open.

The new world has no hostile creatures, bosses or trap encounters; the old creature code is kept in `sky/critters.gd` for a later redesign. Pickups are local to each player. Multiplayer hit decisions are client-side, so rooms are intended for friends. Vehicles are disabled in connected rooms in this build; the train runs locally.

Shared world systems live in `sky/base.gd`; the City-to-Moon layout is `sky/city_moon.gd`, with `sky/city_vehicles.gd`, `sky/city_train.gd` and `sky/city_crowd.gd` for the transport and population. The old Tower City and Great Tree scripts remain on disk but are no longer loaded. To render the new world's inspection screenshots:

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
