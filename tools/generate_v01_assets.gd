extends SceneTree

## Two-phase headless generator for Serenity Wolf Run (V0.3):
## - Crafted pixel-art tilesets (Tundra & Pine Forest), shaded parallax layers, & Arctic overworld map
## - TileSets & BiomeConfig .tres resources
## - Editable 1-minute+ dual-branch Godot 4.8 TileMapLayer stages + Polar Bear Boss Arena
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

	_build_tundra_tileset_png("res://assets/sprites/tundra_tiles.png")
	_build_pine_tileset_png("res://assets/sprites/pine_tiles.png")

	_build_parallax_mountains("res://assets/sprites/tundra_peaks.png", Color(0.24, 0.36, 0.54, 0.90), Color(0.45, 0.60, 0.78, 0.92), Color(0.90, 0.96, 1.0, 0.95), 148, 76, false)
	_build_parallax_mountains("res://assets/sprites/tundra_drifts.png", Color(0.36, 0.50, 0.68, 0.92), Color(0.62, 0.76, 0.88, 0.94), Color(0.95, 0.98, 1.0, 0.98), 228, 36, true)
	_build_parallax_pines("res://assets/sprites/pine_canopy.png", Color(0.14, 0.28, 0.22, 0.90), Color(0.24, 0.46, 0.32, 0.94), Color(0.36, 0.60, 0.40, 0.95), 158)
	_build_parallax_pines("res://assets/sprites/pine_trunks.png", Color(0.09, 0.19, 0.15, 0.94), Color(0.17, 0.34, 0.23, 0.96), Color(0.26, 0.48, 0.31, 0.96), 222)
	_build_overworld_map("res://assets/maps/w1_tundra.png")
	_build_iditarod_alaska_map("res://assets/maps/iditarod_alaska.png")


