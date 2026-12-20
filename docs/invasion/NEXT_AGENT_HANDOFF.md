# Alien Invasion: handoff

## Playable solo mode, December 21

Singleplayer > Invasion opens a map picker for Fogbound, Salvage Yard, Reactor Foundry and Dustbowl Divide. The game keeps the 30-second respawn and endless waves. The director builds a private navigation mesh from static collision and caches it per arena. Ground creatures use paths around cover. Hovering creatures follow the ground routes at a visual offset. Ranged enemies can lock on to elevated players. Move away from the target or break sight before the shot.

The full local build has 48 combat models. The regular and heavy groups each draw from a shuffled bag. Wave one has nine distinct creatures. Both groups finish their first rotation by wave six. Six local-only scenes are listed in `invasion_art/roster/.gitignore`. A checkout without the placeholder assets plays with the other 42. The egg prop and the three rejected models are excluded.

Use Godot 4.7.2 from the project root with a disposable APPDATA profile. Rebuilding the extra 45 scenes with `--headless --script res://tools/bake_invasion.gd` requires the local lab and originals described below. Run `--headless --import` afterwards. The source manifest and audit supply the clip mappings, borrowed animations and timing data. Review credits before redistribution.

- `tools/invasion_roster_check.gd -- --full` validates all local models and clips. A rendered 1440 by 1080 run writes the lineup to `.godot/hive.jpg`.
- `tools/invasion_maps_check.gd` drives selection, restart, close-range pursuit, down and return on all four maps. Add `-- --siege` to replay the six-wave Fogbound pursuit test.
- `tools/invasion_check.gd` exercises the real weapons and damage paths. Use `--fixed-fps 60` for these tests.
- Online co-op is built (21 December 2026, later still): the host runs the swarm and sends one bundled `ia` state at 20 Hz; clients mirror and send their shots as `ih`/`is`. MULTIPLAYER > CO-OP is the room mode, with map and difficulty in the room's setup page. See the Invasion entry in `AGENTS.md` and `tools/invasion_net_check.gd`.

## Historical handoff

> **Update 21 December 2026, later the same day:** the owner asked for a first playable slice, and it is built
> (offline, Dustbowl Divide, SINGLEPLAYER > INVASION). See the Invasion entry in `AGENTS.md` and
> `invasion.gd` / `invasion_alien.gd`. Rules the owner set: **no points or shop** (find something else later),
> **a dead player respawns 30 s later while the swarms keep growing**. Everything below about the menu layout,
> CO-OP, networking and further maps is still to do. The drone, spider and giant mutant (as "brute") are used;
> their imported copies are in `invasion_art/` (the drone is CC BY 4.0, see `invasion_art/CREDITS.txt`).

**State on 21 December 2026: assets acquired and tested; no gameplay, menu or existing file changed; nothing
committed.** Read [INTEGRATION_RESEARCH.md](INTEGRATION_RESEARCH.md) before writing code, and
[ASSET_INVENTORY.md](ASSET_INVENTORY.md) for what to use.

## What exists

| Where | What |
|---|---|
| `tools/invasion_asset_gallery.gd` | Interactive creature lab (not in the game menu) |
| `tools/invasion_animation_check.gd` | Strict deformation check; `--capture` renders sheets and videos |
| `tools/invasion_asset_audit.gd`, `tools/invasion_lib.gd` | Per-file measurements; shared loading and posing |
| `tools/invasion_manifest.json` | 52 candidates: grade, status, source, licence, height, yaw, clip mapping |
| `art/invasion/creatures`, `animations` | Redistributable models and the two CC0 animation libraries |
| `art/invasion/placeholders` | Git-ignored: roach, suture, pf_mantis, pf_chitin |
| `docs/invasion/` | These documents, `audit.json`, `evidence/` |
| `Z:\GITHUB\_ASSETS\invasion_originals` | All downloads, unmodified, plus `_converted/` and `_evidence/` (1.3 GB) |

`art/invasion` has a `.gdignore`, so the game neither imports nor exports it. To ship a model, move it to a folder
Godot imports, add its credit, and check the export size. On a machine without the originals folder, only the
entries copied into `art/invasion` load.

## Working rules for this session's files

- Another agent had uncommitted work in this checkout (`game.gd`, `map_catalog.gd`, `vault/`, tools). Nothing of
  theirs was touched. Commit the Invasion files by path; a `git add -A` would sweep up their work, or ours into
  theirs.
- The task said not to commit, so nothing was.
- Owner, 21 December: licensing need not rule placeholders out. The repository is public, so keep restricted raw
  files in the git-ignored folder. See [ASSET_LICENSES.md](ASSET_LICENSES.md).

## Menu and mode requirements (owner's direction; not yet implemented)

- Invasion is its own mode, **not** part of Arena, not a modifier, team setting or bot type.
- The disabled **CO-OP** button under MULTIPLAYER becomes the Invasion entry, subtitle
  **"ALIEN INVASION • 1–6 PLAYERS"**.
- Intended menu: SINGLEPLAYER: JOURNEY, ARENA, INVASION. MULTIPLAYER: ARENA, CO-OP, FREE ROAM.
- CO-OP opens its own setup page: Host, Join, Private, Map Selection, Difficulty, Character Customisation, in the
  existing visual language with the character preview.
- Own rules, spawning, waves, difficulty, currency and purchasing, upgrades, revival, HUD and scoreboard, stats,
  room filtering, victory and defeat.
- Can use Arena maps plus exclusives (Area 69). Invasion variants of arena maps are active only in Invasion.
  **Game mode and map are independent values.**

**Open question for the owner:** the current menu hides JOURNEY (`menu.gd:633`, commit `905c9d8`) and FREE ROAM
(`menu.gd:645`, commit `30f37df`), both marked as the owner's call. The layout above lists both. Confirm whether to
show them again before building it.

**When implementing:** update `AGENTS.md` ("Co-op is not built" and the main menu description; its map catalog
numbers are also stale) and `tools/menu_check.gd`, which expects CO-OP to be disabled and say "NOT BUILT" (lines
91-97). This direction supersedes "Co-op = Journey" (`menu.gd:639-640`).

## First steps

1. Open the lab and look at the shortlist:
   `godot_console --path . --resolution 1280x720 --script res://tools/invasion_asset_gallery.gd`
2. Run `godot_console --headless --path . --script res://tools/invasion_animation_check.gd` (expect 253/0).
3. Follow "Suggested order of work" at the end of INTEGRATION_RESEARCH.md, starting with `psx_drone`.

## Known gaps

- Art direction: only the drone, giant mutant, alien bug and roach really fit. The paid PSX Sci-Fi Creatures pack
  ($6.79) is the cheapest way to fix that.
- No ready-made animated: cloaking hunter, acid spitter, hive queen, burrower, wall-specific or ceiling clips,
  classic grey.
- No in-game performance measurement. `giant_mutant` is 79k triangles; `hazmat` has 76 surfaces (draw calls).
- Root motion to strip: `wolf_mutant` walk.
- `tools/run_tests.sh` was not changed; add the strict check there when the mode exists. It needs the placeholder
  and originals folders, so it will fail on a clean clone for entries that are not in the repository.
- Secondary assets (environment, effects, audio) are links only, apart from the sci-fi essentials kit and the egg.
