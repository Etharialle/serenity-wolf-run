extends SceneTree

## Two-phase headless generator for crisp V0.1 graybox PNG textures, TileSets,
## BiomeConfig .tres resources, and editable Godot 4.8 TileMapLayer level scenes.
##
## Run:
##   1) godot --headless -s res://tools/generate_v01_assets.gd -- --textures
##   2) godot --headless --import
##   3) godot --headless -s res://tools/generate_v01_assets.gd -- --resources

const TILE_PX: int = 32


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var mode: String = "--all"
	if args.has("--textures"):
		mode = "--textures"
	elif args.has("--resources"):
		mode = "--resources"

	if mode == "--textures" or mode == "--all":
		_generate_all_textures()
	if mode == "--resources" or mode == "--all":
		_generate_tilesets_and_biomes()
		_generate_level_scenes()

	print("generate_v01_assets.gd finished (%s)." % mode)
	quit(0)


func _ensure_dir(res_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(res_dir))


func _generate_all_textures() -> void:
	_ensure_dir("res://assets/sprites")
	_ensure_dir("res://assets/maps")

	# 6 tiles x 32px = 192x32 atlas
	# Slot 0: Packed Snow/Ground (normal)
	# Slot 1: Deep Subsoil/Rock (normal)
	# Slot 2: Slip Ice (slip_ice)
	# Slot 3: Deep Snow / Moss (deep_snow)
	# Slot 4: One-Way Ledge (one_way)
	# Slot 5: Spikes Hazard (hazard)
	_build_tileset_png(
		"res://assets/sprites/tundra_tiles.png",
		Color(0.86, 0.93, 0.98), Color(0.55, 0.67, 0.78),
		Color(0.36, 0.44, 0.56), Color(0.27, 0.34, 0.45),
		Color(0.45, 0.86, 0.98), Color(0.75, 0.96, 1.0),
		Color(0.94, 0.97, 1.0),  Color(0.76, 0.84, 0.93),
		Color(0.68, 0.84, 0.95), Color(0.42, 0.56, 0.70),
		Color(0.92, 0.28, 0.32), Color(1.0, 0.82, 0.82)
	)
	_build_tileset_png(
		"res://assets/sprites/pine_tiles.png",
		Color(0.28, 0.58, 0.34), Color(0.34, 0.25, 0.18),
		Color(0.26, 0.20, 0.15), Color(0.19, 0.14, 0.11),
		Color(0.32, 0.66, 0.68), Color(0.62, 0.88, 0.86),
		Color(0.42, 0.62, 0.26), Color(0.26, 0.44, 0.18),
		Color(0.52, 0.36, 0.22), Color(0.36, 0.24, 0.14),
		Color(0.88, 0.32, 0.20), Color(1.0, 0.78, 0.58)
	)

	_build_parallax_mountains("res://assets/sprites/tundra_peaks.png", Color(0.58, 0.71, 0.84, 0.85), Color(0.88, 0.94, 0.99, 0.9), 150, 72)
	_build_parallax_mountains("res://assets/sprites/tundra_drifts.png", Color(0.70, 0.81, 0.91, 0.90), Color(0.94, 0.97, 1.0, 0.95), 220, 38)
	_build_parallax_pines("res://assets/sprites/pine_canopy.png", Color(0.18, 0.36, 0.26, 0.88), Color(0.25, 0.48, 0.32, 0.92), 165)
	_build_parallax_pines("res://assets/sprites/pine_trunks.png", Color(0.13, 0.26, 0.19, 0.92), Color(0.20, 0.38, 0.25, 0.95), 225)
	_build_overworld_map("res://assets/maps/w1_tundra.png")


