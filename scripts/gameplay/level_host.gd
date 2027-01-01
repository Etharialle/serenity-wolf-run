class_name LevelHost
extends Node2D

const WOLF_SCENE: PackedScene = preload("res://scenes/gameplay/wolf.tscn")
const FROST_WAVE_SCENE: PackedScene = preload("res://scenes/gameplay/frost_wave.tscn")
const TILE_SIZE: float = 32.0

@onready var sky_backdrop: SkyBackdrop = $BackgroundLayer/SkyBackdrop
@onready var parallax_root: Node2D = $ParallaxRoot
@onready var level_mount: Node2D = $LevelMount
@onready var actors_root: Node2D = $ActorsRoot
@onready var camera_rig: CameraRig = $CameraRig
@onready var debug_overlay: DebugOverlay = $DebugOverlay
@onready var ambient_particles: CPUParticles2D = $AmbientLayer/AmbientParticles
@onready var hud: Control = $UILayer/HUD
@onready var boss_bar_panel: PanelContainer = $UILayer/BossBarPanel
@onready var boss_name_label: Label = $UILayer/BossBarPanel/VBox/BossNameLabel
@onready var boss_hp_bar: ProgressBar = $UILayer/BossBarPanel/VBox/BossHPBar
@onready var debug_label: Label = $UILayer/DebugLabel
@onready var warp_fade: ColorRect = $UILayer/WarpFade
@onready var pause_overlay: Control = $UILayer/PauseOverlay
@onready var outcome_overlay: Control = $UILayer/LevelOutcomeOverlay

var active_biome: BiomeConfig = null
var active_tile_layer: TileMapLayer = null
var painted_terrain: PaintedTerrainRenderer = null
var wolf: WolfController = null
var _elapsed_sec: float = 0.0
var elapsed_ms: int = 0
var time_limit_sec: float = float(GameRouter.LEVEL_TIME_LIMIT_SEC)
var remaining_time_sec: float = float(GameRouter.LEVEL_TIME_LIMIT_SEC)
var kill_y: float = 480.0
var _restarting_life: bool = false
var _warping: bool = false
var _warp_cooldown: float = 0.0
var _in_cavern: bool = false
var _main_bounds: Rect2 = Rect2(0.0, -160.0, 640.0, 520.0)
var _cave_bounds: Rect2 = Rect2()
var _has_cave_bounds: bool = false
var _goal_cairns: Array[GoalCairn] = []
var _portals_by_id: Dictionary = {}
var _has_active_boss: bool = false
var _boss_display_name: String = "Frostclaw"


func _ready() -> void:
	debug_label.visible = false
	boss_bar_panel.visible = false
	debug_overlay.status_label = debug_label
	GameRouter.score_popup_requested.connect(_on_score_popup_requested)
	_mount_from_request()


func _exit_tree() -> void:
	if GameRouter.score_popup_requested.is_connected(_on_score_popup_requested):
		GameRouter.score_popup_requested.disconnect(_on_score_popup_requested)


