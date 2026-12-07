# Stooge Wars

A Quake / Unreal Tournament style arena shooter made with Godot 4.7.

Play in a browser: https://stooge-wars.pages.dev (add `?room=name` to share a room).

## Multiplayer

Choose **Multiplayer** and type a room name. Up to six players, first to 10 frags. The longest-standing
player picks the arena. The computer rival only appears while nobody else is in the match.
Each player's own game decides what they hit, so it suits friends, not strangers who cheat.
Pickups are not shared.

## Building and publishing

    godot --headless --path . --export-release "Windows Desktop"
    godot --headless --path . --export-release "Web"
    node server/publish-web.js "../Arena PewPew builds/web"
    npx wrangler pages deploy "../Arena PewPew builds/web" --project-name stooge-wars --branch main

The room server is `server/worker.js` (deploy with `npx wrangler deploy` from `server/`).
