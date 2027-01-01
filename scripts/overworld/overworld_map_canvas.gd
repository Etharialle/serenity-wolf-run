class_name OverworldMapCanvas
extends Node2D

const WOLF_MARKER_TEX_PATH: String = "res://assets/sprites/serenity_wolf_hd.png"
const ROMAN_NUMERALS: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX"]

var overview_mode: bool = false
var world_data: Dictionary = {}
var unlocked_nodes: Dictionary = {}
var cleared_nodes: Array[String] = []
var selected_node_id: String = ""
var selected_reach_id: String = ""
var cursor_pos: Vector2 = Vector2.ZERO
var pulse_time: float = 0.0

var _wolf_tex: Texture2D = null
var _tex_checked: bool = false


func _ensure_wolf_texture() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(WOLF_MARKER_TEX_PATH):
		_wolf_tex = ResourceLoader.load(WOLF_MARKER_TEX_PATH) as Texture2D


func _draw() -> void:
	_ensure_wolf_texture()
	if overview_mode:
		_draw_alaska_overview()
	else:
		_draw_reach_detail()


func _draw_parchment_text(font: Font, center_pos: Vector2, text: String, font_size: int, ink_col: Color, width: float = 112.0, italic_flourish: bool = false) -> void:
	if font == null or text.is_empty():
		return
	var base: Vector2 = Vector2(center_pos.x - width * 0.5, center_pos.y)
	# Warm parchment vellum halo so iron-gall ink reads cleanly over mountain cross-hatching without boxy bars
	var halo_col: Color = Color(0.96, 0.91, 0.79, 0.88)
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
		# Subtle hand-drawn cartographer quill wobble (zero at endpoints so it meets landmarks cleanly)
		var env: float = sin(t * PI)
		var wobble: float = sin(t * PI * 3.0 + seed) * 2.2 * env
		pts.append(pt + perp * wobble)
	return pts


func _draw_tolkien_trail(a: Vector2, b: Vector2, is_open: bool, ink_col: Color, bend: float, seed: float) -> void:
	var pts: PackedVector2Array = _sample_organic_trail(a, b, bend, seed)
	if pts.size() < 2:
		return

	# Walk polyline at uniform arc-length intervals so dashes & dots feel genuinely hand-inked
	var cum: PackedFloat32Array = PackedFloat32Array()
	cum.append(0.0)
	var total_len: float = 0.0
	for i: int in range(1, pts.size()):
		total_len += pts[i].distance_to(pts[i - 1])
		cum.append(total_len)

	# Keep a small clearance around landmark icons at both ends
	var trim: float = minf(13.0, total_len * 0.22)
	if total_len <= trim * 2.0 + 4.0:
		return

	if is_open:
		# Soft parchment wash behind trail so inked dashes pop naturally over rivers & hatching
		var trimmed_pts: PackedVector2Array = PackedVector2Array()
		var s_len: float = trim
		while s_len <= total_len - trim:
			trimmed_pts.append(_point_at_dist(pts, cum, s_len))
			s_len += 5.0
		trimmed_pts.append(_point_at_dist(pts, cum, total_len - trim))
		if trimmed_pts.size() >= 2:
			draw_polyline(trimmed_pts, Color(0.96, 0.91, 0.79, 0.58), 4.8, true)

		# Classic Tolkien hand-inked dash-dot journey trail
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
		# Uncharted trail: delicate evenly-spaced sepia cartographer ink dots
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


