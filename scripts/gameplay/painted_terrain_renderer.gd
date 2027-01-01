class_name PaintedTerrainRenderer
extends Node2D

const TILE_PX: float = 32.0
const STRIP_COLS: int = 4
const SRC_TILE_PX: float = 128.0
const BEDROCK_EXTRA_ROWS: int = 10

var _tile_layer: TileMapLayer = null
var _biome_id: String = "tundra"
var _cavern_mode: bool = false
var _time: float = 0.0
var _cells_by_coord: Dictionary = {}
var _used_cells: Array[Vector2i] = []
var _col_bottom_solid_y: Dictionary = {}
var _col_top_solid_y: Dictionary = {}
var _pits: Array[Dictionary] = []

var _tex_ground: Texture2D = null
var _tex_subsoil: Texture2D = null
var _tex_ice: Texture2D = null
var _tex_deepsnow: Texture2D = null
var _tex_bridge: Texture2D = null
var _tex_canyon: Texture2D = null
var _ready_hd: bool = false


func configure(tile_layer: TileMapLayer, biome_id: String) -> bool:
	_tile_layer = tile_layer
	_biome_id = biome_id
	_cavern_mode = false
	_cells_by_coord.clear()
	_used_cells.clear()
	_col_bottom_solid_y.clear()
	_col_top_solid_y.clear()
	_pits.clear()
	_ready_hd = false

	if _tile_layer == null:
		return false

	var prefix: String = "pine" if (biome_id == "pine_forest_stub" or biome_id == "ghost_timber") else "tundra"
	_tex_ground = _load_tex("res://assets/sprites/terrain_hd/%s_ground_hd.png" % prefix)
	_tex_subsoil = _load_tex("res://assets/sprites/terrain_hd/%s_subsoil_hd.png" % prefix)
	_tex_ice = _load_tex("res://assets/sprites/terrain_hd/%s_ice_hd.png" % prefix)
	_tex_deepsnow = _load_tex("res://assets/sprites/terrain_hd/%s_deepsnow_hd.png" % prefix)
	_tex_bridge = _load_tex("res://assets/sprites/terrain_hd/%s_bridge_hd.png" % prefix)
	_tex_canyon = _load_tex("res://assets/sprites/terrain_hd/%s_canyon_hd.png" % prefix)

	if _tex_ground == null or _tex_subsoil == null:
		return false

	var min_x: int = 999999
	var max_x: int = -999999
	for cell: Vector2i in _tile_layer.get_used_cells():
		var atlas_c: Vector2i = _tile_layer.get_cell_atlas_coords(cell)
		var tid: int = atlas_c.x
		_cells_by_coord[cell] = tid
		_used_cells.append(cell)
		min_x = mini(min_x, cell.x)
		max_x = maxi(max_x, cell.x)
		if tid == 0 or tid == 1 or tid == 2 or tid == 3:
			if not _col_bottom_solid_y.has(cell.x) or cell.y > int(_col_bottom_solid_y[cell.x]):
				_col_bottom_solid_y[cell.x] = cell.y
			if not _col_top_solid_y.has(cell.x) or cell.y < int(_col_top_solid_y[cell.x]):
				_col_top_solid_y[cell.x] = cell.y

	_detect_pit_canyons(min_x, max_x)

	# Hide low-res procedural TileMapLayer visuals while preserving 100% of its physics & tile data
	_tile_layer.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	global_position = _tile_layer.global_position
	_ready_hd = true
	queue_redraw()
	return true


func _detect_pit_canyons(min_x: int, max_x: int) -> void:
	if min_x > max_x:
		return
	# Scan contiguous empty floor runs flanked on both sides by solid cliff columns.
	# Runs >= 10 columns wide are inter-zone separators (e.g., main trail -> subterranean cave vault), not jumpable pits.
	var cx: int = min_x
	while cx <= max_x:
		if not _col_bottom_solid_y.has(cx):
			var start_col: int = cx
			while cx <= max_x and not _col_bottom_solid_y.has(cx):
				cx += 1
			var end_col: int = cx - 1
			var span: int = end_col - start_col + 1
			if span >= 1 and span <= 9 and _col_top_solid_y.has(start_col - 1) and _col_top_solid_y.has(end_col + 1):
				var left_top: int = int(_col_top_solid_y[start_col - 1])
				var right_top: int = int(_col_top_solid_y[end_col + 1])
				var left_bot: int = int(_col_bottom_solid_y[start_col - 1])
				var right_bot: int = int(_col_bottom_solid_y[end_col + 1])
				_pits.append({
					"start_col": start_col,
					"end_col": end_col,
					"lip_y": float(mini(left_top, right_top)) * TILE_PX,
					"bot_y": float(maxi(left_bot, right_bot) + BEDROCK_EXTRA_ROWS) * TILE_PX,
				})
		else:
			cx += 1


