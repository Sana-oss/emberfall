========================================
EMBERFALL - THE LAST RAILWAY
Self-Contained Godot 4.8 Project
========================================

Location: E:\Pixel art\game2
Engine:   Godot 4.8 (GL Compatibility)
Main Scene: res://Scenes/World/MossbrookPlayable.tscn

HOW TO PLAY
-----------
1. Open Godot 4.8.
2. Click "Import" and select:
   E:\Pixel art\game2\project.godot
3. Click "Import & Edit".
4. Open res://Scenes/World/MossbrookPlayable.tscn (already set as Main Scene).
5. Press F5 to play.

CONTROLS
--------
W A S D / Arrow Keys : Move (or navigate inventory slots)
Shift                : Run
Space                : Attack (Kai: equipped weapon / Luma: Energy Pulse)
X                    : Swap equipped weapon (Kai) / Energy Pulse module (Luma) — cycles owned gear; also works in Inventory
Q                    : Kai Dodge Roll / Luma Energy Shield
Tab                  : Switch between Kai and Luma (once unlocked in Chapter 2)
E                    : Talk to NPCs (Mira, Otis, Bruno) / Repair Pump Station / Enter Whitepeak Quarry at the Wilds mine gate / Claim the Crystal Chest
R                    : Enter/Leave buildings, interact with furniture, use Station 07 elevator, operate lab devices
F                    : Activate Railway Terminal (spawns Guardian MK-01 once pump is online)
H                    : Drink Healing Potion (+3 HP)
I                    : Toggle 24-slot Expanded Inventory (PgUp/PgDn to change page)
J                    : Toggle Quest Journal
P / Esc              : Pause Menu (Resume / Save / Load / Settings / Title)
F5 (in-game)         : Quick Save
O (Title / Pause)    : Open Settings panel
Settings panel       : Up/Down/W/S select, Left/Right/A/D adjust volume or toggle, Enter/Space activate, Esc/O/Backspace back

INCLUDED FEATURES
-----------------
Chapter 1 — Mossbrook Village
- Scrolling 1600x1200 world (TileMapLayer grass/roads/animated river, wooden bridge, forest border)
- Generated cozy industrial pixel-art PNG assets (tiles, buildings, trees, bridge, 4-direction Kai animations)
- Dynamic day/night cycle and warm flickering streetlamps
- Pump Station repair sequence and Bruno/Mira/Otis quests & weapon upgrades (Rusty -> Copper -> Steel Wrench)
- Moss, Frost, and Toxic slimes with loot, XP, leveling, coins, particles, floating text, and respawns
- Two doorstep slimes wait just south of town so you can try combat within seconds; slimes also have a
  20% chance to drop a Healing Potion
- Combat feel pass: starter Rusty Wrench deals 2 DMG; slimes have 2/3/4 HP; wider melee arc with soft
  aim-assist; reduced knockback; hit-stop, hit flash, particles, camera shake, and clear death feedback;
  Space attacks on key-press or hold; start with 3 Healing Potions
- Railway Terminal & Guardian MK-01 boss battle (24 HP, telegraphed charge windup with pulsing arrow and
  softer charge/contact damage, on-arena dodge tip; Ancient Core reward unlocks Station 07 elevator)

Whisperwood Wilds (Second Outdoor Map — East of Mossbrook)
- Walk east from the Mossbrook plaza through the open east gate (road leads out at the plaza's east side,
  marked by a "WILDS →" signpost) — no boss or key required; walk back west to return to Mossbrook
- Separate 1280x960 tiled region with its own forest borders, pond, dirt road, old rail clearing, and
  seamless camera scrolling between Mossbrook and the Wilds
- 10 wild slimes (MOSS/FROST/TOXIC) and the Slime King mini-boss (16 HP, 2 DMG, crown and name bar)
- Slime King drops 120 XP, 40 Gold, Slime Crown, and 2 Healing Potions; defeating it unlocks the glowing
  Old Rail Chest [E] in the ruins: grants the Railbreaker Wrench (3 DMG) + Energy Crystal on your first
  clear, or 40 Gold + 2 Healing Potions if you already wield a stronger wrench
- Entrance signpost [E] gives directions; dedicated "wilds" music track; Wilds progress (Slime King and
  chest) persists in saves; quest journal tracks the Wilds objective

