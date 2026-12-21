# Friend Ideas (notes only)

Ideas from chimi420's friend (Hellman), taken down live 2026-12-21.
**Notes only — nothing here is implemented yet.** Each idea stays untouched until the owner says build it.

## Idea 1 — Destructible buildings / environment

- Friend's first idea for Stooge Wars.
- Destructible buildings / destructible environment generally.
- We're currently playing the **Vice District** level, and that's the level this would be attempted in first.
- Code pointers for whenever this gets picked up: `vice_district.gd`, `vice_architecture.gd`, `vice_life.gd` (the Vice district lives there).
- **Update (same session):** the Vice District has decorative flying drone-looking things — Hellman tried to shoot one down and couldn't. They must be destructible/shootable. Falls under this idea: "we want to be able to destroy shit" — buildings included, drones included.

## Idea 2 — Godzilla boss at the end of the Alien Invasion

- Second idea from the same session, builds on Idea 1: once destructible buildings exist, have a **Godzilla-style kaiju boss** at the end of the Alien Invasion mode.
- (2026-12-21) Thought was still mid-sentence — something about "we've already got a planting…". More detail to be captured when he finishes it.
- Invasion mode today: `invasion.gd` (`InvasionDirector`), endless growing waves, co-op host-run — no boss/victory state built yet (AGENTS.md: "Not built: victory states, weak points").

## Idea 3 — "Zombie" (placeholder name) — horror survival mode

- A **completely separate mode** from Arena and Invasion — a third mode alongside them.
- Set in the **full Vice District level**.
- Every NPC becomes a **zombie**: just change their sprites/looks a little to make them look horrific.
- Atmosphere: **break some of the street lights so they flicker** — horror-movie vibe.
- Gameplay: **survival mode**, and it should support **multiplayer co-op** like the other modes.
- Name is a placeholder for now; real name comes later.
- Code pointers: `civilians.gd` and `vice_life.gd` (the NPCs), `vice_district.gd` / `vice_architecture.gd` (street lights, level), `mp.gd` (co-op rooms), `invasion.gd` (the co-op host-run pattern to copy).
