class_name PaintedTerrainRenderer
extends Node2D

const TILE_PX: float = 32.0
const STRIP_COLS: int = 4
const SRC_TILE_PX: float = 128.0

var _tile_layer: TileMapLayer = null
var _biome_id: String = "tundra"
var _cavern_mode: bool = false
var _cells_by_coord: Dictionary = {}
var _used_cells: Array[Vector2i] = []

var _tex_ground: Texture2D = null
var _tex_subsoil: Texture2D = null
var _tex_ice: Texture2D = null
var _tex_deepsnow: Texture2D = null
var _tex_bridge: Texture2D = null
var _ready_hd: bool = false


func configure(tile_layer: TileMapLayer, biome_id: String) -> bool:
	_tile_layer = tile_layer
	_biome_id = biome_id
	_cavern_mode = false
	_cells_by_coord.clear()
	_used_cells.clear()
	_ready_hd = false

	if _tile_layer == null:
		return false

	var prefix: String = "pine" if biome_id == "pine_forest_stub" else "tundra"
	_tex_ground = _load_tex("res://assets/sprites/terrain_hd/%s_ground_hd.png" % prefix)
	_tex_subsoil = _load_tex("res://assets/sprites/terrain_hd/%s_subsoil_hd.png" % prefix)
	_tex_ice = _load_tex("res://assets/sprites/terrain_hd/%s_ice_hd.png" % prefix)
	_tex_deepsnow = _load_tex("res://assets/sprites/terrain_hd/%s_deepsnow_hd.png" % prefix)
	_tex_bridge = _load_tex("res://assets/sprites/terrain_hd/%s_bridge_hd.png" % prefix)

	if _tex_ground == null or _tex_subsoil == null:
		return false

	for cell: Vector2i in _tile_layer.get_used_cells():
		var atlas_c: Vector2i = _tile_layer.get_cell_atlas_coords(cell)
		_cells_by_coord[cell] = atlas_c.x
		_used_cells.append(cell)

	# Hide low-res procedural TileMapLayer visuals while preserving 100% of its physics & tile data!
	_tile_layer.self_modulate = Color(1.0, 1.0, 1.0, 0.0)
	global_position = _tile_layer.global_position
	_ready_hd = true
	queue_redraw()
	return true


func set_cavern_mode(enabled: bool) -> void:
	if _cavern_mode != enabled:
		_cavern_mode = enabled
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

	var base_tint: Color = Color(0.72, 0.84, 0.98, 1.0) if _cavern_mode else Color.WHITE
	var is_pine: bool = (_biome_id == "pine_forest_stub")
	var edge_outline: Color = Color(0.14, 0.20, 0.30, 0.72) if not is_pine else Color(0.18, 0.13, 0.09, 0.72)
	var lip_col: Color = Color(0.92, 0.96, 1.0, 0.92) if not is_pine else Color(0.40, 0.64, 0.32, 0.92)
	var lip_shade: Color = Color(0.62, 0.75, 0.88, 0.80) if not is_pine else Color(0.20, 0.38, 0.18, 0.80)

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
				var sub_src: Rect2 = Rect2(Vector2(float(col_idx) * SRC_TILE_PX, 0.0), Vector2(SRC_TILE_PX, SRC_TILE_PX))
				var sub_tint: Color = base_tint.darkened(0.06 if row_shift > 0.0 else 0.0)
				draw_texture_rect_region(_tex_subsoil, dest, sub_src, sub_tint)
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
			# Soft shaded painterly cliff bevel on exposed vertical sides
			if not has_l:
				draw_rect(Rect2(Vector2(x0, y0), Vector2(3.5, TILE_PX)), Color(0.08, 0.12, 0.20, 0.28))
				draw_line(Vector2(x0 + 0.6, y0 + 1.0), Vector2(x0 + 0.6, y0 + TILE_PX), edge_outline, 1.4, true)
			if not has_r:
				draw_rect(Rect2(Vector2(x0 + TILE_PX - 3.5, y0), Vector2(3.5, TILE_PX)), Color(0.08, 0.12, 0.20, 0.34))
				draw_line(Vector2(x0 + TILE_PX - 0.6, y0 + 1.0), Vector2(x0 + TILE_PX - 0.6, y0 + TILE_PX), edge_outline, 1.4, true)
			# Soft rounded organic snow/moss overhang puff at exposed cliff corners
			if not has_u and (tid == 0 or tid == 3):
				if not has_l:
					draw_circle(Vector2(x0 + 1.0, y0 + 3.5), 3.6, lip_shade)
					draw_circle(Vector2(x0 + 1.5, y0 + 2.5), 3.2, lip_col)
				if not has_r:
					draw_circle(Vector2(x0 + TILE_PX - 1.0, y0 + 3.5), 3.6, lip_shade)
					draw_circle(Vector2(x0 + TILE_PX - 1.5, y0 + 2.5), 3.2, lip_col)
			# Subtle shimmering highlight along exposed top of Ice & Deep Snow so surface rules stay crystal-clear
			if not has_u and tid == 2:
				draw_line(Vector2(x0, y0 + 1.0), Vector2(x0 + TILE_PX, y0 + 1.0), Color(0.88, 0.99, 1.0, 0.85), 2.0, true)
			elif not has_u and tid == 3:
				draw_line(Vector2(x0, y0 + 1.2), Vector2(x0 + TILE_PX, y0 + 1.2), lip_col, 2.2, true)

		elif tid == 4:
			# Hand-painted HD alpine cedar timber bridge (aligned cleanly to top 14px of cell)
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
			# Smooth painted crimson-faceted glacier spikes / forest thorn crystals (bottom 20px)
			_draw_painted_hazard_spikes(x0, y0, is_pine)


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
