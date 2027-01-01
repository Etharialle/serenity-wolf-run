class_name OverworldMapCanvas
extends Node2D

var overview_mode: bool = false
var world_data: Dictionary = {}
var unlocked_nodes: Dictionary = {}
var cleared_nodes: Array[String] = []
var selected_node_id: String = ""
var selected_reach_id: String = ""
var cursor_pos: Vector2 = Vector2.ZERO
var pulse_time: float = 0.0


func _draw() -> void:
	if overview_mode:
		_draw_alaska_overview()
	else:
		_draw_reach_detail()


func _draw_reach_detail() -> void:
	if world_data.is_empty():
		return

	var font: Font = ThemeDB.fallback_font
	var reach_num: int = int(world_data.get("number", 1))

	# Show Home (Anchorage) on Reach 1 SE corner, and Nome Medicine Depot on Reach 9 NW corner
	if reach_num == 1:
		_draw_home_village(Vector2(576.0, 304.0), font)
	elif reach_num == 9:
		_draw_medicine_horizon(Vector2(76.0, 128.0), font)

	var pos_by_id: Dictionary = {}
	for node_variant: Variant in (world_data.get("nodes", []) as Array):
		var nd: Dictionary = node_variant as Dictionary
		var p: Array = nd.get("pos", [0, 0]) as Array
		pos_by_id[str(nd.get("id", ""))] = Vector2(float(p[0]), float(p[1]))

	# Draw connecting edges
	for edge_variant: Variant in (world_data.get("edges", []) as Array):
		var edge: Dictionary = edge_variant as Dictionary
		var from_id: String = str(edge.get("from", ""))
		var to_id: String = str(edge.get("to", ""))
		if not pos_by_id.has(from_id) or not pos_by_id.has(to_id):
			continue
		var a: Vector2 = pos_by_id[from_id] as Vector2
		var b: Vector2 = pos_by_id[to_id] as Vector2
		var is_open: bool = SaveManager.is_edge_unlocked(edge, cleared_nodes)
		if is_open:
			draw_line(a, b, Color(0.14, 0.22, 0.34, 0.92), 7.0)
			draw_line(a, b, Color(0.98, 0.92, 0.65, 1.0), 3.0)
		else:
			draw_dashed_line(a, b, Color(0.32, 0.38, 0.48, 0.72), 3.0, 6.0)

	# Draw checkpoint nodes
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
			var ring_r: float = 17.5 + sin(pulse_time * 4.5) * 2.5
			draw_arc(pos, ring_r, 0.0, TAU, 24, Color(1.0, 0.95, 0.45, 0.95), 2.2)

		if kind == "gate":
			var gate_col: Color = Color(0.96, 0.76, 0.24, 1.0) if is_unlocked else Color(0.38, 0.42, 0.48, 1.0)
			var diamond: PackedVector2Array = PackedVector2Array([
				pos + Vector2(0.0, -12.0),
				pos + Vector2(12.0, 0.0),
				pos + Vector2(0.0, 12.0),
				pos + Vector2(-12.0, 0.0),
			])
			draw_colored_polygon(diamond, Color(0.12, 0.16, 0.24, 1.0))
			var inner_d: PackedVector2Array = PackedVector2Array([
				pos + Vector2(0.0, -9.0),
				pos + Vector2(9.0, 0.0),
				pos + Vector2(0.0, 9.0),
				pos + Vector2(-9.0, 0.0),
			])
			draw_colored_polygon(inner_d, gate_col)
		elif is_wip:
			var wip_col: Color = Color(0.56, 0.68, 0.78, 0.92) if is_unlocked else Color(0.32, 0.36, 0.44, 0.85)
			draw_circle(pos, 10.0, Color(0.14, 0.18, 0.26, 0.95))
			draw_circle(pos, 7.5, wip_col)
			draw_circle(pos, 3.0, Color(0.88, 0.93, 0.98, 0.9))
		else:
			var is_boss: bool = (kind == "boss")
			var fill_col: Color = Color(0.35, 0.39, 0.45, 1.0)
			if is_cleared:
				fill_col = Color(0.95, 0.78, 0.22, 1.0)
			elif is_unlocked:
				fill_col = Color(0.92, 0.28, 0.28, 1.0) if is_boss else Color(0.28, 0.76, 0.95, 1.0)

			var radius: float = 14.5 if is_boss else 12.0
			draw_circle(pos, radius, Color(0.12, 0.16, 0.24, 1.0))
			draw_circle(pos, radius - 2.5, fill_col)
			if is_boss and not is_cleared:
				draw_circle(pos + Vector2(0.0, 2.0), 4.0, Color(0.98, 0.96, 0.95, 0.95))
				draw_circle(pos + Vector2(-4.2, -3.2), 1.8, Color(0.98, 0.96, 0.95, 0.95))
				draw_circle(pos + Vector2(0.0, -4.8), 1.8, Color(0.98, 0.96, 0.95, 0.95))
				draw_circle(pos + Vector2(4.2, -3.2), 1.8, Color(0.98, 0.96, 0.95, 0.95))
			elif is_cleared:
				var fl: float = sin(pulse_time * 5.0) * 1.0
				draw_circle(pos, 13.5 + fl * 0.5, Color(1.0, 0.78, 0.25, 0.20))
				var flame: PackedVector2Array = PackedVector2Array([
					pos + Vector2(fl * 0.4, -7.0),
					pos + Vector2(3.5, -1.0),
					pos + Vector2(0.0, 3.5),
					pos + Vector2(-3.5, -1.0),
				])
				draw_colored_polygon(flame, Color(1.0, 0.96, 0.78, 1.0))

		if font != null:
			var text_pos: Vector2 = pos + Vector2(-46.0, 24.0)
			draw_string(font, text_pos + Vector2(1.0, 1.0), label, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 10, Color(0.04, 0.07, 0.12, 0.92))
			draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_CENTER, 92.0, 10, Color(0.96, 0.98, 1.0, 1.0))

	_draw_wolf_marker(cursor_pos)


