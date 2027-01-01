class_name BossBarrier
extends StaticBody2D

## Organic Alaskan wilderness boss barrier & collapsing chasm bridge:
## - ENTRY_GATE ('['): starts OPEN (low weathered marker), then drops a natural avalanche/deadfall wall
##   behind Serenity when she enters the Boss Chamber.
## - EXIT_BARRIER (']'): stands tall at the cliff rim of a 6-tile chasm (blocking even SKYSTEP)
##   while the glowing Waystation Candle shines across the gap. When the boss falls, the tree topples
##   or the ice/rock barrier avalanches forward to form a solid walkable bridge across the chasm!

enum Role {
	ENTRY_GATE = 0,
	EXIT_BARRIER = 1,
}

enum Style {
	ICEFALL = 0,
	ROCKSLIDE = 1,
	PINE_TREE = 2,
	PRESSURE_RIDGE = 3,
}

const WALL_TEX_PATHS: Dictionary = {
	Style.ICEFALL: "res://assets/sprites/barriers_hd/barrier_icefall_wall.png",
	Style.ROCKSLIDE: "res://assets/sprites/barriers_hd/barrier_rockslide_wall.png",
	Style.PINE_TREE: "res://assets/sprites/barriers_hd/barrier_pine_tree_upright.png",
	Style.PRESSURE_RIDGE: "res://assets/sprites/barriers_hd/barrier_pressure_ridge_wall.png",
}

const BRIDGE_TEX_PATHS: Dictionary = {
	Style.ICEFALL: "res://assets/sprites/barriers_hd/barrier_ice_bridge.png",
	Style.ROCKSLIDE: "res://assets/sprites/barriers_hd/barrier_snow_causeway.png",
	Style.PINE_TREE: "res://assets/sprites/barriers_hd/barrier_pine_bridge.png",
	Style.PRESSURE_RIDGE: "res://assets/sprites/barriers_hd/barrier_floe_bridge.png",
}

const COLLAPSE_DURATION: float = 0.62
const SEAL_DROP_DURATION: float = 0.24
const ENTRY_OPEN_FADE_DURATION: float = 0.36

@export var role: int = Role.EXIT_BARRIER
@export var theme: int = Style.ICEFALL

@onready var body_collider: CollisionShape2D = $CollisionShape2D
@onready var bridge_body: StaticBody2D = $BridgeBody
@onready var bridge_collider: CollisionShape2D = $BridgeBody/BridgeCollision

var is_sealed: bool = true
var bridge_deployed: bool = false
var accent_color: Color = Color(0.48, 0.92, 1.0, 1.0)
var _pulse: float = 0.0
var _collapse_t: float = 0.0
var _collapsing: bool = false
var _seal_drop_t: float = 1.0
var _entry_open_fade: float = 0.0
var _wall_tex: Texture2D = null
var _bridge_tex: Texture2D = null
var _tex_theme: int = -1


func _ready() -> void:
	collision_mask = 0
	is_sealed = (role == Role.EXIT_BARRIER)
	bridge_deployed = false
	_collapse_t = 0.0
	_collapsing = false
	_seal_drop_t = 1.0
	_apply_collision_immediate()
	_apply_bridge_collision_immediate()
	queue_redraw()


func apply_accent(col: Color) -> void:
	accent_color = col
	queue_redraw()


func apply_theme(p_theme: int) -> void:
	theme = clampi(p_theme, Style.ICEFALL, Style.PRESSURE_RIDGE)
	_tex_theme = -1
	_ensure_textures()
	queue_redraw()


func get_collapse_toast(_boss_display_name: String) -> String:
	match theme:
		Style.PINE_TREE:
			return "Victory! The ancient spruce bridged the ravine!"
		Style.ROCKSLIDE:
			return "Victory! The rockslide formed a snow causeway!"
		Style.PRESSURE_RIDGE:
			return "Victory! The sea-ice ridge formed a floe bridge!"
		_:
			return "Victory! The icefall collapsed into a bridge!"


