class_name OverworldMapCanvas
extends Node2D

var world_data: Dictionary = {}
var unlocked_nodes: Dictionary = {}
var cleared_nodes: Array[String] = []
var selected_node_id: String = ""
var cursor_pos: Vector2 = Vector2.ZERO
var pulse_time: float = 0.0


func _draw() -> void:
	if world_data.is_empty():
		return

	var pos_by_id: Dictionary = {}
	for node_variant: Variant in (world_data.get("nodes", []) as Array):
		var nd: Dictionary = node_variant as Dictionary
		var p: Array = nd.get("pos", [0, 0]) as Array
		pos_by_id[str(nd.get("id", ""))] = Vector2(float(p[0]), float(p[1]))

	# Draw subtle Home Village landmark (west) & Medicine Depot horizon marker (east)
	var font: Font = ThemeDB.fallback_font
	_draw_home_village(Vector2(86.0, 232.0), font)
	_draw_medicine_horizon(Vector2(552.0, 182.0), font)

	# Draw connecting edges first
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
			draw_line(a, b, Color(0.18, 0.28, 0.40, 0.9), 7.0)
			draw_line(a, b, Color(0.98, 0.92, 0.65, 1.0), 3.0)
		else:
			draw_dashed_line(a, b, Color(0.32, 0.38, 0.46, 0.7), 3.0, 6.0)

	# Draw node stops
	for node_variant: Variant in (world_data.get("nodes", []) as Array):
		var nd: Dictionary = node_variant as Dictionary
		var nid: String = str(nd.get("id", ""))
		var label: String = str(nd.get("label", nid))
		var pos: Vector2 = pos_by_id[nid] as Vector2
		var is_cleared: bool = cleared_nodes.has(nid)
		var is_unlocked: bool = unlocked_nodes.has(nid)
		var is_selected: bool = (nid == selected_node_id)

		if is_selected:
			var ring_r: float = 17.0 + sin(pulse_time * 4.5) * 2.5
			draw_arc(pos, ring_r, 0.0, TAU, 24, Color(1.0, 0.95, 0.45, 0.95), 2.0)

		var fill_col: Color = Color(0.35, 0.39, 0.45, 1.0) # Locked
		var is_boss: bool = str(nd.get("kind", "level")) == "boss"
		if is_cleared:
			fill_col = Color(0.95, 0.78, 0.22, 1.0) # Cleared gold
		elif is_unlocked:
			fill_col = Color(0.92, 0.28, 0.28, 1.0) if is_boss else Color(0.28, 0.76, 0.95, 1.0)

		var radius: float = 14.5 if is_boss else 12.0
		draw_circle(pos, radius, Color(0.12, 0.16, 0.24, 1.0))
		draw_circle(pos, radius - 2.5, fill_col)
		if is_boss and not is_cleared:
			# Stylized polar bear paw emblem on boss node
			draw_circle(pos + Vector2(0.0, 2.0), 4.0, Color(0.98, 0.96, 0.95, 0.95))
			draw_circle(pos + Vector2(-4.2, -3.2), 1.8, Color(0.98, 0.96, 0.95, 0.95))
			draw_circle(pos + Vector2(0.0, -4.8), 1.8, Color(0.98, 0.96, 0.95, 0.95))
			draw_circle(pos + Vector2(4.2, -3.2), 1.8, Color(0.98, 0.96, 0.95, 0.95))
		elif is_cleared:
			# Lit trail candle flame on cleared waystations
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
			var text_pos: Vector2 = pos + Vector2(-42.0, 26.0)
			draw_string(font, text_pos + Vector2(1.0, 1.0), label, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 11, Color(0.05, 0.08, 0.12, 0.9))
			draw_string(font, text_pos, label, HORIZONTAL_ALIGNMENT_CENTER, 84.0, 11, Color(0.96, 0.98, 1.0, 1.0))

	# Draw Wolf map marker at lerped cursor_pos
	var wp: Vector2 = cursor_pos + Vector2(0.0, -18.0 + sin(pulse_time * 5.0) * 1.8)
	draw_circle(wp + Vector2(0.0, 8.0), 6.0, Color(0.05, 0.08, 0.14, 0.45))
	var wolf_body: PackedVector2Array = PackedVector2Array([
		wp + Vector2(-10.0, 4.0),
		wp + Vector2(-8.0, -4.0),
		wp + Vector2(5.0, -5.0),
		wp + Vector2(12.0, -1.0),
		wp + Vector2(9.0, 4.0),
	])
	draw_colored_polygon(wolf_body, Color(0.96, 0.98, 1.0, 1.0))
	var wolf_ear: PackedVector2Array = PackedVector2Array([
		wp + Vector2(2.0, -5.0),
		wp + Vector2(4.0, -11.0),
		wp + Vector2(7.0, -4.0),
	])
	draw_colored_polygon(wolf_ear, Color(0.24, 0.30, 0.42, 1.0))
	draw_circle(wp + Vector2(7.0, -2.0), 1.4, Color(0.18, 0.82, 1.0, 1.0))


func _draw_home_village(pos: Vector2, font: Font) -> void:
	# Snowbound home cabin with warm hearth window
	var roof: PackedVector2Array = PackedVector2Array([
		pos + Vector2(-12.0, -4.0),
		pos + Vector2(0.0, -14.0),
		pos + Vector2(12.0, -4.0),
	])
	draw_rect(Rect2(pos + Vector2(-9.0, -4.0), Vector2(18.0, 11.0)), Color(0.38, 0.28, 0.22, 1.0))
	draw_colored_polygon(roof, Color(0.95, 0.98, 1.0, 1.0))
	draw_rect(Rect2(pos + Vector2(-3.0, -1.0), Vector2(6.0, 5.0)), Color(1.0, 0.82, 0.34, 1.0))
	if font != null:
		draw_string(font, pos + Vector2(-24.0, 19.0), "Home", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 10, Color(0.98, 0.94, 0.78, 1.0))


func _draw_medicine_horizon(pos: Vector2, font: Font) -> void:
	# Distant Medicine Outpost beacon (serum crate + red-white cross emblem)
	var glow: float = 14.0 + sin(pulse_time * 3.0) * 1.5
	draw_circle(pos, glow, Color(0.96, 0.36, 0.34, 0.18))
	draw_rect(Rect2(pos + Vector2(-9.0, -9.0), Vector2(18.0, 18.0)), Color(0.96, 0.98, 1.0, 1.0))
	draw_rect(Rect2(pos + Vector2(-9.0, -9.0), Vector2(18.0, 18.0)), Color(0.22, 0.30, 0.40, 1.0), false, 1.5)
	draw_rect(Rect2(pos + Vector2(-2.0, -6.0), Vector2(4.0, 12.0)), Color(0.88, 0.22, 0.24, 1.0))
	draw_rect(Rect2(pos + Vector2(-6.0, -2.0), Vector2(12.0, 4.0)), Color(0.88, 0.22, 0.24, 1.0))
	if font != null:
		draw_string(font, pos + Vector2(-32.0, 22.0), "Medicine ->", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 10, Color(1.0, 0.92, 0.92, 1.0))
