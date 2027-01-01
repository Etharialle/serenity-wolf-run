class_name WolfVisual
extends Node2D

const WOLF_RUN3_PATH: String = "res://assets/sprites/serenity_wolf_hd.png"
const WOLF_IDLE_PATH: String = "res://assets/sprites/wolf_anim/serenity_idle.png"
const WOLF_RUN1_PATH: String = "res://assets/sprites/wolf_anim/serenity_run_1.png"
const WOLF_RUN2_PATH: String = "res://assets/sprites/wolf_anim/serenity_run_2.png"
const WOLF_RUN4_PATH: String = "res://assets/sprites/wolf_anim/serenity_run_4.png"
const WOLF_JUMP_PATH: String = "res://assets/sprites/wolf_anim/serenity_jump_up.png"
const WOLF_FALL_PATH: String = "res://assets/sprites/wolf_anim/serenity_fall.png"
const WOLF_POUNCE_PATH: String = "res://assets/sprites/wolf_anim/serenity_pounce.png"
const WOLF_DIGIN_PATH: String = "res://assets/sprites/wolf_anim/serenity_dig_in.png"

# Constant world-units-per-pixel across all 8 poses so Serenity's head & body scale never shrinks or pops!
const WORLD_UNITS_PER_PX: float = 54.0 / 320.0

var wolf_form: GameRouter.WolfForm = GameRouter.WolfForm.PUP
var is_digging_in: bool = false
var is_pouncing: bool = false
var is_air_hopping: bool = false
var is_grounded: bool = true
var velocity_y: float = 0.0
var run_phase: float = 0.0
var speed_ratio: float = 0.0
var sonic_flash_timer: float = 0.0
var air_hop_puff_timer: float = 0.0
var hurt_flash_timer: float = 0.0
var is_dying: bool = false
var death_elapsed: float = 0.0

var _tex_idle: Texture2D = null
var _tex_run: Array[Texture2D] = []
var _tex_jump: Texture2D = null
var _tex_fall: Texture2D = null
var _tex_pounce: Texture2D = null
var _tex_dig_in: Texture2D = null
var _tex_fallback: Texture2D = null
var _tex_checked: bool = false


