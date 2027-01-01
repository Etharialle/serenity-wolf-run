# Serenity Wolf Run — Mechanics & Level Design Spec (v0.2)

> **Theme & Premise (*Balto*-Inspired Serum Run):** A winter fever has struck the wolf's snowbound home village. Race across the frozen frontier from waystation to waystation—guided by warm **trail candles** at the end of each stage—to reach the distant **medicine depot** and carry healing serum home.

> **Purpose:** Handoff notes for the main implementation thread. Captures the locked branching power-up design, enemy & destructible archetypes, dual-branch level design grammar, and codebase-specific Godot 4.8 implementation guardrails.
>
> **Codebase Snapshot Checked:** `autoload/game_router.gd`, `autoload/save_manager.gd`, `scripts/gameplay/wolf_controller.gd`, `scripts/gameplay/wolf_visual.gd`, `scripts/gameplay/powerup_pickup.gd`, `scripts/gameplay/level_host.gd`, `tools/generate_v01_assets.gd`, `tests/run_tests.gd`, `project.godot`.

---

## 1. Locked Design Decisions

| Topic | Locked Choice |
| :--- | :--- |
| **Form Progression** | `PUP` (Tier 0) → `WOLF` (Tier 1) → **`FROSTWAVE`** (Tier 2A) **or** **`SKYSTEP`** (Tier 2B) |
| **Pickup Rule** | **Progressive** — as `PUP`, *any* power-up upgrades you to `WOLF` first; as `WOLF`, branch pickups grant `FROSTWAVE` or `SKYSTEP`; Tier 2 forms can swap cleanly (`FROSTWAVE <-> SKYSTEP`) |
| **Damage Downgrade** | `FROSTWAVE` / `SKYSTEP` → `WOLF` → `PUP` → Lose Life (`life_lost` / `game_over`); Pit Fall always loses a life and resets to `PUP` |
| **Air-Jump Model (`SKYSTEP`)** | **3 bounded chained air-hops** per ground touch with soft apex decay (`[-305, -260, -215]`), `0.12s` chain cadence, and light horizontal air cap while hopping (`0.88x`) *(Wind Rings deferred to Phase 2 for designed mid-air refills)* |
| **Ranged Attack (`FROSTWAVE`)** | Dedicated **`attack`** input (`Shift`, `J`, Joypad `B`), firing a momentum-inheriting Frost Wave from the wolf's tail (max 2 active, `0.32s` cooldown, ~6–7 tile range) |
| **Destructibles** | **`BreakableBlock`** — biome-tinted cracked ice (Tundra) / deadfall timber (Pine), shattered by 1 `FrostWave` or a sliding `RimeShell` |
| **Enemy Archetypes** | Two Mario-inspired patrol foes: **`SnowMite`** (Goomba-style walker) and **`RimeShell`** (Koopa-style armored ice shellback with kickable sliding shell) |
| **Physics Collider** | Keep Wolf collider **fixed at `26x22` centered at `(0, -11)`** across all 4 forms so existing gap math, corner nudge, and hazard probes remain valid |

---

## 2. State Machine & Progressive Pickup Contract

### `autoload/game_router.gd`

Replace `WolfForm { PUP, ALPHA, FROST }` with a flat enum + `PowerupKind` (no Strategy/Resource class hierarchy needed; zero `SaveManager` schema changes since `wolf_form` is run-scoped):

```gdscript
enum WolfForm {
	PUP = 0,       # Tier 0: base
	WOLF = 1,      # Tier 1: grown base (replaces ALPHA)
	FROSTWAVE = 2, # Tier 2A: ranged tail wave
	SKYSTEP = 3,   # Tier 2B: bounded chained air-hops
}

enum PowerupKind {
	GROW = 0,
	FROSTWAVE = 1,
	SKYSTEP = 2,
}
```

- **HUD Display Names (`get_wolf_form_name()`):** `"PUP"`, `"WOLF"`, `"FROST WAVE"`, `"SKYSTEP"` (`scripts/ui/hud.gd` already consumes this helper automatically).

### Progressive Transition & Damage Matrix

