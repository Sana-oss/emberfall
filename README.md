# Emberfall — The Last Railway

![Godot 4.8](https://img.shields.io/badge/Godot-4.8-478cbf?logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/language-GDScript%20only-4b8bbe)
![Release](https://img.shields.io/badge/release-v1.1.0-e0a458)
![Platform](https://img.shields.io/badge/platform-Windows%20x64%20%7C%20source-65e8d6)

**A compact 3-chapter pixel-art action RPG built with Godot 4.8 (GDScript only).**
Repair the Pump Station, tame Whisperwood Wilds, descend into Underground Station 07
with Luma, and ride the Vesper Express to a city that never sleeps — all rendered at
480×270 and scaled 3× to a crisp 1440×810.

### [⬇ Download for Windows x64 (v1.1.0, 37 MB)](https://github.com/Sana-oss/emberfall/releases/latest)

Self-contained `Emberfall.exe` — no install required. See
[all releases](https://github.com/Sana-oss/emberfall/releases),
[the full reference in `game2/README.txt`](game2/README.txt) or the
[content roadmap](ROADMAP.md).

![Emberfall title screen](screenshots/01-title.png)

## Screenshots

| Mossbrook Village | Whisperwood Wilds |
| --- | --- |
| ![Mossbrook Village](screenshots/02-mossbrook.png) | ![Whisperwood Wilds and the Slime King](screenshots/04-whisperwood-wilds.png) |
| **Guardian MK-01** | **Underground Station 07 & Luma** |
| ![Guardian MK-01 boss fight](screenshots/03-guardian-mk01.png) | ![Station 07 lab with Luma firing an Energy Pulse](screenshots/05-station-07-luma.png) |
| **Vesper City — Night Market** | **Vesper City — Grand Railway Station** |
| ![Vesper City Night Market stalls](screenshots/06-vesper-night-market.png) | ![Grand Railway Station and the return train](screenshots/07-vesper-station.png) |
| **Weapon Bench** | **Inventory** |
| ![Mira's Weapon Bench forge menu](screenshots/08-weapon-bench.png) | ![24-slot inventory with weapon stats](screenshots/09-inventory.png) |
| **Whitepeak Quarry** | **Crystal Golem** |
| ![Whitepeak Quarry lift and area banner](screenshots/10-whitepeak-quarry.png) | ![Crystal Golem boss fight in Whitepeak Quarry](screenshots/11-crystal-golem.png) |

## What's inside

### Chapter 1 — Mossbrook Village & Whisperwood Wilds
- A 1600×1200 scrolling village with a dynamic day/night cycle, warm streetlamps, animated river, wooden bridge, and four enterable buildings (Kai's House, Mira's Workshop, Otis's General Store, Abandoned Research House).
- Repair the Pump Station, run errands for Bruno, Mira and Otis, upgrade your wrench, and activate the Railway Terminal to face **Guardian MK-01** (24 HP) — its Ancient Core unlocks Station 07.
- Walk east through the open gate into **Whisperwood Wilds** (1280×960): 10 wild slimes, the **Slime King** mini-boss (16 HP), and the Old Rail Chest that holds the Railbreaker Wrench.
- Moss, Frost and Toxic slimes with XP, leveling, coins, loot, particles and floating damage text. Slimes have a 20% chance to drop a Healing Potion.

### Side map — Whitepeak Quarry
- Find the snowy mine gate north-east of Whisperwood's pond (`[E] Enter Whitepeak Quarry`) to ride the lift into a 1280×960 frozen crystal quarry.
- Four hovering **Frost Wisps** fire telegraphed ice shards and three **Frost Slimes** guard the paths.
- The **Crystal Golem** (30 HP) mini-boss alternates rock volleys at range with shockwave ground slams, and enrages below half health.
- Break the seal on the **Crystal Chest** to claim the **Frostbite Pick** (4 DMG hammer-type slam with a half-damage shockwave and brief chill stun) plus Energy Crystals. Later clears pay out gold and potions.
- Has its own `quarry` music track, boss warning, lift prompts and save persistence.

### Chapter 2 — Underground Station 07 & Luma
- Meet **Luma** and switch between Kai and Luma with `Tab`. Luma fires ranged Energy Pulses, raises an Energy Shield, and has her own energy bar and module collection.
- An off-map research laboratory full of reusable industrial devices: generators, energy relays, pressure switches, steel doors, secret panels, breakable crates and treasure.
- Ranged **Security Drone MK-02** enemies, the Archive Key reward, and guide-rail beacons/prompts for the Station 07 elevator and lab exit.

### Chapter 3 — Vesper City
- Board the **Vesper Express** from the Mossbrook platform (requires the Archive Key) and arrive in a 1280×960 multi-district city: Grand Railway Station, Central Plaza fountain, Night Market, Factory District, Apartments, Clock Tower and Upper Residential terrace.
- Six Night Market stalls sell potions, copper ore and noodles, craft Tinker Batteries, and forge the Gear Boomerang and Luma's Prism Beam.
- Fish at the Upper Residential pond, rest on the apartment bench, and help Nora recover three Ancient Gears to earn the Chrono Wrench.
- Repair the Factory Core to summon **Chronos MK-III** (55 HP); defeating it restores the Clock Tower relay and completes Chapter 3.

### Combat, gear & progression
- **10 weapons**, each with its own reach, timing, swing arc, sound and hit feel: Rusty Wrench, Copper Wrench, Railbreaker Wrench, Steel Wrench, Chrono Wrench, Spark Baton (fast stunning jabs), Signal Lance (long thrust), Rail Maul (heavy slam with shockwave), Gear Boomerang (flies out and returns) and Frostbite Pick (icy quarry slam with chill stun).
- **3 Luma modules**: Energy Pulse, Tri-Bolt Prism (three-bolt fan) and Prism Beam (piercing beam).
- Forge gear at Mira's Weapon Bench, cycle owned weapons/modules with `X`, and track everything in the 24-slot inventory and quest journal.
- Hit-stop, hit flash, particles, camera shake, knockback, dodge roll, shield, healing potions, save/load and quick-save.

### Audio, settings & build
- **10 chiptune music loops** and **60 sound effects**, all generated procedurally from scratch by a checked-in Python script (standard library only). Music switches by area, boss and screen.
- Settings panel (`O` from Title or Pause) for Music/SFX volume, mute toggles and fullscreen, stored in a separate user config alongside the save file.
- Windows x64 export builds a single self-contained `Emberfall.exe` with an embedded PCK.

## Controls

| Action | Key |
| --- | --- |
| Move | `W` `A` `S` `D` or Arrow keys |
| Run | `Shift` |
| Attack (Kai) / fire module (Luma) | `Space` |
| Swap weapon (Kai) / module (Luma) | `X` |
| Dodge roll (Kai) / Energy Shield (Luma) | `Q` |
| Switch between Kai and Luma | `Tab` |
| Talk / interact / repair the pump | `E` |
| Enter or leave buildings, use furniture, elevator, lab devices, board the train | `R` |
| Activate Railway Terminal | `F` |
| Drink Healing Potion | `H` |
| Inventory (24 slots, `PgUp`/`PgDn` to change page) | `I` |
| Quest Journal | `J` |
| Pause menu | `P` or `Esc` |
| Quick save | `F5` |
| Settings (from Title or Pause) | `O` |

In the Settings panel use `Up`/`Down` to select, `Left`/`Right` to adjust, `Enter` to
activate and `Esc` to go back. Inside the inventory, `WASD`/Arrows select slots, `X`
swaps gear, and `I` closes the panel.

## Run from source

Requires **Godot 4.8** (standard build — no C#/.NET needed).

```bash
# From the repository root
godot --path game2
```

Or open `game2/project.godot` in the Godot editor and press **F5**. The main scene is
`res://Scenes/World/MossbrookPlayable.tscn`.

Saves and settings are written to
`%APPDATA%\Godot\app_userdata\Emberfall - The Last Railway\`
(`emberfall_save.cfg` and `emberfall_settings.cfg`).

## Reproducible assets, rebuild & verification

Everything in the game — pixel art, tilesets, world layout, scenes, music and sound
effects — is reproducible from checked-in scripts:

| Tool | Purpose |
| --- | --- |
| `game2/Tools/RebuildEmberfall.ps1` | Full rebuild: art, audio, import, world, scenes, validation |
| `game2/Tools/CreateAssets.gd` / `BuildAssetGenerator.gd` | Procedural pixel-art generator |
| `game2/Tools/CreateWorld.gd` / `BuildWorldGenerator.gd` | Procedural world / tilemap builder |
| `game2/Tools/AssembleGame.gd` | Scene assembly |
| `game2/Tools/generate_audio.py` | Procedural music + SFX generator (Python standard library) |
| `game2/Tools/ValidateGame.gd` | Structural project validation |
| `game2/Tools/SmokeTest.gd` | 259-assertion headless smoke test |
| `game2/Tools/Playtest.gd` | End-to-end simulated-keyboard playtest (68 checks) |
| `game2/Tools/BuildWindows.ps1` | Windows x64 export (`Builds/Windows/Emberfall.exe`) |

```powershell
# Rebuild assets, world, scenes and audio
powershell -ExecutionPolicy Bypass -File "game2/Tools/RebuildEmberfall.ps1"

# Run the checks
godot --headless --path game2 --script "res://Tools/SmokeTest.gd"
godot --headless --fixed-fps 60 --path game2 --script "res://Tools/Playtest.gd"
godot --headless --path game2 --script "res://Tools/ValidateGame.gd"

# Export the Windows build
powershell -ExecutionPolicy Bypass -File "game2/Tools/BuildWindows.ps1"
```

## Project layout

```
game2/                  Emberfall Godot 4.8 project
  project.godot         main scene, window settings, version
  Scripts/              player, combat, companions, chapters, UI, systems
  Scenes/               world, player and building scenes
  Assets/               generated pixel-art PNGs and tilesets
  Audio/                generated music (Music/) and SFX (SFX/)
  Tools/                asset/world generators, tests, rebuild and export scripts
  README.txt            full feature, controls and build reference
screenshots/            images used in this README
```

> Emberfall lives in `game2/`. The repository root also contains an older, unrelated
> Godot prototype (Mosslight) from before Emberfall was added.

## Release notes

- **v1.1.0** — Content update: new **Whitepeak Quarry** side map with Frost Wisps, Frost Slimes
  and the Crystal Golem mini-boss; new **Frostbite Pick** weapon; 3 new sound effects and a new
  `quarry` music track; expanded automated tests.
- **v1.0.1** — Fixed world enemies and scenery showing through building interiors;
  companion HUD no longer overlaps the inventory panel; rebuilt Windows x64 build.
- **v1.0.0** — First public release: 3 chapters, 9 weapons, 3 Luma modules, 9 music
  tracks, 57 sound effects, settings panel and self-contained Windows build.