func _draw_compass_selection(pos: Vector2, radius: float = 17.0) -> void:
	# Graceful Tolkien 4-point compass rose flourish breathing gently around selected landmark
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
		_draw_home_village(Vector2(590.0, 266.0), font)
	elif reach_num == 9:
		_draw_medicine_horizon(Vector2(76.0, 128.0), font)

	var pos_by_id: Dictionary = {}
	for node_variant: Variant in (world_data.get("nodes", []) as Array):
		var nd: Dictionary = node_variant as Dictionary
		var p: Array = nd.get("pos", [0, 0]) as Array
		pos_by_id[str(nd.get("id", ""))] = Vector2(float(p[0]), float(p[1]))

	# Draw organic hand-inked curved trail paths between checkpoints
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

	# Draw custom Tolkien cartography landmarks for every checkpoint (zero generic circle dots!)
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
			_draw_compass_selection(pos, 16.5)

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
		_draw_parchment_text(font, pos + Vector2(0.0, 23.0), label, 10, lbl_ink, 112.0, kind == "boss")

	_draw_wolf_marker(cursor_pos)


func _draw_alaska_overview() -> void:
	var font: Font = ThemeDB.fallback_font
	var reach_pos: Dictionary = {}
	for rid: String in GameCatalog.world_order:
		var r: Dictionary = GameCatalog.get_reach(rid)
		var p: Array = r.get("overview_pos", [320, 180]) as Array
		reach_pos[rid] = Vector2(float(p[0]), float(p[1]))

	# Full Iditarod Trail with custom organic geographic curve bends following real river valleys & passes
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

	# Also draw subtle dotted connecting spurs from Anchorage -> Reach 1 and Reach 9 -> Nome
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

	# Landmarks: Anchorage (Cook Inlet) and Nome (Seward Peninsula)
	_draw_home_village(Vector2(478.0, 286.0), font)
	_draw_medicine_horizon(Vector2(98.0, 114.0), font)

	# Hand-inked parchment route cartouches (zero dark boxes!)
	_draw_parchment_text(font, Vector2(354.0, 74.0), "~ NORTHERN ROUTE ~", 10, Color(0.11, 0.34, 0.52, 0.96), 146.0, true)
	_draw_parchment_text(font, Vector2(284.0, 266.0), "~ SOUTHERN ROUTE ~", 10, Color(0.14, 0.40, 0.22, 0.96), 146.0, true)

	# Draw all 9 Reaches with unique hand-inked Tolkien geographic landmarks + Roman numerals
	for rid: String in GameCatalog.world_order:
		var r: Dictionary = GameCatalog.get_reach(rid)
		var pos: Vector2 = reach_pos[rid] as Vector2
		var num: int = int(r.get("number", 1))
		var route: String = str(r.get("route", "trunk"))
		var is_open: bool = SaveManager.is_reach_unlocked(r, cleared_nodes)
		var is_sel: bool = (rid == selected_reach_id)

		if is_sel:
			_draw_compass_selection(pos, 16.5)

		var wash_col: Color = Color(0.76, 0.66, 0.50, 0.45)
		var accent_ink: Color = Color(0.32, 0.24, 0.16, 0.92)
		if is_open:
			if route == "north":
				wash_col = Color(0.30, 0.66, 0.84, 0.34)
				accent_ink = Color(0.12, 0.36, 0.54, 0.98)
			elif route == "south":
				wash_col = Color(0.32, 0.68, 0.38, 0.34)
				accent_ink = Color(0.14, 0.42, 0.22, 0.98)
			elif route == "coast":
				wash_col = Color(0.88, 0.52, 0.22, 0.36)
				accent_ink = Color(0.62, 0.24, 0.10, 0.98)
			else:
				wash_col = Color(0.86, 0.38, 0.24, 0.34)
				accent_ink = Color(0.58, 0.16, 0.11, 0.98)

		_draw_reach_landmark_icon(pos, num, is_open, wash_col, accent_ink)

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
			_draw_parchment_text(font, pos + Vector2(0.0, 22.0), full_lbl, 9, lbl_col, 120.0, false)

	if reach_pos.has(selected_reach_id):
		_draw_wolf_marker(reach_pos[selected_reach_id] as Vector2)


