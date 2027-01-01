class_name OverworldMapCanvas
extends Node2D

const WOLF_IDLE_TEX_PATH: String = "res://assets/sprites/wolf_anim/serenity_idle.png"
const WOLF_RUN_TEX_PATHS: Array[String] = [
	"res://assets/sprites/wolf_anim/serenity_run_1.png",
	"res://assets/sprites/wolf_anim/serenity_run_2.png",
	"res://assets/sprites/serenity_wolf_hd.png",
	"res://assets/sprites/wolf_anim/serenity_run_4.png",
]
const ICON_DIR: String = "res://assets/sprites/overworld_icons/"
const REACH_ICON_FILES: Array[String] = [
	"",
	"reach_01_susitna.png",
	"reach_02_alaska_range.png",
	"reach_03_ophir.png",
	"reach_04_ruby.png",
	"reach_05_yukon.png",
	"reach_06_ghost_town.png",
	"reach_07_bluffs.png",
	"reach_08_norton_sound.png",
	"reach_09_bering.png",
]
const ROMAN_NUMERALS: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"]

var overview_mode: bool = false
var world_data: Dictionary = {}
var unlocked_nodes: Dictionary = {}
var cleared_nodes: Array[String] = []
var selected_node_id: String = ""
var selected_reach_id: String = ""
var cursor_pos: Vector2 = Vector2.ZERO
var cursor_is_moving: bool = false
var cursor_facing: int = 1
var pulse_time: float = 0.0

var _wolf_idle_tex: Texture2D = null
var _wolf_run_tex: Array[Texture2D] = []
var _icons: Dictionary = {}
var _assets_loaded: bool = false


func _load_optional(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


func _ensure_assets() -> void:
	if _assets_loaded:
		return
	_assets_loaded = true
	_wolf_idle_tex = _load_optional(WOLF_IDLE_TEX_PATH)
	_wolf_run_tex.clear()
	for rp: String in WOLF_RUN_TEX_PATHS:
		var t: Texture2D = _load_optional(rp)
		if t != null:
			_wolf_run_tex.append(t)
	if _wolf_idle_tex == null and not _wolf_run_tex.is_empty():
		_wolf_idle_tex = _wolf_run_tex[0]

	var all_icon_names: Array[String] = [
		"landmark_anchorage.png",
		"landmark_nome.png",
		"node_lantern_unlit.png",
		"node_lantern_lit.png",
		"node_boss_den.png",
		"node_survey_star.png",
		"node_trail_gate.png",
	]
	for rf: String in REACH_ICON_FILES:
		if not rf.is_empty():
			all_icon_names.append(rf)
	for fn: String in all_icon_names:
		var tex: Texture2D = _load_optional(ICON_DIR + fn)
		if tex != null:
			_icons[fn] = tex


func _draw() -> void:
	_ensure_assets()
	if overview_mode:
		_draw_alaska_overview()
	else:
		_draw_reach_detail()


func _draw_icon(fn: String, pos: Vector2, draw_size: float, tint: Color = Color.WHITE, y_offset: float = 0.0) -> bool:
	if not _icons.has(fn):
		return false
	var tex: Texture2D = _icons[fn] as Texture2D
	if tex == null:
		return false
	var rect: Rect2 = Rect2(pos + Vector2(-draw_size * 0.5, -draw_size * 0.5 + y_offset), Vector2(draw_size, draw_size))
	draw_texture_rect(tex, rect, false, tint)
	return true


func _draw_parchment_text(font: Font, center_pos: Vector2, text: String, font_size: int, ink_col: Color, width: float = 112.0, italic_flourish: bool = false) -> void:
	if font == null or text.is_empty():
		return
	var base: Vector2 = Vector2(center_pos.x - width * 0.5, center_pos.y)
	var halo_col: Color = Color(0.96, 0.91, 0.79, 0.90)
	for off: Vector2 in [
		Vector2(-1.4, 0.0), Vector2(1.4, 0.0), Vector2(0.0, -1.4), Vector2(0.0, 1.4),
		Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0),
	]:
		draw_string(font, base + off, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, halo_col)
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_CENTER, width, font_size, ink_col)
	if italic_flourish:
		var tw: float = minf(width - 8.0, font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size).x)
		var y_line: float = center_pos.y + 2.5
		draw_line(Vector2(center_pos.x - tw * 0.52, y_line), Vector2(center_pos.x + tw * 0.52, y_line), Color(ink_col.r, ink_col.g, ink_col.b, 0.55), 1.0, true)


