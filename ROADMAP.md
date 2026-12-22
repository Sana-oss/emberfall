# Emberfall — Content Roadmap

The base v1.0.1 release shipped 3 chapters. This roadmap grows the game with new
maps, enemies, bosses and gear, built in phases. Everything stays reproducible from
checked-in scripts and is covered by the automated tests.

## Phase 1 — Whitepeak Quarry (side map) ✅ Done in v1.1.0
- New 1280×960 map north of Whisperwood Wilds, entered through the snowy Quarry gate (`[E]`).
- New enemies: **Frost Wisp** (ranged, telegraphed ice shards) and **Frost Slime** packs.
- New mini-boss: **Crystal Golem** (30 HP, rock volleys, shockwave slams, enraged phase).
- New weapon: **Frostbite Pick** (4 DMG hammer slam + shockwave + chill stun) from the Crystal Chest.
- New `quarry` music track and 3 SFX (`frost_pick`, `wisp_shot`, `golem_slam`).
- Save persistence under `[quarry]`; SmokeTest and Playtest cover the gate, Golem, chest and load.

## Phase 2 — Vesper City depth
- Make four Vesper buildings enterable using the interior system:
  - **Vesper Inn** — rest to morning + heal, innkeeper dialogue.
  - **Tinker's Workshop** — upgrade Luma modules and craft batteries/gears.
  - **Apartments** — Nora's room, rest bench, lore chests.
  - **Clock Tower** — interior relay chamber tied to the Chapter 3 finale.
- More city NPCs and side quests, plus a **bounty board** with repeatable mini-objectives
  (clear slimes / drones / wisps) that pay coins and materials.
- Extra market stock and a city-only gear upgrade path.

## Phase 3 — Chapter 4: The Last Line (finale)
- Two new connected maps unlocked after restoring the Vesper Clock Tower:
  - **Frostpeak Pass** — snowy mountain railway with wind gusts, new enemies and a rail-car puzzle.
  - **Emberfall Crater / The Last Station** — volcanic final depot.
- New enemy archetypes (Ember Crawler, Frost Wisp variants) and a two-phase final boss.
- New weapon and new Luma module, new music tracks, final quest chain and an ending sequence.
- Save keys added in new sections only; existing chapter saves stay compatible.

## Phase 4 — Breadth & endgame polish
- Hidden collectibles (Rail Tokens / lore fragments) across all maps.
- Boss rush / arena board in Vesper City.
- New Game+ carry-over or difficulty option.
- Additional weapons, modules, interiors and quality-of-life improvements (fast travel signposts).

## Ground rules
- Godot 4.8, GDScript only, 480×270 pixel-art presentation.
- Keep `Tools/SmokeTest.gd`, `Tools/Playtest.gd` and `Tools/ValidateGame.gd` green.
- Never break existing save keys for Chapter 2 / Chapter 3; add new sections for new content.
- Regenerate audio with `game2/Tools/generate_audio.py` and scenes with `Tools/AssembleGame.gd`.