func _draw_reach_landmark_icon(pos: Vector2, num: int, is_open: bool, wash_col: Color, accent: Color) -> void:
	var ink: Color = Color(0.18, 0.11, 0.06, 0.96) if is_open else Color(0.36, 0.27, 0.18, 0.86)
	var fill_light: Color = Color(0.97, 0.93, 0.82, 0.94) if is_open else Color(0.88, 0.82, 0.70, 0.88)

	# Soft hand-painted watercolor parchment halo beneath each inked miniature landmark
	draw_circle(pos, 12.5, Color(0.96, 0.91, 0.80, 0.72))
	draw_circle(pos, 10.2, wash_col)

	match num:
		1:
			# Reach I (Susitna Foothills): Timber roadhouse cabin with glowing amber window
			var roof: PackedVector2Array = PackedVector2Array([pos + Vector2(-9.5, -1.0), pos + Vector2(0.0, -9.5), pos + Vector2(9.5, -1.0)])
			draw_rect(Rect2(pos + Vector2(-7.0, -1.0), Vector2(14.0, 8.0)), fill_light)
			draw_rect(Rect2(pos + Vector2(-7.0, -1.0), Vector2(14.0, 8.0)), ink, false, 1.4)
			draw_colored_polygon(roof, accent)
			draw_polyline(roof, ink, 1.4, true)
			draw_rect(Rect2(pos + Vector2(-2.2, 1.5), Vector2(4.4, 4.0)), Color(1.0, 0.82, 0.30, 1.0) if is_open else ink)
		2:
			# Reach II (Alaska Range): Twin snow-capped alpine pass peaks + red pass pennant
			var pk_l: PackedVector2Array = PackedVector2Array([pos + Vector2(-10.5, 6.5), pos + Vector2(-3.5, -7.5), pos + Vector2(3.5, 6.5)])
			var pk_r: PackedVector2Array = PackedVector2Array([pos + Vector2(-1.5, 6.5), pos + Vector2(5.0, -5.5), pos + Vector2(10.5, 6.5)])
			draw_colored_polygon(pk_l, fill_light)
			draw_colored_polygon(pk_r, Color(0.84, 0.78, 0.68, 0.95))
			draw_polyline(pk_l, ink, 1.3, true)
			draw_polyline(pk_r, ink, 1.3, true)
			draw_line(pos + Vector2(0.5, -1.0), pos + Vector2(0.5, -9.5), ink, 1.3, true)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0.5, -9.5), pos + Vector2(6.5, -7.2), pos + Vector2(0.5, -5.0)]), accent)
		3:
			# Reach III (Ophir Crossroads): Iconic 2-way wooden fork signpost!
			draw_line(pos + Vector2(0.0, 7.5), pos + Vector2(0.0, -8.5), ink, 2.2, true)
			var sign_n: PackedVector2Array = PackedVector2Array([pos + Vector2(-1.0, -7.5), pos + Vector2(7.5, -9.5), pos + Vector2(10.0, -6.5), pos + Vector2(7.5, -4.0), pos + Vector2(-1.0, -3.5)])
			var sign_s: PackedVector2Array = PackedVector2Array([pos + Vector2(1.0, -1.5), pos + Vector2(-7.5, 0.5), pos + Vector2(-10.0, 3.0), pos + Vector2(-7.0, 5.0), pos + Vector2(1.0, 2.5)])
			draw_colored_polygon(sign_n, Color(0.24, 0.54, 0.72, 0.95) if is_open else fill_light)
			draw_polyline(sign_n, ink, 1.2, true)
			draw_colored_polygon(sign_s, Color(0.26, 0.58, 0.34, 0.95) if is_open else fill_light)
			draw_polyline(sign_s, ink, 1.2, true)
		4:
			# Reach IV (Ruby Highlands): Timber watch-spire / ridge cairn
			var spire: PackedVector2Array = PackedVector2Array([pos + Vector2(-5.5, 7.0), pos + Vector2(-3.0, -5.0), pos + Vector2(3.0, -5.0), pos + Vector2(5.5, 7.0)])
			draw_colored_polygon(spire, fill_light)
			draw_polyline(spire, ink, 1.3, true)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-6.5, -4.5), pos + Vector2(0.0, -10.0), pos + Vector2(6.5, -4.5)]), accent)
			draw_polyline(PackedVector2Array([pos + Vector2(-6.5, -4.5), pos + Vector2(0.0, -10.0), pos + Vector2(6.5, -4.5), pos + Vector2(-6.5, -4.5)]), ink, 1.2, true)
		5:
			# Reach V (Middle Yukon): Inked Yukon river skiff & wave ripples
			var hull: PackedVector2Array = PackedVector2Array([pos + Vector2(-9.0, 1.0), pos + Vector2(9.0, 1.0), pos + Vector2(5.5, 6.0), pos + Vector2(-5.5, 6.0)])
			draw_colored_polygon(hull, accent)
			draw_polyline(hull, ink, 1.3, true)
			draw_line(pos + Vector2(0.0, 1.0), pos + Vector2(0.0, -8.5), ink, 1.4, true)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(0.5, -8.0), pos + Vector2(7.5, -2.5), pos + Vector2(0.5, -1.5)]), fill_light)
			draw_polyline(PackedVector2Array([pos + Vector2(0.5, -8.0), pos + Vector2(7.5, -2.5), pos + Vector2(0.5, -1.5)]), ink, 1.1, true)
		6:
			# Reach VI (Ghost Town Trail): Old timber A-frame gold-rush cabin + pine
			var gable: PackedVector2Array = PackedVector2Array([pos + Vector2(-8.0, 6.5), pos + Vector2(-8.0, -2.5), pos + Vector2(-1.5, -8.5), pos + Vector2(5.0, -2.5), pos + Vector2(5.0, 6.5)])
			draw_colored_polygon(gable, fill_light)
			draw_polyline(gable, ink, 1.3, true)
			draw_line(pos + Vector2(-9.0, -2.0), pos + Vector2(-1.5, -9.0), accent, 2.0, true)
			draw_line(pos + Vector2(-1.5, -9.0), pos + Vector2(6.0, -2.0), accent, 2.0, true)
			draw_rect(Rect2(pos + Vector2(-3.5, 1.0), Vector2(4.0, 5.5)), ink)
		7:
			# Reach VII (Lower Yukon Bluffs): Tolkien inked spruce grove & river cliff
			for off_x: float in [-5.5, 0.0, 5.5]:
				var th: float = 11.0 if off_x == 0.0 else 8.5
				var tp: Vector2 = pos + Vector2(off_x, 5.5)
				var tree: PackedVector2Array = PackedVector2Array([tp + Vector2(-3.8, 0.0), tp + Vector2(0.0, -th), tp + Vector2(3.8, 0.0)])
				draw_colored_polygon(tree, accent if is_open else fill_light)
				draw_polyline(tree, ink, 1.1, true)
			draw_line(pos + Vector2(-9.5, 6.5), pos + Vector2(9.5, 6.5), ink, 1.4, true)
		8:
			# Reach VIII (Norton Sound Coast): Stone coastal watch-cairn with wind-swept signal flame
			var cairn: PackedVector2Array = PackedVector2Array([pos + Vector2(-7.0, 7.0), pos + Vector2(-4.0, -3.0), pos + Vector2(4.0, -3.0), pos + Vector2(7.0, 7.0)])
			draw_colored_polygon(cairn, fill_light)
			draw_polyline(cairn, ink, 1.4, true)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-3.5, -3.0), pos + Vector2(1.5, -10.0), pos + Vector2(3.5, -3.0)]), accent)
		_:
			# Reach IX (Bering Sprint): Coastal lighthouse tower with lantern dome
			var tower: PackedVector2Array = PackedVector2Array([pos + Vector2(-5.0, 7.5), pos + Vector2(-3.2, -5.5), pos + Vector2(3.2, -5.5), pos + Vector2(5.0, 7.5)])
			draw_colored_polygon(tower, fill_light)
			draw_polyline(tower, ink, 1.4, true)
			draw_rect(Rect2(pos + Vector2(-3.5, -8.5), Vector2(7.0, 3.2)), Color(1.0, 0.85, 0.34, 1.0) if is_open else fill_light)
			draw_rect(Rect2(pos + Vector2(-3.5, -8.5), Vector2(7.0, 3.2)), ink, false, 1.1)
			draw_colored_polygon(PackedVector2Array([pos + Vector2(-4.8, -8.5), pos + Vector2(0.0, -12.0), pos + Vector2(4.8, -8.5)]), accent)