func set_sealed(sealed: bool, play_fx: bool = false) -> void:
	var changed: bool = (is_sealed != sealed)
	is_sealed = sealed
	if sealed:
		_apply_collision_immediate()
		if role == Role.EXIT_BARRIER:
			bridge_deployed = false
			_collapsing = false
			_collapse_t = 0.0
			_apply_bridge_collision_immediate()
		if play_fx and changed:
			_seal_drop_t = 0.0
			AudioManager.play_sfx(AudioManager.Cue.BLOCK_BREAK, -2.5)
		else:
			_seal_drop_t = 1.0
	else:
		if role == Role.EXIT_BARRIER:
			bridge_deployed = true
			if play_fx and changed:
				_collapsing = true
				_collapse_t = 0.0
				AudioManager.play_sfx(AudioManager.Cue.BLOCK_BREAK, -1.0)
			else:
				_collapsing = false
				_collapse_t = 1.0
		else:
			if changed:
				_entry_open_fade = ENTRY_OPEN_FADE_DURATION
		call_deferred("_apply_unsealed_collision_atomic")
	queue_redraw()


func _apply_unsealed_collision_atomic() -> void:
	if is_sealed:
		return
	_apply_collision_immediate()
	_apply_bridge_collision_immediate()


func _apply_collision_immediate() -> void:
	collision_layer = 1 if is_sealed else 0
	if body_collider != null:
		body_collider.disabled = not is_sealed


func _apply_collision_deferred() -> void:
	collision_layer = 1 if is_sealed else 0
	if body_collider != null:
		body_collider.set_deferred("disabled", not is_sealed)


func _apply_bridge_collision_immediate() -> void:
	var active: bool = (role == Role.EXIT_BARRIER and bridge_deployed)
	if bridge_body != null:
		bridge_body.collision_layer = 1 if active else 0
		bridge_body.collision_mask = 0
	if bridge_collider != null:
		bridge_collider.disabled = not active


func _apply_bridge_collision_deferred() -> void:
	var active: bool = (role == Role.EXIT_BARRIER and bridge_deployed)
	if bridge_body != null:
		bridge_body.collision_layer = 1 if active else 0
		bridge_body.collision_mask = 0
	if bridge_collider != null:
		bridge_collider.set_deferred("disabled", not active)


func _ensure_textures() -> void:
	if _tex_theme == theme:
		return
	_tex_theme = theme
	var wall_p: String = str(WALL_TEX_PATHS.get(theme, WALL_TEX_PATHS[Style.ICEFALL]))
	var bridge_p: String = str(BRIDGE_TEX_PATHS.get(theme, BRIDGE_TEX_PATHS[Style.ICEFALL]))
	_wall_tex = ResourceLoader.load(wall_p) as Texture2D if ResourceLoader.exists(wall_p) else null
	_bridge_tex = ResourceLoader.load(bridge_p) as Texture2D if ResourceLoader.exists(bridge_p) else null


func _process(delta: float) -> void:
	var needs_redraw: bool = false
	if _seal_drop_t < 1.0:
		_seal_drop_t = minf(1.0, _seal_drop_t + delta / SEAL_DROP_DURATION)
		needs_redraw = true
	if _collapsing:
		_collapse_t = minf(1.0, _collapse_t + delta / COLLAPSE_DURATION)
		if _collapse_t >= 1.0:
			_collapsing = false
		needs_redraw = true
	if _entry_open_fade > 0.0:
		_entry_open_fade = maxf(0.0, _entry_open_fade - delta)
		needs_redraw = true
	if (role == Role.ENTRY_GATE and not is_sealed) or (role == Role.EXIT_BARRIER and is_sealed and (theme == Style.PINE_TREE or theme == Style.PRESSURE_RIDGE)):
		_pulse += delta * 3.8
		needs_redraw = true
	if needs_redraw:
		queue_redraw()


func _draw() -> void:
	_ensure_textures()
	var p: float = 0.5 + 0.5 * sin(_pulse)

	if role == Role.ENTRY_GATE:
		_draw_entry_gate(p)
		return
	_draw_exit_barrier(p)