func _draw_alaska_overview() -> void:
	var font: Font = ThemeDB.fallback_font
	var reach_pos: Dictionary = {}
	for rid: String in GameCatalog.world_order:
		var r: Dictionary = GameCatalog.get_reach(rid)
		var p: Array = r.get("overview_pos", [320, 180]) as Array
		reach_pos[rid] = Vector2(float(p[0]), float(p[1]))

	# Full Iditarod Trail links: Trunk (R1-R2-R3), Northern Route (R3-R4-R5-R8), Southern Route (R3-R6-R7-R8), Coast (R8-R9)
	var trail_links: Array = [
		["r1_susitna", "r2_alaska_range", "trunk"],
		["r2_alaska_range", "r3_ophir_fork", "trunk"],
		["r3_ophir_fork", "r4_north_highlands", "north"],
		["r4_north_highlands", "r5_north_yukon", "north"],
		["r5_north_yukon", "r8_norton_sound", "north"],
		["r3_ophir_fork", "r6_south_ghost", "south"],
		["r6_south_ghost", "r7_south_yukon", "south"],
		["r7_south_yukon", "r8_norton_sound", "south"],
		["r8_norton_sound", "r9_bering_sprint", "coast"],
	]

	for link_v: Variant in trail_links:
		var link: Array = link_v as Array
		var a_id: String = str(link[0])
		var b_id: String = str(link[1])
		var route: String = str(link[2])
		if not reach_pos.has(a_id) or not reach_pos.has(b_id):
			continue
		var a: Vector2 = reach_pos[a_id] as Vector2
		var b: Vector2 = reach_pos[b_id] as Vector2
		var target_open: bool = SaveManager.is_reach_unlocked(GameCatalog.get_reach(b_id), cleared_nodes)
		var col: Color = Color(0.98, 0.90, 0.56, 1.0)
		if route == "north":
			col = Color(0.45, 0.90, 1.0, 1.0) if target_open else Color(0.32, 0.52, 0.68, 0.72)
		elif route == "south":
			col = Color(0.48, 0.92, 0.56, 1.0) if target_open else Color(0.30, 0.50, 0.38, 0.72)
		elif not target_open:
			col = Color(0.42, 0.48, 0.56, 0.72)

		if target_open:
			draw_line(a, b, Color(0.10, 0.16, 0.24, 0.90), 6.0)
			draw_line(a, b, col, 3.0)
		else:
			draw_dashed_line(a, b, col, 2.5, 6.0)

	# Landmarks: Anchorage (Start SE) and Nome (Finish NW)
	_draw_home_village(Vector2(552.0, 304.0), font)
	_draw_medicine_horizon(Vector2(62.0, 86.0), font)

	# Route callout labels with crisp shadow contrast
	if font != null:
		draw_string(font, Vector2(316.0, 83.0), "NORTHERN ROUTE", HORIZONTAL_ALIGNMENT_CENTER, 128.0, 10, Color(0.05, 0.10, 0.18, 0.95))
		draw_string(font, Vector2(315.0, 82.0), "NORTHERN ROUTE", HORIZONTAL_ALIGNMENT_CENTER, 128.0, 10, Color(0.45, 0.92, 1.0, 1.0))
		draw_string(font, Vector2(186.0, 267.0), "SOUTHERN ROUTE", HORIZONTAL_ALIGNMENT_CENTER, 128.0, 10, Color(0.05, 0.12, 0.08, 0.95))
		draw_string(font, Vector2(185.0, 266.0), "SOUTHERN ROUTE", HORIZONTAL_ALIGNMENT_CENTER, 128.0, 10, Color(0.55, 0.98, 0.62, 1.0))

	# Draw all 9 Reach markers
	for rid: String in GameCatalog.world_order:
		var r: Dictionary = GameCatalog.get_reach(rid)
		var pos: Vector2 = reach_pos[rid] as Vector2
		var num: int = int(r.get("number", 1))
		var route: String = str(r.get("route", "trunk"))
		var is_open: bool = SaveManager.is_reach_unlocked(r, cleared_nodes)
		var is_sel: bool = (rid == selected_reach_id)

		if is_sel:
			var ring_r: float = 17.5 + sin(pulse_time * 4.5) * 2.5
			draw_arc(pos, ring_r, 0.0, TAU, 24, Color(1.0, 0.95, 0.45, 0.98), 2.4)

		var fill: Color = Color(0.34, 0.38, 0.46, 1.0)
		if is_open:
			if route == "north":
				fill = Color(0.28, 0.78, 0.96, 1.0)
			elif route == "south":
				fill = Color(0.30, 0.78, 0.44, 1.0)
			elif route == "coast":
				fill = Color(0.95, 0.62, 0.24, 1.0)
			else:
				fill = Color(0.95, 0.80, 0.28, 1.0)

		draw_circle(pos, 13.0, Color(0.10, 0.14, 0.22, 1.0))
		draw_circle(pos, 10.5, fill)
		if font != null:
			draw_string(font, pos + Vector2(-8.0, 4.0), str(num), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 11, Color(0.08, 0.10, 0.16, 1.0))
			var short_name: String = str(r.get("name", rid)).split(":")[0]
			if short_name.begins_with("North Route") or short_name.begins_with("South Route"):
				var parts: PackedStringArray = str(r.get("name", rid)).split(": ")
				if parts.size() > 1:
					short_name = parts[1]
			var lbl_pos: Vector2 = pos + Vector2(-58.0, 24.0)
			draw_string(font, lbl_pos + Vector2(1.0, 1.0), short_name, HORIZONTAL_ALIGNMENT_CENTER, 116.0, 9, Color(0.04, 0.07, 0.12, 0.95))
			draw_string(font, lbl_pos, short_name, HORIZONTAL_ALIGNMENT_CENTER, 116.0, 9, Color(0.98, 0.99, 1.0, 1.0))

	if reach_pos.has(selected_reach_id):
		_draw_wolf_marker(reach_pos[selected_reach_id] as Vector2)


