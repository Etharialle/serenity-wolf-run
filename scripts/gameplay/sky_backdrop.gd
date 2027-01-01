class_name SkyBackdrop
extends Control

var biome_id: String = "tundra"
var base_color: Color = Color(0.76, 0.86, 0.95, 1.0)
var cavern_mode: bool = false
var _time: float = 0.0


func configure(id: String, clear_col: Color) -> void:
	biome_id = id
	base_color = clear_col
	cavern_mode = false
	queue_redraw()


func set_cavern_mode(enabled: bool) -> void:
	if cavern_mode != enabled:
		cavern_mode = enabled
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x if size.x > 0.0 else 640.0
	var h: float = size.y if size.y > 0.0 else 360.0
	var bands: int = 24

	if cavern_mode:
		# Subterranean Arctic Ice Cavern backdrop (Mario underground vault feel!)
		var top_c: Color = Color(0.05, 0.08, 0.16, 1.0)
		var bot_c: Color = Color(0.10, 0.18, 0.30, 1.0)
		for i: int in range(bands):
			var t0: float = float(i) / float(bands)
			draw_rect(Rect2(Vector2(0.0, t0 * h), Vector2(w, h / float(bands) + 1.0)), top_c.lerp(bot_c, t0))
		# Distant stone cavern arches & hanging icicle stalactites
		for cx: int in range(24, int(w), 64):
			var stal_h: float = 28.0 + float((cx * 11) % 30)
			var stal: PackedVector2Array = PackedVector2Array([
				Vector2(float(cx) - 10.0, 26.0),
				Vector2(float(cx) + 10.0, 26.0),
				Vector2(float(cx), 26.0 + stal_h),
			])
			draw_colored_polygon(stal, Color(0.24, 0.56, 0.78, 0.42))
		# Bioluminescent ice crystal clusters along background walls
		for i: int in range(10):
			var gx: float = fmod(float(i * 73 + 40), w - 40.0) + 20.0
			var gy: float = 110.0 + fmod(float(i * 47), 160.0)
			var glow: float = 0.25 + 0.15 * sin(_time * 2.0 + float(i))
			draw_circle(Vector2(gx, gy), 12.0, Color(0.28, 0.88, 1.0, glow * 0.45))
			draw_rect(Rect2(Vector2(gx - 2.0, gy - 5.0), Vector2(4.0, 10.0)), Color(0.58, 0.95, 1.0, glow + 0.3))
		return

	if biome_id == "pine_forest_stub":
		# Boreal misty forest dawn gradient + diagonal golden sunbeams
		var top_col: Color = Color(0.24, 0.44, 0.38, 1.0)
		var mid_col: Color = Color(0.48, 0.68, 0.56, 1.0)
		var bot_col: Color = Color(0.78, 0.87, 0.72, 1.0)
		for i: int in range(bands):
			var t0: float = float(i) / float(bands)
			var c: Color = top_col.lerp(mid_col, t0 * 2.0) if t0 < 0.5 else mid_col.lerp(bot_col, (t0 - 0.5) * 2.0)
			var y0: float = t0 * h
			draw_rect(Rect2(Vector2(0.0, y0), Vector2(w, h / float(bands) + 1.0)), c)
		# Soft diagonal sunbeams
		for b: int in range(4):
			var bx: float = 95.0 + float(b) * 145.0 + sin(_time * 0.4 + float(b)) * 8.0
			var beam: PackedVector2Array = PackedVector2Array([
				Vector2(bx, 0.0),
				Vector2(bx + 42.0, 0.0),
				Vector2(bx - 55.0, h),
				Vector2(bx - 105.0, h),
			])
			draw_colored_polygon(beam, Color(1.0, 0.96, 0.78, 0.075))
	else:
		# Arctic twilight aurora sky (Balto Serum Run winter atmosphere)
		var top_col: Color = Color(0.11, 0.20, 0.36, 1.0)
		var mid_col: Color = Color(0.32, 0.50, 0.70, 1.0)
		var bot_col: Color = Color(0.78, 0.88, 0.96, 1.0)
		for i: int in range(bands):
			var t0: float = float(i) / float(bands)
			var c: Color = top_col.lerp(mid_col, t0 * 2.0) if t0 < 0.5 else mid_col.lerp(bot_col, (t0 - 0.5) * 2.0)
			var y0: float = t0 * h
			draw_rect(Rect2(Vector2(0.0, y0), Vector2(w, h / float(bands) + 1.0)), c)

		# Pale arctic winter moon with halo
		var moon_pos: Vector2 = Vector2(w * 0.80, 62.0)
		draw_circle(moon_pos, 32.0, Color(0.88, 0.95, 1.0, 0.12))
		draw_circle(moon_pos, 18.0, Color(0.95, 0.98, 1.0, 0.22))
		draw_circle(moon_pos, 11.5, Color(0.97, 0.98, 0.94, 0.92))

		# Twinkling high-altitude winter stars
		for s: int in range(22):
			var sx: float = fmod(float(s * 97 + 29), w - 20.0) + 10.0
			var sy: float = fmod(float(s * 53 + 17), 115.0) + 26.0
			var tw: float = 0.35 + 0.55 * (0.5 + 0.5 * sin(_time * 2.2 + float(s) * 1.7))
			draw_rect(Rect2(Vector2(sx, sy), Vector2(2.0, 2.0)), Color(0.95, 0.98, 1.0, tw))

		# Shimmering Aurora Borealis ribbons
		var ribbon_pts_a: PackedVector2Array = PackedVector2Array()
		var ribbon_pts_b: PackedVector2Array = PackedVector2Array()
		var segs: int = 24
		for i: int in range(segs + 1):
			var rx: float = float(i) / float(segs) * w
			var wave: float = sin(rx * 0.012 + _time * 0.7) * 14.0 + cos(rx * 0.025 - _time * 0.45) * 7.0
			ribbon_pts_a.append(Vector2(rx, 68.0 + wave))
			ribbon_pts_b.append(Vector2(rx, 92.0 + wave * 0.8 + sin(rx * 0.018 + _time * 0.5) * 6.0))
		for i: int in range(segs):
			var quad: PackedVector2Array = PackedVector2Array([
				ribbon_pts_a[i],
				ribbon_pts_a[i + 1],
				ribbon_pts_b[i + 1],
				ribbon_pts_b[i],
			])
			var pulse: float = 0.09 + 0.05 * sin(_time * 1.1 + float(i) * 0.4)
			draw_colored_polygon(quad, Color(0.32, 0.95, 0.76, pulse))
			draw_line(ribbon_pts_a[i], ribbon_pts_a[i + 1], Color(0.55, 1.0, 0.88, pulse * 2.2), 2.0)