func _mount_from_request() -> void:
	var req: Dictionary = GameRouter.active_request
	if req.is_empty():
		GameRouter.go_to_overworld()
		return

	var biome_path: String = str(req.get("biome_path", ""))
	active_biome = GameCatalog.get_biome(biome_path)
	if active_biome == null:
		GameRouter.toast_requested.emit("Biome failed to load: %s" % biome_path)
		GameRouter.go_to_overworld()
		return

	var level_scene_path: String = str(req.get("level_scene", ""))
	if not ResourceLoader.exists(level_scene_path):
		GameRouter.toast_requested.emit("Level scene missing: %s" % level_scene_path)
		GameRouter.go_to_overworld()
		return

	var level_packed: PackedScene = ResourceLoader.load(level_scene_path) as PackedScene
	if level_packed == null:
		GameRouter.toast_requested.emit("Corrupt level scene: %s" % level_scene_path)
		GameRouter.go_to_overworld()
		return

	var level_instance: Node2D = level_packed.instantiate() as Node2D
	level_mount.add_child(level_instance)

	# Locate TileMapLayer & apply BiomeConfig TileSet (proves zero-code biome swap!)
	active_tile_layer = level_instance.get_node_or_null("Terrain") as TileMapLayer
	if active_tile_layer != null and active_biome.tile_set != null:
		active_tile_layer.tile_set = active_biome.tile_set
		painted_terrain = PaintedTerrainRenderer.new()
		painted_terrain.name = "PaintedTerrainRenderer"
		level_instance.add_child(painted_terrain)
		level_instance.move_child(painted_terrain, active_tile_layer.get_index() + 1)
		painted_terrain.configure(active_tile_layer, active_biome.id)

	_apply_biome_visuals(active_biome)

	# Compute Main Stage bounds + optional horizontally separated Subterranean Cave Vault bounds
	var full_bounds: Rect2 = Rect2(0.0, -160.0, 640.0, 520.0)
	_main_bounds = full_bounds
	_has_cave_bounds = false
	if active_tile_layer != null:
		var used: Rect2i = active_tile_layer.get_used_rect()
		if used.size != Vector2i.ZERO:
			full_bounds = Rect2(
				float(used.position.x) * TILE_SIZE,
				float(used.position.y) * TILE_SIZE - 160.0,
				float(used.size.x) * TILE_SIZE,
				float(used.size.y) * TILE_SIZE + 144.0
			)
			_compute_zone_bounds(used, full_bounds)
	kill_y = full_bounds.position.y + full_bounds.size.y + 80.0
	_spawn_boundary_walls(_main_bounds)
	if _has_cave_bounds:
		_spawn_boundary_walls(_cave_bounds, "CaveBoundaryWalls")

	# Spawn Wolf at Marker2D (set position before add_child + reset interpolation)
	var spawn_marker: Marker2D = level_instance.get_node_or_null("WolfSpawn") as Marker2D
	var spawn_pos: Vector2 = spawn_marker.global_position if spawn_marker != null else Vector2(64.0, 224.0)
	wolf = WOLF_SCENE.instantiate() as WolfController
	wolf.position = spawn_pos
	actors_root.add_child(wolf)
	wolf.reset_physics_interpolation()
	wolf.configure(active_biome, Callable(self, "_sample_surface_at"), Callable(self, "_count_active_frost_waves"))
	wolf.life_lost_requested.connect(_on_wolf_life_lost)
	wolf.frost_wave_requested.connect(_on_frost_wave_requested)

	time_limit_sec = float(maxi(30, int(req.get("time_limit_sec", GameRouter.LEVEL_TIME_LIMIT_SEC))))
	remaining_time_sec = time_limit_sec

	# Wire level actors: GoalCairn(s), CavePortals, biome-skinned BreakableBlocks, Bosses, and enemy kill_y
	_goal_cairns.clear()
	_portals_by_id.clear()
	_has_active_boss = false
	_boss_display_name = "Frostclaw"
	_in_cavern = false
	_wire_level_actors(level_instance)
	if _has_active_boss:
		for g: GoalCairn in _goal_cairns:
			g.set_locked(true)
		# Disable headwind inside boss arenas so stomp & charge timing stays crisp and fair
		wolf.wind_enabled = false
		sky_backdrop.configure(active_biome.id, active_biome.clear_color, 0.0)
		if active_biome.particle_preset == "blizzard":
			ambient_particles.amount = 36
			ambient_particles.gravity = Vector2(-14.0, 38.0)
	else:
		wolf.wind_enabled = true

	AudioManager.play_music(AudioManager.Track.BOSS if _has_active_boss else AudioManager.Track.TRAIL)

	camera_rig.setup(wolf, _main_bounds)
	debug_overlay.wolf = wolf
	debug_overlay.tile_layer = active_tile_layer

	if hud.has_method("set_stage_info"):
		hud.call("set_stage_info", str(req.get("label", "Stage")), active_biome.display_name)
	if hud.has_method("set_remaining_time_sec"):
		hud.call("set_remaining_time_sec", remaining_time_sec)


