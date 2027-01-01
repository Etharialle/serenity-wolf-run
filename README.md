# Serenity Wolf Run

A *Balto*-inspired 2D side-scrolling platformer built in **Godot 4** (GDScript) starring the wolf **Serenity** racing along the historic **Iditarod Serum Run** from Anchorage to Nome across 9 Alaskan Reaches.

## Highlights

- **SMB3-Style Iditarod Overworld:** Hand-inked Tolkien-style Alaska parchment map spanning **9 Reaches**, featuring the historic **Ophir Fork** branching into the **Northern Route** (even years) and **Southern Route** (odd years) before converging at Kaltag toward Nome.
- **Quadruped Wolf Movement:** Tight `640×360` world-space platforming stretched to HD, featuring **Pounce** lunges, **Landing Bounds**, **Dig-In** hard braking on slick glacier ice, coyote time, jump buffering, and overhead corner nudging.
- **Progressive Power-Up Forms:**
  - `PUP` → `WOLF` (enhanced deep-snow traction & breakable block smashing)
  - `FROST WAVE` (mid-close ranged sonic ice slash with tactical armor interactions)
  - `SKYSTEP` (2 bounded decaying air-hops with aerial stomp refills)
- **Enemies & 8 Unique Alaskan Bosses:**
  - **SnowMite**, **RimeShell** (retractable/kickable crystal shell bowling combos), and high-altitude **FrostOwl** sky patrols.
  - **Full Trail-Gauntlet + Natural Boss Chambers (`BossBarrier` + 6-Tile Collapsing Chasm Bridges):** Every boss stage opens with a full side-scrolling Reach gauntlet culminating at an open **Boss Entry Gate**. Crossing into the den triggers a natural avalanche/deadfall rear seal, silences biome wind, kicks in the Boss BGM, and wakes the boss—while a towering hand-painted **natural wilderness barrier** (Glacial Icefall, Alpine Rockslide, Ancient Alaskan Spruce, or Aurora Sea-Ice Pressure Ridge) seals the cliff rim of a **6-tile chasm** in front of the glowing **Waystation Candle**. Defeating the boss collapses the obstacle directly across the chasm into a solid walkable bridge! Losing a life inside the chamber respawns Serenity calmly right outside the boss gate with score/timer anti-farming protection.
  - **Modular 8-Species Alaskan Boss Engine (`BossArchetype` + `BossHazard`):** Every boss features custom 2-pose HD art, distinct signature attacks, Phase 2 enrage escalations at 50% HP, and 100% `PUP`-fair counterplay:
    1. **Frostclaw the Glacial Bear** (Reach 1, 5 HP — Polar Bear, wall-crash charge & stun)
    2. **Ironhorn of McGrath** (Reach 2, 6 HP — Arctic Musk Ox, ram + ground ice shockwave)
    3. **Rimeantler of Yukon Bluff** (Reach 4 North, 7 HP — Alaskan Bull Moose, vaulting perch leap → Phase 2 charge chain)
    4. **Glacierwing of North Kaltag** (Reach 5 North, 7 HP — Giant Gyrfalcon, aerial swoop + telegraphed falling icicles + floor tumble)
    5. **Shadowpaw of Innoko** (Reach 6 South, 7 HP — Spectral Boreal Lynx, agile pounce leaps → Phase 2 double-bound)
    6. **Timbermaw of South Kaltag** (Reach 7 South, 7 HP — Armored Wolverine, sweeping ice-shard barrages)
    7. **Tuskbreaker of Koyuk** (Reach 8 Coast, 8 HP — Bering Bull Walrus, tusk-slam shockwaves + Phase 2 ceiling icicles)
    8. **Whitefang Titan of the Bering** (Reach 9 Nome Finale, 9 HP — Aurora Dire-Wolf, hybrid leaps + Phase 2 shard barrages & aurora shockwaves)
- **Complete 9-Reach Campaign (45/45 Playable Checkpoints, Zero WIP Stubs):**
  - **6 Data-Driven Biomes:** **Snowy Tundra**, **Pine Forest**, **Alpine Pass** (blizzard headwind), **Frozen Yukon** (eastward tailwind iceway), **Ghost Timber** (autumn-dusk twilight with rising embers), and **Bering Sea Ice** (midnight violet polar aurora & coastal gale).
  - Playable end-to-end from **Anchorage Start** through the **Ophir Fork** (choose Northern Route, Southern Route, or both), converging at **Kaltag**, and sprinting across the Bering coast to deliver the serum to **Nome Serum Depot**!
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
- Download **`SerenityWolfRun-v1.3.2-win64.exe`** (single self-contained executable with custom Serenity desktop icon—just double-click to play) or **`SerenityWolfRun-v1.3.2-win64.zip`** (includes `CONTROLS.txt`).
- *Note:* Because the binary is an unsigned indie build, Windows SmartScreen may prompt **"More info → Run anyway"** on first launch.

## Running From Source

### Requirements
- **Godot 4.8+** (Standard / GDScript)

### Launch the Game
- **Windows quick launch:** Double-click [`play.cmd`](play.cmd) (or run `godot --path .`).
- **From Godot Editor:** Open `project.godot` and press `F5`.

### Run the Headless Test Suite
The project includes a 323-assertion automated headless test suite covering controls, full 9-Reach overworld graph & Ophir Fork / Kaltag convergence validation, atomic save/backup recovery, procedural audio synthesis & mute persistence, power-up state transitions, combat balance, cave warps, all 6 biomes & wind fairness, two-phase locked/unlocked swept-BFS reachability across all 42 generated Reach 1–9 stages (including all 8 166×16 gauntlet-to-boss chasm stages), all 8 unique `BossArchetype` bosses & `BossHazard` projectiles, all 4 hand-painted natural `BossBarrier` themes & live collapsing chasm-bridge physics, ephemeral boss-gate checkpoints, the 1.65s death & ready-banner sequence, the Nome finale banner, and scene routing:

```powershell
godot --headless --path . res://tests/test_runner.tscn
```

## Project Layout

```text
serenity-wolf-run/
├── assets/       # Hand-painted HD sprites, wolf animations, terrain strips, Tolkien map & icons
├── autoload/     # Singletons: GameCatalog, SaveManager, GameRouter
├── data/         # Data-driven overworld.json graph, BiomeConfig (.tres), and BossArchetype (.tres) resources
├── docs/         # Design specs and tile reference (mechanics_and_level_design_v02.md, tile_reference.md)
├── scenes/       # GameRoot, Overworld, LevelHost, actors, HUD, and playable stages
├── scripts/      # GDScript gameplay controllers, painted terrain renderer, and UI logic
├── tests/        # Headless automated verification suite (323 assertions)
└── tools/        # Procedural level & tileset generator scripts
```