Whitepeak Quarry (Side Map — North of Whisperwood Wilds)
- Use [E] at the snowy mine gate north-east of Whisperwood's pond ("QUARRY" sign) to ride the
  Whitepeak Lift into a frozen crystal quarry (1280x960 custom-drawn map)
- New enemies: 4 hovering Frost Wisps (ranged ice shards) and 3 Frost Slimes
- Mini-boss: Crystal Golem (30 HP) — telegraphed rock volleys at range, shockwave ground slams up
  close and an enraged phase below half health; boss HP bar and dedicated warning
- Defeat the Golem to break the seal on the Crystal Chest [E] (north-west): first clear grants the
  Frostbite Pick (4 DMG hammer-type slam with half-damage shockwave and brief chill stun) plus
  2 Energy Crystals; later opens grant 60 Gold and 2 Healing Potions
- New "quarry" music track (and the Guardian boss theme near the Golem), 3 new SFX
  (frost_pick, wisp_shot, golem_slam), signpost and lift prompts, area banner
- Quarry progress (visited, golem_defeated, chest_opened) persists in saves under [quarry]

Building Interiors (InteriorSystem.gd)
- Kai's House: Sleep until morning, cook Mushroom Soup (2 Mushrooms -> +5 HP), storage chest, old letter
- Mira's Workshop: Craft Healing Potion (2 Slime Gel), recycle Toxic Gel (1 -> 2 Metal Scrap), blueprints, supply crate
- Otis's General Store: Buy Healing Potion (8g), Metal Scrap (5g), Mushrooms (3g), welcome package chest
- Abandoned Research House: Project LUMA lore, ancient terminal, crystal experiment, research chest

Chapter 2 — Underground Station 07 & Luma
- Luma companion visual (LumaVisual.gd), follower AI, and Tab character switching (CompanionSystem.gd)
- Ranged Energy Pulse projectile (EnergyPulse.gd) and Energy Shield (Q)
- Companion HUD (stamina/energy bars below health)
- Off-map Underground Laboratory with reusable IndustrialDevice puzzles (Generator, Energy Relays, Pressure Switch, Steel Door, Secret Panel, Breakable Crate, Treasure)
- Ranged Security Drone MK-02 enemies
- Archive Key reward and full save/load persistence across Village, Interiors, and Station 07
- Station 07 guide rails: a bobbing beacon/sign marks the elevator, and an on-screen [R] prompt
  (shared 64px interaction radius) reads "Enter Station 07 Elevator" or "Elevator Locked — Restore
  Railway Power" until the Guardian is beaten and the terminal is powered; a pulsing "EXIT [R]" pad
  inside the lab shows "[R] Exit to Mossbrook"

Chapter 3 — Vesper City ("The City That Never Sleeps")
- Express Train platform at Mossbrook (left of Railway Terminal, [R]) — unlocks with the Archive Key
- Large 1280x960 multi-district scrolling city: Grand Railway Station, Central Plaza fountain, Factory District, Apartments, Night Market, Clock Tower, and Upper Residential terrace
- Night Market stalls ([R]): Healing Potion (7g), Copper Ore (6g), Tinker Battery crafting (1 Crystal + 2 Ore), City Noodles (5g full heal)
- Upper Residential Fishing Pond ([R]): fish for Copper Ore, Energy Crystals, Ancient Gears, Healing Potions, or Gold
- Apartment resting bench ([R]) and Nora's Lost Gear side quest (3 Ancient Gears -> Chrono Wrench +6 DMG, 120g, Railway Ticket)
- Factory Core repairs summon the Chronos MK-III boss; defeating it powers the Clock Tower relay for Luma to complete Chapter 3
- NPCs: Conductor Vex, Sable, Nora, Archivist Orin
- Full save/load persistence and safe respawn/exit back to Mossbrook
- Vesper Express guide rails: the Mossbrook platform has a "VESPER EXPRESS" sign, canopy, beacon, bobbing
  arrow and ground chevrons, with a 52px [R] prompt reading "Board Train to Vesper City" or "Locked —
  Recover Archive Key in Station 07" plus a hint panel explaining the requirement; inside Vesper City the
  return mat is marked "RETURN TRAIN" with animated chevrons and a "Return to Mossbrook Village" prompt

Weapons & Arsenal (Scripts/Combat/WeaponDatabase.gd)
- Owned weapon collection: every weapon you earn or forge is kept; press X (or X in the Inventory) to
  cycle between them. The HUD shows the equipped weapon, and the Inventory shows its DMG / SPD / RNG stats
  plus the next weapon in the cycle. Equipped weapon, damage and owned list persist in saves.
