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
	# Palette anchored directly to the Serenity wolf reference:
	# Warm taupe-grey coat, creamy ivory chest ruff/legs/cheeks, dark charcoal ear tips & claws,
	# warm golden-amber forehead blaze & eyes, and 3-tone taupe/gold/cream curved plume tail.
	var coat_main: Color = Color(0.58, 0.55, 0.51, 1.0)
	var coat_dark: Color = Color(0.42, 0.39, 0.36, 1.0)
	var cream_fur: Color = Color(0.96, 0.91, 0.82, 1.0)
	var cream_shade: Color = Color(0.86, 0.79, 0.68, 1.0)
	var ear_tip: Color = Color(0.18, 0.16, 0.15, 1.0)
	var gold_mark: Color = Color(0.95, 0.69, 0.22, 1.0)
	var eye_iris: Color = Color(0.92, 0.58, 0.08, 1.0)
	var tail_tip: Color = Color(0.97, 0.94, 0.87, 1.0)
	var tier_scale: float = 0.90

	if wolf_form == GameRouter.WolfForm.WOLF:
		coat_main = Color(0.55, 0.52, 0.49, 1.0)
		coat_dark = Color(0.38, 0.35, 0.33, 1.0)
		cream_fur = Color(0.97, 0.93, 0.85, 1.0)
		gold_mark = Color(0.98, 0.73, 0.24, 1.0)
		eye_iris = Color(0.96, 0.62, 0.10, 1.0)
		tier_scale = 1.04
	elif wolf_form == GameRouter.WolfForm.FROSTWAVE:
		coat_main = Color(0.62, 0.80, 0.90, 1.0)
		coat_dark = Color(0.24, 0.52, 0.74, 1.0)
		cream_fur = Color(0.94, 0.98, 1.0, 1.0)
		cream_shade = Color(0.76, 0.89, 0.96, 1.0)
		ear_tip = Color(0.12, 0.30, 0.48, 1.0)
		gold_mark = Color(0.32, 0.95, 1.0, 1.0)
		eye_iris = Color(0.16, 0.92, 1.0, 1.0)
		tail_tip = Color(0.82, 0.98, 1.0, 1.0)
		tier_scale = 1.08
	elif wolf_form == GameRouter.WolfForm.SKYSTEP:
		coat_main = Color(0.68, 0.65, 0.60, 1.0)
		coat_dark = Color(0.46, 0.42, 0.38, 1.0)
		cream_fur = Color(0.99, 0.96, 0.89, 1.0)
		cream_shade = Color(0.90, 0.82, 0.66, 1.0)
		gold_mark = Color(1.0, 0.82, 0.26, 1.0)
		eye_iris = Color(0.98, 0.72, 0.16, 1.0)
		tail_tip = Color(1.0, 0.97, 0.86, 1.0)
		tier_scale = 1.08

	# Feet-anchored scale so 26x22 physics collider remains fixed & symmetric across all 4 forms.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(tier_scale, tier_scale))

	var crouch_y: float = 3.0 if is_digging_in else 0.0
	var pounce_tilt: float = -2.5 if (is_pouncing or is_air_hopping) else 0.0
	var stride: float = sin(run_phase) * 5.0 * speed_ratio if is_grounded else 3.8

	# Soft ground contact shadow
	if is_grounded:
		draw_rect(Rect2(Vector2(-12.5, -1.2), Vector2(25.0, 2.6)), Color(0.06, 0.09, 0.15, 0.34))

	# Form-specific background aura / sonic flare / Skystep gust ring
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		draw_circle(Vector2(0.0, -13.0 + crouch_y), 17.0, Color(0.28, 0.86, 1.0, 0.18))
		if sonic_flash_timer > 0.0:
			var fa: float = clampf(sonic_flash_timer / 0.18, 0.0, 1.0)
			draw_arc(Vector2(10.0, -13.0), 15.0, -0.9, 0.9, 12, Color(0.65, 0.98, 1.0, 0.88 * fa), 2.8)
			draw_arc(Vector2(-17.0, -15.0), 11.0, PI - 1.0, PI + 1.0, 10, Color(0.45, 0.95, 1.0, 0.78 * fa), 2.2)

	if air_hop_puff_timer > 0.0:
		var pa: float = clampf(air_hop_puff_timer / 0.20, 0.0, 1.0)
		var spread: float = (1.0 - pa) * 10.0
		draw_line(Vector2(-12.0 - spread, 2.0), Vector2(12.0 + spread, 2.0), Color(0.98, 0.96, 0.90, 0.88 * pa), 2.4)
		draw_arc(Vector2(0.0, 1.0), 8.0 + spread * 0.6, 0.1, PI - 0.1, 10, Color(1.0, 0.84, 0.30, 0.82 * pa), 2.0)

	# 1. Signature curved 3-tone fluffy plume tail (taupe base -> golden band -> creamy tip!)
	if wolf_form == GameRouter.WolfForm.FROSTWAVE:
		var frost_tail: PackedVector2Array = PackedVector2Array([
			Vector2(-10.0, -12.0 + crouch_y),
			Vector2(-18.0, -18.0 + crouch_y + pounce_tilt),
			Vector2(-26.0, -23.0 + crouch_y + pounce_tilt),
			Vector2(-22.0, -15.0 + crouch_y + pounce_tilt),
			Vector2(-26.0, -12.0 + crouch_y + pounce_tilt),
			Vector2(-18.0, -8.0 + crouch_y),
			Vector2(-10.0, -9.0 + crouch_y),
		])
		draw_colored_polygon(frost_tail, tail_tip)
		var frost_core: PackedVector2Array = PackedVector2Array([
			Vector2(-11.0, -12.0 + crouch_y),
			Vector2(-20.0, -17.0 + crouch_y + pounce_tilt),
			Vector2(-18.0, -10.5 + crouch_y),
		])
		draw_colored_polygon(frost_core, coat_dark)
		draw_line(Vector2(-13.0, -10.5 + crouch_y), Vector2(-21.0, -14.0 + crouch_y + pounce_tilt), gold_mark, 2.0)
	else:
		# Big sweeping upward plume tail
		var plume_outer: PackedVector2Array = PackedVector2Array([
			Vector2(-10.5, -12.5 + crouch_y),
			Vector2(-15.5, -18.5 + crouch_y + pounce_tilt),
			Vector2(-23.0, -21.5 + crouch_y + pounce_tilt),
			Vector2(-25.5, -16.5 + crouch_y + pounce_tilt),
			Vector2(-23.5, -10.5 + crouch_y + pounce_tilt),
			Vector2(-16.5, -7.8 + crouch_y),
			Vector2(-10.0, -9.5 + crouch_y),
		])
		draw_colored_polygon(plume_outer, tail_tip)
		# Warm golden band along lower curve of tail
		var tail_gold: PackedVector2Array = PackedVector2Array([
			Vector2(-13.0, -10.5 + crouch_y),
			Vector2(-22.0, -14.5 + crouch_y + pounce_tilt),
			Vector2(-22.5, -10.5 + crouch_y + pounce_tilt),
			Vector2(-16.0, -8.2 + crouch_y),
		])
		draw_colored_polygon(tail_gold, gold_mark)
		# Taupe-grey furry base of tail
		var tail_base: PackedVector2Array = PackedVector2Array([
			Vector2(-10.5, -12.5 + crouch_y),
			Vector2(-15.5, -17.0 + crouch_y + pounce_tilt),
			Vector2(-19.0, -14.5 + crouch_y + pounce_tilt),
			Vector2(-15.5, -10.0 + crouch_y),
			Vector2(-10.0, -9.5 + crouch_y),
		])
		draw_colored_polygon(tail_base, coat_dark)
		draw_polyline(plume_outer, Color(0.22, 0.20, 0.19, 0.55), 1.0, true)

	# 2. Far-side creamy legs with dark espresso paw tips
	_draw_wolf_leg(Vector2(-7.5, -8.5 + crouch_y), Vector2(-9.5 - stride, -1.0), cream_shade, ear_tip)
	_draw_wolf_leg(Vector2(5.5, -8.5 + crouch_y), Vector2(5.5 - stride, -1.0), cream_shade, ear_tip)

	# 3. Torso (warm taupe back + creamy ivory belly & haunch curve)
	var back_body: PackedVector2Array = PackedVector2Array([
		Vector2(-12.0, -12.0 + crouch_y),
		Vector2(-10.0, -17.2 + crouch_y),
		Vector2(6.5, -17.8 + crouch_y),
		Vector2(10.5, -13.0 + crouch_y),
		Vector2(9.0, -7.8 + crouch_y),
		Vector2(-9.5, -7.8 + crouch_y),
	])
	draw_colored_polygon(back_body, coat_main)
	# Creamy underbelly
	var belly: PackedVector2Array = PackedVector2Array([
		Vector2(-8.5, -11.0 + crouch_y),
		Vector2(8.5, -11.5 + crouch_y),
		Vector2(8.5, -7.2 + crouch_y),
		Vector2(-8.0, -7.2 + crouch_y),
	])
	draw_colored_polygon(belly, cream_fur)

	# 4. Near-side creamy legs with dark espresso paw tips
	_draw_wolf_leg(Vector2(-4.0, -8.5 + crouch_y), Vector2(-5.0 + stride, -1.0), cream_fur, ear_tip)
	_draw_wolf_leg(Vector2(8.0, -8.5 + crouch_y), Vector2(9.8 + stride, -1.0), cream_fur, ear_tip)

	# 5. Fluffy creamy chest ruff (signature triangular V-tuft chest fur!)
	var chest_ruff: PackedVector2Array = PackedVector2Array([
		Vector2(4.0, -16.5 + crouch_y),
		Vector2(12.5, -15.5 + crouch_y),
		Vector2(14.0, -10.5 + crouch_y),
		Vector2(10.8, -6.2 + crouch_y),
		Vector2(8.0, -9.2 + crouch_y),
		Vector2(5.2, -6.8 + crouch_y),
		Vector2(3.5, -11.5 + crouch_y),
	])
	draw_colored_polygon(chest_ruff, cream_fur)
	draw_line(Vector2(6.5, -11.5 + crouch_y), Vector2(9.5, -7.8 + crouch_y), cream_shade, 1.2)

	# Optional SKYSTEP feathered golden-cream shoulder wing crest
	if wolf_form == GameRouter.WolfForm.SKYSTEP:
		var wing_crest: PackedVector2Array = PackedVector2Array([
			Vector2(2.0, -17.0 + crouch_y),
			Vector2(-8.5, -24.5 + crouch_y + pounce_tilt),
			Vector2(-3.0, -18.5 + crouch_y),
			Vector2(-9.5, -19.0 + crouch_y + pounce_tilt),
			Vector2(3.5, -11.5 + crouch_y),
		])
		draw_colored_polygon(wing_crest, gold_mark)
		draw_line(Vector2(1.5, -16.5 + crouch_y), Vector2(-7.0, -23.0 + crouch_y + pounce_tilt), cream_fur, 1.6)

	# 6. Far ear (tall dark-tipped wolf ear with creamy inner fluff)
	_draw_wolf_ear(Vector2(12.0, -20.5 + crouch_y + pounce_tilt), Vector2(15.2, -28.0 + crouch_y + pounce_tilt), Vector2(17.5, -19.8 + crouch_y + pounce_tilt), coat_dark, ear_tip, cream_shade)

	# 7. Head: warm taupe crown + fluffy creamy cheek tufts + slender smiling muzzle
	var head_crown: PackedVector2Array = PackedVector2Array([
		Vector2(7.0, -20.0 + crouch_y + pounce_tilt),
		Vector2(12.5, -22.2 + crouch_y + pounce_tilt),
		Vector2(18.5, -20.5 + crouch_y + pounce_tilt),
		Vector2(24.0, -15.5 + crouch_y + pounce_tilt),
		Vector2(22.5, -11.8 + crouch_y + pounce_tilt),
		Vector2(10.0, -11.5 + crouch_y + pounce_tilt),
		Vector2(6.0, -15.2 + crouch_y + pounce_tilt),
	])
	draw_colored_polygon(head_crown, coat_main)

	# Fluffy creamy cheek & lower muzzle
	var cheek_muzzle: PackedVector2Array = PackedVector2Array([
		Vector2(5.5, -15.0 + crouch_y + pounce_tilt),
		Vector2(11.5, -16.5 + crouch_y + pounce_tilt),
		Vector2(17.5, -15.8 + crouch_y + pounce_tilt),
		Vector2(23.8, -14.8 + crouch_y + pounce_tilt),
		Vector2(22.2, -11.6 + crouch_y + pounce_tilt),
		Vector2(13.0, -10.8 + crouch_y + pounce_tilt),
		Vector2(7.5, -12.0 + crouch_y + pounce_tilt),
	])
	draw_colored_polygon(cheek_muzzle, cream_fur)

	# 8. Signature Golden S-Curved Forehead Blaze!
	var blaze: PackedVector2Array = PackedVector2Array([
		Vector2(13.2, -22.0 + crouch_y + pounce_tilt),
		Vector2(15.6, -21.5 + crouch_y + pounce_tilt),
		Vector2(16.8, -19.2 + crouch_y + pounce_tilt),
		Vector2(18.4, -17.6 + crouch_y + pounce_tilt),
		Vector2(16.4, -17.8 + crouch_y + pounce_tilt),
		Vector2(14.8, -19.8 + crouch_y + pounce_tilt),
	])
	draw_colored_polygon(blaze, gold_mark)

	# 9. Near ear (swept slightly back on SKYSTEP; classic upright dark-tipped ear otherwise)
	if wolf_form == GameRouter.WolfForm.SKYSTEP:
		_draw_wolf_ear(Vector2(7.5, -19.8 + crouch_y + pounce_tilt), Vector2(4.5, -28.0 + crouch_y + pounce_tilt), Vector2(13.0, -20.5 + crouch_y + pounce_tilt), coat_main, gold_mark, cream_fur)
	else:
		_draw_wolf_ear(Vector2(7.8, -19.8 + crouch_y + pounce_tilt), Vector2(9.8, -28.2 + crouch_y + pounce_tilt), Vector2(13.8, -20.2 + crouch_y + pounce_tilt), coat_main, ear_tip, cream_fur)

	# 10. Expressive warm golden-amber eye with dark eyeline + bright catchlight, shiny black nose & gentle smile
	var eye_c: Vector2 = Vector2(16.5, -16.8 + crouch_y + pounce_tilt)
	draw_circle(eye_c, 2.3, ear_tip)
	draw_circle(eye_c + Vector2(0.2, 0.1), 1.7, eye_iris)
	draw_circle(eye_c + Vector2(0.4, 0.1), 0.9, ear_tip)
	draw_circle(eye_c + Vector2(-0.5, -0.6), 0.65, Color(1.0, 1.0, 1.0, 1.0))
	draw_line(eye_c + Vector2(-2.2, -1.5), eye_c + Vector2(1.8, -2.1), ear_tip, 1.2)

	# Shiny black button nose & subtle warm smile line
	draw_circle(Vector2(23.5, -14.8 + crouch_y + pounce_tilt), 1.7, ear_tip)
	draw_circle(Vector2(23.1, -15.3 + crouch_y + pounce_tilt), 0.5, Color(0.85, 0.88, 0.92, 0.85))
	draw_line(Vector2(18.0, -12.8 + crouch_y + pounce_tilt), Vector2(21.6, -13.2 + crouch_y + pounce_tilt), Color(0.24, 0.20, 0.18, 0.85), 1.0)

	# Dig-In snow claw spray cue
	if is_digging_in and is_grounded:
		draw_rect(Rect2(Vector2(11.0, -4.0), Vector2(4.0, 4.0)), Color(0.95, 0.98, 1.0, 0.88))
		draw_rect(Rect2(Vector2(16.0, -7.0), Vector2(3.0, 3.0)), Color(0.95, 0.98, 1.0, 0.68))