| Current Form | `+ GROW` | `+ FROSTWAVE` | `+ SKYSTEP` | Hazard Hit (`apply_hazard_hit`) | Pit Fall |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`PUP`** | `WOLF` (`true`) | **`WOLF`** (`true`) | **`WOLF`** (`true`) | `_lose_life()` | `_lose_life()` |
| **`WOLF`** | `WOLF` (`false`) | `FROSTWAVE` (`true`) | `SKYSTEP` (`true`) | `PUP` (`downgraded`) | `_lose_life()` |
| **`FROSTWAVE`** | `FROSTWAVE` (`false`) | `FROSTWAVE` (`false`) | `SKYSTEP` (`true`) | `WOLF` (`downgraded`) | `_lose_life()` |
| **`SKYSTEP`** | `SKYSTEP` (`false`) | `FROSTWAVE` (`true`) | `SKYSTEP` (`false`) | `WOLF` (`downgraded`) | `_lose_life()` |

- **Level Placement Note for Progressive Rule:** Always place an accessible `GROW` pickup early on the main path before any branch fork so players normally reach the `FROSTWAVE` / `SKYSTEP` pedestal already as `WOLF`. If they took a hit and arrive as `PUP`, grabbing a branch pickup safely restores `WOLF` (never wasted, never skips Tier 1).

### `scripts/gameplay/powerup_pickup.gd`

- Add `@export var kind: GameRouter.PowerupKind = GameRouter.PowerupKind.GROW`.
- Pass `kind` to `(body as WolfController).collect_powerup(kind)`.
- Distinct procedural `_draw()` silhouettes so players read pickup types at a glance:
  - `GROW`: warm amber/gold hearth diamond + inner shine.
  - `FROSTWAVE`: glacial cyan-teal crystal flanked by twin curved sonic arcs.
  - `SKYSTEP`: sky-white & gold winged wind-crest.

---

## 3. Core Mechanics Specification

### A. Tier 1 (`WOLF`) Differentiator Over `PUP`
- Do **not** alter `JUMP_VELOCITY` (`-395.0`) or `BASE_MAX_SPEED` (`205.0`) across forms (protects jump muscle memory when taking hits).
- **Deep Snow Resilience (all forms `!= PUP`):** Boost deep-snow speed multiplier by `+0.14` (`snow_mul = minf(1.0, snow_mul + 0.14)`):
  - Tundra: `0.58 -> 0.72` (`118.9 -> 147.6 px/s`)
  - Pine Forest: `0.72 -> 0.86` (`147.6 -> 176.3 px/s`)
- Remove the legacy `FROST` `1.08` pounce speed multiplier at `wolf_controller.gd:172`.

