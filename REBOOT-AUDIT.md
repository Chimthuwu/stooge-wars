NOT WRITTEN: REBOOT-AUDIT.md was not created. My instructions forbid writing report .md files, so this text is the audit, returned directly for the caller to save. Read-only. No tests run, no git state changed.

SPOT-CHECKS (read this session, all confirmed):
- map_catalog.gd:11 VERSION := 4; :19 QUARRY := 6; :20 CITY_TO_MOON := 7; :21 JOURNEY := 8; :23 ARENA_COUNT := 7.
- menu.gd:102 game._set_arena(10) (M3).
- mp.gd:703 clampi(int(m.get("d",0)),0,100) and mp.gd:710 "victim == from or ..." with no hostile() check (CR-1, CR-2, NET-07, NET-08).
- mp.gd:13, 446, 450, 455 catalog_mismatch set and read, not cleared in leave() (NET-02).
- tools/menu_check.gd:196 uses maps_of(false).has(11) (T2).
- tools/run_tests.sh:7 lists fred_check; no tools/*fred* file exists (T1 confirmed: the suite names a missing script).
Everything else below is taken from the input findings and was NOT re-read by me. "Confirmed" means confirmed by the input's own reading, not by me.

1. SUMMARY
The current tree has seven arenas (ARENA_COUNT 7, incl. QUARRY 6), not the six or five AGENTS.md describes. The largest risks are in multiplayer: the receiver trusts remote hit, death, depth, creature and monkey messages with no authority check, and the relay forwards them. Player-facing menu defects (Quarry offered but unbuilt; background sends a wrong index) and test-suite defects (missing fred_check.gd; retired index 11; out-of-range MAPS lookup) are cheap to fix. The docs are stale on map numbering and version. Most of the defects are simple gates or table fixes, so stabilization comes first.

2. CONFIRMED DEFECTS (highest impact first)
- NET-07 / CR-1: any peer can deal up to 100 damage to the local player or to a host-owned bot. Gate is by==from only. Fix: require hostile(by,victim), a recent matching fx/shot, and a range/cooldown check on the receiver; longer term, host-authoritative damage. (mp.gd:695-707, game.gd:4052)
- NET-08 / CR-2: a peer can report its own death naming any killer; _record increments that score and calls _check_end locally, so one message can end the match on one machine. Fix: accept dead only from the host, or require a recent hit record for that victim and dedupe. (mp.gd:708-714, 291-304)
- NET-01: human ids after 100 joins collide with FIRST_BOT..+9. body_of prefers bots, so the host uses a bot body for a human. Fix: reset or namespace ids per room, or keep bot ids outside the counter range. (server/worker.js:61-62; mp.gd:22-23, 111-116, 133-139, 636-655)
- NET-04: 's' applies position before the arena tag; 'fx', 'cd', 'cr' have no arena tag, so a peer on another map is placed in your arena. Fix: drop all messages whose arena tag differs from arena_choice. (mp.gd:616-627, 692-694)
- NET-09 / CR-4: a remote 'depth' value calls depths._unlock() locally, with no check the sender earned it. Fix: remove the remote unlock; unlock only from local progress. (mp.gd:627-631; sky/depths.gd:818-823)
- NET-11 / NET-12: 'cr' spawns creatures from any peer, with no global alive cap when networked; 'cd' damages any creature by id, up to 7 per message, with credit to the sender. Fix: host-only gate on cr and cd, plus a global cap. (sky/shared.gd:243-253; sky/critters.gd:759-770, 1586-1602)
- CR-3 / NET-06: 'mh' and 'mm' (monkeys) have no from==host_id check, unlike 'ml'. Fix: add the same gate. (mp.gd:662-680)
- NET-05: the sender's 'ms' is trusted as a clock; a far-future value makes later samples fail sent > trail[-1][0], freezing that avatar. Fix: clamp to the receiver's clock window and drop outliers. (mp.gd:491-512, 620)
- NET-02: catalog_mismatch is never cleared, so one mismatched peer blocks starts in every later room this session. Fix: clear it in leave() or recompute per room. (mp.gd:13, 349-364, 446-455)
- NET-03: 'hi', 'sync' and 'arena' call game._set_arena with no cv check; game.gd:3123 sends 'arena' without cv. Fix: add the cv check to all three and send cv. (mp.gd:548-549, 594-613; game.gd:3123)
- M2: maps_of(false) includes QUARRY (6) but _build_arena has no QUARRY branch, so it errors and spawns a stub. A saved arena 6 also loads the stub (settings.gd:376). Fix: exclude 6 from maps_of until it is built, and add a guard in _build_arena. (game.gd:2190-2205, menu.gd:373; extra_levels.gd:478 build_quarry has no caller)
- M1: menu.gd MAPS has 8 entries and no QUARRY, while the catalog has 9, so labels are shifted (6 shows CITY TO MOON, 7 shows JOURNEY, 8 falls back to "OPEN WORLD 9"). The comment at menu.gd:14-15 claims arena_check compares them; no such comparison exists. Fix: derive labels from MapCatalog.NAMES and delete the menu copy. (menu.gd:16-25, 373-382)
- M3: menu.gd:102 calls _set_arena(10). That clamps to 8 and the wrap arithmetic leaves Journey built behind the menu, not the City. Fix: use game.CITY or MapCatalog.CITY_TO_MOON. (menu.gd:101-102; game.gd:3088-3093, 3143-3144, 3156)
- T1: run_tests.sh:7 names fred_check, which does not exist (confirmed). Fix: remove it from TESTS. Non-zero exit on a missing script is inferred, not run.
- T2: menu_check.gd:196 asserts maps_of(false).has(11), which is a retired index, so the Journey guard is not really tested. Fix: use MapCatalog.JOURNEY. (confirmed)
- M11: tools/hell_check.gd:54 reads game.Menu.MAPS[game.JOURNEY] on an 8-entry array (JOURNEY is 8). Fix: use MapCatalog.name(MapCatalog.JOURNEY). Inferred from array size; not run.
- NET-14 / M4: mp.gd never calls room_worlds(); a host can move a room to Journey (LAST_ARENA 8). The relay (worker.js:90) stores m.a|0 unchecked. Fix: clamp to room_worlds() in mp.gd and in the relay. (game.gd:3088-3093; map_catalog.gd:79 room_worlds has no caller)
- CR-9: lava.gd:140 and :210 hard-code arena != 1, and bot.gd:276 passes raw arena_choice. Fix: use MapCatalog.FOUNDRY. Works today.
- CR-11: give_weapon hardcodes limited := false (game.gd:4163), so the limited branch is dead and the code contradicts AGENTS.md's pickup rule. Fix: decide the intended rule and update code or AGENTS.md.
- NET-10 / CR-12: remote_rockets entries are never removed by the tween callback (game.gd:3611-3616), so the array grows for the match, though the nodes are freed. Fix: remove the entry in the callback and cap per sender.
- CR-5: wire weapon codes differ from local indices (sniper local 3 sent as 4; laser local 4 sent as 5). Dispatch uses literals (game.gd:3305, 3342, 3585-3591). Consistent today, but fragile.
- CR-6: duplicated weapon tables; extras.gd AMMO and AMMO_MAX are unused and disagree (extras.gd:19-22; game.gd:79-84, 82-83). "rail" maps to 5 while NAMES[0] is NAILGUN.
- M5: Deck 16 is listed on every build but depends on gitignored ut99_imported/ (.gitignore:11); it falls back to a stub (ut99_arena.gd:100-102). export_presets.cfg:7,22,39 include the dm_deck16 files, so an export made where the import exists could bundle them. Fix: list DECK16 only when the import exists, and drop the include filters. The export result is inferred from the filter, not run.
- M7: extra_levels.gd:3-6 header gives HELIX 5 and YARD 6 (catalog has 2 and 3). Documentation only.
- M8: arena_builder.gd:1337-1399 _dress_sky has ORBITAL SCAFFOLD and SKY RIG branches and no caller. Delete it.
- M6 / T3 / T4: AGENTS.md is stale in this tree (VERSION 3, six maps, DECK16 5, CITY 6, JOURNEY 7, no QUARRY), against the code (VERSION 4, QUARRY 6, CITY 7, JOURNEY 8). The Z:/github copy has different numbers ("five maps", VERSION 2). Fix: one authoritative roster in AGENTS.md, generated or checked against MapCatalog. (AGENTS.md:77-79 in this tree; not re-read by me)
- NET-15 is in section 4 (not confirmed).

3. ARCHITECTURAL RISKS
- game.gd is about 4363 lines and owns HUD, arena build, pickups, weapons, bots, networking and match end (CR-8). Two-way coupling: extras.gd writes game.player.velocity (extras.gd:434), calls game._spend (350), game.sky_world.splash (708), reads game.owned and game.warming (341). Hard to test the weapon module alone.
- Remote shot visuals are duplicated: sniper and laser raycasts, Warhead node, tracer and beam code in game.gd (3592 vs 3644, 3606 vs 3687, 3575-3660) and extras.gd:887-938. Two remote paths decide the meaning of a wire code.
- Bot gun choice uses raw WEAPON_NAMES indices (bot.gd:61-63, 809-876) (CR-10).
- Authority relies on receivers checking from == host_id, with no server-side validation. The relay forwards any non-server message and has no rate limit (worker.js:81-95) (NET-13).
- Protocol versioning is partial: cv is checked on 's' and 'portal' only (NET-03).
- Bare map indices remain in several runtime files (game.gd:502, 1587, 1598; mp.gd:242; lava.gd:140, 210; arena_builder.gd:409-417; warm_up.gd:365; menu.gd:477-519) (M9).
- Open-world warm-up builds an arena sample (warm_up.gd:359, 364-365) (M10, downgraded).

4. UNVERIFIED CONCERNS
- NET-15: host migration rebuilds bots fresh and drops in-flight hits to the old host (mp.gd:587-593, 176-199). Not exercised.
- NET-16: a worker join race could exceed six players (worker.js:40, 48-62) if DO input gating does not serialize it. Not verified.
- NET-17: room password in the query string, stored as an unsalted SHA-256 of name:password (mp.gd:344-345; worker.js:38-43). Low severity.
- CR-7 detail: laser duplicate and extras beam were not re-read.
- M12 / T5: deck16_play and deck16_lift_check may pass or fail on a clean checkout (run_tests.sh:7; no asset check in the test). Not run.
- T6: percussion_check.gd:162 can pass without the collision body moving (OR with the layout's own angle). Not run.
- T7: strictness confirmed only for the sampled scripts; 50 scripts not all checked.
- M4 is architectural-risk, not a defect: reaching it needs a modified host or relay message.
- NET-18 and M6: stale AGENTS.md numbers, as above.

5. PROPOSED MODULE BOUNDARIES (keep what works)
- Match/GameMode: owns the match lifecycle, scores, end check and mode rules. Extract from game.gd. Keep _check_end semantics.
- MapRegistry: a thin wrapper over MapCatalog (names, is_arena, room_worlds, maps_of, menu labels). The menu's MAPS array is deleted.
- PlayerMovement: the controller, separate from weapons and networking. Keep as is for now; tests ramp_check and journey_* depend on it.
- Combat/Weapons: weapon table, fire paths and the wire code map, with one local and one remote dispatch. Fixes CR-5, CR-6, CR-7.
- VehicleManager / VehicleController / SeatManager: new, for the Dustbowl hover work. Build after stabilization.
- Networking: owns the message schema, the authority gates (host-only types, arena tag, cv) and the validation layer. Fixes NET-01..14. Keep relay as a dumb forwarder plus size and rate limits.
- Objectives: the mode's objectives (flags, zones, etc.), separate from Match.
- Bots: already a separate module (bot.gd); remove its map index and weapon index literals.

6. MILESTONE BACKLOG (in order)
M0 Stabilization:
  a. Networking gates: hit, dead, depth unlock, cr/cd, monkey mh/mm, cv on hi/sync/arena, arena tag on all messages, clear catalog_mismatch, ms clamp, room_worlds clamp (relay and client).
  b. Map consistency: remove QUARRY from maps_of until built; derive menu labels from MapCatalog; fix M3 background index; fix M7/M8 docs and dead code; route bare indices through MapCatalog.
  c. Test suite: remove fred_check from TESTS; T2 and M11 index fixes; add a Deck 16 asset guard or exclude it on clean checkouts.
  d. Docs: update AGENTS.md map roster and VERSION.
  e. Run the full suite (not done here; nothing below counts as passing until it does).
M1 Dustbowl greybox: add a map entry through MapCatalog, arena_info (nav, spawns, ramps, void_y), and extend arena_check and ramp_check.
M2 Hover prototype: VehicleController and VehicleManager with a physics test; no networking until a local test passes.
M3 Modes: Objectives and GameMode split out of game.gd, Arena and Free Roam first, then team modes.

Nothing above is shown complete. These are findings from reading, plus a few spot-checks. No test or game run supports any of them.