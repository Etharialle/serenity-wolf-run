class_name BiomeConfig
extends Resource

@export var id: String = "tundra"
@export var display_name: String = "Snowy Tundra"

@export_group("Visuals")
@export var tile_set: TileSet
@export var clear_color: Color = Color(0.76, 0.86, 0.95, 1.0)
@export var parallax_layers: Array[ParallaxLayerConfig] = []
@export_enum("none", "snow", "pine_needles", "embers", "blizzard") var particle_preset: String = "snow"

@export_group("Movement Modifiers")
@export var ground_accel_mul: float = 0.85
@export var ground_friction_mul: float = 0.45
@export var air_drag_mul: float = 0.95
@export var dig_in_decel_mul: float = 3.2
@export var pounce_impulse_mul: float = 1.05
@export var wind_force_x: float = 0.0

@export_group("Surface Overrides")
@export var slip_ice_friction_mul: float = 0.18
@export var deep_snow_speed_mul: float = 0.60
@export var hazard_knockback: float = 260.0