func _build_tileset_png(
	out_path: String,
	top_c: Color, body_c: Color,
	rock_a: Color, rock_b: Color,
	ice_a: Color, ice_b: Color,
	snow_a: Color, snow_b: Color,
	ledge_a: Color, ledge_b: Color,
	spike_a: Color, spike_b: Color
) -> void:
	var img: Image = Image.create(TILE_PX * 6, TILE_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Tile 0: Top ground block
	_fill_rect(img, 0, 0, 32, 32, body_c)
	_fill_rect(img, 0, 0, 32, 9, top_c)
	_fill_rect(img, 0, 9, 32, 2, top_c.darkened(0.18))
	_outline_rect(img, 0, 0, 32, 32, body_c.darkened(0.22))

	# Tile 1: Subsoil/rock block
	_fill_rect(img, 32, 0, 32, 32, rock_a)
	_fill_rect(img, 36, 6, 10, 8, rock_b)
	_fill_rect(img, 49, 17, 11, 9, rock_b)
	_outline_rect(img, 32, 0, 32, 32, rock_b.darkened(0.2))

	# Tile 2: Slip Ice
	_fill_rect(img, 64, 0, 32, 32, ice_a)
	_fill_rect(img, 64, 0, 32, 6, ice_b)
	for i: int in range(20):
		img.set_pixel(68 + i, 10 + (i / 2), ice_b)
		img.set_pixel(74 + (i / 2), 16 + (i / 2), ice_b)
	_outline_rect(img, 64, 0, 32, 32, ice_a.darkened(0.25))

	# Tile 3: Deep Snow / Moss
	_fill_rect(img, 96, 0, 32, 32, snow_b)
	_fill_rect(img, 96, 0, 32, 13, snow_a)
	for x: int in range(0, 32, 8):
		_fill_rect(img, 96 + x, 12, 5, 4, snow_a)
	_outline_rect(img, 96, 0, 32, 32, snow_b.darkened(0.2))

	# Tile 4: One-way ledge (top 10 px solid slab)
	_fill_rect(img, 128, 0, 32, 10, ledge_b)
	_fill_rect(img, 128, 0, 32, 5, ledge_a)
	_outline_rect(img, 128, 0, 32, 10, ledge_b.darkened(0.3))

	# Tile 5: Hazard Spikes (3 crisp triangular spikes rising from bottom)
	for s: int in range(3):
		var base_x: int = 160 + s * 10 + 1
		for row: int in range(20):
			var y: int = 31 - row
			var half_w: int = maxi(1, int((20 - row) / 4))
			var cx: int = base_x + 4
			for dx: int in range(-half_w, half_w + 1):
				var px: int = clampi(cx + dx, 160, 191)
				var col: Color = spike_b if dx == 0 else spike_a
				img.set_pixel(px, y, col)

	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_parallax_mountains(out_path: String, col_body: Color, col_cap: Color, base_y: int, amp: int) -> void:
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for x: int in range(w):
		var t: float = float(x) / float(w) * TAU
		var ridge: float = sin(t * 2.0) * 0.55 + sin(t * 5.0 + 1.2) * 0.30 + cos(t * 3.0 + 0.5) * 0.15
		var top_y: int = clampi(base_y - int(ridge * float(amp)), 20, h - 10)
		for y: int in range(top_y, h):
			var c: Color = col_cap if (y - top_y) < 14 else col_body
			img.set_pixel(x, y, c)
	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_parallax_pines(out_path: String, col_dark: Color, col_light: Color, base_y: int) -> void:
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_fill_rect(img, 0, base_y + 40, w, h - (base_y + 40), col_dark)
	for tx: int in range(20, w, 40):
		var tree_h: int = 64 + ((tx * 17) % 36)
		var peak_y: int = base_y + 40 - tree_h
		for row: int in range(tree_h):
			var half_w: int = int(float(row) * 0.28)
			var y: int = peak_y + row
			if y < 0 or y >= h:
				continue
			for dx: int in range(-half_w, half_w + 1):
				var px: int = (tx + dx + w) % w
				var c: Color = col_light if dx < 0 else col_dark
				img.set_pixel(px, y, c)
	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_overworld_map(out_path: String) -> void:
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	# Deep arctic sea
	img.fill(Color(0.24, 0.42, 0.58, 1.0))
	# Snowy tundra island plateau
	for y: int in range(44, 316):
		for x: int in range(52, 588):
			var nx: float = (float(x) - 320.0) / 260.0
			var ny: float = (float(y) - 180.0) / 128.0
			var wobble: float = sin(float(x) * 0.03) * 0.07 + cos(float(y) * 0.04) * 0.07
			var d: float = nx * nx + ny * ny + wobble
			if d < 0.92:
				var col: Color = Color(0.84, 0.91, 0.96, 1.0)
				if d > 0.78:
					col = Color(0.66, 0.78, 0.88, 1.0)
				elif x > 440:
					# Hint of Pine Forest transition on the east edge!
					col = Color(0.64, 0.79, 0.68, 1.0)
				img.set_pixel(x, y, col)
	# Decorative ridge markers in northern tundra
	for mx: int in [170, 225, 290, 390, 445]:
		for row: int in range(22):
			for dx: int in range(-row, row + 1):
				var px: int = clampi(mx + dx, 0, w - 1)
				var py: int = clampi(84 + row, 0, h - 1)
				img.set_pixel(px, py, Color(0.95, 0.98, 1.0, 1.0) if row < 9 else Color(0.56, 0.68, 0.79, 1.0))
	img.save_png(ProjectSettings.globalize_path(out_path))


func _fill_rect(img: Image, rx: int, ry: int, rw: int, rh: int, col: Color) -> void:
	for y: int in range(ry, mini(ry + rh, img.get_height())):
		for x: int in range(rx, mini(rx + rw, img.get_width())):
			img.set_pixel(x, y, col)


func _outline_rect(img: Image, rx: int, ry: int, rw: int, rh: int, col: Color) -> void:
	for x: int in range(rx, mini(rx + rw, img.get_width())):
		img.set_pixel(x, ry, col)
		img.set_pixel(x, mini(ry + rh - 1, img.get_height() - 1), col)
	for y: int in range(ry, mini(ry + rh, img.get_height())):
		img.set_pixel(rx, y, col)
		img.set_pixel(mini(rx + rw - 1, img.get_width() - 1), y, col)


func _generate_tilesets_and_biomes() -> void:
	_ensure_dir("res://data/biomes")

	var tundra_ts: TileSet = _create_tileset("res://assets/sprites/tundra_tiles.png")
	ResourceSaver.save(tundra_ts, "res://data/biomes/tundra_tileset.tres")

	var pine_ts: TileSet = _create_tileset("res://assets/sprites/pine_tiles.png")
	ResourceSaver.save(pine_ts, "res://data/biomes/pine_tileset.tres")

	var tundra_biome: BiomeConfig = BiomeConfig.new()
	tundra_biome.id = "tundra"
	tundra_biome.display_name = "Snowy Tundra"
	tundra_biome.tile_set = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	tundra_biome.clear_color = Color(0.76, 0.86, 0.95, 1.0)
	tundra_biome.particle_preset = "snow"
	tundra_biome.ground_accel_mul = 0.88
	tundra_biome.ground_friction_mul = 0.42
	tundra_biome.air_drag_mul = 0.95
	tundra_biome.dig_in_decel_mul = 3.4
	tundra_biome.pounce_impulse_mul = 1.05
	tundra_biome.slip_ice_friction_mul = 0.16
	tundra_biome.deep_snow_speed_mul = 0.58
	tundra_biome.hazard_knockback = 260.0
	tundra_biome.parallax_layers = [
		_make_parallax_cfg("res://assets/sprites/tundra_peaks.png", Vector2(0.18, 0.04), Color(0.92, 0.96, 1.0, 1.0)),
		_make_parallax_cfg("res://assets/sprites/tundra_drifts.png", Vector2(0.42, 0.08), Color(1.0, 1.0, 1.0, 1.0)),
	]
	ResourceSaver.save(tundra_biome, "res://data/biomes/tundra.tres")

	var pine_biome: BiomeConfig = BiomeConfig.new()
	pine_biome.id = "pine_forest_stub"
	pine_biome.display_name = "Pine Forest"
	pine_biome.tile_set = ResourceLoader.load("res://data/biomes/pine_tileset.tres") as TileSet
	pine_biome.clear_color = Color(0.62, 0.78, 0.68, 1.0)
	pine_biome.particle_preset = "pine_needles"
	pine_biome.ground_accel_mul = 1.25
	pine_biome.ground_friction_mul = 1.15
	pine_biome.air_drag_mul = 1.0
	pine_biome.dig_in_decel_mul = 2.4
	pine_biome.pounce_impulse_mul = 0.96
	pine_biome.slip_ice_friction_mul = 0.45
	pine_biome.deep_snow_speed_mul = 0.72
	pine_biome.hazard_knockback = 240.0
	pine_biome.parallax_layers = [
		_make_parallax_cfg("res://assets/sprites/pine_canopy.png", Vector2(0.20, 0.05), Color(0.92, 1.0, 0.94, 1.0)),
		_make_parallax_cfg("res://assets/sprites/pine_trunks.png", Vector2(0.48, 0.10), Color(1.0, 1.0, 1.0, 1.0)),
	]
	ResourceSaver.save(pine_biome, "res://data/biomes/pine_forest_stub.tres")


func _make_parallax_cfg(tex_path: String, scroll: Vector2, tint: Color) -> ParallaxLayerConfig:
	var cfg: ParallaxLayerConfig = ParallaxLayerConfig.new()
	cfg.texture = ResourceLoader.load(tex_path) as Texture2D
	cfg.scroll_scale = scroll
	cfg.tint = tint
	cfg.repeat_size = Vector2(640.0, 0.0)
	return cfg


func _create_tileset(atlas_path: String) -> TileSet:
	var ts: TileSet = TileSet.new()
	ts.tile_size = Vector2i(TILE_PX, TILE_PX)
	ts.add_physics_layer()
	ts.set_physics_layer_collision_layer(0, 1)
	ts.set_physics_layer_collision_mask(0, 0)
	ts.add_custom_data_layer()
	ts.set_custom_data_layer_name(0, "surface_tag")
	ts.set_custom_data_layer_type(0, TYPE_STRING)

	var source: TileSetAtlasSource = TileSetAtlasSource.new()
	source.texture = ResourceLoader.load(atlas_path) as Texture2D
	source.texture_region_size = Vector2i(TILE_PX, TILE_PX)
	ts.add_source(source, 0)

	var full_box: PackedVector2Array = PackedVector2Array([
		Vector2(-16.0, -16.0),
		Vector2(16.0, -16.0),
		Vector2(16.0, 16.0),
		Vector2(-16.0, 16.0),
	])
	var ledge_box: PackedVector2Array = PackedVector2Array([
		Vector2(-16.0, -16.0),
		Vector2(16.0, -16.0),
		Vector2(16.0, -6.0),
		Vector2(-16.0, -6.0),
	])

	var tags: Array[String] = ["normal", "normal", "slip_ice", "deep_snow", "one_way", "hazard"]
	for col_idx: int in range(6):
		var coords: Vector2i = Vector2i(col_idx, 0)
		source.create_tile(coords)
		var td: TileData = source.get_tile_data(coords, 0)
		td.set_custom_data("surface_tag", tags[col_idx])
		if col_idx <= 3:
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, full_box)
		elif col_idx == 4:
			td.add_collision_polygon(0)
			td.set_collision_polygon_points(0, 0, ledge_box)
			td.set_collision_polygon_one_way(0, 0, true)
			td.set_collision_polygon_one_way_margin(0, 0, 4.0)
		# col_idx == 5 (hazard spikes) has no solid block so wolf clips into spikes cleanly and triggers knockback.

	return ts