- Wrenches (reworked with distinct stats):
  - Rusty Wrench (starter): 2 DMG, 0.30s swing, RNG 66
  - Copper Wrench (Mira quest, 3 Slime Gel): 2 DMG, fast 0.23s swing, extra knockback, RNG 68
  - Railbreaker Wrench (Whisperwood Old Rail Chest): 3 DMG, 0.30s, longer reach, RNG 76
  - Steel Wrench (Mira: 5 Scrap + 2 Crystal + 50g): 5 DMG, slower 0.38s swing, RNG 71
  - Chrono Wrench (Nora, 3 Ancient Gears): 6 DMG, 0.34s swing, wide arc, RNG 76
- New weapons:
  - Spark Baton (Mira's Weapon Bench: 4 Scrap + 25g): 1 DMG, blazing 0.16s jabs, RNG 53; each hit
    briefly stuns enemies (yellow sparks over stunned foes; a per-enemy lockout prevents chain-stunning,
    and King/bosses resist most of the stun)
  - Signal Lance (Weapon Bench: 5 Scrap + 2 Crystal + 40g): 3 DMG, 0.36s; long narrow 76px thrust
    with heavy knockback that strikes from outside wrench range
  - Rail Maul (Weapon Bench: 8 Scrap + 3 Crystal + 60g): 5 DMG, slow 0.56s slam, RNG 72; wide heavy arc
    plus a ground shockwave around the impact point (half damage to nearby foes) and huge knockback
  - Gear Boomerang (Vesper City Tinker stall: 1 Battery + 1 Energy Crystal + 45g): 2 DMG, 0.42s; throws a
    spinning gear that flies out 130px and returns, hitting each enemy once per throw
  - Frostbite Pick (Whitepeak Quarry Crystal Chest): 4 DMG, 0.46s, RNG 72; icy quarry pick with a
    ground shockwave (half damage around the impact) and a brief 0.25s chill stun on primary targets
- Each weapon has its own swing arc/thrust/projectile drawing, sound pitch, hit-stop, camera shake and
  knockback; melee weapons keep gentle aim-assist toward the nearest enemy in front.
- Acquisition: Mira's Workshop has a Weapon Bench [R] (UP/DOWN select, ENTER/R forge, ESC close) listing
  recipes, stat summaries, costs and OWNED status; Vesper's Night Market Tinker stalls sell the Gear
  Boomerang and Luma's Prism Beam.
- Legacy saves without the weapon collection are migrated from their saved weapon name automatically.
- Dedicated procedural SFX per weapon type: spark_zap, lance_thrust, maul_slam (+ impact boom),
  boomerang_throw; wrenches use the classic swing sound with pitch variation.

Luma Energy Pulse Modules (Scripts/Combat/LumaModuleDatabase.gd)
- Luma's Space attack uses an equipped module; press X while playing as Luma (or X in the Inventory) to
  cycle owned modules. The HUD top-right badge and Inventory stats/swap hint switch to module info
  while Luma is active. Owned modules and the equipped module persist in saves.
  - Energy Pulse (default): 2 DMG, 0.30s cooldown, 190 range, 12 energy — balanced bolt
  - Tri-Bolt Prism (Mira's Weapon Bench: 5 Scrap + 2 Crystal + 45g): fires 3 bolts in a 0.20 rad fan,
    1 DMG each, 0.40s cooldown, 165 range, 14 energy — crowd control; forging auto-equips for Luma
  - Prism Beam (Vesper Tinker stall: 1 Battery + 2 Energy Crystal + 50g): 3 DMG piercing beam (hits every
    enemy in its line once), 0.55s cooldown, 250 range, 18 energy — long-range line clear
- Each module has its own projectile colour/radius, trail, cast sound (energy_pulse, luma_tri, luma_beam)
  and Explosion tint; module levels still add +1 damage per two player levels.

24-Slot Expanded Inventory (Scripts/UI/InventoryUI.gd)
- Dynamic display of all items, icons, counts, descriptions, coins, level, weapon/module stats, swap hint, and XP

Audio Pass (Scripts/Systems/AudioManager.gd + Tools/generate_audio.py)
- 10 procedurally generated chiptune music loops (22.05 kHz mono WAV): title, mossbrook, interior, lab, vesper, wilds, quarry, boss_guardian, boss_chronos, victory
- 60 procedurally generated SFX: UI, dialogue, doors/chests, crafting/shops, combat, per-weapon SFX (spark_zap, lance_thrust, maul_slam, boomerang_throw, frost_pick), Luma abilities (energy_pulse, luma_tri, luma_beam), frost wisp / golem (wisp_shot, golem_slam), bosses, drones, slimes, fishing, train, save/load, level-up
- Context-aware music switching by area/boss/screen, with paused-screen ducking and pooled SFX voices
- All assets regenerate deterministically from Tools/generate_audio.py (pure Python standard library)

Settings & Audio Buses (Scripts/Systems/SettingsManager.gd)
- Audio buses: Music and SFX (both route to Master) defined in default_bus_layout.tres
- Title/Pause Settings panel (O): Music Volume, SFX Volume, Music Mute, SFX Mute, Fullscreen, Back
- Music/SFX volumes step by 10% (default 80%); changes apply immediately to the real AudioServer buses
- Settings persist in user://emberfall_settings.cfg (sections [audio] and [video]; on Windows:
  %APPDATA%\Godot\app_userdata\Emberfall - The Last Railway\emberfall_settings.cfg); defaults are 80% / unmuted / windowed
- Opening Settings from the title or pause menu keeps that screen's music and ducks the Music bus while the panel is open
- Fullscreen toggles the OS window mode; skipped safely in headless runs

Windows Build & Icon
- Project icon: res://icon.png (128x128, generated procedurally by Tools/BuildAssetGenerator.gd)
- Export preset "Windows Desktop" (export_presets.cfg) builds a single-file x86_64 executable with embedded PCK:
  Builds/Windows/Emberfall.exe (version 1.1.0.0, product "Emberfall - The Last Railway")
- Tools/ and Builds/ are excluded from the exported PCK
- Requires Godot 4.8.stable export templates installed in %APPDATA%\Godot\export_templates\4.8.stable\

REBUILDING & VALIDATING (OPTIONAL)
----------------------------------
Everything is already generated and verified. To regenerate assets/world/scenes/audio or re-run checks:

  powershell -ExecutionPolicy Bypass -File "E:\Pixel art\game2\Tools\RebuildEmberfall.ps1"
  godot --headless --path "E:\Pixel art\game2" --script "res://Tools/SmokeTest.gd"

Automated end-to-end playtest (simulated keyboard input, no save files touched):

  godot --headless --fixed-fps 60 --path "E:\Pixel art\game2" --script "res://Tools/Playtest.gd"

It boots to the title screen, presses ENTER to start, walks with WASD/Shift, kills a doorstep slime
and a Whisperwood slime with SPACE, walks through the east gate into Whisperwood Wilds and back
(verifying area state, camera limits and music switching), enters Mira's workshop with R, drives the
Weapon Bench menu with arrow/ENTER/ESC keys to forge Tri-Bolt Prism and Spark Baton, swaps weapons
with X, unlocks Luma, TAB-switches, swaps modules with X, fires a Tri-Bolt volley with SPACE,
toggles pause with P, then exercises the Chapter 3 guide rails at the Mossbrook Express platform
(locked prompt and R refusal without the Archive Key, unlock prompt and R boarding after granting
it), rides to Vesper City, and presses R on the return mat to ride back, then presses E at the
Whisperwood quarry gate to enter Whitepeak Quarry and E at the lift to return. --fixed-fps 60 keeps
movement and fades deterministic. Playtest.gd runs 68 checks. SmokeTest.gd runs 259 assertions
(including the Chapter 2 elevator/lab-exit prompts, Chapter 3 platform/return-mat prompt radii,
and the Whitepeak Quarry gate, Golem, Crystal Chest, Frostbite Pick and save/load checks).

The rebuild script runs Python (python or py) for STEP 2 to regenerate Audio/Music and Audio/SFX.
To regenerate audio only:
  python "E:\Pixel art\game2\Tools\generate_audio.py"

To export the Windows release build:

  powershell -ExecutionPolicy Bypass -File "E:\Pixel art\game2\Tools\BuildWindows.ps1"

The export script imports the project, exports preset "Windows Desktop" to
Builds/Windows/Emberfall.exe, and logs to BuildLog.txt. The output is self-contained
(embedded PCK) and can be copied to any Windows x64 machine.

