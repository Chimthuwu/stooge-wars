# Stooge Wars

A Quake / Unreal Tournament style arena shooter and open-world grappling game made with Godot 4.7.

Play in a browser: https://stooge-wars.pages.dev (add `?room=name` to share a room). The published browser build can lag behind the source in this repository.

## Playing

The main menu has three choices:

- **Arena Match:** five maps, free-for-all or neon green versus neon purple, up to eight bots, bot teams and four skill levels. Arena weapons have unlimited ammo.
- **Open Worlds:** explore Tower City or the Great Tree, climb towards the moon, travel between planets, or descend into the depths. There are no arena bots here; the worlds have their own creatures, elites and bosses.
- **Multiplayer:** browse or create a room, then choose an arena match.

In the open worlds, you start with the rifle. Find the launcher, shotgun and sniper in weapon pickups; these guns have limited ammo and pickups return after seven seconds. Health, energy and mayhem pickups are also scattered through the worlds. Some platforms bounce you upward, while special platforms can close into an enemy encounter and open again when it is cleared. A rare portal module gives the rifle an alternate right-click fire.

Use WASD to move, Space to jump and double-jump, hold jump after the second jump to glide, and hold Q to grapple (110 m range). Release the grapple or jump to fling yourself. Options include mouse sensitivity, volume and key bindings; settings are saved between sessions.

Sprinting and slide kicks use energy. Flak shards bounce and hurt you after they hit a wall.

## Open worlds

Tower City and the Great Tree have distinct layouts. Each streams nearby platforms as you travel. The moon is a visible destination reached by a long route of jumps, grapples and rest points; there is no lift to the moon. Falling through the depths brings you back into the sky away from the moon.

The worlds continue above and below the starting height. Reach Mars, Jupiter, Saturn, The Rot and Osis beyond the moon. Below, explore the Sump, Spore Vaults, Ossuary, Psychosis Hollow and Hell, down to the Furnace Throne at platform -1000.

Jungle, rave and glitch regions affect movement and change the sky, clouds, fog, lighting, platform colours, weather and nearby creatures when you land. Jungle platforms have larger trees and monkey groups. The current source also adds biome-shaped ground skins and distant skyline changes; these new visuals still need a playthrough in both worlds.

Creatures and bosses are shared between players in a room. Pickups remain local to each player. Multiplayer hit decisions are client-side, so rooms are intended for friends.

Shared world systems live in `sky/base.gd`; each world has its own layout script. To draw the two worlds from above and the side:

    godot --headless --path . --script res://tools/map.gd -- <output folder>

More design and audit notes: `PLAN-SKYWORLD.md` and `to-do.md`.

## Audio

The soundtrack is the author's own and is not in this repository. Put `track01.mp3` and so on in `music/` before building.

## Building and publishing

    godot --headless --path . --export-release "Windows Desktop"
    godot --headless --path . --export-release "Web"
    node server/publish-web.js "../Arena PewPew builds/web"
    npx wrangler pages deploy "../Arena PewPew builds/web" --project-name stooge-wars --branch main

The room server is `server/worker.js` (deploy with `npx wrangler deploy` from `server/`).