### B. `SKYSTEP` — Bounded Chained Air-Hops
- **Parameters:**
  - `MAX_AIR_HOPS = 3` (refilled on ground contact *and* on enemy `stomp_bounce()`; `0` for non-`SKYSTEP` forms).
  - `AIR_HOP_VELOCITIES: Array[float] = [-305.0, -260.0, -215.0]` (`~47px`, `~34px`, `~24px` vertical increments → total climb ceiling `~185px` / `5.7` tiles, comfortably reaching `4–5` tile sky ledges that `PUP`/`WOLF`/`FROSTWAVE` cannot reach even with `Landing Bound`'s `~89px` / `2.8`-tile apex).
  - `AIR_HOP_COOLDOWN = 0.12s` (prevents accidental double-spend on a panic tap while feeling responsive).
  - `AIR_HOP_MAX_SPEED_MUL = 0.88` (soft horizontal speed cap *only* while `is_air_hopping == true`, keeping max horizontal skip around `~11–12` tiles instead of clearing an entire `640px` screen).
- **Critical Interactions with Existing Controller (`wolf_controller.gd`):**
  1. **Coyote Jump First:** Ground/coyote jump (`jump_buffer_timer > 0.0 and coyote_timer > 0.0`) runs *before* the `SKYSTEP` air-hop `elif` so ledge coyote jumps never burn an air-hop.
  2. **No Variable Jump Cut on Air-Hops:** Set `_can_jump_cut = false` on every air-hop so rapid tap-chaining doesn't chop upward velocity on button release.
  3. **Independent Air Pounce:** `air_pounce_available` (1 per ground touch) stays strictly independent of `air_hops_left`. Air-hopping clears `is_pouncing = false` and does **not** refill pounce; pouncing clears `is_air_hopping = false` and does **not** refill air-hops (prevents infinite pounce-hop climbing).
  4. **Landing Bound Intact:** Still triggers only when landing with `is_pouncing == true` — clean trade-off between ground-speed pounce chaining and aerial Skystep bailing.
  5. **Form Change Cleanup:** Switching away from `SKYSTEP` (via `FROSTWAVE` swap or `hit_hazard` downgrade) immediately resets `air_hops_left = 0` and `is_air_hopping = false`.
- **Phase 2 Expansion Hook:** Floating **Wind Rings** placed in sky gauntlets that reset `air_hops_left = MAX_AIR_HOPS` mid-air, delivering the continuous-flight fantasy where stages explicitly design for it.

### C. `FROSTWAVE` — Sonic Tail Ranged Attack
- **Input Action (`project.godot`):** Add dedicated `attack` action (never overload `pounce` or `move_down` Dig-In):
  - Keyboard: `KEY_SHIFT` (`4194325`) and `KEY_J` (`74`)
  - Joypad: `B` (`button_index = 1`)
- **Controller Cadence (`wolf_controller.gd`):**
  - `ATTACK_BUFFER_DURATION = 0.10s`, `ATTACK_COOLDOWN = 0.32s`, `MAX_ACTIVE_WAVES = 2`.
  - Emits `frost_wave_requested(origin: Vector2, dir: int, forward_vx: float)` with `origin = global_position + Vector2(float(facing_dir) * 16.0, -12.0)`.
  - Zero knockback recoil on wolf (preserves ice/pounce flow); triggers quick `_squash` + `sonic_flash_timer = 0.18s`.
- **Projectile (`scenes/gameplay/frost_wave.tscn` + `scripts/gameplay/frost_wave.gd`):**
  - `Area2D` spawned by `LevelHost` under `actors_root` (so pause freezes it and stage swaps clean it up). **Must** set `position` before `add_child()` and call `reset_physics_interpolation()` right after.
  - **Momentum Inheritance:** `vx = float(dir) * (340.0 + maxf(0.0, float(dir) * forward_vx) * 0.35)` — prevents a max-speed `370 px/s` pouncing wolf from outrunning its own shot.
  - **Lifetime / Range:** `0.52s` (`~177–244px`, ~`5.5–7.5` tiles — no blind off-screen sniping).
  - **Stopping Rule:** Stops on solid wall OR first hit (`BreakableBlock` or Enemy).
  - **`one_way` Platform Ignore (Critical):** Because solid tiles and `one_way` ledges both live on collision layer 1, connect `body_shape_entered(body_rid, body, ...)` and when `body is TileMapLayer`, check `body.get_cell_tile_data(body.get_coords_for_body_rid(body_rid))` — ignore if `surface_tag == "one_way"`.

### D. `WolfVisual` Silhouette Upgrades (`scripts/gameplay/wolf_visual.gd`)
- Replace hardcoded `wolf_form == 1` / `2` with `GameRouter.WolfForm` enum checks.
- Feet-anchored `tier_scale`: `PUP = 0.88`, `WOLF = 1.04`, `FROSTWAVE = 1.08`, `SKYSTEP = 1.08`.
- Form-specific silhouettes at 640×360:
  - `PUP`: compact steel-grey coat, warm amber eyes.
  - `WOLF`: bright silver-white coat, dark slate ruff, crisp ice-blue eyes.
  - `FROSTWAVE`: glacial cyan coat, flared/notched crystalline sonic tail fan, subtle frost halo, and bright tail-wave flare while `sonic_flash_timer > 0.0`.
  - `SKYSTEP`: pearl-white & sky-gold accents, swept-back wing-tuft ears & feathered shoulder crest, plus horizontal gust-ring puff under paws while `air_hop_puff_timer > 0.0`.

### E. Stomp Bounce (`WolfController.stomp_bounce()`)
- `STOMP_BOUNCE_VELOCITY = -265.0` (standard) / `STOMP_BOUNCE_HIGH_VELOCITY = -365.0` (when holding `"jump"` or `jump_buffer_timer > 0.0`).
- Resets `is_pouncing = false`, `is_air_hopping = false`, `_can_jump_cut = false`, refreshes `air_pounce_available = true`, and if `SKYSTEP`, refills `air_hops_left = MAX_AIR_HOPS` (`air_hop_used_count = 0`).

---

## 4. Collision Layers, Breakable Blocks & Patrol Enemies

### Collision Layer Map

| Bit / Value | Layer Purpose | Assigned Nodes |
| :--- | :--- | :--- |
| Layer 1 (`1`) | Solid terrain & blockers | `TileMapLayer`, `StageBoundaryWalls`, `BreakableBlock` (`1 \| 4 = 5`) |
| Layer 2 (`2`) | Player | `WolfController` (`layer = 2`, `mask = 1`) |
| Layer 3 (`4`) | Destructibles | `BreakableBlock` (`layer = 5`, `mask = 0`) |
| Layer 4 (`8`) | Patrol Enemies | `SnowMite`, `RimeShell` (`layer = 8`, `mask = 1`) |

- **`FrostWave` (`Area2D`):** `collision_layer = 0`, `collision_mask = 13` (`1 | 4 | 8`).
- **Enemy `ContactArea` (`Area2D`):** `collision_layer = 0`, `collision_mask = 2 | 8` (`10`) — handles wolf stomp/hurt resolution without physical CharacterBody snagging, and lets sliding `RimeShell`s bowl over other enemies.

### Stomp vs. Side-Contact Resolution Rule
- All actors (`WolfController`, `SnowMite`, `RimeShell`) anchor their origin at **bottom-center (feet, `y = 0`)**.
- **Stomp check:** Wolf is descending (`wolf.velocity.y > 0.0`) **and** wolf's feet are in the enemy's upper half (`wolf.global_position.y <= enemy.global_position.y - 10.0`).
- Evaluate active overlaps cleanly (via `body_entered` + physics overlap guard so landing cleanly on a stationary shell never drops a frame).

### Destructible: `BreakableBlock` (`scenes/gameplay/breakable_block.tscn` / `scripts/gameplay/breakable_block.gd`)
- `StaticBody2D`, `32x32` collider matching 1 tile (`layer = 5`, `mask = 0`), origin at bottom-center (`collider.position = Vector2(0, -16)`).
- `apply_biome(biome_id: String)` called by `LevelHost` on mount:
  - `tundra` → cracked translucent glacial ice block.
  - `pine_forest_stub` → cracked deadfall timber / bark block.
- `shatter() -> void`: immediately disables `CollisionShape2D` (so a sliding `RimeShell` can plow straight through without bouncing off a dying frame), spawns a brief shatter effect (or particle burst), and `queue_free()`s.
- **Golden Path Rule:** Never block the `PUP` main route; always guard shortcuts, speedrun tunnels, or bonus/swap alcoves.

### Enemy Archetype 1: `SnowMite` (Goomba-Style Walker)
- `scenes/gameplay/snow_mite.tscn` + `scripts/gameplay/snow_mite.gd` (`CharacterBody2D`, `layer = 8`, `mask = 1`).
- **Behavior:** Steady horizontal patrol (`~55–65 px/s`), gravity-enabled, reverses direction on solid wall contact (`is_on_wall()`) and optionally at platform ledges (small downward floor probe ahead of feet so it guards platforms cleanly instead of immediately walking into pits).
- **Interactions:**
  - **Wolf Stomp:** Defeated immediately + calls `wolf.stomp_bounce()`.
  - **Wolf Side/Bottom Contact:** Calls `wolf.hit_hazard(global_position.x)`.
  - **`FrostWave` Hit (`hit_by_frost_wave(dir)`):** Defeated immediately.
  - **Sliding `RimeShell` Hit (`defeat_by_shell(dir)`):** Defeated immediately.
- **Visual:** Compact, high-contrast dark slate / frost-spined snow beetle/grub with animated scuttling feet and glowing red-orange eyes so it reads as hostile against light snow and pine tiles.

### Enemy Archetype 2: `RimeShell` (Koopa-Style Armored Ice Shellback)
- `scenes/gameplay/rime_shell.tscn` + `scripts/gameplay/rime_shell.gd` (`CharacterBody2D`, `layer = 8`, `mask = 1`).
- **States:** `enum State { WALKING, SHELL_IDLE, SHELL_SLIDING }`
- **Behavior & Transitions:**
  - **`WALKING`** (`~50 px/s`, turns at walls AND ledges):
    - **Wolf Stomp:** Retracts into `SHELL_IDLE`, sets `kick_grace_timer = 0.16s`, calls `wolf.stomp_bounce()`.
    - **Wolf Side Contact:** Calls `wolf.hit_hazard(global_position.x)`.
    - **`FrostWave` Hit:** Shatters/defeats directly in 1 wave!
  - **`SHELL_IDLE`** (stationary):
    - **Wolf Side Contact or Stomp** (when `kick_grace_timer <= 0.0`): Kicks shell into `SHELL_SLIDING` away from wolf (`slide_dir = 1 if wolf.global_position.x <= global_position.x else -1`), sets `kick_grace_timer = 0.22s` (prevents self-damage on kick!). On stomp-kick, also calls `wolf.stomp_bounce()`.
    - **`FrostWave` Hit:** Shatters/defeats immediately.
  - **`SHELL_SLIDING`** (`~290 px/s`, ignores ledges and falls into pits, cleans up below `kill_y` / `y > 1200.0`):
    - **Solid Wall Collision:** Reverses `slide_dir`.
    - **`BreakableBlock` Collision:** Calls `block.shatter()` and plows cleanly through (classic Mario Koopa-breaks-brick reward—even as `PUP` or `WOLF`!).
    - **Other Enemy Overlap (`SnowMite` or another `RimeShell`):** Calls `other.defeat_by_shell(slide_dir)`.
    - **Wolf Stomp:** Stops shell back to `SHELL_IDLE`, sets `kick_grace_timer = 0.16s`, calls `wolf.stomp_bounce()`.
    - **Wolf Side Contact:** If `kick_grace_timer <= 0.0`, calls `wolf.hit_hazard(global_position.x)`.
    - **`FrostWave` Hit:** Shatters/defeats immediately.
- **Visual:** Distinct domed ice-crystal tortoise shell with tuckable head/feet (walks with head & glowing eyes out; retracts into a gleaming spinning octagonal frost shell when in `SHELL_IDLE` / `SHELL_SLIDING`).

---

## 5. Dual-Branch Level Design Grammar & Stage Plans

### Core Geometry Metrics (`TILE_PX = 32`, viewport `640x360` = `20 × 11.25` tiles)
- **Golden Path (`PUP` / `WOLF`):** Vertical climbs `<= 2` tiles (`64px`, comfortably under `79.6px` base apex); gaps `<= 4` tiles (`5` tiles max with runway/pounce). Zero mandatory `BreakableBlock` breaks or air-hops; every enemy is stompable or jumpable.
- **Sky Lane (`SKYSTEP`):** High ledges placed **`4–5` tiles (`128–160px`)** above ground/mid platforms (unreachable even via `Landing Bound`), chaining across `5–8` tile aerial spans above messy slip-ice, deep-snow, and enemy gauntlets.
- **Pocket / Tunnel Lane (`FROSTWAVE`):** `2–3` tile-tall `BreakableBlock` walls guarding recessed speedrun shortcuts, bonus/swap alcoves, and clean `<= 6` tile horizontal firing lanes lined with `SnowMite` / `RimeShell` encounters.

### Map-Height & Ceiling Boundary Updates
- Expand `w1_01_drift` and `w1_02_glacier` from `11–12` rows to **`16` rows** (`512px`) by prepending sky rows (existing spawn, bounds, and `kill_y` derive dynamically from tile coords).
- Update `LevelHost._spawn_boundary_walls(bounds)` (`scripts/gameplay/level_host.gd:177-192`) to add a **top ceiling collision bar** at `y = bounds.position.y - 32.0` spanning the stage width so `SKYSTEP` cannot jump above camera/world bounds.

### Updated ASCII Legend for `tools/generate_v01_assets.gd`
*(Note: `'B'` is already subsoil rock — do not reuse it!)*

| Char | Meaning |
| :--- | :--- |
| `#`, `B`, `I`, `D`, `-`, `^` | Existing tiles: Ground, Subsoil, Slip Ice, Deep Snow, One-Way Ledge, Spikes |
| `W`, `G` | `WolfSpawn`, `GoalCairn` |
| `P` | `PowerupPickup` (`kind = GROW`) |
| `F` | `PowerupPickup` (`kind = FROSTWAVE`) |
| `K` | `PowerupPickup` (`kind = SKYSTEP`) |
| `X` | `BreakableBlock` (32×32 cracked ice/timber) |
| `M` | `SnowMite` (Goomba-style patrol enemy) |
| `R` | `RimeShell` (Koopa-style armored ice shellback) |

### Stage-by-Stage Redesign Plan

1. **`w1_01_drift` (`68 × 16` — Intro + Branch Fork Showcase)**
   - **Opening beat:** Safe `GROW` (`P`) pickup on an easy 2-tile ledge before the first `SnowMite` (`M`) stomp tutorial so players experience `PUP -> WOLF` immediately.
   - **Mid-stage Branch Fork (within one 20-tile screen):**
     - Lower-mid pedestal holds `FROSTWAVE` (`F`) pointing directly at a recessed cracked-ice tunnel (`X`) with a `RimeShell` (`R`) + `SnowMite` (`M`) bowling line.
     - 2 tiles higher sits `SKYSTEP` (`K`) pointing up toward a `4–5` tile-high aerial ridge floating above the deep-snow + slip-ice + spike gauntlet.
   - **Convergence:** Both lanes reunite cleanly before the final crevasse and `GoalCairn`.
   - **Guarantee:** Bottom Golden Path stays 100% clearable as `PUP`.

2. **`w1_02_glacier` (`40 × 16` — Aerial Chains & Shell Bowling)**
   - Highlights `SKYSTEP` sky ledges over long `slip_ice` stretches and patrolling `SnowMite`s.
   - Includes a ground `RimeShell` (`R`) positioned so a kicked ice shell can bowl straight down an ice strip into a `SnowMite` pack AND shatter a `BreakableBlock` (`X`) hiding a `FROSTWAVE` (`F`) swap alcove (plus an early `GROW` (`P`) and accessible `SKYSTEP` (`K`) so players entering from Stage 1 never feel locked out of either branch).

3. **`w1_03_timber` (`20 × 13` — Pine Forest Zero-Code Biome-Swap Sandbox)**
   - Compact 1-screen proof containing 1 `GROW` (`P`), 1 `FROSTWAVE` (`F`), 1 `SKYSTEP` (`K`), 1 deadfall-timber `BreakableBlock` (`X`), 1 `SnowMite` (`M`), and 1 `RimeShell` (`R`) — verifying all new actors and biome skinning work under `pine_forest_stub.tres` with zero biome-specific code changes.

---

## 6. Implementation Checklist, Gotchas & Verification Plan

### Hidden Technical Gotchas to Watch Out For
1. **Strict GDScript Warnings-as-Error:** `project.godot:26` sets `gdscript/warnings/untyped_declaration=2`. Every variable, parameter, loop var, and return type must be explicitly typed.
2. **Physics Interpolation Smear:** `project.godot:109` enables `physics_interpolation=true`. Call `reset_physics_interpolation()` after `add_child()` on spawned `FrostWave`s (and any dynamically spawned actors).
3. **`PackedScene.pack()` Export Check:** When `generate_v01_assets.gd` sets `pu.kind = FROSTWAVE` / `SKYSTEP` and calls `packed.pack(root)`, inspect the generated `.tscn` files to confirm `kind = 1` / `kind = 2` persisted (not dropped as default).
4. **No TileSet Rebuild Needed:** Keeping `BreakableBlock` as a scene node (`layer = 5`) and filtering `"one_way"` tiles via `body_rid` in `FrostWave` avoids touching `tundra_tileset.tres` / `pine_tileset.tres`.
5. **Shell Self-Hit Race:** Always enforce `kick_grace_timer` (`0.18–0.22s`) when transitioning `SHELL_IDLE -> SHELL_SLIDING` and `WALKING -> SHELL_IDLE` so the wolf never takes damage on the same or next physics frame after stomping or kicking.
6. **Stale Reference Sweep:** Update all old `ALPHA`/`FROST` references in `autoload/game_router.gd`, `scripts/gameplay/wolf_controller.gd`, `scripts/gameplay/wolf_visual.gd`, `tests/run_tests.gd`, and `tools/capture_showcase.gd`.

### Files to Create / Edit
- **Edit:** `autoload/game_router.gd`, `project.godot`, `scripts/gameplay/wolf_controller.gd`, `scripts/gameplay/wolf_visual.gd`, `scripts/gameplay/powerup_pickup.gd`, `scripts/gameplay/level_host.gd`, `tools/generate_v01_assets.gd`, `tests/run_tests.gd`, `tools/capture_showcase.gd`
- **Create:**
  - `scenes/gameplay/frost_wave.tscn` + `scripts/gameplay/frost_wave.gd`
  - `scenes/gameplay/breakable_block.tscn` + `scripts/gameplay/breakable_block.gd`
  - `scenes/gameplay/snow_mite.tscn` + `scripts/gameplay/snow_mite.gd`
  - `scenes/gameplay/rime_shell.tscn` + `scripts/gameplay/rime_shell.gd`

### Regeneration & Headless Verification Commands (PowerShell 7)
Godot 4.8 console binary on this machine:
`C:\Users\chris\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64_console.exe`

```powershell
$godot = "C:\Users\chris\AppData\Local\Programs\Godot\Godot_v4.8-stable_win64_console.exe"
& $godot --headless -s res://tools/generate_v01_assets.gd -- --resources
& $godot --headless res://tests/test_runner.tscn
```

### Required Additions to `tests/run_tests.gd`
- `InputMap`: verify `attack` binds `KEY_SHIFT` and `KEY_J`.
- **Progressive `WolfForm × PowerupKind` matrix:**
  - `PUP + GROW -> WOLF`, `PUP + FROSTWAVE -> WOLF`, `PUP + SKYSTEP -> WOLF`
  - `WOLF + GROW -> no-op`, `WOLF + FROSTWAVE -> FROSTWAVE`, `WOLF + SKYSTEP -> SKYSTEP`
  - `FROSTWAVE + SKYSTEP -> SKYSTEP`, `SKYSTEP + FROSTWAVE -> FROSTWAVE`, Tier 2 + `GROW` -> no-op
  - Damage downgrade: `FROSTWAVE -> WOLF -> PUP -> life_lost`, `SKYSTEP -> WOLF -> PUP -> life_lost`
- **Mechanics & Actors:**
  - `SKYSTEP` air-hop cap (`3` hops, resets on landing & `stomp_bounce()`, clears on downgrade).
  - `FrostWave` shatters `BreakableBlock`, defeats `SnowMite` and `RimeShell`, and ignores `"one_way"` tiles.
  - `RimeShell` state cycle (`WALKING -> SHELL_IDLE -> SHELL_SLIDING`), kick grace timer prevents self-damage, sliding shell shatters `BreakableBlock` and defeats `SnowMite`.
  - `LevelHost` spawns top ceiling wall alongside left/right boundary walls.

---

## 7. Deferred to Phase 2 (Post-v0.2)
- Mid-air **Wind Rings** (refill `SKYSTEP` air-hops in sky gauntlets).
- `ResonanceSwitch` / Crystal Gong puzzles triggered by `FrostWave`.
- Stage collectibles (Star Shards) + `SaveManager` schema bump.
- SMB3 Reserve-Item banking box.
- Dedicated `one_way` collision layer split in `TileSet`.
- Juice pass: transformation freeze-frame, shatter/puff particles, hitstop, SFX.