func _load_optional(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


func _ensure_textures() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	_tex_fallback = _load_optional(WOLF_RUN3_PATH)
	_tex_idle = _load_optional(WOLF_IDLE_PATH)
	_tex_jump = _load_optional(WOLF_JUMP_PATH)
	_tex_fall = _load_optional(WOLF_FALL_PATH)
	_tex_pounce = _load_optional(WOLF_POUNCE_PATH)
	_tex_dig_in = _load_optional(WOLF_DIGIN_PATH)

	var r1: Texture2D = _load_optional(WOLF_RUN1_PATH)
	var r2: Texture2D = _load_optional(WOLF_RUN2_PATH)
	var r3: Texture2D = _tex_fallback
	var r4: Texture2D = _load_optional(WOLF_RUN4_PATH)
	_tex_run.clear()
	for frame: Texture2D in [r1, r2, r3, r4]:
		if frame != null:
			_tex_run.append(frame)


func _select_pose_texture() -> Texture2D:
	if is_dying:
		if _tex_fall != null:
			return _tex_fall
		if _tex_jump != null:
			return _tex_jump
	if is_pouncing and _tex_pounce != null:
		return _tex_pounce
	if not is_grounded:
		if (velocity_y < -25.0 or is_air_hopping) and _tex_jump != null:
			return _tex_jump
		if _tex_fall != null:
			return _tex_fall
	if is_digging_in and _tex_dig_in != null:
		return _tex_dig_in
	if speed_ratio > 0.08 and not _tex_run.is_empty():
		var idx: int = posmod(int(floorf(run_phase * 0.72)), _tex_run.size())
		return _tex_run[idx]
	if _tex_idle != null:
		return _tex_idle
	return _tex_fallback


func _draw() -> void:
	_ensure_textures()
	var active_tex: Texture2D = _select_pose_texture()
	if active_tex != null:
		_draw_hd_anime_wolf(active_tex)
	else:
		_draw_fallback_wolf()


func _draw_hd_anime_wolf(active_tex: Texture2D) -> void:
	var tier_scale: float = 0.85
	var tint: Color = Color(1.0, 1.0, 1.0, 1.0)

	if wolf_form == GameRouter.WolfForm.WOLF:
		tier_scale = 1.00
		tint = Color(1.02, 1.01, 0.99, 1.0)
	elif wolf_form == GameRouter.WolfForm.FROSTWAVE:
		tier_scale = 1.06
		tint = Color(0.84, 0.97, 1.08, 1.0)
	elif wolf_form == GameRouter.WolfForm.SKYSTEP:
		tier_scale = 1.06
		tint = Color(1.06, 1.02, 0.90, 1.0)

	# Soft elliptical contact shadow anchored at feet (y = 0)
	if is_grounded and not is_dying:
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(tier_scale * 1.18, tier_scale * 0.24))
		draw_circle(Vector2.ZERO, 16.0, Color(0.05, 0.08, 0.16, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Form-specific background auras & Skystep wind wings (drawn behind Serenity)
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		var pulse: float = 0.16 + 0.05 * sin(run_phase * 0.7)
		draw_circle(Vector2(0.0, -15.0 * tier_scale), 20.0 * tier_scale, Color(0.28, 0.86, 1.0, pulse))
		if sonic_flash_timer > 0.0:
			var fa: float = clampf(sonic_flash_timer / 0.18, 0.0, 1.0)
			draw_arc(Vector2(15.0, -16.0), 17.0, -0.95, 0.95, 16, Color(0.70, 0.98, 1.0, 0.90 * fa), 2.8, true)
			draw_arc(Vector2(-22.0, -17.0), 12.0, PI - 1.0, PI + 1.0, 14, Color(0.45, 0.95, 1.0, 0.80 * fa), 2.2, true)
	elif wolf_form == GameRouter.WolfForm.SKYSTEP:
		draw_circle(Vector2(0.0, -15.0 * tier_scale), 19.0 * tier_scale, Color(1.0, 0.88, 0.42, 0.15))
		var wing_flap: float = sin(run_phase * 1.3 + Time.get_ticks_msec() * 0.006) * 3.0 if not is_grounded else sin(Time.get_ticks_msec() * 0.004) * 1.2
		var wing_y: float = -12.0 if is_pouncing else -18.0
		var wing_outer: PackedVector2Array = PackedVector2Array([
			Vector2(2.0, wing_y * tier_scale),
			Vector2(-15.0 * tier_scale, (wing_y - 12.0 + wing_flap) * tier_scale),
			Vector2(-6.0 * tier_scale, (wing_y - 3.0 + wing_flap * 0.5) * tier_scale),
			Vector2(-18.0 * tier_scale, (wing_y - 5.0 + wing_flap * 0.8) * tier_scale),
			Vector2(-4.0 * tier_scale, (wing_y + 3.0) * tier_scale),
		])
		draw_colored_polygon(wing_outer, Color(1.0, 0.92, 0.56, 0.72))
		draw_polyline(wing_outer, Color(1.0, 0.98, 0.86, 0.85), 1.2, true)

	if air_hop_puff_timer > 0.0:
		var pa: float = clampf(air_hop_puff_timer / 0.20, 0.0, 1.0)
		var spread: float = (1.0 - pa) * 12.0
		draw_arc(Vector2(0.0, 1.0), 10.0 + spread * 0.8, 0.15, PI - 0.15, 16, Color(1.0, 0.88, 0.42, 0.86 * pa), 2.4, true)
		draw_arc(Vector2(0.0, 2.5), 14.0 + spread, 0.25, PI - 0.25, 16, Color(0.98, 0.98, 1.0, 0.68 * pa), 1.8, true)

	# Subtle organic follow-through so hand-drawn multi-frame poses shine without artificial rocking
	var bob_y: float = 0.0
	var tilt: float = 0.0
	var sx: float = tier_scale
	var sy: float = tier_scale

	if is_dying:
		# Classic expressive death hop & mid-air tumble (never a frozen idle statue!)
		bob_y = -6.0
		tilt = -clampf(0.28 + death_elapsed * 2.4, 0.28, 1.45)
		sx = tier_scale * 0.96
		sy = tier_scale * 1.04
	elif is_pouncing:
		bob_y = -4.0
		# Speed wind streaks behind pouncing wolf
		draw_line(Vector2(-38.0, -14.0), Vector2(-18.0, -14.0), Color(0.90, 0.96, 1.0, 0.62), 1.8, true)
		draw_line(Vector2(-44.0, -8.0), Vector2(-24.0, -8.0), Color(0.90, 0.96, 1.0, 0.48), 1.4, true)
	elif is_digging_in and is_grounded:
		bob_y = 0.5
	elif not is_grounded:
		bob_y = -1.0
	elif speed_ratio > 0.08:
		# Subtle stride vertical lift synced to gallop phase
		bob_y = -absf(sin(run_phase * 0.72 * PI * 0.5)) * 1.4 * minf(speed_ratio, 1.0)
		tilt = sin(run_phase * 0.72) * 0.025 * minf(speed_ratio, 1.0)
	else:
		var breath: float = sin(Time.get_ticks_msec() * 0.0032) * 0.015
		sx = tier_scale * (1.0 - breath * 0.35)
		sy = tier_scale * (1.0 + breath)

	draw_set_transform(Vector2(0.0, bob_y), tilt, Vector2(sx, sy))

	var tex_size: Vector2 = active_tex.get_size()
	var scale_adj: float = 0.92 if active_tex == _tex_pounce else (0.94 if active_tex == _tex_idle else 1.0)
	var draw_w: float = tex_size.x * WORLD_UNITS_PER_PX * scale_adj
	var draw_h: float = tex_size.y * WORLD_UNITS_PER_PX * scale_adj
	var dest_rect: Rect2 = Rect2(Vector2(-draw_w * 0.48, -draw_h + 1.2), Vector2(draw_w, draw_h))
	var draw_tint: Color = tint
	if hurt_flash_timer > 0.0:
		var hf: float = clampf(hurt_flash_timer / 0.22, 0.0, 1.0)
		draw_tint = tint.lerp(Color(1.45, 0.44, 0.38, 1.0), hf)
	elif is_dying:
		draw_tint = tint.lerp(Color(0.86, 0.72, 0.74, 1.0), 0.35)
	draw_texture_rect(active_tex, dest_rect, false, draw_tint)

	# Frostwave crystalline shimmer accent
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		draw_circle(Vector2(-draw_w * 0.38, -draw_h * 0.62), 4.2, Color(0.55, 0.96, 1.0, 0.42))
		draw_circle(Vector2(draw_w * 0.28, -draw_h * 0.68), 2.4, Color(0.65, 0.98, 1.0, 0.52))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Instant frame-0 impact starburst ring on damage downgrade
	if hurt_flash_timer > 0.0:
		var hf2: float = clampf(hurt_flash_timer / 0.16, 0.0, 1.0)
		var ring_r: float = 12.0 + (1.0 - hf2) * 18.0
		draw_arc(Vector2(0.0, -14.0), ring_r, 0.0, TAU, 20, Color(1.0, 0.92, 0.85, 0.92 * hf2), 3.0, true)
		draw_arc(Vector2(0.0, -14.0), ring_r * 0.72, 0.0, TAU, 16, Color(1.0, 0.32, 0.24, 0.88 * hf2), 2.2, true)

	# Dig-In powdery snow kick spray in front of braced front paws
	if is_digging_in and is_grounded:
		draw_circle(Vector2(18.0, -3.5), 3.4, Color(0.95, 0.98, 1.0, 0.88))
		draw_circle(Vector2(24.0, -7.0), 2.4, Color(0.92, 0.97, 1.0, 0.68))
		draw_circle(Vector2(14.0, -1.8), 2.2, Color(0.86, 0.94, 1.0, 0.72))


func _draw_fallback_wolf() -> void:
	var tier_scale: float = 1.0 if wolf_form != GameRouter.WolfForm.PUP else 0.86
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(tier_scale, tier_scale))
	draw_rect(Rect2(Vector2(-12.0, -18.0), Vector2(24.0, 18.0)), Color(0.58, 0.55, 0.51, 1.0))
	draw_circle(Vector2(14.0, -15.0), 6.0, Color(0.96, 0.91, 0.82, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
