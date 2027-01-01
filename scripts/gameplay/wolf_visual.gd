class_name WolfVisual
extends Node2D

var wolf_form: int = 0 # GameRouter.WolfForm
var is_digging_in: bool = false
var is_pouncing: bool = false
var is_grounded: bool = true
var run_phase: float = 0.0
var speed_ratio: float = 0.0


func _draw() -> void:
	var body_color: Color = Color(0.84, 0.87, 0.92, 1.0)
	var accent_color: Color = Color(0.32, 0.37, 0.46, 1.0)
	var belly_color: Color = Color(0.95, 0.97, 1.0, 1.0)
	var eye_color: Color = Color(0.98, 0.78, 0.22, 1.0)
	var tier_scale: float = 0.88

	if wolf_form == 1: # ALPHA
		body_color = Color(0.93, 0.95, 0.98, 1.0)
		accent_color = Color(0.22, 0.28, 0.38, 1.0)
		eye_color = Color(0.35, 0.88, 1.0, 1.0)
		tier_scale = 1.04
	elif wolf_form == 2: # FROST
		body_color = Color(0.76, 0.94, 1.0, 1.0)
		accent_color = Color(0.18, 0.56, 0.86, 1.0)
		belly_color = Color(0.94, 0.99, 1.0, 1.0)
		eye_color = Color(0.15, 1.0, 0.92, 1.0)
		tier_scale = 1.12

	# Visual scale anchored at feet (y = 0) so collider stays symmetric & unchanged.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(tier_scale, tier_scale))

	var crouch_y: float = 3.0 if is_digging_in else 0.0
	var pounce_tilt: float = -2.5 if is_pouncing else 0.0
	var leg_swing: float = sin(run_phase) * 4.5 * speed_ratio if is_grounded else 3.0

	# Frost aura halo for FROST tier
	if wolf_form == 2:
		draw_circle(Vector2(0.0, -12.0 + crouch_y), 17.0, Color(0.35, 0.85, 1.0, 0.22))

	# Bushy tail (back-left overhang)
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

	# Shoulder mane / ruff
	var mane_pts: PackedVector2Array = PackedVector2Array([
		Vector2(3.0, -18.5 + crouch_y),
		Vector2(12.0, -18.0 + crouch_y),
		Vector2(10.0, -10.0 + crouch_y),
		Vector2(2.0, -12.0 + crouch_y),
	])
	draw_colored_polygon(mane_pts, accent_color)

	# Head & forward snout wedge (clearly reads facing direction)
	var head_pts: PackedVector2Array = PackedVector2Array([
		Vector2(9.0, -21.0 + crouch_y + pounce_tilt),
		Vector2(17.0, -20.0 + crouch_y + pounce_tilt),
		Vector2(24.0, -15.0 + crouch_y + pounce_tilt),
		Vector2(22.0, -12.0 + crouch_y + pounce_tilt),
		Vector2(10.0, -11.0 + crouch_y + pounce_tilt),
	])
	draw_colored_polygon(head_pts, body_color)

	# Pointed wolf ears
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