func _draw_wolf_leg(hip: Vector2, paw: Vector2, leg_col: Color, claw_col: Color) -> void:
	draw_line(hip, paw, leg_col, 3.2)
	draw_circle(paw + Vector2(1.0, 0.5), 1.8, leg_col)
	draw_rect(Rect2(paw + Vector2(1.4, -0.2), Vector2(1.8, 1.6)), claw_col)


func _draw_wolf_ear(base_l: Vector2, tip: Vector2, base_r: Vector2, outer_col: Color, tip_col: Color, inner_col: Color) -> void:
	var outer: PackedVector2Array = PackedVector2Array([base_l, tip, base_r])
	draw_colored_polygon(outer, outer_col)
	var mid_l: Vector2 = base_l.lerp(tip, 0.58)
	var mid_r: Vector2 = base_r.lerp(tip, 0.58)
	draw_colored_polygon(PackedVector2Array([mid_l, tip, mid_r]), tip_col)
	var in_l: Vector2 = base_l.lerp(base_r, 0.24)
	var in_r: Vector2 = base_l.lerp(base_r, 0.76)
	var in_tip: Vector2 = tip.lerp((base_l + base_r) * 0.5, 0.34)
	draw_colored_polygon(PackedVector2Array([in_l, in_tip, in_r]), inner_col)
