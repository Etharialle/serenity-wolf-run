class_name SkyBackdrop
extends Control

const BG_TUNDRA_PATH: String = "res://assets/sprites/bg_tundra_anime.png"
const BG_PINE_PATH: String = "res://assets/sprites/bg_pine_anime.png"
const BG_TUNDRA_PANO_PATH: String = "res://assets/sprites/bg_tundra_pano.png"
const BG_PINE_PANO_PATH: String = "res://assets/sprites/bg_pine_pano.png"

var biome_id: String = "tundra"
var base_color: Color = Color(0.76, 0.86, 0.95, 1.0)
var wind_force_x: float = 0.0
var cavern_mode: bool = false
var _time: float = 0.0
var _camera_x: float = 0.0
var _tundra_tex: Texture2D = null
var _pine_tex: Texture2D = null
var _tex_loaded: bool = false


func _ensure_textures() -> void:
	if _tex_loaded:
		return
	_tex_loaded = true
	if ResourceLoader.exists(BG_TUNDRA_PANO_PATH):
		_tundra_tex = ResourceLoader.load(BG_TUNDRA_PANO_PATH) as Texture2D
	elif ResourceLoader.exists(BG_TUNDRA_PATH):
		_tundra_tex = ResourceLoader.load(BG_TUNDRA_PATH) as Texture2D

	if ResourceLoader.exists(BG_PINE_PANO_PATH):
		_pine_tex = ResourceLoader.load(BG_PINE_PANO_PATH) as Texture2D
	elif ResourceLoader.exists(BG_PINE_PATH):
		_pine_tex = ResourceLoader.load(BG_PINE_PATH) as Texture2D


func configure(id: String, clear_col: Color, wind_x: float = 0.0) -> void:
	biome_id = id
	base_color = clear_col
	wind_force_x = wind_x
	cavern_mode = false
	_camera_x = 0.0
	queue_redraw()


func set_camera_x(cam_x: float) -> void:
	_camera_x = cam_x


func set_wind_force_x(wind_x: float) -> void:
	if not is_equal_approx(wind_force_x, wind_x):
		wind_force_x = wind_x
		queue_redraw()


func set_cavern_mode(enabled: bool) -> void:
	if cavern_mode != enabled:
		cavern_mode = enabled
		queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw_scrolling_panorama(tex: Texture2D, w: float, h: float, parallax_factor: float, tint: Color = Color.WHITE) -> void:
	var tex_sz: Vector2 = tex.get_size()
	var scale_h: float = h / maxf(1.0, tex_sz.y)
	var tile_w: float = maxf(w, tex_sz.x * scale_h)
	var offset: float = fposmod(_camera_x * parallax_factor, tile_w)
	# Draw two seamless wrapped spans so the horizon glides continuously across 6,000px+ stages!
	draw_texture_rect(tex, Rect2(Vector2(-offset, 0.0), Vector2(tile_w, h)), false, tint)
	if tile_w - offset < w:
		draw_texture_rect(tex, Rect2(Vector2(tile_w - offset, 0.0), Vector2(tile_w, h)), false, tint)