func _build_tundra_tileset_png(out_path: String) -> void:
	var img: Image = Image.create(TILE_PX * 6, TILE_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Tile 0: Soft painterly snowdrift bank over blended alpine slate (no blocky grid outlines)
	for y: int in range(32):
		for x: int in range(32):
			var wave: float = 11.5 + sin(float(x) * TAU / 32.0) * 2.2 + cos(float(x) * TAU / 16.0) * 0.9
			var t_stone: float = clampf((float(y) - wave) / 20.0, 0.0, 1.0)
			if float(y) < wave:
				var st: float = clampf(float(y) / maxf(1.0, wave), 0.0, 1.0)
				var snow_top: Color = Color(0.95, 0.98, 1.0, 1.0)
				var snow_mid: Color = Color(0.84, 0.91, 0.97, 1.0)
				var snow_lip: Color = Color(0.62, 0.75, 0.88, 1.0)
				var c: Color = snow_top.lerp(snow_mid, st * 1.4) if st < 0.7 else snow_mid.lerp(snow_lip, (st - 0.7) / 0.3)
				img.set_pixel(x, y, c)
			else:
				var rock_top: Color = Color(0.32, 0.42, 0.56, 1.0)
				var rock_bot: Color = Color(0.21, 0.29, 0.42, 1.0)
				var grain: float = sin(float(x) * 0.55 + float(y) * 0.35) * 0.04 + cos(float(x) * 0.28 - float(y) * 0.62) * 0.03
				var c: Color = rock_top.lerp(rock_bot, t_stone)
				if float(y) < wave + 2.0:
					c = c.darkened(0.22) # Soft ambient occlusion under overhanging snow lip
				c = Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain, 0.0, 1.0), clampf(c.b + grain * 1.2, 0.0, 1.0), 1.0)
				img.set_pixel(x, y, c)

	# Tile 1: Seamless painted glacial slate subsoil with soft stone depth (no harsh diagonal stripes)
	for y: int in range(32):
		for x: int in range(32):
			var base_a: Color = Color(0.21, 0.29, 0.42, 1.0)
			var base_b: Color = Color(0.16, 0.22, 0.34, 1.0)
			var tx: float = float(x) * TAU / 32.0
			var ty: float = float(y) * TAU / 32.0
			var blotch: float = 0.5 + 0.28 * sin(tx) * cos(ty) + 0.22 * cos(tx * 2.0 + 0.7) * sin(ty + 1.1)
			var c: Color = base_a.lerp(base_b, clampf(blotch, 0.0, 1.0))
			img.set_pixel(32 + x, y, c)

	# Tile 2: Translucent crystalline Slip Ice with soft luminous sheen
	for y: int in range(32):
		for x: int in range(32):
			var ty: float = float(y) / 31.0
			var c: Color = Color(0.76, 0.96, 1.0, 1.0).lerp(Color(0.26, 0.68, 0.88, 1.0), clampf(ty * 1.35, 0.0, 1.0))
			if ty > 0.65:
				c = c.lerp(Color(0.18, 0.46, 0.70, 1.0), (ty - 0.65) / 0.35)
			var diag: float = sin((float(x) - float(y) * 0.9) * TAU / 32.0)
			if diag > 0.72:
				c = c.lerp(Color(0.95, 0.99, 1.0, 1.0), (diag - 0.72) * 2.2)
			if y < 3:
				c = c.lerp(Color(0.98, 1.0, 1.0, 1.0), 0.7)
			img.set_pixel(64 + x, y, c)

	# Tile 3: Plush sunlit Deep Snow drift with soft periwinkle shadow folds
	for y: int in range(32):
		for x: int in range(32):
			var ty: float = float(y) / 31.0
			var ripple: float = sin(float(x) * TAU / 32.0 + float(y) * 0.16) * 0.12
			var c: Color = Color(0.96, 0.98, 1.0, 1.0).lerp(Color(0.72, 0.82, 0.93, 1.0), clampf(ty * 0.88 + ripple, 0.0, 1.0))
			if y < 4:
				c = c.lightened(0.05)
			img.set_pixel(96 + x, y, c)
	for pt: Vector2i in [Vector2i(102, 6), Vector2i(114, 9), Vector2i(122, 5), Vector2i(108, 15)]:
		img.set_pixel(pt.x, pt.y, Color(1.0, 1.0, 1.0, 1.0))

	# Tile 4: Hand-painted snow-capped alpine cedar footbridge (One-Way Ledge, top 10px)
	for y: int in range(11):
		for x: int in range(32):
			var snow_lip: float = 3.8 + sin(float(x) * TAU / 32.0) * 0.9
			if float(y) < snow_lip:
				var st: float = float(y) / maxf(1.0, snow_lip)
				var sc: Color = Color(0.96, 0.99, 1.0, 1.0).lerp(Color(0.76, 0.87, 0.96, 1.0), st)
				img.set_pixel(128 + x, y, sc)
			elif y < 10:
				var wt: float = (float(y) - 3.5) / 6.5
				var grain: float = sin(float(x) * 0.6) * 0.03
				var wc: Color = Color(0.58, 0.41, 0.27, 1.0).lerp(Color(0.32, 0.21, 0.14, 1.0), clampf(wt, 0.0, 1.0))
				if x == 10 or x == 22:
					wc = wc.darkened(0.28)
				img.set_pixel(128 + x, y, Color(clampf(wc.r + grain, 0.0, 1.0), clampf(wc.g + grain, 0.0, 1.0), clampf(wc.b + grain, 0.0, 1.0), 1.0))

	# Tile 5: Translucent crimson-faceted glacial ice spikes (bottom 20px)
	for y: int in range(28, 32):
		for x: int in range(160, 192):
			img.set_pixel(x, y, Color(0.26, 0.34, 0.46, 0.92))
	for s: int in range(3):
		var cx: float = 165.5 + float(s) * 10.5
		for row: int in range(22):
			var y: int = 30 - row
			var half_w: float = maxf(0.6, (22.0 - float(row)) * 0.22)
			for px: int in range(160, 192):
				var dx: float = float(px) - cx
				var dist: float = absf(dx)
				if dist <= half_w + 0.6:
					var cov: float = clampf((half_w + 0.6 - dist) / 1.0, 0.0, 1.0)
					var col: Color = Color(0.76, 0.18, 0.26, cov) if dx > 0.2 else Color(0.98, 0.46, 0.48, cov)
					if absf(dx) < 0.7:
						col = Color(1.0, 0.88, 0.88, cov)
					img.set_pixel(px, y, col)

	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_pine_tileset_png(out_path: String) -> void:
	var img: Image = Image.create(TILE_PX * 6, TILE_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	# Tile 0: Soft Studio Ghibli mossy forest turf over blended woodland loam
	for y: int in range(32):
		for x: int in range(32):
			var wave: float = 11.0 + sin(float(x) * TAU / 32.0) * 2.0 + cos(float(x) * TAU / 16.0) * 1.0
			if float(y) < wave:
				var mt: float = clampf(float(y) / maxf(1.0, wave), 0.0, 1.0)
				var c: Color = Color(0.42, 0.70, 0.36, 1.0).lerp(Color(0.20, 0.45, 0.23, 1.0), mt)
				var blade: float = sin(float(x) * 1.1) * 0.03
				img.set_pixel(x, y, Color(clampf(c.r + blade, 0.0, 1.0), clampf(c.g + blade, 0.0, 1.0), clampf(c.b, 0.0, 1.0), 1.0))
			else:
				var dt: float = clampf((float(y) - wave) / 20.0, 0.0, 1.0)
				var c: Color = Color(0.34, 0.24, 0.16, 1.0).lerp(Color(0.22, 0.15, 0.10, 1.0), dt)
				if float(y) < wave + 2.0:
					c = c.darkened(0.22)
				var grain: float = sin(float(x) * 0.5 + float(y) * 0.4) * 0.025
				img.set_pixel(x, y, Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain, 0.0, 1.0), clampf(c.b + grain, 0.0, 1.0), 1.0))

	# Tile 1: Seamless painted woodland loam & root subsoil
	for y: int in range(32):
		for x: int in range(32):
			var wave: float = 0.5 + 0.5 * sin(float(x) * TAU / 32.0 + float(y) * 0.25)
			var c: Color = Color(0.23, 0.16, 0.11, 1.0).lerp(Color(0.18, 0.12, 0.08, 1.0), wave)
			var root: float = absf(sin(float(x) * 0.22 - float(y) * 0.30))
			if root > 0.96:
				c = c.lerp(Color(0.40, 0.28, 0.17, 1.0), 0.4)
			img.set_pixel(32 + x, y, c)

	# Tile 2: Wet mossy stream-slate (Slippery stone in Pine)
	for y: int in range(32):
		for x: int in range(32):
			var ty: float = float(y) / 31.0
			var c: Color = Color(0.58, 0.86, 0.82, 1.0).lerp(Color(0.20, 0.48, 0.52, 1.0), ty)
			var diag: float = sin((float(x) - float(y) * 0.85) * TAU / 32.0)
			if diag > 0.75:
				c = c.lerp(Color(0.86, 0.98, 0.96, 1.0), (diag - 0.75) * 2.0)
			img.set_pixel(64 + x, y, c)

	# Tile 3: Plush deep woodland moss cushion
	for y: int in range(32):
		for x: int in range(32):
			var ty: float = float(y) / 31.0
			var tuft: float = sin(float(x) * TAU / 16.0) * 0.08
			var c: Color = Color(0.44, 0.68, 0.28, 1.0).lerp(Color(0.20, 0.38, 0.16, 1.0), clampf(ty + tuft, 0.0, 1.0))
			img.set_pixel(96 + x, y, c)

	# Tile 4: Warm cedar timber plank bridge (One-Way Ledge, top 10px)
	for y: int in range(10):
		for x: int in range(32):
			var wt: float = float(y) / 9.0
			var c: Color = Color(0.66, 0.48, 0.29, 1.0).lerp(Color(0.36, 0.23, 0.13, 1.0), wt)
			if x == 10 or x == 22:
				c = c.darkened(0.28)
			img.set_pixel(128 + x, y, c)

	# Tile 5: Painted forest thorn-bramble spikes (bottom 20px)
	for y: int in range(28, 32):
		for x: int in range(160, 192):
			img.set_pixel(x, y, Color(0.26, 0.18, 0.12, 0.92))
	for s: int in range(3):
		var cx: float = 165.5 + float(s) * 10.5
		for row: int in range(22):
			var y: int = 30 - row
			var half_w: float = maxf(0.6, (22.0 - float(row)) * 0.22)
			for px: int in range(160, 192):
				var dx: float = float(px) - cx
				var dist: float = absf(dx)
				if dist <= half_w + 0.6:
					var cov: float = clampf((half_w + 0.6 - dist) / 1.0, 0.0, 1.0)
					var col: Color = Color(0.76, 0.24, 0.16, cov) if dx > 0.2 else Color(0.96, 0.48, 0.28, cov)
					if absf(dx) < 0.7:
						col = Color(1.0, 0.86, 0.64, cov)
					img.set_pixel(px, y, col)

	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_parallax_mountains(out_path: String, col_shade: Color, col_lit: Color, col_cap: Color, base_y: int, amp: int, add_firs: bool) -> void:
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var heights: PackedInt32Array = PackedInt32Array()
	heights.resize(w)
	for x: int in range(w):
		var t: float = float(x) / float(w) * TAU
		var ridge: float = sin(t * 2.0) * 0.52 + sin(t * 5.0 + 1.1) * 0.30 + cos(t * 3.0 + 0.5) * 0.18
		heights[x] = clampi(base_y - int(ridge * float(amp)), 26, h - 16)

	for x: int in range(w):
		var top_y: int = heights[x]
		var left_y: int = heights[(x - 5 + w) % w]
		var right_y: int = heights[(x + 5) % w]
		var lit_slope: bool = right_y >= left_y
		for y: int in range(top_y, h):
			var depth: int = y - top_y
			var c: Color = col_lit if lit_slope else col_shade
			if depth < 16:
				c = col_cap if lit_slope else col_cap.lerp(col_shade, 0.35)
			elif depth > 95:
				c = c.lerp(Color(0.84, 0.91, 0.97, c.a), 0.35)
			img.set_pixel(x, y, c)

	if add_firs:
		# Tiny silhouette Arctic firs dotting the snowy drift ridgeline
		for tx: int in range(18, w, 34):
			var fy: int = heights[tx]
			var fh: int = 16 + ((tx * 13) % 12)
			for row: int in range(fh):
				var hw: int = maxi(0, int(float(row) * 0.32))
				var py: int = fy - fh + row + 3
				if py < 0 or py >= h:
					continue
				for dx: int in range(-hw, hw + 1):
					var px: int = (tx + dx + w) % w
					img.set_pixel(px, py, Color(0.22, 0.35, 0.48, 0.92))

	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_parallax_pines(out_path: String, col_dark: Color, col_mid: Color, col_rim: Color, base_y: int) -> void:
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	_fill_rect(img, 0, base_y + 42, w, h - (base_y + 42), col_dark)
	for tx: int in range(16, w, 32):
		var tree_h: int = 66 + ((tx * 19) % 42)
		var peak_y: int = base_y + 42 - tree_h
		for row: int in range(tree_h):
			var tier_mod: int = (row % 16) / 3
			var half_w: int = int(float(row) * 0.25) + tier_mod
			var y: int = peak_y + row
			if y < 0 or y >= h:
				continue
			for dx: int in range(-half_w, half_w + 1):
				var px: int = (tx + dx + w) % w
				var c: Color = col_dark
				if dx <= -half_w + 1:
					c = col_rim
				elif dx < 0:
					c = col_mid
				img.set_pixel(px, y, c)
	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_overworld_map(out_path: String) -> void:
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	# Multi-ring Arctic ocean depth bathymetry
	for y: int in range(h):
		for x: int in range(w):
			var nx: float = (float(x) - 320.0) / 270.0
			var ny: float = (float(y) - 182.0) / 136.0
			var wobble: float = sin(float(x) * 0.028) * 0.065 + cos(float(y) * 0.042) * 0.065 + sin(float(x + y) * 0.015) * 0.04
			var d: float = nx * nx + ny * ny + wobble
			if d < 0.88:
				var col: Color = Color(0.86, 0.92, 0.97, 1.0)
				if d > 0.78:
					col = Color(0.62, 0.75, 0.87, 1.0) # Icy cliff coast
				elif x > 385 and y > 152:
					col = Color(0.56, 0.75, 0.62, 1.0) # Eastern pine woodland
				elif x > 445 and y <= 152:
					col = Color(0.76, 0.87, 0.95, 1.0) # Frostclaw glacial den ridge
				# Subtle snow contour banding
				if d < 0.76 and ((x + y) % 18 == 0):
					col = col.lightened(0.03)
				img.set_pixel(x, y, col)
			elif d < 1.04:
				img.set_pixel(x, y, Color(0.28, 0.50, 0.68, 1.0)) # Coastal ice-shelf water
			elif d < 1.24:
				img.set_pixel(x, y, Color(0.20, 0.39, 0.56, 1.0))
			else:
				img.set_pixel(x, y, Color(0.14, 0.28, 0.44, 1.0))

	# Frozen turquoise glacial lake in central valley
	for y: int in range(215, 255):
		for x: int in range(240, 340):
			var lx: float = (float(x) - 290.0) / 48.0
			var ly: float = (float(y) - 235.0) / 18.0
			if lx * lx + ly * ly < 0.95:
				img.set_pixel(x, y, Color(0.42, 0.82, 0.95, 1.0) if (x + y) % 9 != 0 else Color(0.78, 0.96, 1.0, 1.0))

	# Shaded 3D snow-capped mountain peaks along the northern ridge
	for peak: Array in [[165, 82, 26], [205, 76, 30], [250, 84, 24], [345, 78, 28], [392, 84, 25], [440, 74, 30]]:
		var mx: int = int(peak[0])
		var my: int = int(peak[1])
		var mh: int = int(peak[2])
		for row: int in range(mh):
			for dx: int in range(-row, row + 1):
				var px: int = clampi(mx + dx, 0, w - 1)
				var py: int = clampi(my + row, 0, h - 1)
				var c: Color = Color(0.46, 0.59, 0.74, 1.0) if dx < 0 else Color(0.68, 0.80, 0.90, 1.0)
				if row < int(float(mh) * 0.42):
					c = Color(0.88, 0.94, 0.99, 1.0) if dx < 0 else Color(0.98, 0.99, 1.0, 1.0)
				img.set_pixel(px, py, c)

	# Miniature pine forest cluster on the east side
	for tree: Array in [[402, 242], [418, 250], [445, 244], [462, 232], [478, 248], [435, 174], [492, 218]]:
		var tx: int = int(tree[0])
		var ty: int = int(tree[1])
		for row: int in range(14):
			var hw: int = int(float(row) * 0.38)
			for dx: int in range(-hw, hw + 1):
				var px: int = clampi(tx + dx, 0, w - 1)
				var py: int = clampi(ty - 14 + row, 0, h - 1)
				img.set_pixel(px, py, Color(0.16, 0.38, 0.24, 1.0) if dx > 0 else Color(0.26, 0.54, 0.34, 1.0))

	img.save_png(ProjectSettings.globalize_path(out_path))