func _draw_icon_waystation_lantern(pos: Vector2, is_unlocked: bool, is_cleared: bool) -> void:
	var ink: Color = Color(0.18, 0.11, 0.06, 0.96) if is_unlocked else Color(0.38, 0.29, 0.20, 0.82)
	draw_circle(pos, 11.5, Color(0.96, 0.91, 0.80, 0.72))
	if is_cleared:
		var fl: float = sin(pulse_time * 5.0) * 1.1
		draw_circle(pos + Vector2(1.5, -3.0), 12.5 + fl, Color(1.0, 0.76, 0.24, 0.26))
	elif is_unlocked:
		draw_circle(pos, 9.5, Color(0.24, 0.56, 0.72, 0.24))

	# Stone cairn base + crooked timber lantern post
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-7.0, 7.0), pos + Vector2(-4.5, 2.5), pos + Vector2(4.5, 2.5), pos + Vector2(7.0, 7.0)]), Color(0.76, 0.69, 0.58, 0.95))
	draw_polyline(PackedVector2Array([pos + Vector2(-7.0, 7.0), pos + Vector2(-4.5, 2.5), pos + Vector2(4.5, 2.5), pos + Vector2(7.0, 7.0), pos + Vector2(-7.0, 7.0)]), ink, 1.2, true)
	draw_line(pos + Vector2(-3.0, 3.0), pos + Vector2(-3.0, -8.5), ink, 1.8, true)
	draw_line(pos + Vector2(-3.0, -8.5), pos + Vector2(4.0, -8.5), ink, 1.6, true)

	# Hanging brass lantern & flame
	var l_fill: Color = Color(1.0, 0.86, 0.34, 1.0) if is_cleared else (Color(0.62, 0.86, 0.96, 0.96) if is_unlocked else Color(0.78, 0.72, 0.62, 0.85))
	draw_rect(Rect2(pos + Vector2(0.5, -6.5), Vector2(6.0, 7.5)), l_fill)
	draw_rect(Rect2(pos + Vector2(0.5, -6.5), Vector2(6.0, 7.5)), ink, false, 1.3)
	if is_cleared:
		draw_circle(pos + Vector2(3.5, -3.0), 2.1, Color(1.0, 0.98, 0.86, 1.0))


