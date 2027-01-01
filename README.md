# Serenity Wolf Run

A *Balto*-inspired 2D side-scrolling platformer built in **Godot 4** (GDScript) starring the wolf **Serenity** racing along the historic **Iditarod Serum Run** from Anchorage to Nome across 9 Alaskan Reaches.

## Highlights

- **SMB3-Style Iditarod Overworld:** Hand-inked Tolkien-style Alaska parchment map spanning **9 Reaches**, featuring the historic **Ophir Fork** branching into the **Northern Route** (even years) and **Southern Route** (odd years) before converging at Kaltag toward Nome.
- **Quadruped Wolf Movement:** Tight `640×360` world-space platforming stretched to HD, featuring **Pounce** lunges, **Landing Bounds**, **Dig-In** hard braking on slick glacier ice, coyote time, jump buffering, and overhead corner nudging.
- **Progressive Power-Up Forms:**
  - `PUP` → `WOLF` (enhanced deep-snow traction & breakable block smashing)
  - `FROST WAVE` (mid-close ranged sonic ice slash with tactical armor interactions)
  - `SKYSTEP` (2 bounded decaying air-hops with aerial stomp refills)
- **Enemies & Boss Counterplay:**
  - **SnowMite**, **RimeShell** (retractable/kickable crystal shell bowling combos), and high-altitude **FrostOwl** sky patrols.
  - **4 Escalating Glacial & Dusk Bosses:** **Frostclaw** (Reach 1, 5 HP), **Ironjaw of McGrath** (Reach 2, 6 HP), **Rimefang of Yukon Bluff** (Reach 4 North Route, 7 HP), and **Shadowpaw of Innoko** (Reach 6 South Route, 7 HP)—glacial armor deflects Frost Waves until you bait their arena charge into a wall to stun them, or land a risky stomp from above.
- **Biomes & Playable Reaches (24 Playable Stages across 5 Full Reaches):**
  - **5 Data-Driven Biomes:** **Snowy Tundra**, **Pine Forest**, **Alpine Pass** (blizzard headwind gusts), **Frozen Yukon** (eastward tailwind iceway), and **Ghost Timber** (autumn-dusk twilight canopy with rising embers).
  - Playable end-to-end from **Anchorage** through **Reach 2 (Alaska Range)**, **Reach 3 (Ophir Crossroads Fork)**, and BOTH branches: **Reach 4 (North Route: Ruby Highlands)** and **Reach 6 (South Route: Ghost Town Trail)** converging toward Kaltag.
- **Procedural Audio & SFX Engine:** Built-in zero-dependency PCM synthesizer (`AudioManager`) with 18 SFX cues, 4 seamless looping ambient/music tracks (Overworld, Trail, Cavern, Boss) with pause ducking, and `F4` / Pause-menu mute persistence.
- **Hand-Painted 4× HD Visuals:** Multi-pose animated wolf sprites, seamless painted terrain strips over a deterministic `32×32` `TileMapLayer` grid, pit-aligned glacial canyons and timber ravines, subterranean Cave/Den warps, Waystation Candles, 5-minute stage timers, and scoring with local save persistence.

## Controls

| Action | Keys |
| :--- | :--- |
| **Move / Navigate Map** | `Arrow Keys` (or `W` `A` `S` `D`) |
| **Dig-In / Enter Cave Den** | `Down Arrow` (or `S`) |
| **Jump / Skystep Air-Hop / Enter Stage** | `Space` (or `Enter` on map) |
| **Pounce** | `Ctrl` |
| **Frost Wave Attack** | `Shift` or `J` |
| **Toggle 9-Reach Map Overview** | `Tab` or `M` |
| **Pause** | `Esc` |
| **Mute / Unmute Audio** | `F4` (or Pause Menu) |
| **Debug Overlay** | `F3` |

## Download & Play (Windows — No Godot Required)

Grab the latest standalone Windows x64 build from [**GitHub Releases**](https://github.com/Etharialle/serenity-wolf-run/releases/latest):
- Download **`SerenityWolfRun-v0.6.0-win64.exe`** (single self-contained executable—just double-click to play) or **`SerenityWolfRun-v0.6.0-win64.zip`** (includes `CONTROLS.txt`).
- *Note:* Because the binary is an unsigned indie build, Windows SmartScreen may prompt **"More info → Run anyway"** on first launch.

## Running From Source

### Requirements
- **Godot 4.8+** (Standard / GDScript)

### Launch the Game
- **Windows quick launch:** Double-click [`play.cmd`](play.cmd) (or run `godot --path .`).
- **From Godot Editor:** Open `project.godot` and press `F5`.

### Run the Headless Test Suite
The project includes a 224-assertion automated headless test suite covering controls, overworld graph & Ophir Fork convergence validation, atomic save/backup recovery, procedural audio synthesis & mute persistence, power-up state transitions, combat balance, cave warps, Alpine/Yukon wind fairness, swept-BFS stage reachability across all 20 Reach 2–6 stages, boss states, and scene routing:

```powershell
godot --headless --path . res://tests/test_runner.tscn
```

## Project Layout

```text
serenity-wolf-run/
├── assets/       # Hand-painted HD sprites, wolf animations, terrain strips, Tolkien map & icons
├── autoload/     # Singletons: GameCatalog, SaveManager, GameRouter
├── data/         # Data-driven overworld.json graph and BiomeConfig (.tres) resources
├── docs/         # Design specs and tile reference (mechanics_and_level_design_v02.md, tile_reference.md)
├── scenes/       # GameRoot, Overworld, LevelHost, actors, HUD, and playable stages
├── scripts/      # GDScript gameplay controllers, painted terrain renderer, and UI logic
├── tests/        # Headless automated verification suite (163 assertions)
└── tools/        # Procedural level & tileset generator scripts
```