func _build_iditarod_alaska_map(out_path: String) -> void:
	# Stylized Western & Interior Alaska Iditarod Trail map (SE Anchorage -> Ophir Fork -> NW Nome)
	var w: int = 640
	var h: int = 360
	var img: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)

	# 1. Ocean & Landmass silhouette inspired by western Alaska (Seward Peninsula, Norton Sound, Cook Inlet)
	for y: int in range(h):
		for x: int in range(w):
			var fx: float = float(x)
			var fy: float = float(y)
			# West coastline curves inward at Norton Sound (y~105..185) and juts out at Seward Peninsula (y~55..105)
			var coast_x: float = 115.0 + sin(fy * 0.025) * 28.0
			if fy < 112.0:
				coast_x = 42.0 + absf(fy - 78.0) * 1.15 + sin(fy * 0.08) * 10.0 # Seward Peninsula (Nome)
			elif fy < 192.0:
				coast_x = 182.0 - absf(fy - 148.0) * 0.85 + cos(fy * 0.07) * 12.0 # Norton Sound bay
			elif fy < 290.0:
				coast_x = 84.0 + (fy - 192.0) * 0.45 + sin(fy * 0.06) * 14.0 # Yukon-Kuskokwim Delta
			else:
				coast_x = 155.0 + (fy - 290.0) * 2.2

			# Organic wavy Southeast Cook Inlet & Far North sea curves (no hard straight rectangles)
			var cook_curve: float = 316.0 - sin((fx - 430.0) * 0.035) * 14.0
			var cook_inlet: bool = (fx > 435.0 and fx < 535.0 and fy > cook_curve) or (fx > 495.0 and fy > 332.0)
			var north_sea_y: float = 30.0 + sin(fx * 0.022) * 10.0
			var far_north_sea: bool = fy < north_sea_y and fx < 285.0
			var is_land: bool = (fx > coast_x) and (not cook_inlet) and (not far_north_sea) and (fy > 22.0)

			if is_land:
				var dist_coast: float = fx - coast_x
				var bio_wave: float = sin(fx * 0.03) * 16.0 + cos(fy * 0.04) * 14.0
				var col: Color = Color(0.86, 0.92, 0.96, 1.0) # Snowy interior tundra
				if dist_coast < 10.0:
					col = Color(0.68, 0.80, 0.90, 1.0) # Coastal ice rim
				elif (fy + bio_wave) > 188.0 and (fx + bio_wave * 0.6) > 185.0 and (fx - bio_wave * 0.5) < 435.0:
					col = Color(0.72, 0.84, 0.75, 1.0) # Boreal Southern Route spruce lowlands
				elif (fy + bio_wave * 0.7) > 242.0 and fx > 410.0:
					col = Color(0.78, 0.88, 0.82, 1.0) # Susitna foothills
				if ((x + y) % 24 == 0):
					col = col.lightened(0.025)
				img.set_pixel(x, y, col)
			else:
				# Multi-ring Bering Sea / Norton Sound bathymetry
				var sea_d: float = absf(fx - coast_x)
				var sea: Color = Color(0.16, 0.34, 0.52, 1.0)
				if sea_d < 18.0:
					sea = Color(0.32, 0.56, 0.74, 1.0)
				elif sea_d < 46.0:
					sea = Color(0.23, 0.44, 0.63, 1.0)
				img.set_pixel(x, y, sea)

	# 2. Winding Yukon River (NE -> Ruby -> Kaltag -> Anvik -> SW Delta) & Kuskokwim River
	for t_i: int in range(420):
		var t: float = float(t_i) / 420.0
		var rx: int = int(lerpf(560.0, 125.0, t) + sin(t * TAU * 2.2) * 14.0)
		var ry: int = int(105.0 + t * 145.0 + cos(t * TAU * 1.5) * 26.0)
		_fill_rect(img, clampi(rx - 2, 0, w - 5), clampi(ry - 2, 0, h - 5), 4, 4, Color(0.42, 0.76, 0.92, 1.0))

	for t_i: int in range(260):
		var t: float = float(t_i) / 260.0
		var kx: int = int(lerpf(410.0, 145.0, t))
		var ky: int = int(lerpf(210.0, 308.0, t) + sin(t * TAU * 1.8) * 10.0)
		_fill_rect(img, clampi(kx - 1, 0, w - 4), clampi(ky - 1, 0, h - 4), 3, 3, Color(0.44, 0.74, 0.88, 1.0))

	# 3. Shaded Alaska Range mountain spine (central-south interior around Rainy Pass)
	for peak: Array in [[375, 224, 22], [412, 206, 28], [448, 212, 26], [488, 204, 24], [526, 216, 22], [468, 92, 22], [510, 86, 25]]:
		var mx: int = int(peak[0])
		var my: int = int(peak[1])
		var mh: int = int(peak[2])
		for row: int in range(mh):
			for dx: int in range(-row, row + 1):
				var px: int = clampi(mx + dx, 0, w - 1)
				var py: int = clampi(my + row, 0, h - 1)
				var c: Color = Color(0.46, 0.58, 0.72, 1.0) if dx < 0 else Color(0.68, 0.79, 0.89, 1.0)
				if row < int(float(mh) * 0.42):
					c = Color(0.90, 0.95, 0.99, 1.0) if dx < 0 else Color(0.99, 0.99, 1.0, 1.0)
				img.set_pixel(px, py, c)

	# 4. Boreal spruce forest clusters along the Southern Route & Susitna valley
	for tree: Array in [[230, 248], [254, 260], [282, 252], [312, 242], [340, 256], [472, 268], [496, 260], [220, 212]]:
		var tx: int = int(tree[0])
		var ty: int = int(tree[1])
		for row: int in range(13):
			var hw: int = int(float(row) * 0.36)
			for dx: int in range(-hw, hw + 1):
				var px: int = clampi(tx + dx, 0, w - 1)
				var py: int = clampi(ty - 13 + row, 0, h - 1)
				img.set_pixel(px, py, Color(0.16, 0.38, 0.24, 1.0) if dx > 0 else Color(0.26, 0.54, 0.34, 1.0))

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

	var alpine_biome: BiomeConfig = BiomeConfig.new()
	alpine_biome.id = "alpine_pass"
	alpine_biome.display_name = "Alpine Pass"
	alpine_biome.tile_set = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	alpine_biome.clear_color = Color(0.56, 0.66, 0.80, 1.0)
	alpine_biome.particle_preset = "blizzard"
	alpine_biome.ground_accel_mul = 0.82
	alpine_biome.ground_friction_mul = 0.48
	alpine_biome.air_drag_mul = 0.82
	alpine_biome.dig_in_decel_mul = 3.8
	alpine_biome.pounce_impulse_mul = 1.02
	alpine_biome.wind_force_x = -68.0
	alpine_biome.slip_ice_friction_mul = 0.22
	alpine_biome.deep_snow_speed_mul = 0.56
	alpine_biome.hazard_knockback = 270.0
	alpine_biome.parallax_layers = [
		_make_parallax_cfg("res://assets/sprites/tundra_peaks.png", Vector2(0.18, 0.04), Color(0.76, 0.82, 0.96, 1.0)),
		_make_parallax_cfg("res://assets/sprites/tundra_drifts.png", Vector2(0.42, 0.08), Color(0.84, 0.88, 0.98, 1.0)),
	]
	ResourceSaver.save(alpine_biome, "res://data/biomes/alpine_pass.tres")

	var yukon_biome: BiomeConfig = BiomeConfig.new()
	yukon_biome.id = "yukon_river"
	yukon_biome.display_name = "Frozen Yukon"
	yukon_biome.tile_set = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	yukon_biome.clear_color = Color(0.62, 0.84, 0.88, 1.0)
	yukon_biome.particle_preset = "blizzard"
	yukon_biome.ground_accel_mul = 0.88
	yukon_biome.ground_friction_mul = 0.42
	yukon_biome.air_drag_mul = 0.86
	yukon_biome.dig_in_decel_mul = 3.8
	yukon_biome.pounce_impulse_mul = 1.06
	yukon_biome.wind_force_x = 58.0
	yukon_biome.slip_ice_friction_mul = 0.18
	yukon_biome.deep_snow_speed_mul = 0.58
	yukon_biome.hazard_knockback = 260.0
	yukon_biome.parallax_layers = [
		_make_parallax_cfg("res://assets/sprites/tundra_peaks.png", Vector2(0.18, 0.04), Color(0.82, 0.96, 0.96, 1.0)),
		_make_parallax_cfg("res://assets/sprites/tundra_drifts.png", Vector2(0.42, 0.08), Color(0.88, 0.98, 1.0, 1.0)),
	]
	ResourceSaver.save(yukon_biome, "res://data/biomes/yukon_river.tres")

	var ghost_biome: BiomeConfig = BiomeConfig.new()
	ghost_biome.id = "ghost_timber"
	ghost_biome.display_name = "Ghost Timber"
	ghost_biome.tile_set = ResourceLoader.load("res://data/biomes/pine_tileset.tres") as TileSet
	ghost_biome.clear_color = Color(0.46, 0.34, 0.36, 1.0)
	ghost_biome.particle_preset = "embers"
	ghost_biome.ground_accel_mul = 1.28
	ghost_biome.ground_friction_mul = 1.18
	ghost_biome.air_drag_mul = 1.0
	ghost_biome.dig_in_decel_mul = 2.6
	ghost_biome.pounce_impulse_mul = 0.98
	ghost_biome.wind_force_x = 0.0
	ghost_biome.slip_ice_friction_mul = 0.48
	ghost_biome.deep_snow_speed_mul = 0.70
	ghost_biome.hazard_knockback = 250.0
	ghost_biome.parallax_layers = [
		_make_parallax_cfg("res://assets/sprites/pine_canopy.png", Vector2(0.20, 0.05), Color(0.86, 0.68, 0.60, 1.0)),
		_make_parallax_cfg("res://assets/sprites/pine_trunks.png", Vector2(0.48, 0.10), Color(0.92, 0.74, 0.64, 1.0)),
	]
	ResourceSaver.save(ghost_biome, "res://data/biomes/ghost_timber.tres")

	var bering_biome: BiomeConfig = BiomeConfig.new()
	bering_biome.id = "bering_coast"
	bering_biome.display_name = "Bering Sea Ice"
	bering_biome.tile_set = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	bering_biome.clear_color = Color(0.18, 0.24, 0.42, 1.0)
	bering_biome.particle_preset = "blizzard"
	bering_biome.ground_accel_mul = 0.84
	bering_biome.ground_friction_mul = 0.44
	bering_biome.air_drag_mul = 0.84
	bering_biome.dig_in_decel_mul = 3.9
	bering_biome.pounce_impulse_mul = 1.04
	bering_biome.wind_force_x = -62.0
	bering_biome.slip_ice_friction_mul = 0.22
	bering_biome.deep_snow_speed_mul = 0.56
	bering_biome.hazard_knockback = 275.0
	bering_biome.parallax_layers = [
		_make_parallax_cfg("res://assets/sprites/tundra_peaks.png", Vector2(0.18, 0.04), Color(0.62, 0.68, 0.90, 1.0)),
		_make_parallax_cfg("res://assets/sprites/tundra_drifts.png", Vector2(0.42, 0.08), Color(0.74, 0.80, 0.96, 1.0)),
	]
	ResourceSaver.save(bering_biome, "res://data/biomes/bering_coast.tres")
	_generate_boss_archetypes()


