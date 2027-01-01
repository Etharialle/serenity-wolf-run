class_name WolfVisual
extends Node2D

var wolf_form: GameRouter.WolfForm = GameRouter.WolfForm.PUP
var is_digging_in: bool = false
var is_pouncing: bool = false
var is_air_hopping: bool = false
var is_grounded: bool = true
var run_phase: float = 0.0
var speed_ratio: float = 0.0
var sonic_flash_timer: float = 0.0
var air_hop_puff_timer: float = 0.0


func _draw() -> void:
	var body_color: Color = Color(0.76, 0.80, 0.86, 1.0)
	var accent_color: Color = Color(0.32, 0.37, 0.46, 1.0)
	var belly_color: Color = Color(0.93, 0.96, 1.0, 1.0)
	var eye_color: Color = Color(0.98, 0.76, 0.20, 1.0)
	var tier_scale: float = 0.88

	if wolf_form == GameRouter.WolfForm.WOLF:
		body_color = Color(0.93, 0.95, 0.98, 1.0)
		accent_color = Color(0.22, 0.28, 0.38, 1.0)
		eye_color = Color(0.35, 0.86, 1.0, 1.0)
		tier_scale = 1.04
	elif wolf_form == GameRouter.WolfForm.FROSTWAVE:
		body_color = Color(0.72, 0.93, 1.0, 1.0)
		accent_color = Color(0.14, 0.56, 0.84, 1.0)
		belly_color = Color(0.94, 0.99, 1.0, 1.0)
		eye_color = Color(0.12, 1.0, 0.92, 1.0)
		tier_scale = 1.08
	elif wolf_form == GameRouter.WolfForm.SKYSTEP:
		body_color = Color(0.97, 0.98, 1.0, 1.0)
		accent_color = Color(0.94, 0.78, 0.26, 1.0)
		belly_color = Color(1.0, 0.99, 0.92, 1.0)
		eye_color = Color(0.26, 0.84, 1.0, 1.0)
		tier_scale = 1.08

	# Visual scale anchored at feet (y = 0) so physics collider stays symmetric & fixed at 26x22.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(tier_scale, tier_scale))

	var crouch_y: float = 3.0 if is_digging_in else 0.0
	var pounce_tilt: float = -2.5 if (is_pouncing or is_air_hopping) else 0.0
	var leg_swing: float = sin(run_phase) * 4.5 * speed_ratio if is_grounded else 3.0

	# Soft ground contact shadow for crisp visual grounding
	if is_grounded:
		draw_rect(Rect2(Vector2(-12.0, -1.0), Vector2(24.0, 2.5)), Color(0.06, 0.10, 0.18, 0.34))

	# Form-specific background aura / gust ring
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		draw_circle(Vector2(0.0, -12.0 + crouch_y), 16.5, Color(0.28, 0.86, 1.0, 0.20))
		if sonic_flash_timer > 0.0:
			var flash_alpha: float = clampf(sonic_flash_timer / 0.18, 0.0, 1.0)
			draw_arc(Vector2(10.0, -13.0), 15.0, -0.9, 0.9, 12, Color(0.65, 0.98, 1.0, 0.85 * flash_alpha), 2.8)
			draw_arc(Vector2(-16.0, -14.0), 10.0, PI - 1.0, PI + 1.0, 10, Color(0.45, 0.95, 1.0, 0.75 * flash_alpha), 2.2)

	if air_hop_puff_timer > 0.0:
		var puff_alpha: float = clampf(air_hop_puff_timer / 0.20, 0.0, 1.0)
		var spread: float = (1.0 - puff_alpha) * 10.0
		draw_line(
			Vector2(-12.0 - spread, 2.0),
			Vector2(12.0 + spread, 2.0),
			Color(0.95, 0.98, 1.0, 0.85 * puff_alpha),
			2.5
		)
		draw_arc(Vector2(0.0, 1.0), 8.0 + spread * 0.6, 0.1, PI - 0.1, 10, Color(0.98, 0.88, 0.45, 0.75 * puff_alpha), 2.0)

	# Tail silhouette: flared crystalline sonic tail fan for FROSTWAVE; standard bushy tail otherwise
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		var fan_outer: PackedVector2Array = PackedVector2Array([
			Vector2(-11.0, -13.0 + crouch_y),
			Vector2(-25.0, -21.0 + crouch_y + pounce_tilt),
			Vector2(-21.0, -15.0 + crouch_y + pounce_tilt),
			Vector2(-26.0, -13.0 + crouch_y + pounce_tilt),
			Vector2(-21.0, -9.5 + crouch_y),
			Vector2(-11.0, -8.5 + crouch_y),
		])
		draw_colored_polygon(fan_outer, accent_color)
		var fan_core: PackedVector2Array = PackedVector2Array([
			Vector2(-12.0, -12.5 + crouch_y),
			Vector2(-21.0, -17.0 + crouch_y + pounce_tilt),
			Vector2(-20.0, -11.0 + crouch_y),
		])
		draw_colored_polygon(fan_core, Color(0.68, 0.97, 1.0, 0.95))
	else:
		var tail_pts: PackedVector2Array = PackedVector2Array([
			Vector2(-12.0, -13.0 + crouch_y),
			Vector2(-23.0, -17.0 + crouch_y + pounce_tilt),
			Vector2(-21.0, -10.0 + crouch_y),
			Vector2(-12.0, -9.0 + crouch_y),
		])
		draw_colored_polygon(tail_pts, accent_color)

	# Back & front legs
	draw_line(Vector2(-8.0, -8.0 + crouch_y), Vector2(-10.0 - leg_swing, 0.0), accent_color, 3.0)
	draw_line(Vector2(-4.0, -8.0 + crouch_y), Vector2(-5.0 + leg_swing, 0.0), body_color, 3.0)
	draw_line(Vector2(6.0, -8.0 + crouch_y), Vector2(6.0 - leg_swing, 0.0), accent_color, 3.0)
	draw_line(Vector2(10.0, -8.0 + crouch_y), Vector2(11.0 + leg_swing, 0.0), body_color, 3.0)

	# Torso (wide horizontal quadruped silhouette)
	draw_rect(Rect2(Vector2(-13.0, -17.0 + crouch_y), Vector2(25.0, 10.5)), body_color)
	draw_rect(Rect2(Vector2(-10.0, -10.5 + crouch_y), Vector2(19.0, 4.0)), belly_color)

	# Shoulder mane / feathered wing crest for SKYSTEP
	if wolf_form == GameRouter.WolfForm.SKYSTEP:
		var wing_crest: PackedVector2Array = PackedVector2Array([
			Vector2(1.0, -17.5 + crouch_y),
			Vector2(-8.0, -24.5 + crouch_y + pounce_tilt),
			Vector2(-3.0, -18.5 + crouch_y),
			Vector2(-9.0, -19.5 + crouch_y + pounce_tilt),
			Vector2(4.0, -11.0 + crouch_y),
			Vector2(11.0, -16.5 + crouch_y),
		])
		draw_colored_polygon(wing_crest, accent_color)
		draw_line(Vector2(2.0, -16.5 + crouch_y), Vector2(-6.5, -22.5 + crouch_y + pounce_tilt), Color(1.0, 0.99, 0.92, 0.9), 1.6)
	else:
		var mane_pts: PackedVector2Array = PackedVector2Array([
			Vector2(3.0, -18.5 + crouch_y),
			Vector2(12.0, -18.0 + crouch_y),
			Vector2(10.0, -10.0 + crouch_y),
			Vector2(2.0, -12.0 + crouch_y),
		])
		draw_colored_polygon(mane_pts, accent_color)

	# Head & forward snout wedge
	var head_pts: PackedVector2Array = PackedVector2Array([
		Vector2(9.0, -21.0 + crouch_y + pounce_tilt),
		Vector2(17.0, -20.0 + crouch_y + pounce_tilt),
		Vector2(24.0, -15.0 + crouch_y + pounce_tilt),
		Vector2(22.0, -12.0 + crouch_y + pounce_tilt),
		Vector2(10.0, -11.0 + crouch_y + pounce_tilt),
	])
	draw_colored_polygon(head_pts, body_color)

	# Pointed wolf ears (swept-back wing-tuft ears for SKYSTEP)
	if wolf_form == GameRouter.WolfForm.SKYSTEP:
		var wing_ear: PackedVector2Array = PackedVector2Array([
			Vector2(9.5, -20.0 + crouch_y + pounce_tilt),
			Vector2(5.0, -27.0 + crouch_y + pounce_tilt),
			Vector2(12.5, -22.0 + crouch_y + pounce_tilt),
			Vector2(15.5, -20.0 + crouch_y + pounce_tilt),
		])
		draw_colored_polygon(wing_ear, accent_color)
	else:
		var ear_pts: PackedVector2Array = PackedVector2Array([
			Vector2(10.0, -20.0 + crouch_y + pounce_tilt),
			Vector2(12.0, -26.5 + crouch_y + pounce_tilt),
			Vector2(15.5, -20.0 + crouch_y + pounce_tilt),
		])
		draw_colored_polygon(ear_pts, accent_color)

	# Nose & glowing eye
	draw_circle(Vector2(23.5, -14.5 + crouch_y + pounce_tilt), 1.6, Color(0.1, 0.12, 0.16, 1.0))
	draw_circle(Vector2(16.0, -17.0 + crouch_y + pounce_tilt), 1.5, eye_color)

	# Dig-In snow claw spray cue
	if is_digging_in and is_grounded:
		draw_rect(Rect2(Vector2(11.0, -4.0), Vector2(4.0, 4.0)), Color(0.95, 0.98, 1.0, 0.85))
		draw_rect(Rect2(Vector2(16.0, -7.0), Vector2(3.0, 3.0)), Color(0.95, 0.98, 1.0, 0.65))