func _sample_organic_trail(a: Vector2, b: Vector2, bend: float, seed: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	var diff: Vector2 = b - a
	var dist: float = maxf(1.0, diff.length())
	var perp: Vector2 = Vector2(-diff.y, diff.x) / dist
	var ctrl: Vector2 = (a + b) * 0.5 + perp * bend
	var steps: int = clampi(int(dist / 7.0), 10, 32)
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var u: float = 1.0 - t
		var pt: Vector2 = (u * u) * a + (2.0 * u * t) * ctrl + (t * t) * b
		var env: float = sin(t * PI)
		var wobble: float = sin(t * PI * 3.0 + seed) * 2.2 * env
		pts.append(pt + perp * wobble)
	return pts


func _draw_tolkien_trail(a: Vector2, b: Vector2, is_open: bool, ink_col: Color, bend: float, seed: float) -> void:
	var pts: PackedVector2Array = _sample_organic_trail(a, b, bend, seed)
	if pts.size() < 2:
		return

	var cum: PackedFloat32Array = PackedFloat32Array()
	cum.append(0.0)
	var total_len: float = 0.0
	for i: int in range(1, pts.size()):
		total_len += pts[i].distance_to(pts[i - 1])
		cum.append(total_len)

	var trim: float = minf(15.0, total_len * 0.24)
	if total_len <= trim * 2.0 + 4.0:
		return

	if is_open:
		var trimmed_pts: PackedVector2Array = PackedVector2Array()
		var s_len: float = trim
		while s_len <= total_len - trim:
			trimmed_pts.append(_point_at_dist(pts, cum, s_len))
			s_len += 5.0
		trimmed_pts.append(_point_at_dist(pts, cum, total_len - trim))
		if trimmed_pts.size() >= 2:
			draw_polyline(trimmed_pts, Color(0.96, 0.91, 0.79, 0.58), 4.8, true)

		var d: float = trim
		var idx: int = 0
		while d < total_len - trim - 2.0:
			var dash_len: float = 7.5 if (idx % 2 == 0) else 3.2
			var d_end: float = minf(d + dash_len, total_len - trim)
			var p0: Vector2 = _point_at_dist(pts, cum, d)
			var p1: Vector2 = _point_at_dist(pts, cum, d_end)
			draw_line(p0, p1, Color(0.18, 0.11, 0.06, 0.42), 3.1, true)
			draw_line(p0, p1, ink_col, 2.0, true)
			d = d_end + 4.2
			idx += 1
	else:
		var d: float = trim
		while d <= total_len - trim:
			var p: Vector2 = _point_at_dist(pts, cum, d)
			draw_circle(p, 2.0, Color(0.95, 0.90, 0.78, 0.65))
			draw_circle(p, 1.35, Color(ink_col.r, ink_col.g, ink_col.b, 0.78))
			d += 7.5


func _point_at_dist(pts: PackedVector2Array, cum: PackedFloat32Array, target_d: float) -> Vector2:
	for i: int in range(1, cum.size()):
		if cum[i] >= target_d:
			var seg: float = maxf(0.001, cum[i] - cum[i - 1])
			var t: float = clampf((target_d - cum[i - 1]) / seg, 0.0, 1.0)
			return pts[i - 1].lerp(pts[i], t)
	return pts[pts.size() - 1]


func _draw_compass_selection(pos: Vector2, radius: float = 18.5) -> void:
	var r: float = radius + sin(pulse_time * 4.2) * 1.8
	var ink_red: Color = Color(0.68, 0.16, 0.11, 0.90)
	var gold_col: Color = Color(0.86, 0.62, 0.18, 0.85)
	draw_arc(pos, r - 2.0, 0.0, TAU, 28, Color(0.96, 0.90, 0.78, 0.65), 2.4, true)
	draw_arc(pos, r - 2.0, 0.0, TAU, 28, ink_red, 1.3, true)
	for i: int in range(4):
		var ang: float = float(i) * (PI * 0.5)
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		var perp: Vector2 = Vector2(-dir.y, dir.x)
		var tip: Vector2 = pos + dir * (r + 4.5)
		var base_l: Vector2 = pos + dir * (r - 3.0) + perp * 2.4
		var base_r: Vector2 = pos + dir * (r - 3.0) - perp * 2.4
		draw_colored_polygon(PackedVector2Array([base_l, tip, base_r]), ink_red if i % 2 == 0 else gold_col)


func _draw_reach_detail() -> void:
	if world_data.is_empty():
		return

	var font: Font = ThemeDB.fallback_font
	var reach_num: int = int(world_data.get("number", 1))

	if reach_num == 1:
		_draw_home_village(Vector2(588.0, 264.0), font)
	elif reach_num == 9:
		_draw_medicine_horizon(Vector2(76.0, 128.0), font)

	var pos_by_id: Dictionary = {}
	for node_variant: Variant in (world_data.get("nodes", []) as Array):
		var nd: Dictionary = node_variant as Dictionary
		var p: Array = nd.get("pos", [0, 0]) as Array
		pos_by_id[str(nd.get("id", ""))] = Vector2(float(p[0]), float(p[1]))

	var edge_idx: int = 0
	for edge_variant: Variant in (world_data.get("edges", []) as Array):
		var edge: Dictionary = edge_variant as Dictionary
		var from_id: String = str(edge.get("from", ""))
		var to_id: String = str(edge.get("to", ""))
		if not pos_by_id.has(from_id) or not pos_by_id.has(to_id):
			continue
		var a: Vector2 = pos_by_id[from_id] as Vector2
		var b: Vector2 = pos_by_id[to_id] as Vector2
		var is_open: bool = SaveManager.is_edge_unlocked(edge, cleared_nodes)
		var bend: float = 11.0 if (edge_idx % 2 == 0) else -10.0
		var trail_ink: Color = Color(0.68, 0.18, 0.12, 0.94) if is_open else Color(0.36, 0.26, 0.18, 0.85)
		_draw_tolkien_trail(a, b, is_open, trail_ink, bend, float(edge_idx) * 1.7 + float(reach_num))
		edge_idx += 1

	for node_variant: Variant in (world_data.get("nodes", []) as Array):
		var nd: Dictionary = node_variant as Dictionary
		var nid: String = str(nd.get("id", ""))
		var label: String = str(nd.get("label", nid))
		var pos: Vector2 = pos_by_id[nid] as Vector2
		var kind: String = str(nd.get("kind", "level"))
		var is_wip: bool = bool(nd.get("wip", false))
		var is_cleared: bool = cleared_nodes.has(nid)
		var is_unlocked: bool = unlocked_nodes.has(nid)
		var is_selected: bool = (nid == selected_node_id)

		if is_selected:
			_draw_compass_selection(pos, 18.0)

		if kind == "gate":
			_draw_icon_signpost_gate(pos, is_unlocked)
		elif is_wip:
			_draw_icon_survey_star(pos, is_unlocked)
		elif kind == "boss":
			_draw_icon_boss_den(pos, is_unlocked, is_cleared)
		else:
			_draw_icon_waystation_lantern(pos, is_unlocked, is_cleared)

		var lbl_ink: Color = Color(0.20, 0.12, 0.06, 0.98)
		if kind == "boss":
			lbl_ink = Color(0.54, 0.12, 0.09, 0.98)
		elif is_wip:
			lbl_ink = Color(0.36, 0.27, 0.18, 0.90)
		_draw_parchment_text(font, pos + Vector2(0.0, 24.0), label, 10, lbl_ink, 114.0, kind == "boss")

	_draw_wolf_marker(cursor_pos)


func _draw_alaska_overview() -> void:
	var font: Font = ThemeDB.fallback_font
	var reach_pos: Dictionary = {}
	for rid: String in GameCatalog.world_order:
		var r: Dictionary = GameCatalog.get_reach(rid)
		var p: Array = r.get("overview_pos", [320, 180]) as Array
		reach_pos[rid] = Vector2(float(p[0]), float(p[1]))

	var trail_links: Array = [
		["r1_susitna", "r2_alaska_range", "trunk", -10.0],
		["r2_alaska_range", "r3_ophir_fork", "trunk", 9.0],
		["r3_ophir_fork", "r4_north_highlands", "north", -12.0],
		["r4_north_highlands", "r5_north_yukon", "north", -8.0],
		["r5_north_yukon", "r8_norton_sound", "north", -9.0],
		["r3_ophir_fork", "r6_south_ghost", "south", 11.0],
		["r6_south_ghost", "r7_south_yukon", "south", 10.0],
		["r7_south_yukon", "r8_norton_sound", "south", 8.0],
		["r8_norton_sound", "r9_bering_sprint", "coast", -10.0],
	]

	if reach_pos.has("r1_susitna"):
		_draw_tolkien_trail(Vector2(478.0, 286.0), reach_pos["r1_susitna"] as Vector2, true, Color(0.68, 0.18, 0.12, 0.88), -6.0, 0.3)
	if reach_pos.has("r9_bering_sprint"):
		var r9_open: bool = SaveManager.is_reach_unlocked(GameCatalog.get_reach("r9_bering_sprint"), cleared_nodes)
		_draw_tolkien_trail(reach_pos["r9_bering_sprint"] as Vector2, Vector2(98.0, 114.0), r9_open, Color(0.72, 0.24, 0.12, 0.90), -6.0, 9.1)

	var l_idx: int = 0
	for link_v: Variant in trail_links:
		var link: Array = link_v as Array
		var a_id: String = str(link[0])
		var b_id: String = str(link[1])
		var route: String = str(link[2])
		var bend: float = float(link[3])
		if not reach_pos.has(a_id) or not reach_pos.has(b_id):
			continue
		var a: Vector2 = reach_pos[a_id] as Vector2
		var b: Vector2 = reach_pos[b_id] as Vector2
		var target_open: bool = SaveManager.is_reach_unlocked(GameCatalog.get_reach(b_id), cleared_nodes)
		var ink_col: Color = Color(0.68, 0.18, 0.12, 0.94)
		if route == "north":
			ink_col = Color(0.12, 0.38, 0.56, 0.94) if target_open else Color(0.24, 0.38, 0.48, 0.82)
		elif route == "south":
			ink_col = Color(0.16, 0.44, 0.24, 0.94) if target_open else Color(0.25, 0.38, 0.28, 0.82)
		elif route == "coast":
			ink_col = Color(0.70, 0.28, 0.12, 0.94) if target_open else Color(0.44, 0.28, 0.20, 0.82)
		elif not target_open:
			ink_col = Color(0.40, 0.28, 0.20, 0.82)

		_draw_tolkien_trail(a, b, target_open, ink_col, bend, float(l_idx) * 2.1)
		l_idx += 1

	_draw_home_village(Vector2(478.0, 286.0), font)
	_draw_medicine_horizon(Vector2(98.0, 114.0), font)

	_draw_parchment_text(font, Vector2(354.0, 74.0), "~ NORTHERN ROUTE ~", 10, Color(0.11, 0.34, 0.52, 0.96), 146.0, true)
	_draw_parchment_text(font, Vector2(284.0, 266.0), "~ SOUTHERN ROUTE ~", 10, Color(0.14, 0.40, 0.22, 0.96), 146.0, true)

	for rid: String in GameCatalog.world_order:
		var r: Dictionary = GameCatalog.get_reach(rid)
		var pos: Vector2 = reach_pos[rid] as Vector2
		var num: int = int(r.get("number", 1))
		var route: String = str(r.get("route", "trunk"))
		var is_open: bool = SaveManager.is_reach_unlocked(r, cleared_nodes)
		var is_sel: bool = (rid == selected_reach_id)

		if is_sel:
			_draw_compass_selection(pos, 18.0)

		var wash_col: Color = Color(0.76, 0.66, 0.50, 0.25)
		var accent_ink: Color = Color(0.32, 0.24, 0.16, 0.92)
		if is_open:
			if route == "north":
				wash_col = Color(0.30, 0.66, 0.84, 0.24)
				accent_ink = Color(0.12, 0.36, 0.54, 0.98)
			elif route == "south":
				wash_col = Color(0.32, 0.68, 0.38, 0.24)
				accent_ink = Color(0.14, 0.42, 0.22, 0.98)
			elif route == "coast":
				wash_col = Color(0.88, 0.52, 0.22, 0.26)
				accent_ink = Color(0.62, 0.24, 0.10, 0.98)
			else:
				wash_col = Color(0.86, 0.38, 0.24, 0.24)
				accent_ink = Color(0.58, 0.16, 0.11, 0.98)

		_draw_reach_landmark_icon(pos, num, is_open, wash_col)

		if font != null:
			var roman: String = ROMAN_NUMERALS[num] if (num >= 1 and num < ROMAN_NUMERALS.size()) else str(num)
			var short_name: String = str(r.get("name", rid)).split(":")[0]
			if short_name.begins_with("North Route") or short_name.begins_with("South Route"):
				var parts: PackedStringArray = str(r.get("name", rid)).split(": ")
				if parts.size() > 1:
					short_name = parts[1]
			short_name = short_name.replace(" & Rainy Pass", "").replace(" — Nome", "").replace(" (Fork)", "")
			var full_lbl: String = "%s. %s" % [roman, short_name]
			var lbl_col: Color = accent_ink if is_open else Color(0.32, 0.24, 0.16, 0.88)
			_draw_parchment_text(font, pos + Vector2(0.0, 23.5), full_lbl, 9, lbl_col, 120.0, false)

	if reach_pos.has(selected_reach_id):
		_draw_wolf_marker(reach_pos[selected_reach_id] as Vector2)


func _draw_reach_landmark_icon(pos: Vector2, num: int, is_open: bool, wash_col: Color) -> void:
	# Soft translucent parchment halo so delicate Tolkien ink stands out cleanly over mountains
	draw_circle(pos, 15.0, Color(0.96, 0.91, 0.80, 0.62))
	draw_circle(pos, 12.5, wash_col)

	var tint: Color = Color.WHITE if is_open else Color(0.76, 0.71, 0.64, 0.80)
	var fn: String = REACH_ICON_FILES[num] if (num >= 1 and num < REACH_ICON_FILES.size()) else ""
	if not fn.is_empty() and _draw_icon(fn, pos, 32.0, tint, -1.0):
		return

	draw_circle(pos, 7.0, Color(0.45, 0.35, 0.25, 0.9))


func _draw_icon_waystation_lantern(pos: Vector2, is_unlocked: bool, is_cleared: bool) -> void:
	draw_circle(pos, 14.5, Color(0.96, 0.91, 0.80, 0.64))
	if is_cleared:
		var fl: float = sin(pulse_time * 5.0) * 1.2
		draw_circle(pos + Vector2(3.0, -2.0), 14.5 + fl, Color(1.0, 0.78, 0.24, 0.26))
	elif is_unlocked:
		draw_circle(pos, 11.5, Color(0.24, 0.56, 0.72, 0.18))

	var fn: String = "node_lantern_lit.png" if is_cleared else "node_lantern_unlit.png"
	var tint: Color = Color.WHITE if is_unlocked else Color(0.72, 0.68, 0.62, 0.76)
	if _draw_icon(fn, pos, 31.0, tint, -1.0):
		return
	draw_circle(pos, 6.0, Color(0.86, 0.64, 0.20, 1.0))


func _draw_icon_boss_den(pos: Vector2, is_unlocked: bool, is_cleared: bool) -> void:
	draw_circle(pos, 16.0, Color(0.96, 0.90, 0.78, 0.68))
	var aura: Color = Color(0.92, 0.70, 0.22, 0.26) if is_cleared else (Color(0.76, 0.18, 0.14, 0.24) if is_unlocked else Color(0.45, 0.38, 0.32, 0.18))
	draw_circle(pos, 13.5, aura)
	var tint: Color = Color.WHITE if is_unlocked else Color(0.74, 0.70, 0.64, 0.78)
	if _draw_icon("node_boss_den.png", pos, 35.0, tint, -2.0):
		return
	draw_circle(pos, 8.0, Color(0.74, 0.16, 0.14, 1.0))


func _draw_icon_survey_star(pos: Vector2, is_unlocked: bool) -> void:
	draw_circle(pos, 11.5, Color(0.96, 0.91, 0.80, 0.62))
	var tint: Color = Color.WHITE if is_unlocked else Color(0.78, 0.73, 0.66, 0.82)
	if _draw_icon("node_survey_star.png", pos, 24.0, tint, 0.0):
		return
	draw_circle(pos, 5.0, Color(0.45, 0.38, 0.30, 0.85))


func _draw_icon_signpost_gate(pos: Vector2, is_unlocked: bool) -> void:
	draw_circle(pos, 14.5, Color(0.96, 0.91, 0.80, 0.66))
	var tint: Color = Color.WHITE if is_unlocked else Color(0.74, 0.69, 0.62, 0.78)
	if _draw_icon("node_trail_gate.png", pos, 31.0, tint, -1.0):
		return
	draw_circle(pos, 7.0, Color(0.84, 0.58, 0.22, 1.0))


func _draw_wolf_marker(anchor_pos: Vector2) -> void:
	var bob: float = sin(pulse_time * 4.8) * 1.4
	var wp: Vector2 = anchor_pos + Vector2(0.0, -14.0 + bob)
	var tex: Texture2D = _wolf_idle_tex
	if cursor_is_moving and not _wolf_run_tex.is_empty():
		var idx: int = posmod(int(floorf(pulse_time * 12.0)), _wolf_run_tex.size())
		tex = _wolf_run_tex[idx]

	if tex != null:
		draw_set_transform(anchor_pos + Vector2(0.0, -12.0), 0.0, Vector2(1.2, 0.28))
		draw_circle(Vector2.ZERO, 10.5, Color(0.18, 0.12, 0.07, 0.34))
		var face: float = float(cursor_facing) if cursor_is_moving else 1.0
		draw_set_transform(wp, 0.0, Vector2(face, 1.0))
		var tex_size: Vector2 = tex.get_size()
		var aspect: float = tex_size.y / maxf(1.0, tex_size.x)
		var draw_w: float = 38.0
		var draw_h: float = draw_w * aspect
		draw_texture_rect(tex, Rect2(Vector2(-draw_w * 0.5, -draw_h + 3.0), Vector2(draw_w, draw_h)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	draw_circle(wp, 6.0, Color(0.58, 0.55, 0.51, 1.0))


func _draw_home_village(pos: Vector2, font: Font) -> void:
	draw_circle(pos, 16.5, Color(0.96, 0.91, 0.80, 0.68))
	if not _draw_icon("landmark_anchorage.png", pos, 36.0, Color.WHITE, -2.0):
		draw_circle(pos, 8.0, Color(0.68, 0.22, 0.15, 1.0))
	_draw_parchment_text(font, pos + Vector2(0.0, 20.0), "Anchorage", 10, Color(0.24, 0.14, 0.06, 0.98), 80.0, true)


func _draw_medicine_horizon(pos: Vector2, font: Font) -> void:
	var glow: float = 16.0 + sin(pulse_time * 3.0) * 1.5
	draw_circle(pos, glow, Color(0.84, 0.22, 0.16, 0.18))
	draw_circle(pos, 15.0, Color(0.97, 0.92, 0.81, 0.72))
	if not _draw_icon("landmark_nome.png", pos, 35.0, Color.WHITE, -2.0):
		draw_circle(pos, 8.0, Color(0.80, 0.16, 0.16, 1.0))
	_draw_parchment_text(font, pos + Vector2(0.0, 21.0), "Nome", 10, Color(0.58, 0.12, 0.10, 0.98), 64.0, true)