func _generate_boss_archetypes() -> void:
	_ensure_dir("res://data/bosses")

	# 1. Reach 1: Frostclaw the Glacial Bear (Polar Bear — baseline)
	var b1: BossArchetype = BossArchetype.new()
	b1.id = "frostclaw"
	b1.display_name = "FROSTCLAW THE GLACIAL BEAR"
	b1.sprite_path = "res://assets/sprites/boss_frostclaw_hd.png"
	b1.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_frostclaw_attack.png"
	b1.draw_width_px = 88.0
	b1.body_size = Vector2(52.0, 44.0)
	b1.stomp_y_offset = 24.0
	b1.max_hp = 5
	b1.patrol_speed = 68.0
	b1.charge_speed = 250.0
	b1.patrol_cycle = 2.15
	b1.telegraph_duration = 0.65
	b1.charge_max_duration = 3.40
	b1.stunned_duration = 1.65
	b1.signature_module = BossArchetype.AttackModule.NONE
	b1.has_phase2 = false
	b1.accent_color = Color(0.50, 0.94, 1.0, 1.0)
	b1.barrier_theme = 0 # ICEFALL
	ResourceSaver.save(b1, "res://data/bosses/frostclaw.tres")

	# 2. Reach 2: Ironhorn of McGrath (Arctic Musk Ox — Ground Shockwave)
	var b2: BossArchetype = BossArchetype.new()
	b2.id = "ironhorn"
	b2.display_name = "IRONHORN OF MCGRATH"
	b2.sprite_path = "res://assets/sprites/bosses_hd/boss_ironhorn_musk_ox.png"
	b2.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_ironhorn_musk_ox_attack.png"
	b2.draw_width_px = 92.0
	b2.body_size = Vector2(58.0, 42.0)
	b2.stomp_y_offset = 22.0
	b2.max_hp = 6
	b2.patrol_speed = 82.0
	b2.charge_speed = 295.0
	b2.patrol_cycle = 1.75
	b2.telegraph_duration = 0.52
	b2.charge_max_duration = 3.20
	b2.stunned_duration = 1.40
	b2.signature_module = BossArchetype.AttackModule.GROUND_SHOCKWAVE
	b2.has_phase2 = true
	b2.hazard_speed = 175.0
	b2.accent_color = Color(0.56, 0.90, 1.0, 1.0)
	b2.barrier_theme = 1 # ROCKSLIDE
	b2.armor_hint_text = "Ironhorn's shaggy armor deflects Frost Waves! Bait his ram into a wall and leap the shockwave!"
	ResourceSaver.save(b2, "res://data/bosses/musk_ox.tres")

	# 3. Reach 4 (North): Rimeantler of Yukon Bluff (Alaskan Bull Moose — Perch Leap -> P2 Charge Chain)
	var b3: BossArchetype = BossArchetype.new()
	b3.id = "rimeantler"
	b3.display_name = "RIMEANTLER OF YUKON BLUFF"
	b3.sprite_path = "res://assets/sprites/bosses_hd/boss_rimeantler_moose.png"
	b3.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_rimeantler_moose_attack.png"
	b3.draw_width_px = 94.0
	b3.body_size = Vector2(52.0, 52.0)
	b3.stomp_y_offset = 28.0
	b3.max_hp = 7
	b3.patrol_speed = 90.0
	b3.charge_speed = 315.0
	b3.patrol_cycle = 1.60
	b3.telegraph_duration = 0.48
	b3.charge_max_duration = 3.00
	b3.stunned_duration = 1.32
	b3.signature_module = BossArchetype.AttackModule.PERCH_LEAP
	b3.has_phase2 = true
	b3.leap_velocity_y = -430.0
	b3.leap_to_charge_phase2 = true
	b3.accent_color = Color(0.45, 0.96, 1.0, 1.0)
	b3.barrier_theme = 1 # ROCKSLIDE
	b3.armor_hint_text = "Rimeantler's ice-crowned antlers deflect Frost Waves! Punish his leap landings and wall crashes!"
	ResourceSaver.save(b3, "res://data/bosses/bull_moose.tres")

	# 4. Reach 5 (North): Glacierwing of North Kaltag (Giant Gyrfalcon — Aerial Swoop + Icicles)
	var b4: BossArchetype = BossArchetype.new()
	b4.id = "glacierwing"
	b4.display_name = "GLACIERWING OF NORTH KALTAG"
	b4.sprite_path = "res://assets/sprites/bosses_hd/boss_glacierwing_gyrfalcon.png"
	b4.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_glacierwing_gyrfalcon_attack.png"
	b4.draw_width_px = 100.0
	b4.anchor_center_y = true
	b4.attack_anchor_center_y = true
	b4.locomotion = BossArchetype.Locomotion.AERIAL
	b4.body_size = Vector2(52.0, 38.0)
	b4.stomp_y_offset = 10.0
	b4.hover_height_above_floor = 192.0
	b4.stun_drop_above_floor = 18.0
	b4.max_hp = 7
	b4.patrol_speed = 118.0
	b4.charge_speed = 325.0
	b4.patrol_cycle = 1.70
	b4.telegraph_duration = 0.60
	b4.charge_max_duration = 2.90
	b4.stunned_duration = 1.65
	b4.signature_module = BossArchetype.AttackModule.AERIAL_SWOOP
	b4.phase2_module = BossArchetype.AttackModule.FALLING_ICICLES
	b4.has_phase2 = true
	b4.hazard_count = 2
	b4.accent_color = Color(0.50, 0.92, 1.0, 1.0)
	b4.barrier_theme = 3 # PRESSURE_RIDGE
	b4.armor_hint_text = "Glacierwing's gale plumage deflects Frost Waves! Dodge the swoop and strike when she tumbles!"
	ResourceSaver.save(b4, "res://data/bosses/gyrfalcon.tres")

	# 5. Reach 6 (South): Shadowpaw of Innoko (Spectral Boreal Lynx — Perch Leap -> P2 Double Bound)
	var b5: BossArchetype = BossArchetype.new()
	b5.id = "shadowpaw"
	b5.display_name = "SHADOWPAW OF INNOKO"
	b5.sprite_path = "res://assets/sprites/bosses_hd/boss_shadowpaw_lynx.png"
	b5.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_shadowpaw_lynx_attack.png"
	b5.draw_width_px = 88.0
	b5.anchor_center_y = false
	b5.attack_anchor_center_y = true
	b5.body_size = Vector2(48.0, 38.0)
	b5.stomp_y_offset = 20.0
	b5.max_hp = 7
	b5.patrol_speed = 96.0
	b5.charge_speed = 320.0
	b5.patrol_cycle = 1.55
	b5.telegraph_duration = 0.46
	b5.charge_max_duration = 2.95
	b5.stunned_duration = 1.30
	b5.signature_module = BossArchetype.AttackModule.PERCH_LEAP
	b5.has_phase2 = true
	b5.leap_velocity_y = -370.0
	b5.double_bound_phase2 = true
	b5.accent_color = Color(0.86, 0.52, 1.0, 1.0)
	b5.barrier_theme = 2 # PINE_TREE
	b5.armor_hint_text = "Shadowpaw's spectral coat deflects Frost Waves! Wait for her pounce recovery or wall stun!"
	ResourceSaver.save(b5, "res://data/bosses/lynx.tres")

	# 6. Reach 7 (South): Timbermaw of South Kaltag (Armored Wolverine — Ice Shard Barrage)
	var b6: BossArchetype = BossArchetype.new()
	b6.id = "timbermaw"
	b6.display_name = "TIMBERMAW OF SOUTH KALTAG"
	b6.sprite_path = "res://assets/sprites/bosses_hd/boss_timbermaw_wolverine.png"
	b6.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_timbermaw_wolverine_attack.png"
	b6.draw_width_px = 88.0
	b6.body_size = Vector2(52.0, 36.0)
	b6.stomp_y_offset = 18.0
	b6.max_hp = 7
	b6.patrol_speed = 94.0
	b6.charge_speed = 325.0
	b6.patrol_cycle = 1.52
	b6.telegraph_duration = 0.45
	b6.charge_max_duration = 2.90
	b6.stunned_duration = 1.28
	b6.signature_module = BossArchetype.AttackModule.ICE_SHARD_BARRAGE
	b6.has_phase2 = true
	b6.hazard_count = 2
	b6.hazard_speed = 225.0
	b6.accent_color = Color(1.0, 0.68, 0.28, 1.0)
	b6.barrier_theme = 2 # PINE_TREE
	b6.armor_hint_text = "Timbermaw's armored hide deflects Frost Waves! Hop his claw shards and bait his charge!"
	ResourceSaver.save(b6, "res://data/bosses/wolverine.tres")

	# 7. Reach 8 (Coast): Tuskbreaker of Koyuk (Bering Bull Walrus — Shockwave + P2 Falling Icicles)
	var b7: BossArchetype = BossArchetype.new()
	b7.id = "tuskbreaker"
	b7.display_name = "TUSKBREAKER OF KOYUK"
	b7.sprite_path = "res://assets/sprites/bosses_hd/boss_tuskbreaker_walrus.png"
	b7.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_tuskbreaker_walrus_attack.png"
	b7.draw_width_px = 102.0
	b7.body_size = Vector2(64.0, 44.0)
	b7.stomp_y_offset = 24.0
	b7.max_hp = 8
	b7.patrol_speed = 92.0
	b7.charge_speed = 335.0
	b7.patrol_cycle = 1.50
	b7.telegraph_duration = 0.46
	b7.charge_max_duration = 2.85
	b7.stunned_duration = 1.25
	b7.signature_module = BossArchetype.AttackModule.GROUND_SHOCKWAVE
	b7.phase2_module = BossArchetype.AttackModule.FALLING_ICICLES
	b7.has_phase2 = true
	b7.hazard_count = 2
	b7.hazard_speed = 185.0
	b7.accent_color = Color(0.42, 0.90, 1.0, 1.0)
	b7.barrier_theme = 0 # ICEFALL
	b7.armor_hint_text = "Tuskbreaker's thick blubber deflects Frost Waves! Leap his tidal wave and watch for ceiling icicles!"
	ResourceSaver.save(b7, "res://data/bosses/walrus.tres")

	# 8. Reach 9 (Finale): Whitefang Titan of the Bering (Aurora Dire-Wolf — Perch Leap + P2 Shards + Shockwave)
	var b8: BossArchetype = BossArchetype.new()
	b8.id = "whitefang"
	b8.display_name = "WHITEFANG TITAN OF THE BERING"
	b8.sprite_path = "res://assets/sprites/bosses_hd/boss_whitefang_dire_wolf.png"
	b8.attack_sprite_path = "res://assets/sprites/bosses_hd/boss_whitefang_dire_wolf_attack.png"
	b8.draw_width_px = 104.0
	b8.body_size = Vector2(58.0, 48.0)
	b8.stomp_y_offset = 26.0
	b8.max_hp = 9
	b8.patrol_speed = 102.0
	b8.charge_speed = 345.0
	b8.patrol_cycle = 1.40
	b8.telegraph_duration = 0.42
	b8.charge_max_duration = 2.80
	b8.stunned_duration = 1.22
	b8.signature_module = BossArchetype.AttackModule.PERCH_LEAP
	b8.phase2_module = BossArchetype.AttackModule.ICE_SHARD_BARRAGE
	b8.has_phase2 = true
	b8.hazard_count = 2
	b8.hazard_speed = 235.0
	b8.leap_velocity_y = -400.0
	b8.accent_color = Color(0.45, 1.0, 0.82, 1.0)
	b8.barrier_theme = 3 # PRESSURE_RIDGE
	b8.armor_hint_text = "Whitefang's aurora mane deflects Frost Waves! Outmaneuver his leaps and strike when stunned!"
	ResourceSaver.save(b8, "res://data/bosses/dire_wolf.tres")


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

	return ts