func set_cavern_mode(enabled: bool) -> void:
	if _cavern_mode != enabled:
		_cavern_mode = enabled
		queue_redraw()


func _process(delta: float) -> void:
	if _ready_hd and not _pits.is_empty():
		_time += delta
		queue_redraw()


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


func _is_solid_mass(cell: Vector2i) -> bool:
	if not _cells_by_coord.has(cell):
		return false
	var tid: int = int(_cells_by_coord[cell])
	return tid == 0 or tid == 1 or tid == 2 or tid == 3


func _draw() -> void:
	if not _ready_hd:
		return

	var base_tint: Color = Color.WHITE
	if _cavern_mode:
		base_tint = Color(0.72, 0.84, 0.98, 1.0)
	elif _biome_id == "alpine_pass":
		base_tint = Color(0.86, 0.90, 0.98, 1.0)
	elif _biome_id == "yukon_river":
		base_tint = Color(0.88, 0.98, 1.0, 1.0)
	elif _biome_id == "bering_coast":
		base_tint = Color(0.80, 0.86, 0.98, 1.0)
	elif _biome_id == "ghost_timber":
		base_tint = Color(0.95, 0.84, 0.78, 1.0)
	var is_pine: bool = (_biome_id == "pine_forest_stub" or _biome_id == "ghost_timber")
	var is_ghost: bool = (_biome_id == "ghost_timber")
	var edge_outline: Color = Color(0.14, 0.20, 0.30, 0.72) if not is_pine else Color(0.18, 0.13, 0.09, 0.72)
	var lip_col: Color = Color(0.92, 0.96, 1.0, 0.92) if not is_pine else (Color(0.68, 0.44, 0.24, 0.92) if is_ghost else Color(0.40, 0.64, 0.32, 0.92))
	var lip_shade: Color = Color(0.62, 0.75, 0.88, 0.80) if not is_pine else (Color(0.36, 0.22, 0.12, 0.80) if is_ghost else Color(0.20, 0.38, 0.18, 0.80))

	# Pass 0: World-Space Obstacle-Aligned Canyon / Ravine Chasms directly behind every jumpable pit!
	if not _cavern_mode:
		for pit: Dictionary in _pits:
			_draw_pit_canyon(pit, is_pine)

	# Pass 0.5: Deep Bedrock Extension below every solid column so ground ALWAYS extends past the bottom edge!
	for col_v: Variant in _col_bottom_solid_y.keys():
		var cx: int = int(col_v)
		var bot_row: int = int(_col_bottom_solid_y[cx])
		var x0: float = float(cx) * TILE_PX
		var col_idx: int = posmod(cx, STRIP_COLS)
		var src: Rect2 = Rect2(Vector2(float(col_idx) * SRC_TILE_PX, 0.0), Vector2(SRC_TILE_PX, SRC_TILE_PX))
		for extra: int in range(1, BEDROCK_EXTRA_ROWS + 1):
			var y0: float = float(bot_row + extra) * TILE_PX
			var depth_t: float = clampf(float(extra) / 6.0, 0.0, 1.0)
			var dark_mul: float = lerpf(0.92, 0.38, depth_t)
			var row_tint: Color = Color(base_tint.r * dark_mul, base_tint.g * dark_mul, base_tint.b * (dark_mul + 0.04 * depth_t), 1.0)
			draw_texture_rect_region(_tex_subsoil, Rect2(Vector2(x0, y0), Vector2(TILE_PX, TILE_PX)), src, row_tint)

	# Pass 1: Draw seamless 4-tile-wide panoramic painted HD tiles (Ground, Subsoil, Ice, Deep Snow)
	for cell: Vector2i in _used_cells:
		var tid: int = int(_cells_by_coord[cell])
		var x0: float = float(cell.x) * TILE_PX
		var y0: float = float(cell.y) * TILE_PX
		var col_idx: int = posmod(cell.x, STRIP_COLS)
		var dest: Rect2 = Rect2(Vector2(x0, y0), Vector2(TILE_PX, TILE_PX))
		var src: Rect2 = Rect2(Vector2(float(col_idx) * SRC_TILE_PX, 0.0), Vector2(SRC_TILE_PX, SRC_TILE_PX))

		match tid:
			0:
				draw_texture_rect_region(_tex_ground, dest, src, base_tint)
			1:
				var row_shift: float = float(posmod(cell.y, 2)) * 16.0
				var sub_tint: Color = base_tint.darkened(0.05 if row_shift > 0.0 else 0.0)
				draw_texture_rect_region(_tex_subsoil, dest, src, sub_tint)
			2:
				if _tex_ice != null:
					draw_texture_rect_region(_tex_ice, dest, src, base_tint)
			3:
				if _tex_deepsnow != null:
					draw_texture_rect_region(_tex_deepsnow, dest, src, base_tint)

	# Pass 2: Soft organic cliff-edge shading, overhanging snow/moss lips, HD timber bridges & hazard crystals
	for cell: Vector2i in _used_cells:
		var tid: int = int(_cells_by_coord[cell])
		var x0: float = float(cell.x) * TILE_PX
		var y0: float = float(cell.y) * TILE_PX
		var col_idx: int = posmod(cell.x, STRIP_COLS)

		if tid == 0 or tid == 1 or tid == 2 or tid == 3:
			var has_l: bool = _is_solid_mass(cell + Vector2i(-1, 0))
			var has_r: bool = _is_solid_mass(cell + Vector2i(1, 0))
			var has_u: bool = _is_solid_mass(cell + Vector2i(0, -1))
			if not has_l:
				draw_rect(Rect2(Vector2(x0, y0), Vector2(3.5, TILE_PX)), Color(0.08, 0.12, 0.20, 0.28))
				draw_line(Vector2(x0 + 0.6, y0 + 1.0), Vector2(x0 + 0.6, y0 + TILE_PX), edge_outline, 1.4, true)
			if not has_r:
				draw_rect(Rect2(Vector2(x0 + TILE_PX - 3.5, y0), Vector2(3.5, TILE_PX)), Color(0.08, 0.12, 0.20, 0.34))
				draw_line(Vector2(x0 + TILE_PX - 0.6, y0 + 1.0), Vector2(x0 + TILE_PX - 0.6, y0 + TILE_PX), edge_outline, 1.4, true)
			if not has_u and (tid == 0 or tid == 3):
				if not has_l:
					draw_circle(Vector2(x0 + 1.0, y0 + 3.5), 3.6, lip_shade)
					draw_circle(Vector2(x0 + 1.5, y0 + 2.5), 3.2, lip_col)
				if not has_r:
					draw_circle(Vector2(x0 + TILE_PX - 1.0, y0 + 3.5), 3.6, lip_shade)
					draw_circle(Vector2(x0 + TILE_PX - 1.5, y0 + 2.5), 3.2, lip_col)
			if not has_u and tid == 2:
				draw_line(Vector2(x0, y0 + 1.0), Vector2(x0 + TILE_PX, y0 + 1.0), Color(0.88, 0.99, 1.0, 0.78), 1.6, true)
				# Soft snow/moss drift transition where normal ground meets Slip Ice edge
				if has_l and int(_cells_by_coord[cell + Vector2i(-1, 0)]) == 0:
					draw_colored_polygon(PackedVector2Array([
						Vector2(x0 - 2.0, y0), Vector2(x0 + 7.0, y0),
						Vector2(x0 + 3.0, y0 + 8.0), Vector2(x0 - 2.0, y0 + 11.0),
					]), lip_col)
				if has_r and int(_cells_by_coord[cell + Vector2i(1, 0)]) == 0:
					draw_colored_polygon(PackedVector2Array([
						Vector2(x0 + TILE_PX + 2.0, y0), Vector2(x0 + TILE_PX - 7.0, y0),
						Vector2(x0 + TILE_PX - 3.0, y0 + 8.0), Vector2(x0 + TILE_PX + 2.0, y0 + 11.0),
					]), lip_col)
			elif not has_u and tid == 3:
				if not is_pine:
					draw_line(Vector2(x0, y0 + 1.2), Vector2(x0 + TILE_PX, y0 + 1.2), Color(0.95, 0.98, 1.0, 0.65), 1.6, true)

		elif tid == 4:
			if _tex_bridge != null:
				var b_src: Rect2 = Rect2(Vector2(float(col_idx) * SRC_TILE_PX, 0.0), Vector2(SRC_TILE_PX, 64.0))
				var b_dest: Rect2 = Rect2(Vector2(x0, y0 - 2.0), Vector2(TILE_PX, 15.0))
				draw_texture_rect_region(_tex_bridge, b_dest, b_src, base_tint)
				var has_bl: bool = _cells_by_coord.has(cell + Vector2i(-1, 0)) and int(_cells_by_coord[cell + Vector2i(-1, 0)]) == 4
				var has_br: bool = _cells_by_coord.has(cell + Vector2i(1, 0)) and int(_cells_by_coord[cell + Vector2i(1, 0)]) == 4
				if not has_bl:
					draw_rect(Rect2(Vector2(x0, y0 + 2.0), Vector2(2.2, 10.0)), Color(0.20, 0.13, 0.08, 0.88))
				if not has_br:
					draw_rect(Rect2(Vector2(x0 + TILE_PX - 2.2, y0 + 2.0), Vector2(2.2, 10.0)), Color(0.20, 0.13, 0.08, 0.88))

		elif tid == 5:
			_draw_painted_hazard_spikes(x0, y0, is_pine)


