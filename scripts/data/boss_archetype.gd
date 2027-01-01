class_name BossArchetype
extends Resource

## Data-driven Alaskan boss definition consumed by BossPolarBear.
## Enables 8 distinct Alaskan wildlife species with reusable movement & signature attack modules.

enum Locomotion {
	GROUNDED = 0,
	AERIAL = 1,
}

enum AttackModule {
	NONE = 0,
	GROUND_SHOCKWAVE = 1,
	PERCH_LEAP = 2,
	AERIAL_SWOOP = 3,
	FALLING_ICICLES = 4,
	ICE_SHARD_BARRAGE = 5,
}

@export_group("Identity & Art")
@export var id: String = "frostclaw"
@export var display_name: String = "FROSTCLAW THE GLACIAL BEAR"
@export var sprite_path: String = "res://assets/sprites/boss_frostclaw_hd.png"
@export var attack_sprite_path: String = "res://assets/sprites/bosses_hd/boss_frostclaw_attack.png"
@export var draw_width_px: float = 88.0
@export var anchor_center_y: bool = false
@export var attack_anchor_center_y: bool = false
@export var body_tint: Color = Color.WHITE
@export var accent_color: Color = Color(0.45, 0.92, 1.0, 1.0)
@export var barrier_theme: int = 0
@export var armor_hint_text: String = "Glacial armor deflects Frost Waves! Bait his charge into a wall or stomp him!"

@export_group("Physics & Bounds")
@export var locomotion: int = Locomotion.GROUNDED
@export var body_size: Vector2 = Vector2(52.0, 44.0)
@export var stomp_y_offset: float = 24.0
@export var hover_height_above_floor: float = 192.0
@export var stun_drop_above_floor: float = 18.0

@export_group("Combat & Phase 2")
@export var max_hp: int = 5
@export var patrol_speed: float = 68.0
@export var charge_speed: float = 250.0
@export var patrol_cycle: float = 2.15
@export var telegraph_duration: float = 0.65
@export var charge_max_duration: float = 3.40
@export var stunned_duration: float = 1.65
@export var signature_module: int = AttackModule.NONE
@export var phase2_module: int = AttackModule.NONE
@export var has_phase2: bool = false
@export var hazard_count: int = 1
@export var hazard_speed: float = 185.0
@export var phase2_speed_mul: float = 1.15
@export var leap_velocity_y: float = -410.0
@export var double_bound_phase2: bool = false
@export var leap_to_charge_phase2: bool = false