func _apply_biome_visuals(biome_cfg: BiomeConfig) -> void:
	sky_backdrop.configure(biome_cfg.id, biome_cfg.clear_color, biome_cfg.wind_force_x)

	for child: Node in parallax_root.get_children():
		child.queue_free()

	# When painted full-bleed anime backdrops are present for Tundra/Pine, let them shine cleanly
	# without blocky procedural silhouette cutouts covering the hand-painted vistas.
	var is_pine_bg: bool = (biome_cfg.id == "pine_forest_stub" or biome_cfg.id == "ghost_timber")
	var uses_painted_bg: bool = (
		(is_pine_bg and ResourceLoader.exists(SkyBackdrop.BG_PINE_PATH))
		or ((not is_pine_bg) and ResourceLoader.exists(SkyBackdrop.BG_TUNDRA_PATH))
	)
	if not uses_painted_bg:
		for layer_cfg: ParallaxLayerConfig in biome_cfg.parallax_layers:
			if layer_cfg == null or layer_cfg.texture == null:
				continue
			var p2d: Parallax2D = Parallax2D.new()
			p2d.scroll_scale = layer_cfg.scroll_scale
			p2d.repeat_size = layer_cfg.repeat_size
			p2d.scroll_offset = Vector2(0.0, layer_cfg.y_offset)
			var sprite: Sprite2D = Sprite2D.new()
			sprite.texture = layer_cfg.texture
			sprite.centered = false
			sprite.modulate = layer_cfg.tint
			p2d.add_child(sprite)
			parallax_root.add_child(p2d)

	# Ambient particle preset
	ambient_particles.position = Vector2(320.0, -10.0)
	ambient_particles.direction = Vector2(-0.3, 1.0)
	ambient_particles.emission_rect_extents = Vector2(360.0, 1.0)
	ambient_particles.lifetime = 4.2
	match biome_cfg.particle_preset:
		"snow":
			ambient_particles.emitting = true
			ambient_particles.amount = 48
			ambient_particles.color = Color(0.95, 0.98, 1.0, 0.75)
			ambient_particles.gravity = Vector2(-18.0, 38.0)
			ambient_particles.scale_amount_min = 1.5
			ambient_particles.scale_amount_max = 3.0
		"blizzard":
			ambient_particles.emitting = true
			ambient_particles.amount = 84
			ambient_particles.lifetime = 3.2
			ambient_particles.emission_rect_extents = Vector2(480.0, 1.0)
			ambient_particles.color = Color(0.92, 0.96, 1.0, 0.84)
			ambient_particles.gravity = Vector2(clampf(biome_cfg.wind_force_x * 2.8, -220.0, 220.0), 68.0)
			ambient_particles.scale_amount_min = 1.5
			ambient_particles.scale_amount_max = 3.4
		"pine_needles":
			ambient_particles.emitting = true
			ambient_particles.amount = 48
			ambient_particles.color = Color(0.32, 0.62, 0.36, 0.8)
			ambient_particles.gravity = Vector2(-12.0, 26.0)
			ambient_particles.scale_amount_min = 2.0
			ambient_particles.scale_amount_max = 3.5
		"embers":
			ambient_particles.emitting = true
			ambient_particles.position = Vector2(320.0, 368.0)
			ambient_particles.direction = Vector2(0.25, -1.0)
			ambient_particles.emission_rect_extents = Vector2(360.0, 1.0)
			ambient_particles.lifetime = 4.5
			ambient_particles.amount = 48
			ambient_particles.color = Color(1.0, 0.56, 0.22, 0.85)
			ambient_particles.gravity = Vector2(10.0, -24.0)
			ambient_particles.scale_amount_min = 1.6
			ambient_particles.scale_amount_max = 3.2
		_:
			ambient_particles.emitting = false


