class_name WolfVisual
extends Node2D

const WOLF_TEX_PATH: String = "res://assets/sprites/serenity_wolf_hd.png"

var wolf_form: GameRouter.WolfForm = GameRouter.WolfForm.PUP
var is_digging_in: bool = false
var is_pouncing: bool = false
var is_air_hopping: bool = false
var is_grounded: bool = true
var run_phase: float = 0.0
var speed_ratio: float = 0.0
var sonic_flash_timer: float = 0.0
var air_hop_puff_timer: float = 0.0

var _wolf_tex: Texture2D = null
var _tex_checked: bool = false


func _ensure_texture() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(WOLF_TEX_PATH):
		_wolf_tex = ResourceLoader.load(WOLF_TEX_PATH) as Texture2D


func _draw() -> void:
	_ensure_texture()
	if _wolf_tex != null:
		_draw_hd_anime_wolf()
	else:
		_draw_fallback_wolf()


func _draw_hd_anime_wolf() -> void:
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
	if is_grounded:
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(tier_scale * 1.15, tier_scale * 0.24))
		draw_circle(Vector2(0.0, 0.0), 15.5, Color(0.05, 0.08, 0.16, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Form-specific background auras (drawn behind the painted wolf)
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		var pulse: float = 0.16 + 0.05 * sin(run_phase * 0.7)
		draw_circle(Vector2(0.0, -14.0 * tier_scale), 20.0 * tier_scale, Color(0.28, 0.86, 1.0, pulse))
		if sonic_flash_timer > 0.0:
			var fa: float = clampf(sonic_flash_timer / 0.18, 0.0, 1.0)
			draw_arc(Vector2(14.0, -15.0), 17.0, -0.95, 0.95, 16, Color(0.70, 0.98, 1.0, 0.90 * fa), 2.8, true)
			draw_arc(Vector2(-22.0, -17.0), 12.0, PI - 1.0, PI + 1.0, 14, Color(0.45, 0.95, 1.0, 0.80 * fa), 2.2, true)
	elif wolf_form == GameRouter.WolfForm.SKYSTEP:
		draw_circle(Vector2(0.0, -14.0 * tier_scale), 19.0 * tier_scale, Color(1.0, 0.88, 0.42, 0.15))
		# Sweeping translucent golden-white wind wing crest behind shoulders
		var wing_flap: float = sin(run_phase * 1.3) * 3.0 if not is_grounded else sin(run_phase * 0.6) * 1.2
		var wing_outer: PackedVector2Array = PackedVector2Array([
			Vector2(2.0, -17.0 * tier_scale),
			Vector2(-15.0 * tier_scale, (-29.0 + wing_flap) * tier_scale),
			Vector2(-6.0 * tier_scale, (-20.0 + wing_flap * 0.5) * tier_scale),
			Vector2(-18.0 * tier_scale, (-22.0 + wing_flap * 0.8) * tier_scale),
			Vector2(-4.0 * tier_scale, -14.0 * tier_scale),
		])
		draw_colored_polygon(wing_outer, Color(1.0, 0.92, 0.56, 0.72))
		draw_polyline(wing_outer, Color(1.0, 0.98, 0.86, 0.85), 1.2, true)

	if air_hop_puff_timer > 0.0:
		var pa: float = clampf(air_hop_puff_timer / 0.20, 0.0, 1.0)
		var spread: float = (1.0 - pa) * 12.0
		draw_arc(Vector2(0.0, 1.0), 10.0 + spread * 0.8, 0.15, PI - 0.15, 16, Color(1.0, 0.88, 0.42, 0.86 * pa), 2.4, true)
		draw_arc(Vector2(0.0, 2.5), 14.0 + spread, 0.25, PI - 0.25, 16, Color(0.98, 0.98, 1.0, 0.68 * pa), 1.8, true)

	# Lively locomotion bounce, tilt, and squash-stretch anchored to feet (y = 0)
	var bob_y: float = 0.0
	var tilt: float = 0.0
	var sx: float = tier_scale
	var sy: float = tier_scale

	if is_digging_in and is_grounded:
		bob_y = 2.0
		tilt = -0.10
		sx = tier_scale * 1.04
		sy = tier_scale * 0.86
	elif is_pouncing:
		bob_y = -2.0
		tilt = -0.12
		sx = tier_scale * 1.08
		sy = tier_scale * 0.92
	elif is_air_hopping:
		bob_y = -3.0
		tilt = -0.15
		sx = tier_scale * 1.04
		sy = tier_scale * 0.96
	elif not is_grounded:
		bob_y = -1.5
		tilt = -0.08
	elif speed_ratio > 0.05:
		bob_y = -absf(sin(run_phase)) * 3.0 * speed_ratio
		tilt = sin(run_phase) * 0.085 * speed_ratio
		var stretch: float = sin(run_phase * 2.0) * 0.035 * speed_ratio
		sx = tier_scale * (1.0 + stretch)
		sy = tier_scale * (1.0 - stretch * 0.8)
	else:
		# Subtle idle breathing motion
		var breath: float = sin(Time.get_ticks_msec() * 0.0032) * 0.018
		sx = tier_scale * (1.0 - breath * 0.4)
		sy = tier_scale * (1.0 + breath)

	draw_set_transform(Vector2(0.0, bob_y), tilt, Vector2(sx, sy))

	var tex_size: Vector2 = _wolf_tex.get_size()
	var aspect: float = tex_size.y / maxf(1.0, tex_size.x)
	var draw_w: float = 54.0
	var draw_h: float = draw_w * aspect
	# Align bottom paws cleanly on y = 0 (accounting for tiny transparent bottom margin)
	var dest_rect: Rect2 = Rect2(Vector2(-draw_w * 0.48, -draw_h + 2.2), Vector2(draw_w, draw_h))
	draw_texture_rect(_wolf_tex, dest_rect, false, tint)

	# Frostwave crystalline tail shimmer overlay
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		draw_circle(Vector2(-21.0, -21.0), 4.5, Color(0.55, 0.96, 1.0, 0.42))
		draw_circle(Vector2(15.0, -22.0), 2.5, Color(0.65, 0.98, 1.0, 0.55))

	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Dig-In powdery snow kick spray in front of paws
	if is_digging_in and is_grounded:
		draw_circle(Vector2(14.0, -3.5), 3.2, Color(0.95, 0.98, 1.0, 0.86))
		draw_circle(Vector2(19.5, -6.5), 2.2, Color(0.92, 0.97, 1.0, 0.68))
		draw_circle(Vector2(11.0, -1.8), 2.0, Color(0.86, 0.94, 1.0, 0.72))


func _draw_fallback_wolf() -> void:
	var tier_scale: float = 1.0 if wolf_form != GameRouter.WolfForm.PUP else 0.86
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(tier_scale, tier_scale))
	draw_rect(Rect2(Vector2(-12.0, -18.0), Vector2(24.0, 18.0)), Color(0.58, 0.55, 0.51, 1.0))
	draw_circle(Vector2(14.0, -15.0), 6.0, Color(0.96, 0.91, 0.82, 1.0))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
