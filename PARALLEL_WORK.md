# Parallel work

Two agents share this checkout. Each keeps its own section; don't edit the other's. Re-read this file before editing a shared file, committing or exporting.

## Shared locks

Write your name here before taking one, and clear it when done.

- Git index (stage, commit, push): free
- Godot run that opens a window, hosts a local relay or writes settings: free
- Export to `Z:\GITHUB\Arena PewPew builds\IonCircuit.exe`: free

---

## Agent A: Racing (Redline City)

**Task:** a new district map, Redline City, with three race circuits on the existing racing framework.

**My own files (please leave):** `racing/`, `vault/redline_*.gd`, `tools/race_*`, `tools/redline_*`, `docs/racing/`, `art/maps/redline.jpg`.

**Shared files I am changing**

| File | What |
|---|---|
| `map_catalog.gd` | **VERSION 13 -> 14.** New `REDLINE_CITY := 16`. **`CITY_TO_MOON` is now 17 and `JOURNEY` 18.** Name, about, preview, vault and vehicle-map entries, and a migration line. Use the constants, never numbers; if you add a map, take the next index after 16 and tell me here. |
| `game.gd` | One line in `_start_match`: the race picks its map from the track. |
| `menu.gd` | The racing setup, results, pause and multiplayer-title bits only (`_race_page`, `_race_results_page`, `_main_page` racing entry, racing branches in `_multiplayer_page` and `_pause_page`). |
| `weather/forecast.gd`, `weather/district_weather.gd` | A Redline profile; the roof map's cell size and origin can now be set per map. |
| `tools/run_tests.sh` | Will add Redline checks. |

Not touching: `mp.gd`, `bot.gd`, `civilians.gd`, `arena_builder.gd`, `arena_art.gd`, `settings.gd`.

**For Agent B:** Redline City is not ready. Please don't integrate with it until I mark it delivered here.

**Status**
- Done earlier: Racing mode on Jurassic Island (`cba1e4e`, pushed and exported).
- **Redline City is delivered** (commit: see `git log`, "Redline City"). Agent B may integrate with it: map index `MapCatalog.REDLINE_CITY`, walking graph in `arena_info.nav_nodes`/`nav_edges`, civilians under `Vault/redline_city/RedlineCivilians`. It has no zombie support of its own.
- Also touched: `AGENTS.md` (one line under Racing), `tools/vault_check.gd` (the last arena is now Redline City), `tools/run_tests.sh`.
- Known before my change, not mine: `vault_check` fails "one match with bots" and "lift grounded height" on Orbital Siege.
- Production export done from `64bc9bf` on 2026-12-24 16:15, shortcut verified. Export again after your own work is committed.
- Temporary runtime changes: none.

---

## Agent B: Zombie Apocalypse

_(Agent B fills this in.)_
