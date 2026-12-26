# Website and promo media

Everything on the site and the GitHub GIF comes from the game itself, captured with `capture.gd` and
assembled by `build.py`. Nothing is generated or mocked up.

## Capture

Run it from a **copy** of the project at the release you are advertising, never the working folder: the
copy is patched so the window cannot take the mouse or keyboard, and it gets its own settings folder.

1. `git archive <release tag> | tar -x -C <copy>`, then copy `.godot/` across.
2. In `<copy>/project.godot` set `config/use_custom_user_dir=true` with its own
   `custom_user_dir_name`, and under `[display]`: `window/size/no_focus=true`, `borderless=true`,
   `initial_position_type=2`, `initial_screen=1`, window overrides 1920x1080.
3. In the copy's `.gd` files replace `MOUSE_MODE_CAPTURED` assignments with `MOUSE_MODE_VISIBLE`, the
   `== CAPTURED` tests with `true` (mouse look: `false`), and disable the pause on focus loss.
4. Copy `tools/media/` into it and run (screen 1 is the right-hand monitor):

       godot --path <copy> --screen 1 --resolution 1920x1080 --fixed-fps 30 --audio-driver Dummy \
             --script res://tools/media/capture.gd -- jobs.json <raw folder>

Finished jobs are skipped, so a stopped run can be started again.

## Build

    python tools/media/build.py <raw folder> --gif <path to StoogeWars.gif>
    python tools/media/build.py --only release     # just re-stamp the newest downloadable release

`media.json` says which capture becomes which picture or clip.

## Publish

    npx wrangler pages deploy site --project-name stooge-wars --branch preview   # look first
    npx wrangler pages deploy site --project-name stooge-wars --branch main

`site/` is plain static files with a `.gdignore`, so Godot never imports it. The game exports and the
multiplayer relay (`server/`) are separate and untouched by these commands.
