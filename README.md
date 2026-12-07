# Stooge Wars

A Quake / Unreal Tournament style arena shooter made with Godot 4.7.

Play in a browser: https://stooge-wars.pages.dev (add `?room=name` to share a room).

## Playing

Every weapon has unlimited ammo. Sprinting and slide kicks use energy, which refills. Flak shards bounce
and will hurt you once they have hit a wall. Pickups: health, unlimited energy, and mayhem (much faster
firing).

**Play** sets the arena, free for all (to 10) or neon green against neon purple (to 20), up to eight bots,
which team each bot is on, and their skill: Chill, Normal, Nasty or Nightmare.

Hold the grapple key to reel in (110 m range); let go, or jump, to fling yourself on.

**Options** has mouse sensitivity, volume and key bindings. They are saved between sessions.

The soundtrack is the author's own and is not in this repository. Put `track01.mp3` and so on in `music/` before building.

## Multiplayer

Choose **Multiplayer** and type a room name, then **Start match**. Up to six people. The longest-standing player picks the
arena and match, and their game runs the bots. Each person picks their own team. Each player's own game
decides what they hit, so it suits friends, not strangers who cheat. Pickups are not shared.

## Building and publishing

    godot --headless --path . --export-release "Windows Desktop"
    godot --headless --path . --export-release "Web"
    node server/publish-web.js "../Arena PewPew builds/web"
    npx wrangler pages deploy "../Arena PewPew builds/web" --project-name stooge-wars --branch main

The room server is `server/worker.js` (deploy with `npx wrangler deploy` from `server/`).