func _draw_wolf_marker(anchor_pos: Vector2) -> void:
	# Mini Serenity wolf marker matching reference coat, dark-tipped ears, golden blaze & 3-tone tail
	var wp: Vector2 = anchor_pos + Vector2(0.0, -18.0 + sin(pulse_time * 5.0) * 1.8)
	draw_circle(wp + Vector2(0.0, 8.0), 6.5, Color(0.05, 0.08, 0.14, 0.45))
	# Sweeping 3-tone plume tail
	draw_colored_polygon(PackedVector2Array([
		wp + Vector2(-8.0, 2.0),
		wp + Vector2(-15.0, -4.0),
		wp + Vector2(-13.0, 3.0),
	]), Color(0.97, 0.94, 0.87, 1.0))
	draw_line(wp + Vector2(-9.0, 2.0), wp + Vector2(-13.5, 0.5), Color(0.95, 0.69, 0.22, 1.0), 1.6)
	# Warm taupe-grey body & creamy chest
	draw_colored_polygon(PackedVector2Array([
		wp + Vector2(-9.0, 4.0),
		wp + Vector2(-7.0, -4.0),
		wp + Vector2(5.0, -5.0),
		wp + Vector2(12.0, -1.0),
		wp + Vector2(9.0, 4.0),
	]), Color(0.58, 0.55, 0.51, 1.0))
	draw_colored_polygon(PackedVector2Array([
		wp + Vector2(2.0, -1.0),
		wp + Vector2(11.5, -1.0),
		wp + Vector2(9.0, 4.0),
		wp + Vector2(1.0, 4.0),
	]), Color(0.96, 0.91, 0.82, 1.0))
	# Dark-tipped ear + golden forehead streak + warm amber eye + black nose
	draw_colored_polygon(PackedVector2Array([
		wp + Vector2(1.5, -4.8),
		wp + Vector2(3.8, -11.5),
		wp + Vector2(6.8, -4.2),
	]), Color(0.20, 0.18, 0.17, 1.0))
	draw_line(wp + Vector2(5.5, -5.2), wp + Vector2(7.8, -3.2), Color(0.95, 0.69, 0.22, 1.0), 1.6)
	draw_circle(wp + Vector2(7.5, -1.8), 1.5, Color(0.95, 0.62, 0.10, 1.0))
	draw_circle(wp + Vector2(11.8, -1.0), 1.2, Color(0.14, 0.12, 0.11, 1.0))