func _generate_level_scenes() -> void:
	_ensure_dir("res://scenes/levels")
	var tundra_ts: TileSet = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	var pine_ts: TileSet = ResourceLoader.load("res://data/biomes/pine_tileset.tres") as TileSet

	# Legend:
	# '#' = Packed Snow/Ground (0,0)  'B' = Subsoil rock (1,0)
	# 'I' = Slip Ice (2,0)            'D' = Deep Snow (3,0)
	# '-' = One-Way Ledge (4,0)       '^' = Hazard Spikes (5,0)
	# 'W' = WolfSpawn                 'G' = GoalCairn
	# 'P' = PowerupPickup (GROW)      'F' = PowerupPickup (FROSTWAVE)
	# 'K' = PowerupPickup (SKYSTEP)   'X' = BreakableBlock (32x32 cracked ice/timber)
	# 'M' = SnowMite (Goomba patrol)  'R' = RimeShell (Koopa shellback)

	# Stage 1: First Drift (68 x 16 — Intro + Dual-Branch Fork Showcase)
	# Golden Path (PUP): every climb <= 2 tiles (64px), gaps <= 4 tiles, zero mandatory breaks.
	# Sky Lane (SKYSTEP): ledges 4-5 tiles (128-160px) above mid platforms.
	# Pocket Tunnel (FROSTWAVE): cracked-ice wall (X) guarding RimeShell + SnowMite bowling tunnel.
	var stage1_rows: Array[String] = [
		"....................................................................",
		"....................................................................",
		"....................................................................",
		"....................................................................",
		"............................................------..................",
		"..................................-----.............................",
		"......................................................----..........",
		"....................................................................",
		"...........................K........................................",
		"..........................----......................................",
		".........P................F.......#########.........................",
		".......-----.............----..---X........X...............---......",
		"..W............M..................X..R...M.X.......^.....M.......G..",
		"#################...######IIIIII..###########DDDD#####IIII....######",
		"BBBBBBBBBBBBBBBBB...BBBBBBBBBBBB..BBBBBBBBBBBBBBBBBBBBBBBB....BBBBBB",
		"BBBBBBBBBBBBBBBBB...BBBBBBBBBBBB..BBBBBBBBBBBBBBBBBBBBBBBB....BBBBBB",
	]
	_save_level_scene("res://scenes/levels/w1_01_drift.tscn", "W1_01_Drift", tundra_ts, stage1_rows)

	# Stage 2: Glacier Ridge (40 x 16 — Aerial Chains & Ice Shell Bowling)
	# Ground RimeShell (R) bowls straight down Slip Ice through 2 SnowMites and shatters X -> F alcove!
	var stage2_rows: Array[String] = [
		"........................................",
		"........................................",
		"........................................",
		"........................................",
		".......................-----............",
		"..............-----.....................",
		"........................................",
		"........................................",
		".........K..............................",
		"........----............................",
		".....P.......................#####......",
		"....----..................---X..........",
		"..W..........R.....M...M.....X.F.....G..",
		"##########..IIIIIIIIIIIIIIIIII##########",
		"BBBBBBBBBB..BBBBBBBBBBBBBBBBBBBBBBBBBBBB",
		"BBBBBBBBBB..BBBBBBBBBBBBBBBBBBBBBBBBBBBB",
	]
	_save_level_scene("res://scenes/levels/w1_02_glacier.tscn", "W1_02_Glacier", tundra_ts, stage2_rows)

	# Stage 3: Timber Edge (20 x 13 — Pine Forest Zero-Code Biome-Swap Sandbox)
	var stage3_rows: Array[String] = [
		"....................",
		"....................",
		"............----....",
		"....................",
		"....................",
		"........K...........",
		".......---..........",
		"....P.......---.....",
		"...---..............",
		"..W...F..M.R.X...G..",
		"#####DDD############",
		"BBBBBBBBBBBBBBBBBBBB",
		"BBBBBBBBBBBBBBBBBBBB",
	]
	_save_level_scene("res://scenes/levels/w1_03_timber.tscn", "W1_03_Timber", pine_ts, stage3_rows)