func _concat_chunks(chunks: Array) -> Array[String]:
	var row_count: int = (chunks[0] as Array).size()
	var out: Array[String] = []
	for r: int in range(row_count):
		var line: String = ""
		for chunk_v: Variant in chunks:
			var chunk: Array = chunk_v as Array
			assert(chunk.size() == row_count, "Chunk row-count mismatch!")
			line += str(chunk[r])
		out.append(line)
	return out


func _generate_level_scenes() -> void:
	_ensure_dir("res://scenes/levels")
	var tundra_ts: TileSet = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	var pine_ts: TileSet = ResourceLoader.load("res://data/biomes/pine_tileset.tres") as TileSet

	# Legend:
	# '#' = Packed Snow/Ground (0,0)  'B' = Subsoil rock (1,0)
	# 'I' = Slip Ice (2,0)            'D' = Deep Snow (3,0)
	# '-' = One-Way Ledge (4,0)       '^' = Hazard Spikes (5,0)
	# 'W' = WolfSpawn                 'G' = GoalCairn (Waystation Candle)
	# 'P' = PowerupPickup (GROW)      'F' = PowerupPickup (FROSTWAVE)
	# 'K' = PowerupPickup (SKYSTEP)   'X' = BreakableBlock (32x32)
	# 'M' = SnowMite (Goomba patrol)  'R' = RimeShell (Koopa shellback)
	# 'O' = FrostOwl (Sky patrol)     '@' = BossPolarBear (Frostclaw)
	# '1' = Cave Entrance (Surface -> Vault)   '2' = Cave Vault Entry (Vault -> Surface)
	# '3' = Cave Vault Exit (Vault -> Ahead)   '4' = Surface Cave Exit (Ahead on Trail)

	# Reusable 8-col empty buffer + 24-col Subterranean Ice Cavern Bonus Vault!
	var cave_vault_16: Array[String] = [
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"........########################",
		"........#......................#",
		"........#........K.............#",
		"........#.......---............#",
		"........#...........X..........#",
		"........#....---....X....F.....#",
		"........#.2..R...M..X...---..3.#",
		"........########################",
		"........BBBBBBBBBBBBBBBBBBBBBBBB",
		"........BBBBBBBBBBBBBBBBBBBBBBBB",
	]

	# =========================================================================
	# STAGE 1: Anchorage Start / First Drift (192x16 main + 24-col Cave Vault!)
	# =========================================================================
	var s1_c1: Array[String] = [
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"...................----.........",
		"........P.......................",
		"......-----.......---.......---.",
		"..W......1.....M........M.......",
		"################...#############",
		"BBBBBBBBBBBBBBBB...BBBBBBBBBBBBB",
		"BBBBBBBBBBBBBBBB...BBBBBBBBBBBBB",
	]
	var s1_c2: Array[String] = [
		"................................",
		"................................",
		"................................",
		"..............O.................",
		"...................------.......",
		".........-----..................",
		".............................---",
		"................................",
		"....K...........................",
		"...----.........................",
		"...F......#########.............",
		"..----.--X........X.............",
		".........X..R...M.X....^...M....",
		"IIIIII...##########DDDD#########",
		"BBBBBB...BBBBBBBBBBBBBBBBBBBBBBB",
		"BBBBBB...BBBBBBBBBBBBBBBBBBBBBBB",
	]
	var s1_c3: Array[String] = [
		"................................",
		"................................",
		"................................",
		"..........O............O........",
		".............-----..............",
		"....-----.............-----.....",
		"................................",
		"................................",
		"................................",
		"..................----..........",
		".............P..................",
		"....---....----........----.....",
		".4....R......M.....M........^...",
		"###..IIIIIIIIIIIIIII...#########",
		"BBB..BBBBBBBBBBBBBBB...BBBBBBBBB",
		"BBB..BBBBBBBBBBBBBBB...BBBBBBBBB",
	]
	var s1_c4: Array[String] = [
		"................................",
		"................................",
		"................................",
		"...............O................",
		"................................",
		"......................-----.....",
		"................................",
		"................................",
		"....................K...........",
		"...................----.........",
		"....######......................",
		".---X...F.......---........---..",
		"....X...P......M......^..M......",
		"###########...######DDDD########",
		"BBBBBBBBBBB...BBBBBBBBBBBBBBBBBB",
		"BBBBBBBBBBB...BBBBBBBBBBBBBBBBBB",
	]
	var s1_c5: Array[String] = [
		"................................",
		"................................",
		"................................",
		"................O...............",
		".........-----........-----.....",
		"................................",
		"....---.....................---.",
		"................................",
		"................................",
		"..............----..............",
		".........................#####..",
		"......---.............---X......",
		"..M.......R.....M...M....X..F...",
		"#####..IIIIIIIIIIIIIIIIII#######",
		"BBBBB..BBBBBBBBBBBBBBBBBBBBBBBBB",
		"BBBBB..BBBBBBBBBBBBBBBBBBBBBBBBB",
	]
	var s1_c6: Array[String] = [
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"..............----..............",
		"................................",
		"......---.............---.......",
		"..M.......^....M.............G..",
		"#####DDDD#####IIII....##########",
		"BBBBBBBBBBBBBBBBBB....BBBBBBBBBB",
		"BBBBBBBBBBBBBBBBBB....BBBBBBBBBB",
	]
	_save_level_scene("res://scenes/levels/w1_01_drift.tscn", "W1_01_Drift", tundra_ts, _concat_chunks([s1_c1, s1_c2, s1_c3, s1_c4, s1_c5, s1_c6, cave_vault_16]))

	# =========================================================================
	# STAGE 2: Glacier Ridge (192 x 16 = 6,144px — ~60-85s, Aerial + Shell Bowling)
	# =========================================================================
	var s2_c1: Array[String] = [
		"................................",
		"................................",
		"................................",
		"..................O.............",
		".......................-----....",
		"..............-----.............",
		"................................",
		"................................",
		".........K......................",
		"........----....................",
		".....P..........................",
		"....----................---.....",
		"..W..........R.....M.......M....",
		"##########..IIIIIIIIIIIIIIIIIIII",
		"BBBBBBBBBB..BBBBBBBBBBBBBBBBBBBB",
		"BBBBBBBBBB..BBBBBBBBBBBBBBBBBBBB",
	]
	var s2_c2: Array[String] = [
		"................................",
		"................................",
		"................................",
		"..............O.................",
		"......-----.........-----.......",
		"................................",
		"................................",
		"................................",
		"................................",
		"....................----........",
		"....#####.......................",
		".---X.........---..........---..",
		"....X.F..M.........^....M.......",
		"###########...######DDDD########",
		"BBBBBBBBBBB...BBBBBBBBBBBBBBBBBB",
		"BBBBBBBBBBB...BBBBBBBBBBBBBBBBBB",
	]
	var s2_c3: Array[String] = [
		"................................",
		"................................",
		"................................",
		".................O..............",
		"...........-----.......-----....",
		"................................",
		"................................",
		"................................",
		"....K...........................",
		"...----.........................",
		"...............P................",
		"..---........----......---......",
		"..R.....M...M......^......M.....",
		"IIIIIIIIIIIIIIII..##############",
		"BBBBBBBBBBBBBBBB..BBBBBBBBBBBBBB",
		"BBBBBBBBBBBBBBBB..BBBBBBBBBBBBBB",
	]
	var s2_c4: Array[String] = [
		"................................",
		"................................",
		"................................",
		".............O..................",
		"...................-----........",
		".......-----....................",
		"................................",
		"................................",
		"................................",
		"..............----..............",
		".....#####......................",
		"..---X...F........---.....---...",
		".....X..R..M...^.......M........",
		"################...#####DDDD####",
		"BBBBBBBBBBBBBBBB...BBBBBBBBBBBBB",
		"BBBBBBBBBBBBBBBB...BBBBBBBBBBBBB",
	]
	var s2_c5: Array[String] = [
		"................................",
		"................................",
		"................................",
		"................O...............",
		".........-----........-----.....",
		"................................",
		"................................",
		"................................",
		"....K...........................",
		"...----.........................",
		"........................#####...",
		"......---............---X.......",
		"..M.......R.....M...M...X..F....",
		"#####..IIIIIIIIIIIIIIIIII#######",
		"BBBBB..BBBBBBBBBBBBBBBBBBBBBBBBB",
		"BBBBB..BBBBBBBBBBBBBBBBBBBBBBBBB",
	]
	var s2_c6: Array[String] = [
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"................................",
		"...............---..............",
		"................................",
		".....---..............---.......",
		"..M......^....R....M.........G..",
		"####DDDD####..IIIIIII....#######",
		"BBBBBBBBBBBB..BBBBBBB....BBBBBBB",
		"BBBBBBBBBBBB..BBBBBBB....BBBBBBB",
	]
	_save_level_scene("res://scenes/levels/w1_02_glacier.tscn", "W1_02_Glacier", tundra_ts, _concat_chunks([s2_c1, s2_c2, s2_c3, s2_c4, s2_c5, s2_c6]))

	# =========================================================================
	# STAGE 3: Timber Outpost (180 x 15 = 5,760px — Full 1-min+ Pine Forest Leg!)
	# =========================================================================
	var s3_c1: Array[String] = [
		"..............................",
		"..............................",
		"................O.............",
		".................-----........",
		"..............................",
		"..............................",
		"..............................",
		"........K.....................",
		".......---........---.........",
		"....P.........................",
		"...---.......----.............",
		"..W...F..M.R.X........M.......",
		"#####DDD############..########",
		"BBBBBBBBBBBBBBBBBBBB..BBBBBBBB",
		"BBBBBBBBBBBBBBBBBBBB..BBBBBBBB",
	]
	var s3_c2: Array[String] = [
		"..............................",
		"..............................",
		"..............O...............",
		"......-----.......-----.......",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		".................---..........",
		".....#####....................",
		"..---X...F............---.....",
		".....X..R..M....^..M..........",
		"#############DDDD#############",
		"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
		"BBBBBBBBBBBBBBBBBBBBBBBBBBBBBB",
	]
	var s3_c3: Array[String] = [
		"..............................",
		"..............................",
		"...............O..............",
		"...........-----..............",
		"..............................",
		"......................-----...",
		"..............................",
		"....K.........................",
		"...---........................",
		".............P................",
		"..---......----.......---.....",
		"..M....R......M....^......M...",
		"####..IIIIIIIIII..############",
		"BBBB..BBBBBBBBBB..BBBBBBBBBBBB",
		"BBBB..BBBBBBBBBB..BBBBBBBBBBBB",
	]
	var s3_c4: Array[String] = [
		"..............................",
		"..............................",
		"...............O..............",
		"......-----........-----......",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............----............",
		".......................#####..",
		".....---............---X......",
		"..M.......R...M........X..F...",
		"#####DDDD######..#############",
		"BBBBBBBBBBBBBBB..BBBBBBBBBBBBB",
		"BBBBBBBBBBBBBBB..BBBBBBBBBBBBB",
	]
	var s3_c5: Array[String] = [
		"..............................",
		"..............................",
		"..............O...............",
		"...........-----..............",
		"..............................",
		"..............................",
		"..............................",
		".....K........................",
		"....---.......----............",
		"..............................",
		"...---................---.....",
		"..M.......^....R...M......M...",
		"#####...IIIIIIIIIIIII..#######",
		"BBBBB...BBBBBBBBBBBBB..BBBBBBB",
		"BBBBB...BBBBBBBBBBBBB..BBBBBBB",
	]
	var s3_c6: Array[String] = [
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		"..............................",
		".............----.............",
		".....#####....................",
		"..---X...............---......",
		".....X..M....^............G...",
		"##########DDDD#####...########",
		"BBBBBBBBBBBBBBBBBBB...BBBBBBBB",
		"BBBBBBBBBBBBBBBBBBB...BBBBBBBB",
	]
	_save_level_scene("res://scenes/levels/w1_03_timber.tscn", "W1_03_Timber", pine_ts, _concat_chunks([s3_c1, s3_c2, s3_c3, s3_c4, s3_c5, s3_c6]))

	# =========================================================================
	# STAGE 4 (BOSS): Frostclaw's Den (160 x 16 — Tundra Gauntlet + Locked Boss Chamber!)
	# =========================================================================
	var r9_boss_helper: Script = ResourceLoader.load("res://tools/level_chunks_r9.gd") as Script
	_save_level_scene("res://scenes/levels/w1_04_boss_den.tscn", "W1_04_Boss_Den", tundra_ts, r9_boss_helper.call("get_w1_04_frostclaw_boss") as Array[String], {"archetype": ResourceLoader.load("res://data/bosses/frostclaw.tres")})

	# =========================================================================
	# REACH 2 (ALASKA RANGE & RAINY PASS): 5 Bespoke Stages + Ironjaw Boss
	# =========================================================================
	var r2_script: Script = ResourceLoader.load("res://tools/level_chunks_r2.gd") as Script
	_save_level_scene("res://scenes/levels/r2_01_finger_lake.tscn", "R2_01_Finger_Lake", tundra_ts, r2_script.call("get_r2_01_finger_lake") as Array[String])
	_save_level_scene("res://scenes/levels/r2_02_rainy_pass.tscn", "R2_02_Rainy_Pass", tundra_ts, r2_script.call("get_r2_02_rainy_pass") as Array[String])
	_save_level_scene("res://scenes/levels/r2_03_rohn.tscn", "R2_03_Rohn", tundra_ts, r2_script.call("get_r2_03_rohn") as Array[String])
	_save_level_scene("res://scenes/levels/r2_04_nikolai.tscn", "R2_04_Nikolai", pine_ts, r2_script.call("get_r2_04_nikolai") as Array[String])
	_save_level_scene("res://scenes/levels/r2_05_mcgrath.tscn", "R2_05_McGrath", tundra_ts, r2_script.call("get_r2_05_mcgrath_boss") as Array[String], r2_script.call("get_r2_boss_overrides") as Dictionary)

	# =========================================================================
	# REACH 3 (OPHIR CROSSROADS FORK): 5 Bespoke Stages
	# =========================================================================
	var r3_script: Script = ResourceLoader.load("res://tools/level_chunks_r3.gd") as Script
	_save_level_scene("res://scenes/levels/r3_01_takotna.tscn", "R3_01_Takotna", pine_ts, r3_script.call("get_r3_01_takotna") as Array[String])
	_save_level_scene("res://scenes/levels/r3_02_dishna.tscn", "R3_02_Dishna", pine_ts, r3_script.call("get_r3_02_dishna") as Array[String])
	_save_level_scene("res://scenes/levels/r3_03_ophir.tscn", "R3_03_Ophir", pine_ts, r3_script.call("get_r3_03_ophir") as Array[String])
	_save_level_scene("res://scenes/levels/r3_04_north_spur.tscn", "R3_04_North_Spur", tundra_ts, r3_script.call("get_r3_04_north_spur") as Array[String])
	_save_level_scene("res://scenes/levels/r3_05_south_spur.tscn", "R3_05_South_Spur", pine_ts, r3_script.call("get_r3_05_south_spur") as Array[String])

	# =========================================================================
	# REACH 4 (NORTH ROUTE: RUBY HIGHLANDS): 5 Bespoke Stages + Rimefang Boss
	# =========================================================================
	var r4_script: Script = ResourceLoader.load("res://tools/level_chunks_r4.gd") as Script
	_save_level_scene("res://scenes/levels/r4_01_cripple.tscn", "R4_01_Cripple", tundra_ts, r4_script.call("get_r4_01_cripple") as Array[String])
	_save_level_scene("res://scenes/levels/r4_02_sulatna.tscn", "R4_02_Sulatna", tundra_ts, r4_script.call("get_r4_02_sulatna") as Array[String])
	_save_level_scene("res://scenes/levels/r4_03_poorman.tscn", "R4_03_Poorman", tundra_ts, r4_script.call("get_r4_03_poorman") as Array[String])
	_save_level_scene("res://scenes/levels/r4_04_ruby.tscn", "R4_04_Ruby", tundra_ts, r4_script.call("get_r4_04_ruby") as Array[String])
	_save_level_scene("res://scenes/levels/r4_05_bluff_boss.tscn", "R4_05_Bluff_Boss", tundra_ts, r4_script.call("get_r4_05_bluff_boss") as Array[String], r4_script.call("get_r4_boss_overrides") as Dictionary)

	# =========================================================================
	# REACH 6 (SOUTH ROUTE: GHOST TOWN TRAIL): 5 Bespoke Stages + Shadowpaw Boss
	# =========================================================================
	var r6_script: Script = ResourceLoader.load("res://tools/level_chunks_r6.gd") as Script
	_save_level_scene("res://scenes/levels/r6_01_iditarod.tscn", "R6_01_Iditarod", pine_ts, r6_script.call("get_r6_01_iditarod") as Array[String])
	_save_level_scene("res://scenes/levels/r6_02_flat.tscn", "R6_02_Flat", pine_ts, r6_script.call("get_r6_02_flat") as Array[String])
	_save_level_scene("res://scenes/levels/r6_03_donlin.tscn", "R6_03_Donlin", tundra_ts, r6_script.call("get_r6_03_donlin") as Array[String])
	_save_level_scene("res://scenes/levels/r6_04_shageluk.tscn", "R6_04_Shageluk", pine_ts, r6_script.call("get_r6_04_shageluk") as Array[String])
	_save_level_scene("res://scenes/levels/r6_05_innoko_boss.tscn", "R6_05_Innoko_Boss", pine_ts, r6_script.call("get_r6_05_innoko_boss") as Array[String], r6_script.call("get_r6_boss_overrides") as Dictionary)

	# =========================================================================
	# REACH 5 (NORTH ROUTE: MIDDLE YUKON): 5 Bespoke Stages + Glacierfang Boss
	# =========================================================================
	var r5_script: Script = ResourceLoader.load("res://tools/level_chunks_r5.gd") as Script
	_save_level_scene("res://scenes/levels/r5_01_galena.tscn", "R5_01_Galena", tundra_ts, r5_script.call("get_r5_01_galena") as Array[String])
	_save_level_scene("res://scenes/levels/r5_02_bishop.tscn", "R5_02_Bishop", tundra_ts, r5_script.call("get_r5_02_bishop") as Array[String])
	_save_level_scene("res://scenes/levels/r5_03_nulato.tscn", "R5_03_Nulato", tundra_ts, r5_script.call("get_r5_03_nulato") as Array[String])
	_save_level_scene("res://scenes/levels/r5_04_koyukuk.tscn", "R5_04_Koyukuk", tundra_ts, r5_script.call("get_r5_04_koyukuk") as Array[String])
	_save_level_scene("res://scenes/levels/r5_05_north_kaltag.tscn", "R5_05_North_Kaltag", tundra_ts, r5_script.call("get_r5_05_north_kaltag_boss") as Array[String], r5_script.call("get_r5_boss_overrides") as Dictionary)

	# =========================================================================
	# REACH 7 (SOUTH ROUTE: LOWER YUKON BLUFFS): 5 Bespoke Stages + Timbermaw Boss
	# =========================================================================
	var r7_script: Script = ResourceLoader.load("res://tools/level_chunks_r7.gd") as Script
	_save_level_scene("res://scenes/levels/r7_01_anvik.tscn", "R7_01_Anvik", pine_ts, r7_script.call("get_r7_01_anvik") as Array[String])
	_save_level_scene("res://scenes/levels/r7_02_bonasila.tscn", "R7_02_Bonasila", pine_ts, r7_script.call("get_r7_02_bonasila") as Array[String])
	_save_level_scene("res://scenes/levels/r7_03_grayling.tscn", "R7_03_Grayling", pine_ts, r7_script.call("get_r7_03_grayling") as Array[String])
	_save_level_scene("res://scenes/levels/r7_04_eagle_island.tscn", "R7_04_Eagle_Island", tundra_ts, r7_script.call("get_r7_04_eagle_island") as Array[String])
	_save_level_scene("res://scenes/levels/r7_05_south_kaltag.tscn", "R7_05_South_Kaltag", pine_ts, r7_script.call("get_r7_05_south_kaltag_boss") as Array[String], r7_script.call("get_r7_boss_overrides") as Dictionary)

	# =========================================================================
	# REACH 8 (NORTON SOUND COAST): 5 Bespoke Stages + Stormclaw Boss
	# =========================================================================
	var r8_script: Script = ResourceLoader.load("res://tools/level_chunks_r8.gd") as Script
	_save_level_scene("res://scenes/levels/r8_01_kaltag.tscn", "R8_01_Kaltag", tundra_ts, r8_script.call("get_r8_01_kaltag") as Array[String])
	_save_level_scene("res://scenes/levels/r8_02_portage.tscn", "R8_02_Portage", tundra_ts, r8_script.call("get_r8_02_portage") as Array[String])
	_save_level_scene("res://scenes/levels/r8_03_unalakleet.tscn", "R8_03_Unalakleet", tundra_ts, r8_script.call("get_r8_03_unalakleet") as Array[String])
	_save_level_scene("res://scenes/levels/r8_04_shaktoolik.tscn", "R8_04_Shaktoolik", tundra_ts, r8_script.call("get_r8_04_shaktoolik") as Array[String])
	_save_level_scene("res://scenes/levels/r8_05_koyuk.tscn", "R8_05_Koyuk", tundra_ts, r8_script.call("get_r8_05_koyuk_boss") as Array[String], r8_script.call("get_r8_boss_overrides") as Dictionary)

	# =========================================================================
	# REACH 9 (BERING SPRINT — NOME FINALE) + REACH 1 EAGLE RIVER COMPLETION
	# =========================================================================
	var r9_script: Script = ResourceLoader.load("res://tools/level_chunks_r9.gd") as Script
	_save_level_scene("res://scenes/levels/r1_02_eagle_river.tscn", "R1_02_Eagle_River", tundra_ts, r9_script.call("get_r1_02_eagle_river") as Array[String])
	_save_level_scene("res://scenes/levels/r9_01_elim.tscn", "R9_01_Elim", tundra_ts, r9_script.call("get_r9_01_elim") as Array[String])
	_save_level_scene("res://scenes/levels/r9_02_golovin.tscn", "R9_02_Golovin", tundra_ts, r9_script.call("get_r9_02_golovin") as Array[String])
	_save_level_scene("res://scenes/levels/r9_03_white_mountain.tscn", "R9_03_White_Mountain", tundra_ts, r9_script.call("get_r9_03_white_mountain") as Array[String])
	_save_level_scene("res://scenes/levels/r9_04_safety.tscn", "R9_04_Safety", tundra_ts, r9_script.call("get_r9_04_safety") as Array[String])
	_save_level_scene("res://scenes/levels/r9_05_nome_depot.tscn", "R9_05_Nome_Depot", tundra_ts, r9_script.call("get_r9_05_nome_boss") as Array[String], r9_script.call("get_r9_boss_overrides") as Dictionary)