func _draw_icon_boss_den(pos: Vector2, is_unlocked: bool, is_cleared: bool) -> void:
	var ink: Color = Color(0.20, 0.10, 0.07, 0.98)
	var banner: Color = Color(0.86, 0.64, 0.20, 1.0) if is_cleared else (Color(0.74, 0.16, 0.14, 1.0) if is_unlocked else Color(0.45, 0.36, 0.30, 0.88))
	draw_circle(pos, 13.5, Color(0.96, 0.90, 0.78, 0.76))
	draw_circle(pos, 11.2, Color(banner.r, banner.g, banner.b, 0.26))
	# Jagged inked glacier cave arch
	var arch: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-10.5, 7.5),
		pos + Vector2(-8.5, -3.0),
		pos + Vector2(-2.5, -8.0),
		pos + Vector2(3.0, -7.5),
		pos + Vector2(8.5, -2.5),
		pos + Vector2(10.5, 7.5),
	])
	draw_colored_polygon(arch, Color(0.88, 0.84, 0.76, 0.96))
	draw_polyline(arch, ink, 1.5, true)
	draw_colored_polygon(PackedVector2Array([pos + Vector2(-5.5, 7.5), pos + Vector2(-4.5, -0.5), pos + Vector2(0.0, -3.0), pos + Vector2(4.5, -0.5), pos + Vector2(5.5, 7.5)]), Color(0.18, 0.13, 0.10, 0.92))
	# Fluttering crimson / gold crest pennant above den
	draw_line(pos + Vector2(0.0, -7.5), pos + Vector2(0.0, -15.0), ink, 1.5, true)
	var wave: float = sin(pulse_time * 4.5) * 1.2
	draw_colored_polygon(PackedVector2Array([pos + Vector2(0.0, -15.0), pos + Vector2(9.5, -13.0 + wave), pos + Vector2(0.0, -10.0)]), banner)