func _save_level_scene(out_path: String, root_name: String, ts: TileSet, rows: Array[String]) -> void:
	var root: Node2D = Node2D.new()
	root.name = root_name

	var terrain: TileMapLayer = TileMapLayer.new()
	terrain.name = "Terrain"
	terrain.tile_set = ts
	root.add_child(terrain)
	terrain.owner = root

	var goal_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/goal_cairn.tscn") as PackedScene
	var powerup_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/powerup_pickup.tscn") as PackedScene
	var block_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/breakable_block.tscn") as PackedScene
	var mite_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/snow_mite.tscn") as PackedScene
	var shell_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/rime_shell.tscn") as PackedScene
	var pu_count: int = 0
	var block_count: int = 0
	var mite_count: int = 0
	var shell_count: int = 0

	for y: int in range(rows.size()):
		var row: String = rows[y]
		for x: int in range(row.length()):
			var ch: String = row.substr(x, 1)
			var cell_bottom_center: Vector2 = Vector2(float(x) * float(TILE_PX) + 16.0, float(y + 1) * float(TILE_PX))
			match ch:
				"#":
					terrain.set_cell(Vector2i(x, y), 0, Vector2i(0, 0))
				"B":
					terrain.set_cell(Vector2i(x, y), 0, Vector2i(1, 0))
				"I":
					terrain.set_cell(Vector2i(x, y), 0, Vector2i(2, 0))
				"D":
					terrain.set_cell(Vector2i(x, y), 0, Vector2i(3, 0))
				"-":
					terrain.set_cell(Vector2i(x, y), 0, Vector2i(4, 0))
				"^":
					terrain.set_cell(Vector2i(x, y), 0, Vector2i(5, 0))
				"W":
					var spawn: Marker2D = Marker2D.new()
					spawn.name = "WolfSpawn"
					spawn.position = cell_bottom_center
					root.add_child(spawn)
					spawn.owner = root
				"G":
					var goal: Node2D = goal_packed.instantiate() as Node2D
					goal.name = "GoalCairn"
					goal.position = cell_bottom_center
					root.add_child(goal)
					goal.owner = root
				"P", "F", "K":
					pu_count += 1
					var pu: Node2D = powerup_packed.instantiate() as Node2D
					pu.name = "PowerupPickup_%d" % pu_count
					pu.position = cell_bottom_center
					if ch == "F":
						pu.set("kind", 1) # GameRouter.PowerupKind.FROSTWAVE
					elif ch == "K":
						pu.set("kind", 2) # GameRouter.PowerupKind.SKYSTEP
					else:
						pu.set("kind", 0) # GameRouter.PowerupKind.GROW
					root.add_child(pu)
					pu.owner = root
				"X":
					block_count += 1
					var blk: Node2D = block_packed.instantiate() as Node2D
					blk.name = "BreakableBlock_%d" % block_count
					blk.position = cell_bottom_center
					root.add_child(blk)
					blk.owner = root
				"M":
					mite_count += 1
					var mite: Node2D = mite_packed.instantiate() as Node2D
					mite.name = "SnowMite_%d" % mite_count
					mite.position = cell_bottom_center
					root.add_child(mite)
					mite.owner = root
				"R":
					shell_count += 1
					var shell: Node2D = shell_packed.instantiate() as Node2D
					shell.name = "RimeShell_%d" % shell_count
					shell.position = cell_bottom_center
					root.add_child(shell)
					shell.owner = root

	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(root)
	if err != OK:
		push_error("Failed to pack level scene %s (err=%d)" % [out_path, err])
		return
	ResourceSaver.save(packed, out_path)
	root.free()