func _physics_process(delta: float) -> void:
	if GameRouter.play_mode != GameRouter.PlayMode.ACTIVE or _restarting_life or not is_instance_valid(wolf):
		return

	if sky_backdrop != null and camera_rig != null:
		sky_backdrop.set_camera_x(camera_rig.global_position.x)

	_warp_cooldown = maxf(0.0, _warp_cooldown - delta)
	_elapsed_sec += delta
	elapsed_ms = int(roundf(_elapsed_sec * 1000.0))
	remaining_time_sec = maxf(0.0, time_limit_sec - _elapsed_sec)
	if hud.has_method("set_remaining_time_sec"):
		hud.call("set_remaining_time_sec", remaining_time_sec)

	# 300-second stage time-up check (classic SMB3 time-out loses a life)
	if remaining_time_sec <= 0.0:
		GameRouter.toast_requested.emit("Time's up! The blizzard closed in.")
		wolf.fall_in_pit()
		return

	# Pit death check
	if wolf.global_position.y > kill_y:
		wolf.fall_in_pit()
		return

	# Hazard tile overlap check (aligned to bottom 20px rendered spikes)
	_check_hazard_tiles()


func _compute_zone_bounds(used: Rect2i, full_bounds: Rect2) -> void:
	_main_bounds = full_bounds
	_has_cave_bounds = false
	if active_tile_layer == null:
		return
	# Scan columns for an empty gap >= 8 tiles wide separating Main Surface from Subterranean Cave Vault
	var col_has_tile: Dictionary = {}
	for cell: Vector2i in active_tile_layer.get_used_cells():
		col_has_tile[cell.x] = true
	var empty_run: int = 0
	var main_end_col: int = used.position.x + used.size.x - 1
	var cave_start_col: int = -1
	for cx: int in range(used.position.x, used.position.x + used.size.x):
		if col_has_tile.has(cx):
			if empty_run >= 8:
				cave_start_col = cx
				break
			empty_run = 0
			main_end_col = cx
		else:
			empty_run += 1

	if cave_start_col >= 0:
		_main_bounds = Rect2(
			float(used.position.x) * TILE_SIZE,
			full_bounds.position.y,
			float(main_end_col - used.position.x + 1) * TILE_SIZE,
			full_bounds.size.y
		)
		var cave_cols: int = (used.position.x + used.size.x) - cave_start_col
		_cave_bounds = Rect2(
			float(cave_start_col) * TILE_SIZE,
			full_bounds.position.y,
			float(cave_cols) * TILE_SIZE,
			full_bounds.size.y
		)
		_has_cave_bounds = true


func _spawn_boundary_walls(bounds: Rect2, body_name: String = "StageBoundaryWalls") -> void:
	var wall_body: StaticBody2D = StaticBody2D.new()
	wall_body.name = body_name
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	var wall_h: float = bounds.size.y + 512.0
	var mid_y: float = bounds.position.y + bounds.size.y * 0.5

	for wall_x: float in [bounds.position.x - 8.0, bounds.position.x + bounds.size.x + 8.0]:
		var cs: CollisionShape2D = CollisionShape2D.new()
		var rect: RectangleShape2D = RectangleShape2D.new()
		rect.size = Vector2(16.0, wall_h)
		cs.shape = rect
		cs.position = Vector2(wall_x, mid_y)
		wall_body.add_child(cs)

	# Top ceiling bar so SKYSTEP air-hops cannot jump above world/camera bounds
	var ceil_cs: CollisionShape2D = CollisionShape2D.new()
	ceil_cs.name = "CeilingBar"
	var ceil_rect: RectangleShape2D = RectangleShape2D.new()
	ceil_rect.size = Vector2(bounds.size.x + 64.0, 16.0)
	ceil_cs.shape = ceil_rect
	ceil_cs.position = Vector2(bounds.position.x + bounds.size.x * 0.5, bounds.position.y - 32.0)
	wall_body.add_child(ceil_cs)

	level_mount.add_child(wall_body)