func _draw_home_village(pos: Vector2, font: Font) -> void:
	var roof: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-12.0, -4.0),
		pos + Vector2(0.0, -14.0),
		pos + Vector2(12.0, -4.0),
	])
	draw_rect(Rect2(pos + Vector2(-9.0, -4.0), Vector2(18.0, 11.0)), Color(0.38, 0.28, 0.22, 1.0))
	draw_colored_polygon(roof, Color(0.95, 0.98, 1.0, 1.0))
	draw_rect(Rect2(pos + Vector2(-3.0, -1.0), Vector2(6.0, 5.0)), Color(1.0, 0.82, 0.34, 1.0))
	if font != null:
		draw_string(font, pos + Vector2(-32.0, 19.0), "Anchorage", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 9, Color(0.98, 0.94, 0.78, 1.0))


func _draw_medicine_horizon(pos: Vector2, font: Font) -> void:
	var glow: float = 14.0 + sin(pulse_time * 3.0) * 1.5
	draw_circle(pos, glow, Color(0.96, 0.36, 0.34, 0.18))
	draw_rect(Rect2(pos + Vector2(-9.0, -9.0), Vector2(18.0, 18.0)), Color(0.96, 0.98, 1.0, 1.0))
	draw_rect(Rect2(pos + Vector2(-9.0, -9.0), Vector2(18.0, 18.0)), Color(0.22, 0.30, 0.40, 1.0), false, 1.5)
	draw_rect(Rect2(pos + Vector2(-2.0, -6.0), Vector2(4.0, 12.0)), Color(0.88, 0.22, 0.24, 1.0))
	draw_rect(Rect2(pos + Vector2(-6.0, -2.0), Vector2(12.0, 4.0)), Color(0.88, 0.22, 0.24, 1.0))
	if font != null:
		draw_string(font, pos + Vector2(-30.0, 21.0), "Nome", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, Color(1.0, 0.92, 0.92, 1.0))