func _draw() -> void:
	_ensure_textures()
	var w: float = size.x if size.x > 0.0 else 640.0
	var h: float = size.y if size.y > 0.0 else 360.0

	if cavern_mode:
		_draw_ice_cavern(w, h)
		return

	if (biome_id == "pine_forest_stub" or biome_id == "ghost_timber") and _pine_tex != null:
		var is_ghost: bool = (biome_id == "ghost_timber")
		var pine_tint: Color = Color(0.76, 0.56, 0.52, 1.0) if is_ghost else Color.WHITE
		_draw_scrolling_panorama(_pine_tex, w, h, 0.22, pine_tint)
		# Living sunbeam / twilight ember rays drifting subtly with parallax
		for b: int in range(3):
			var bx: float = fposmod(170.0 + float(b) * 210.0 - _camera_x * 0.14 + sin(_time * 0.45 + float(b)) * 10.0, w + 160.0) - 40.0
			var alpha: float = 0.055 + 0.025 * sin(_time * 0.9 + float(b) * 1.4)
			var beam: PackedVector2Array = PackedVector2Array([
				Vector2(bx, 0.0),
				Vector2(bx + 46.0, 0.0),
				Vector2(bx - 75.0, h),
				Vector2(bx - 125.0, h),
			])
			var ray_col: Color = Color(1.0, 0.62, 0.34, alpha) if is_ghost else Color(1.0, 0.96, 0.76, alpha)
			draw_colored_polygon(beam, ray_col)
		# Soft floating golden sunlit forest motes / ghost-town twilight fireflies
		for m: int in range(14):
			var mx: float = fposmod(float(m * 93) - _camera_x * 0.30 + _time * (6.0 + float(m % 3) * 3.0), w)
			var my: float = fposmod(float(m * 57) + sin(_time * 0.9 + float(m)) * 12.0, h * 0.85) + 20.0
			var ma: float = 0.26 + 0.24 * (0.5 + 0.5 * sin(_time * 1.8 + float(m)))
			var mote_col: Color = Color(1.0, 0.68, 0.32, ma) if is_ghost else Color(1.0, 0.96, 0.80, ma)
			draw_circle(Vector2(mx, my), 1.8 if is_ghost else 1.6, mote_col)
		return

	if _tundra_tex != null:
		var is_alpine: bool = (biome_id == "alpine_pass")
		var is_yukon: bool = (biome_id == "yukon_river")
		var is_bering: bool = (biome_id == "bering_coast")
		var sky_tint: Color = Color.WHITE
		if is_alpine:
			sky_tint = Color(0.74, 0.80, 0.96, 1.0)
		elif is_yukon:
			sky_tint = Color(0.84, 0.98, 0.96, 1.0)
		elif is_bering:
			sky_tint = Color(0.60, 0.64, 0.86, 1.0)
		_draw_scrolling_panorama(_tundra_tex, w, h, 0.22, sky_tint)
		# Animated Aurora Borealis shimmer veil gliding gently with camera parallax
		var ribbon_a: PackedVector2Array = PackedVector2Array()
		var ribbon_b: PackedVector2Array = PackedVector2Array()
		var segs: int = 22
		for i: int in range(segs + 1):
			var rx: float = float(i) / float(segs) * w
			var wx: float = rx + _camera_x * 0.12
			var wave: float = sin(wx * 0.011 + _time * 0.65) * 10.0 + cos(wx * 0.022 - _time * 0.4) * 5.0
			ribbon_a.append(Vector2(rx, 54.0 + wave))
			ribbon_b.append(Vector2(rx, 86.0 + wave * 0.7))
		for i: int in range(segs):
			var quad: PackedVector2Array = PackedVector2Array([
				ribbon_a[i],
				ribbon_a[i + 1],
				ribbon_b[i + 1],
				ribbon_b[i],
			])
			var pulse: float = 0.045 + 0.035 * sin(_time * 1.2 + float(i) * 0.42)
			var aurora_col: Color = Color(0.38, 0.98, 0.80, pulse)
			if is_alpine:
				aurora_col = Color(0.56, 0.78, 1.0, pulse * 1.1)
			elif is_yukon:
				aurora_col = Color(0.28, 1.0, 0.74, pulse * 1.35)
			elif is_bering:
				aurora_col = Color(0.84, 0.56, 1.0, pulse * 1.45)
			draw_colored_polygon(quad, aurora_col)
		# Soft twinkling stars scrolling slowly
		for s: int in range(16):
			var sx: float = fposmod(float(s * 103 + 31) - _camera_x * 0.06, w - 24.0) + 12.0
			var sy: float = fmod(float(s * 41 + 19), 95.0) + 18.0
			var tw: float = 0.25 + 0.55 * (0.5 + 0.5 * sin(_time * 2.4 + float(s) * 1.9))
			draw_circle(Vector2(sx, sy), 1.2, Color(0.95, 0.98, 1.0, tw))
		# Readable alpine wind streaks drifting in wind_force_x direction
		if absf(wind_force_x) > 1.0:
			var wdir: float = signf(wind_force_x)
			var speed: float = clampf(absf(wind_force_x) * 3.8, 140.0, 320.0)
			for g: int in range(10):
				var gx: float = fposmod(float(g * 87 + 19) + wdir * _time * speed - _camera_x * 0.35, w + 90.0) - 45.0
				var gy: float = 34.0 + fmod(float(g * 53 + 11), h - 68.0) + sin(_time * 2.2 + float(g)) * 4.0
				var glen: float = 28.0 + float(g % 3) * 14.0
				draw_line(
					Vector2(gx, gy),
					Vector2(gx + wdir * glen, gy + 3.5),
					Color(0.88, 0.95, 1.0, 0.22),
					1.3,
					true
				)
		return

	draw_rect(Rect2(Vector2.ZERO, Vector2(w, h)), base_color)


func _draw_ice_cavern(w: float, h: float) -> void:
	var bands: int = 32
	var top_c: Color = Color(0.05, 0.09, 0.17, 1.0)
	var mid_c: Color = Color(0.08, 0.15, 0.27, 1.0)
	var bot_c: Color = Color(0.11, 0.22, 0.36, 1.0)
	for i: int in range(bands):
		var t0: float = float(i) / float(bands)
		var c: Color = top_c.lerp(mid_c, t0 * 2.0) if t0 < 0.5 else mid_c.lerp(bot_c, (t0 - 0.5) * 2.0)
		draw_rect(Rect2(Vector2(0.0, t0 * h), Vector2(w, h / float(bands) + 1.5)), c)

	for cx: int in range(28, int(w), 58):
		var stal_h: float = 26.0 + float((cx * 13) % 34)
		var stal: PackedVector2Array = PackedVector2Array([
			Vector2(float(cx) - 9.0, 22.0),
			Vector2(float(cx) + 9.0, 22.0),
			Vector2(float(cx), 22.0 + stal_h),
		])
		draw_colored_polygon(stal, Color(0.32, 0.66, 0.88, 0.32))
		var highlight: PackedVector2Array = PackedVector2Array([
			Vector2(float(cx) - 4.0, 22.0),
			Vector2(float(cx) + 1.0, 22.0),
			Vector2(float(cx), 22.0 + stal_h * 0.85),
		])
		draw_colored_polygon(highlight, Color(0.75, 0.95, 1.0, 0.25))

	for i: int in range(10):
		var gx: float = fposmod(float(i * 73 + 42) - _camera_x * 0.18, w - 48.0) + 24.0
		var gy: float = 105.0 + fmod(float(i * 47), 165.0)
		var glow: float = 0.22 + 0.14 * sin(_time * 2.0 + float(i))
		draw_circle(Vector2(gx, gy), 18.0, Color(0.28, 0.88, 1.0, glow * 0.35))
		draw_circle(Vector2(gx, gy), 8.0, Color(0.55, 0.96, 1.0, glow * 0.55))
		var shard: PackedVector2Array = PackedVector2Array([
			Vector2(gx, gy - 8.0),
			Vector2(gx + 3.5, gy),
			Vector2(gx, gy + 7.0),
			Vector2(gx - 3.5, gy),
		])
		draw_colored_polygon(shard, Color(0.82, 0.98, 1.0, glow + 0.35))