func _wire_level_actors(node: Node) -> void:
	for child: Node in node.get_children():
		if child is GoalCairn:
			var goal: GoalCairn = child as GoalCairn
			_goal_cairns.append(goal)
			if not goal.goal_reached.is_connected(_on_goal_reached):
				goal.goal_reached.connect(_on_goal_reached)
		elif child is CavePortal:
			var portal: CavePortal = child as CavePortal
			portal.apply_biome(active_biome.id)
			_portals_by_id[portal.portal_id] = portal
			if not portal.warp_requested.is_connected(_on_cave_warp_requested):
				portal.warp_requested.connect(_on_cave_warp_requested)
		elif child is BreakableBlock:
			(child as BreakableBlock).apply_biome(active_biome.id)
		elif child is SnowMite:
			(child as SnowMite).kill_y = kill_y
		elif child is RimeShell:
			(child as RimeShell).kill_y = kill_y
		elif child is BossPolarBear:
			var boss: BossPolarBear = child as BossPolarBear
			_has_active_boss = true
			_boss_display_name = boss.boss_name
			boss.target_wolf = wolf
			boss.arena_bounds = _main_bounds
			boss_name_label.text = boss.boss_name
			boss_hp_bar.max_value = float(boss.max_hp)
			boss_hp_bar.value = float(boss.hp)
			boss_bar_panel.visible = true
			boss.boss_hp_changed.connect(_on_boss_hp_changed)
			boss.boss_defeated.connect(_on_boss_defeated)
		_wire_level_actors(child)


func _on_cave_warp_requested(source_portal: CavePortal, target_id: String) -> void:
	if _warping or _restarting_life or _warp_cooldown > 0.0 or not is_instance_valid(wolf):
		return
	if not _portals_by_id.has(target_id):
		return
	var target_portal: CavePortal = _portals_by_id[target_id] as CavePortal
	if not is_instance_valid(target_portal):
		return
	_execute_cave_warp(source_portal, target_portal)


func _execute_cave_warp(source_portal: CavePortal, target_portal: CavePortal) -> void:
	_warping = true
	wolf.set_controls_locked(true)
	AudioManager.play_sfx(AudioManager.Cue.CAVE_WARP, -3.5)
	warp_fade.color = Color(0.03, 0.06, 0.12, 0.85)
	var t_in: SceneTreeTimer = get_tree().create_timer(0.11, false)
	await t_in.timeout
	if not is_inside_tree() or not is_instance_valid(wolf) or not is_instance_valid(target_portal):
		_warping = false
		return

	wolf.global_position = target_portal.global_position
	wolf.velocity = Vector2.ZERO
	wolf.reset_physics_interpolation()

	_in_cavern = source_portal.enters_subterranean
	wolf.wind_enabled = (not _in_cavern) and (not _has_active_boss)
	sky_backdrop.set_cavern_mode(_in_cavern)
	if painted_terrain != null:
		painted_terrain.set_cavern_mode(_in_cavern)
	parallax_root.visible = not _in_cavern
	ambient_particles.emitting = (not _in_cavern) and (active_biome.particle_preset != "none")
	AudioManager.play_music(AudioManager.Track.CAVERN if _in_cavern else (AudioManager.Track.BOSS if _has_active_boss else AudioManager.Track.TRAIL))
	var zone_bounds: Rect2 = _cave_bounds if (_in_cavern and _has_cave_bounds) else _main_bounds
	camera_rig.setup(wolf, zone_bounds)

	var t_out: SceneTreeTimer = get_tree().create_timer(0.11, false)
	await t_out.timeout
	if not is_inside_tree() or not is_instance_valid(wolf):
		_warping = false
		return
	warp_fade.color = Color(0.03, 0.06, 0.12, 0.0)
	wolf.set_controls_locked(false)
	_warp_cooldown = 0.45
	_warping = false