func _draw_entry_gate(p: float) -> void:
	# Natural weathered trail-cairn / mossy timber marker at the boss den threshold
	var marker_col: Color = Color(0.32, 0.23, 0.16, 0.94) if theme == Style.PINE_TREE else Color(0.26, 0.34, 0.44, 0.94)
	var cap_col: Color = Color(0.88, 0.95, 1.0, 0.92)
	var plinth: PackedVector2Array = PackedVector2Array([
		Vector2(-15.0, 0.0),
		Vector2(-11.0, -13.0),
		Vector2(11.0, -13.0),
		Vector2(15.0, 0.0),
	])
	draw_colored_polygon(plinth, marker_col)
	draw_line(Vector2(-10.0, -12.0), Vector2(10.0, -12.0), cap_col, 2.5, true)

	if is_sealed:
		# Dramatic avalanche / deadfall slam from above sealing the den behind Serenity
		var ease_t: float = 1.0 - pow(1.0 - _seal_drop_t, 3.0)
		var drop_y: float = lerpf(-220.0, 0.0, ease_t)
		_draw_upright_wall(Vector2(-16.0, drop_y), 118.0, 236.0, 0.0, Color(0.95, 0.97, 1.0, 1.0), true)
		if _seal_drop_t < 1.0:
			var dust_a: float = (1.0 - _seal_drop_t) * 0.72
			var spread: float = 14.0 + _seal_drop_t * 36.0
			draw_circle(Vector2(-spread, -6.0), 8.0 * (1.0 - _seal_drop_t * 0.4), Color(0.94, 0.98, 1.0, dust_a))
			draw_circle(Vector2(spread * 0.7, -6.0), 7.0 * (1.0 - _seal_drop_t * 0.4), Color(0.94, 0.98, 1.0, dust_a))
	else:
		if _entry_open_fade > 0.0:
			var fade: float = clampf(_entry_open_fade / ENTRY_OPEN_FADE_DURATION, 0.0, 1.0)
			_draw_upright_wall(Vector2(-16.0, 0.0), 118.0, 236.0 * lerpf(0.25, 1.0, fade), 0.0, Color(1.0, 1.0, 1.0, fade), true)
		else:
			# Subtle warm golden trail chevron inviting Serenity into the boss den
			var ay: float = -30.0 + sin(_pulse * 0.9) * 2.5
			var a: float = 0.42 + 0.25 * p
			draw_line(Vector2(-4.0, ay - 6.0), Vector2(5.0, ay), Color(1.0, 0.88, 0.48, a), 2.2, true)
			draw_line(Vector2(-4.0, ay + 6.0), Vector2(5.0, ay), Color(1.0, 0.88, 0.48, a), 2.2, true)