func _save_level_scene(out_path: String, root_name: String, ts: TileSet, rows: Array[String], boss_overrides: Dictionary = {}) -> void:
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
	var owl_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/frost_owl.tscn") as PackedScene
	var boss_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/boss_polar_bear.tscn") as PackedScene
	var barrier_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/boss_barrier.tscn") as PackedScene
	var portal_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/cave_portal.tscn") as PackedScene
	var pu_count: int = 0
	var block_count: int = 0
	var mite_count: int = 0
	var shell_count: int = 0
	var owl_count: int = 0
	var boss_count: int = 0
	var portal_count: int = 0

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
						pu.set("kind", 1)
					elif ch == "K":
						pu.set("kind", 2)
					else:
						pu.set("kind", 0)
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
				"O":
					owl_count += 1
					var owl: Node2D = owl_packed.instantiate() as Node2D
					owl.name = "FrostOwl_%d" % owl_count
					owl.position = cell_bottom_center
					root.add_child(owl)
					owl.owner = root
				"@":
					boss_count += 1
					var boss: Node2D = boss_packed.instantiate() as Node2D
					boss.name = "BossPolarBear_%d" % boss_count
					boss.position = cell_bottom_center
					for prop_k: Variant in boss_overrides.keys():
						boss.set(str(prop_k), boss_overrides[prop_k])
					root.add_child(boss)
					boss.owner = root
				"[", "]":
					var barrier: Node2D = barrier_packed.instantiate() as Node2D
					barrier.name = "BossEntryGate" if ch == "[" else "BossExitBarrier"
					barrier.position = cell_bottom_center
					barrier.set("role", 0 if ch == "[" else 1)
					root.add_child(barrier)
					barrier.owner = root
				"1", "2", "3", "4":
					portal_count += 1
					var portal: Node2D = portal_packed.instantiate() as Node2D
					portal.name = "CavePortal_%d" % portal_count
					portal.position = cell_bottom_center
					if ch == "1":
						portal.set("portal_id", "cave_a_in")
						portal.set("target_portal_id", "cave_a_vault_in")
						portal.set("enters_subterranean", true)
					elif ch == "2":
						portal.set("portal_id", "cave_a_vault_in")
						portal.set("target_portal_id", "cave_a_in")
						portal.set("enters_subterranean", false)
					elif ch == "3":
						portal.set("portal_id", "cave_a_vault_out")
						portal.set("target_portal_id", "cave_a_surface_out")
						portal.set("enters_subterranean", false)
					else:
						portal.set("portal_id", "cave_a_surface_out")
						portal.set("target_portal_id", "")
						portal.set("enters_subterranean", false)
					root.add_child(portal)
					portal.owner = root

	var packed: PackedScene = PackedScene.new()
	var err: Error = packed.pack(root)
	if err != OK:
		push_error("Failed to pack level scene %s (err=%d)" % [out_path, err])
		return
	ResourceSaver.save(packed, out_path)
	root.free()
