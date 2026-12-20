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
Space                : Attack (Kai: Wrench melee / Luma: Energy Pulse)
Q                    : Kai Dodge Roll / Luma Energy Shield
Tab                  : Switch between Kai and Luma (once unlocked in Chapter 2)
E                    : Talk to NPCs (Mira, Otis, Bruno) / Repair Pump Station
R                    : Enter/Leave buildings, interact with furniture, use Station 07 elevator, operate lab devices
F                    : Activate Railway Terminal (spawns Guardian MK-01 once pump is online)
H                    : Drink Healing Potion (+3 HP)
I                    : Toggle 24-slot Expanded Inventory (PgUp/PgDn to change page)
J                    : Toggle Quest Journal
P / Esc              : Pause Menu (Resume / Save / Load / Title)
F5 (in-game)         : Quick Save

INCLUDED FEATURES
-----------------
Chapter 1 — Mossbrook Village
- Scrolling 1600x1200 world (TileMapLayer grass/roads/animated river, wooden bridge, forest border)
- Generated cozy industrial pixel-art PNG assets (tiles, buildings, trees, bridge, 4-direction Kai animations)
- Dynamic day/night cycle and warm flickering streetlamps
- Pump Station repair sequence and Bruno/Mira/Otis quests & weapon upgrades (Rusty -> Copper -> Steel Wrench)
- Moss, Frost, and Toxic slimes with loot, XP, leveling, coins, particles, floating text, and respawns
- Railway Terminal & Guardian MK-01 boss battle (Ancient Core reward unlocks Station 07 elevator)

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

Chapter 3 — Vesper City ("The City That Never Sleeps")
- Express Train platform at Mossbrook (left of Railway Terminal, [R]) — unlocks with the Archive Key
- Large 1280x960 multi-district scrolling city: Grand Railway Station, Central Plaza fountain, Factory District, Apartments, Night Market, Clock Tower, and Upper Residential terrace
- Night Market stalls ([R]): Healing Potion (7g), Copper Ore (6g), Tinker Battery crafting (1 Crystal + 2 Ore), City Noodles (5g full heal)
- Upper Residential Fishing Pond ([R]): fish for Copper Ore, Energy Crystals, Ancient Gears, Healing Potions, or Gold
- Apartment resting bench ([R]) and Nora's Lost Gear side quest (3 Ancient Gears -> Chrono Wrench +6 DMG, 120g, Railway Ticket)
- Factory Core repairs summon the Chronos MK-III boss; defeating it powers the Clock Tower relay for Luma to complete Chapter 3
- NPCs: Conductor Vex, Sable, Nora, Archivist Orin
- Full save/load persistence and safe respawn/exit back to Mossbrook

24-Slot Expanded Inventory (Scripts/UI/InventoryUI.gd)
- Dynamic display of all items, icons, counts, descriptions, coins, level, weapon, and XP

Audio Pass (Scripts/Systems/AudioManager.gd + Tools/generate_audio.py)
- 8 procedurally generated chiptune music loops (22.05 kHz mono WAV): title, mossbrook, interior, lab, vesper, boss_guardian, boss_chronos, victory
- 51 procedurally generated SFX: UI, dialogue, doors/chests, crafting/shops, combat, Luma abilities, bosses, drones, slimes, fishing, train, save/load, level-up
- Context-aware music switching by area/boss/screen, with paused-screen ducking and pooled SFX voices
- All assets regenerate deterministically from Tools/generate_audio.py (pure Python standard library)

REBUILDING & VALIDATING (OPTIONAL)
----------------------------------
Everything is already generated and verified. To regenerate assets/world/scenes/audio or re-run checks:

  powershell -ExecutionPolicy Bypass -File "E:\Pixel art\game2\Tools\RebuildEmberfall.ps1"
  godot --headless --path "E:\Pixel art\game2" --script "res://Tools/SmokeTest.gd"

The rebuild script runs Python (python or py) for STEP 2 to regenerate Audio/Music and Audio/SFX.
To regenerate audio only:
  python "E:\Pixel art\game2\Tools\generate_audio.py"