func _draw_exit_barrier(p: float) -> void:
	if is_sealed:
		# Towering natural wilderness obstacle anchored right at the chasm rim (blocking even SKYSTEP)
		var sway: float = sin(_pulse * 0.45) * 0.012 if theme == Style.PINE_TREE else 0.0
		_draw_upright_wall(Vector2(14.0, 0.0), 132.0, 264.0, sway, Color.WHITE, false)
		if theme == Style.PRESSURE_RIDGE:
			# Subtle emerald-teal northern lights refraction shimmer along the ice ridge
			draw_circle(Vector2(12.0, -90.0), 26.0, Color(0.38, 1.0, 0.84, 0.08 + 0.05 * p))
		return

	# Boss defeated -> collapsing animation transforming upright obstacle into a solid natural chasm bridge!
	var t: float = clampf(_collapse_t, 0.0, 1.0)
	if t >= 1.0:
		_draw_bridge_sprite(1.0, 0.0)
		return

	# Quadratic fall acceleration (feels heavy and physical!)
	var fall_e: float = minf(1.0, t * t * 1.45)
	var bridge_alpha: float = clampf((fall_e - 0.62) / 0.34, 0.0, 1.0)
	var wall_alpha: float = clampf(1.0 - (t - 0.66) / 0.28, 0.0, 1.0)

	if bridge_alpha > 0.0:
		var settle_y: float = (1.0 - bridge_alpha) * 4.0
		_draw_bridge_sprite(bridge_alpha, settle_y)

	if wall_alpha > 0.0:
		if theme == Style.PINE_TREE:
			# Giant Alaskan spruce rotates smoothly 0 -> +90 degrees clockwise around its root pivot,
			# tapering neatly onto the 192px ravine span without dipping below ground or overshooting the Candle!
			var angle_rad: float = lerpf(0.0, PI * 0.5, fall_e)
			var fall_w: float = lerpf(132.0, 62.0, fall_e)
			var fall_h: float = lerpf(264.0, 212.0, fall_e)
			_draw_upright_wall(Vector2(12.0, 0.0), fall_w, fall_h, angle_rad, Color(1.0, 1.0, 1.0, wall_alpha), false)
		else:
			# Glacial icefall / rockslide / pressure ridge shears & avalanches cleanly into the crevasse!
			var tilt_rad: float = lerpf(0.0, 0.85, fall_e)
			var slide_x: float = 14.0 + fall_e * 52.0
			var crumble_h: float = lerpf(264.0, 96.0, fall_e)
			_draw_upright_wall(Vector2(slide_x, 0.0), 132.0, crumble_h, tilt_rad, Color(1.0, 1.0, 1.0, wall_alpha), false)

	# Impact burst of snow, ice splinters, or pine needles as the natural bridge slams into place!
	if t > 0.38:
		var burst_t: float = clampf((t - 0.38) / 0.62, 0.0, 1.0)
		var fade: float = 1.0 - burst_t
		var puff_col: Color = Color(0.76, 0.88, 0.72, fade * 0.85) if theme == Style.PINE_TREE else Color(0.92, 0.98, 1.0, fade * 0.90)
		var chunk_col: Color = Color(0.46, 0.32, 0.18, fade * 0.90) if theme == Style.PINE_TREE else Color(accent_color.r, accent_color.g, accent_color.b, fade * 0.90)
		for i: int in range(12):
			var px: float = 24.0 + float(i) * 16.0 + sin(float(i) * 2.3) * burst_t * 18.0
			var py: float = -6.0 - sin(burst_t * PI) * (18.0 + float(i % 4) * 9.0)
			draw_circle(Vector2(px, py), (5.0 - burst_t * 2.5), puff_col)
			draw_circle(Vector2(px + 6.0, py + 5.0), (3.0 - burst_t * 1.5), chunk_col)


func _draw_upright_wall(pivot: Vector2, draw_w: float, draw_h: float, rot: float, tint: Color, flip_x: bool) -> void:
	draw_set_transform(pivot, rot, Vector2(-1.0 if flip_x else 1.0, 1.0))
	if _wall_tex != null:
		var dest: Rect2 = Rect2(Vector2(-draw_w * 0.5, -draw_h + 3.0), Vector2(draw_w, draw_h))
		draw_texture_rect(_wall_tex, dest, false, tint)
	else:
		draw_rect(Rect2(Vector2(-24.0, -draw_h), Vector2(48.0, draw_h)), Color(0.45, 0.72, 0.88, tint.a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_bridge_sprite(alpha: float, y_offset: float) -> void:
	# All 4 Astra bridge PNGs (1024x256) have top_gap=0.250 exact:
	# at draw_h=64.0, placing top_y=-16.0 aligns the flat snow-dusted walking surface flush with y=0.0!
	var dest: Rect2 = Rect2(Vector2(2.0, -16.0 + y_offset), Vector2(220.0, 64.0))
	if _bridge_tex != null:
		draw_texture_rect(_bridge_tex, dest, false, Color(1.0, 1.0, 1.0, alpha))
	else:
		draw_rect(Rect2(Vector2(4.0, y_offset), Vector2(216.0, 24.0)), Color(0.55, 0.78, 0.92, alpha))