func _draw_icon_survey_star(pos: Vector2, is_unlocked: bool) -> void:
	var ink: Color = Color(0.28, 0.20, 0.13, 0.92) if is_unlocked else Color(0.42, 0.34, 0.26, 0.78)
	draw_circle(pos, 8.5, Color(0.96, 0.91, 0.80, 0.70))
	var star: PackedVector2Array = PackedVector2Array([
		pos + Vector2(0.0, -8.5),
		pos + Vector2(2.4, -2.4),
		pos + Vector2(8.5, 0.0),
		pos + Vector2(2.4, 2.4),
		pos + Vector2(0.0, 8.5),
		pos + Vector2(-2.4, 2.4),
		pos + Vector2(-8.5, 0.0),
		pos + Vector2(-2.4, -2.4),
	])
	draw_colored_polygon(star, Color(0.94, 0.88, 0.74, 0.92))
	draw_polyline(star, ink, 1.2, true)
	draw_circle(pos, 1.8, ink)


func _draw_icon_signpost_gate(pos: Vector2, is_unlocked: bool) -> void:
	var ink: Color = Color(0.18, 0.11, 0.06, 0.96)
	var wood: Color = Color(0.84, 0.58, 0.22, 0.98) if is_unlocked else Color(0.62, 0.55, 0.46, 0.90)
	draw_circle(pos, 12.0, Color(0.96, 0.91, 0.80, 0.74))
	# Twin timber milestone arch + crossbeam
	draw_line(pos + Vector2(-7.0, 7.5), pos + Vector2(-7.0, -6.5), ink, 2.4, true)
	draw_line(pos + Vector2(7.0, 7.5), pos + Vector2(7.0, -6.5), ink, 2.4, true)
	var beam: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-11.0, -7.0),
		pos + Vector2(11.0, -7.0),
		pos + Vector2(9.5, -2.5),
		pos + Vector2(-9.5, -2.5),
	])
	draw_colored_polygon(beam, wood)
	draw_polyline(beam, ink, 1.3, true)


func _draw_wolf_marker(anchor_pos: Vector2) -> void:
	var bob: float = sin(pulse_time * 4.8) * 1.8
	var wp: Vector2 = anchor_pos + Vector2(0.0, -14.0 + bob)
	if _wolf_tex != null:
		draw_set_transform(anchor_pos + Vector2(0.0, -11.0), 0.0, Vector2(1.2, 0.28))
		draw_circle(Vector2.ZERO, 10.0, Color(0.18, 0.12, 0.07, 0.34))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tex_size: Vector2 = _wolf_tex.get_size()
		var aspect: float = tex_size.y / maxf(1.0, tex_size.x)
		var draw_w: float = 42.0
		var draw_h: float = draw_w * aspect
		draw_texture_rect(_wolf_tex, Rect2(wp + Vector2(-draw_w * 0.5, -draw_h + 4.0), Vector2(draw_w, draw_h)), false)
		return

	draw_circle(wp, 6.0, Color(0.58, 0.55, 0.51, 1.0))