func _draw_pit_canyon(pit: Dictionary, is_pine: bool) -> void:
	# Draws a hand-painted receding canyon / ravine chasm aligned directly inside the pit opening
	var x_left: float = float(int(pit["start_col"])) * TILE_PX
	var x_right: float = float(int(pit["end_col"]) + 1) * TILE_PX
	var w: float = x_right - x_left
	var lip_y: float = float(pit["lip_y"])
	var bot_y: float = float(pit["bot_y"])
	var h: float = maxf(180.0, bot_y - lip_y)

	if _tex_canyon != null:
		# Softly overlap 4px behind the foreground cliff lips so rock edges seamlessly interlock
		var dest: Rect2 = Rect2(Vector2(x_left - 4.0, lip_y - 2.0), Vector2(w + 8.0, h + 4.0))
		draw_texture_rect(_tex_canyon, dest, false)
		# Gentle breathing abyss mist glow drifting up through the gorge
		var mist_col: Color = Color(0.58, 0.84, 0.98, 0.08 + 0.04 * sin(_time * 1.1 + x_left * 0.01)) if not is_pine else Color(0.84, 0.90, 0.72, 0.08 + 0.04 * sin(_time * 1.1 + x_left * 0.01))
		draw_rect(Rect2(Vector2(x_left, lip_y + 28.0), Vector2(w, h - 28.0)), mist_col)
		return

	draw_rect(Rect2(Vector2(x_left, lip_y), Vector2(w, h)), Color(0.08, 0.14, 0.24, 0.85))