func _on_boss_hp_changed(cur_hp: int, m_hp: int, b_name: String) -> void:
	boss_name_label.text = b_name
	boss_hp_bar.max_value = float(m_hp)
	boss_hp_bar.value = float(cur_hp)


func _on_boss_defeated() -> void:
	_has_active_boss = false
	boss_bar_panel.visible = false
	for g: GoalCairn in _goal_cairns:
		if is_instance_valid(g):
			g.set_locked(false)
	AudioManager.play_music(AudioManager.Track.TRAIL)
	GameRouter.toast_requested.emit("%s defeated! Light the Waystation Candle!" % _boss_display_name)


func _on_score_popup_requested(points: int, world_pos: Vector2, category: String) -> void:
	if not is_inside_tree():
		return
	var popup: ScorePopup = ScorePopup.new()
	var col: Color = Color(1.0, 0.94, 0.45, 1.0)
	if category == "powerup":
		col = Color(0.45, 0.95, 1.0, 1.0)
	elif category == "boss":
		col = Color(1.0, 0.62, 0.24, 1.0)
	popup.position = world_pos
	actors_root.add_child(popup)
	popup.setup("+%d" % points, col)


func _count_active_frost_waves() -> int:
	var count: int = 0
	for child: Node in actors_root.get_children():
		if child is FrostWave and not child.is_queued_for_deletion():
			count += 1
	return count


func _on_frost_wave_requested(origin: Vector2, dir: int, forward_vx: float) -> void:
	if _count_active_frost_waves() >= WolfController.MAX_ACTIVE_WAVES:
		return
	var wave: FrostWave = FROST_WAVE_SCENE.instantiate() as FrostWave
	wave.position = origin
	actors_root.add_child(wave)
	wave.reset_physics_interpolation()
	wave.launch(dir, forward_vx)


func _sample_surface_at(world_pos: Vector2) -> String:
	if active_tile_layer == null:
		return ""
	var local_pt: Vector2 = active_tile_layer.to_local(world_pos)
	var cell: Vector2i = active_tile_layer.local_to_map(local_pt)
	var data: TileData = active_tile_layer.get_cell_tile_data(cell)
	if data == null:
		return ""
	var tag: String = str(data.get_custom_data("surface_tag"))
	return tag if not tag.is_empty() else "normal"


func _check_hazard_tiles() -> void:
	if active_tile_layer == null or not is_instance_valid(wolf):
		return
	var probe_offsets: Array[Vector2] = [
		Vector2(-9.0, -3.0),
		Vector2(9.0, -3.0),
		Vector2(0.0, -10.0),
		Vector2(-9.0, -16.0),
		Vector2(9.0, -16.0),
	]
	for off: Vector2 in probe_offsets:
		var sample_world: Vector2 = wolf.global_position + off
		var local_pt: Vector2 = active_tile_layer.to_local(sample_world)
		var cell: Vector2i = active_tile_layer.local_to_map(local_pt)
		var data: TileData = active_tile_layer.get_cell_tile_data(cell)
		if data != null and str(data.get_custom_data("surface_tag")) == "hazard":
			# Spikes occupy the lower 20px of the 32px cell (local y >= cell_center.y - 4.0)
			var cell_center: Vector2 = active_tile_layer.map_to_local(cell)
			if local_pt.y >= cell_center.y - 4.0:
				var tile_center_x: float = active_tile_layer.to_global(cell_center).x
				wolf.hit_hazard(tile_center_x)
				return


func _on_goal_reached() -> void:
	if _restarting_life:
		return
	GameRouter.complete_level(elapsed_ms, int(ceilf(remaining_time_sec)))


func _on_wolf_life_lost() -> void:
	if _restarting_life:
		return
	_restarting_life = true
	_restart_after_life_lost.call_deferred()


func _restart_after_life_lost() -> void:
	if is_inside_tree() and GameRouter.app_state == GameRouter.AppState.PLAYING and GameRouter.play_mode == GameRouter.PlayMode.ACTIVE:
		GameRouter.restart_level()