func _draw_home_village(pos: Vector2, font: Font) -> void:
	var ink: Color = Color(0.18, 0.11, 0.06, 0.96)
	draw_circle(pos, 14.0, Color(0.96, 0.91, 0.80, 0.76))
	# Inked multi-cabin settlement cluster (Anchorage)
	var roof_a: PackedVector2Array = PackedVector2Array([pos + Vector2(-12.0, -2.0), pos + Vector2(-3.0, -11.5), pos + Vector2(6.0, -2.0)])
	draw_rect(Rect2(pos + Vector2(-9.5, -2.0), Vector2(13.0, 9.0)), Color(0.95, 0.90, 0.79, 1.0))
	draw_rect(Rect2(pos + Vector2(-9.5, -2.0), Vector2(13.0, 9.0)), ink, false, 1.3)
	draw_colored_polygon(roof_a, Color(0.68, 0.22, 0.15, 0.95))
	draw_polyline(roof_a, ink, 1.3, true)
	draw_rect(Rect2(pos + Vector2(-5.0, 1.0), Vector2(4.0, 4.0)), Color(1.0, 0.82, 0.30, 1.0))
	# Side cabin
	var roof_b: PackedVector2Array = PackedVector2Array([pos + Vector2(1.0, 0.5), pos + Vector2(7.0, -6.0), pos + Vector2(13.0, 0.5)])
	draw_rect(Rect2(pos + Vector2(2.5, 0.5), Vector2(9.0, 6.5)), Color(0.92, 0.86, 0.74, 1.0))
	draw_rect(Rect2(pos + Vector2(2.5, 0.5), Vector2(9.0, 6.5)), ink, false, 1.2)
	draw_colored_polygon(roof_b, Color(0.46, 0.30, 0.20, 0.95))
	draw_polyline(roof_b, ink, 1.2, true)
	_draw_parchment_text(font, pos + Vector2(0.0, 18.5), "Anchorage", 10, Color(0.24, 0.14, 0.06, 0.98), 80.0, true)


func _draw_medicine_horizon(pos: Vector2, font: Font) -> void:
	var ink: Color = Color(0.20, 0.10, 0.07, 0.98)
	var glow: float = 15.0 + sin(pulse_time * 3.0) * 1.5
	draw_circle(pos, glow, Color(0.84, 0.22, 0.16, 0.18))
	draw_circle(pos, 12.5, Color(0.97, 0.92, 0.81, 0.82))
	# Inked apothecary gable + crimson serum cross emblem
	var roof: PackedVector2Array = PackedVector2Array([pos + Vector2(-11.0, -3.5), pos + Vector2(0.0, -12.5), pos + Vector2(11.0, -3.5)])
	draw_rect(Rect2(pos + Vector2(-9.0, -3.5), Vector2(18.0, 12.0)), Color(0.98, 0.95, 0.88, 1.0))
	draw_rect(Rect2(pos + Vector2(-9.0, -3.5), Vector2(18.0, 12.0)), ink, false, 1.4)
	draw_colored_polygon(roof, Color(0.76, 0.18, 0.15, 0.96))
	draw_polyline(roof, ink, 1.4, true)
	draw_rect(Rect2(pos + Vector2(-1.6, -1.5), Vector2(3.2, 8.2)), Color(0.80, 0.16, 0.16, 1.0))
	draw_rect(Rect2(pos + Vector2(-4.1, 1.0), Vector2(8.2, 3.2)), Color(0.80, 0.16, 0.16, 1.0))
	_draw_parchment_text(font, pos + Vector2(0.0, 20.5), "Nome", 10, Color(0.58, 0.12, 0.10, 0.98), 64.0, true)