func _draw_painted_hazard_spikes(x0: float, y0: float, is_pine: bool) -> void:
	var base_y: float = y0 + TILE_PX
	var base_col: Color = Color(0.22, 0.28, 0.40, 0.95) if not is_pine else Color(0.26, 0.18, 0.12, 0.95)
	var lit_col: Color = Color(0.98, 0.42, 0.44, 0.96) if not is_pine else Color(0.96, 0.48, 0.26, 0.96)
	var dark_col: Color = Color(0.68, 0.14, 0.22, 0.96) if not is_pine else Color(0.66, 0.18, 0.12, 0.96)
	var glow_col: Color = Color(1.0, 0.36, 0.38, 0.18) if not is_pine else Color(1.0, 0.44, 0.20, 0.18)
	var outline: Color = Color(0.24, 0.06, 0.10, 0.85)

	draw_circle(Vector2(x0 + 16.0, base_y - 10.0), 15.0, glow_col)
	draw_rect(Rect2(Vector2(x0 + 1.0, base_y - 4.0), Vector2(30.0, 4.0)), base_col)

	for i: int in range(3):
		var cx: float = x0 + 5.5 + float(i) * 10.5
		var h: float = 20.0 if i == 1 else 17.5
		var left_face: PackedVector2Array = PackedVector2Array([
			Vector2(cx - 4.8, base_y - 2.0),
			Vector2(cx, base_y - h),
			Vector2(cx, base_y - 2.0),
		])
		var right_face: PackedVector2Array = PackedVector2Array([
			Vector2(cx, base_y - 2.0),
			Vector2(cx, base_y - h),
			Vector2(cx + 4.8, base_y - 2.0),
		])
		draw_colored_polygon(left_face, lit_col)
		draw_colored_polygon(right_face, dark_col)
		draw_line(Vector2(cx, base_y - h + 1.0), Vector2(cx - 1.2, base_y - 5.0), Color(1.0, 0.92, 0.92, 0.85), 1.2, true)
		draw_polyline(PackedVector2Array([
			Vector2(cx - 4.8, base_y - 2.0),
			Vector2(cx, base_y - h),
			Vector2(cx + 4.8, base_y - 2.0),
		]), outline, 1.2, true)
