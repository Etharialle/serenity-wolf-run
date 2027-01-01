class_name LevelHost
extends Node2D

enum BossChamberState {
	NONE = 0,
	DORMANT = 1,
	LOCKED = 2,
	DEFEATED = 3,
}

const WOLF_SCENE: PackedScene = preload("res://scenes/gameplay/wolf.tscn")
const FROST_WAVE_SCENE: PackedScene = preload("res://scenes/gameplay/frost_wave.tscn")
const TILE_SIZE: float = 32.0
const DEATH_SEQUENCE_DURATION: float = 1.65
const DEATH_BANNER_DELAY: float = 0.42
const DEATH_SKIP_AFTER: float = 0.55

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
var _checkpoint_max_bonus_sec: float = -1.0
var kill_y: float = 480.0
var _restarting_life: bool = false
var _restart_dispatched: bool = false
var _death_timer: float = 0.0
var _death_skip_requested: bool = false
var _death_banner_panel: PanelContainer = null
var _death_title_label: Label = null
var _death_lives_label: Label = null
var _death_sub_label: Label = null
var _death_prompt_label: Label = null
var _warping: bool = false
var _warp_cooldown: float = 0.0
var _in_cavern: bool = false
var _main_bounds: Rect2 = Rect2(0.0, -160.0, 640.0, 520.0)
var _cave_bounds: Rect2 = Rect2()
var _has_cave_bounds: bool = false
var _goal_cairns: Array[GoalCairn] = []
var _portals_by_id: Dictionary = {}
var _boss_state: BossChamberState = BossChamberState.NONE
var _boss_ref: BossPolarBear = null
var _entry_gate: BossBarrier = null
var _exit_barrier: BossBarrier = null
var _boss_camera_bounds: Rect2 = Rect2()
var _boss_display_name: String = "Frostclaw"


func _ready() -> void:
	debug_label.visible = false
	boss_bar_panel.visible = false
	debug_overlay.status_label = debug_label
	_build_death_banner()
	GameRouter.score_popup_requested.connect(_on_score_popup_requested)
	_mount_from_request()


func _build_death_banner() -> void:
	var ui_layer: CanvasLayer = $UILayer
	if ui_layer == null:
		return
	var panel: PanelContainer = PanelContainer.new()
	panel.name = "DeathBannerPanel"
	panel.visible = false
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchors_preset = Control.PRESET_CENTER
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.offset_left = -168.0
	panel.offset_top = -54.0
	panel.offset_right = 168.0
	panel.offset_bottom = 54.0

	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.10, 0.19, 0.90)
	sb.border_color = Color(0.68, 0.88, 1.0, 0.92)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 18.0
	sb.content_margin_right = 18.0
	sb.content_margin_top = 12.0
	sb.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", sb)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)
	panel.add_child(vbox)

	var title_lbl: Label = Label.new()
	title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_lbl.add_theme_font_size_override("font_size", 15)
	title_lbl.add_theme_color_override("font_color", Color(1.0, 0.78, 0.36, 1.0))
	vbox.add_child(title_lbl)

	var lives_lbl: Label = Label.new()
	lives_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lives_lbl.add_theme_font_size_override("font_size", 13)
	lives_lbl.add_theme_color_override("font_color", Color(0.95, 0.98, 1.0, 1.0))
	vbox.add_child(lives_lbl)

	var sub_lbl: Label = Label.new()
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.add_theme_font_size_override("font_size", 10)
	sub_lbl.add_theme_color_override("font_color", Color(0.62, 0.90, 1.0, 0.95))
	vbox.add_child(sub_lbl)

	var prompt_lbl: Label = Label.new()
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_lbl.add_theme_font_size_override("font_size", 9)
	prompt_lbl.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92, 0.82))
	vbox.add_child(prompt_lbl)

	ui_layer.add_child(panel)
	ui_layer.move_child(panel, warp_fade.get_index() + 1)
	_death_banner_panel = panel
	_death_title_label = title_lbl
	_death_lives_label = lives_lbl
	_death_sub_label = sub_lbl
	_death_prompt_label = prompt_lbl


func _unhandled_input(event: InputEvent) -> void:
	if GameRouter.play_mode != GameRouter.PlayMode.ACTIVE:
		return
	if _restarting_life and not _restart_dispatched and _death_timer >= DEATH_SKIP_AFTER:
		if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
			_death_skip_requested = true
			get_viewport().set_input_as_handled()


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
	_checkpoint_max_bonus_sec = -1.0

	# Wire level actors: GoalCairn(s), CavePortals, biome-skinned BreakableBlocks, Bosses, BossBarriers, and enemy kill_y
	_goal_cairns.clear()
	_portals_by_id.clear()
	_boss_state = BossChamberState.NONE
	_boss_ref = null
	_entry_gate = null
	_exit_barrier = null
	_boss_display_name = "Frostclaw"
	_in_cavern = false
	_wire_level_actors(level_instance)

	if _boss_ref != null:
		for g: GoalCairn in _goal_cairns:
			g.set_locked(true)
		var accent_col: Color = _boss_ref.archetype.accent_color if _boss_ref.archetype != null else Color(0.48, 0.92, 1.0, 1.0)
		var b_theme: int = _boss_ref.archetype.barrier_theme if _boss_ref.archetype != null else BossBarrier.Style.ICEFALL
		if _entry_gate != null:
			_entry_gate.apply_accent(accent_col)
			_entry_gate.apply_theme(b_theme)
		if _exit_barrier != null:
			_exit_barrier.apply_accent(accent_col)
			_exit_barrier.apply_theme(b_theme)

		if _entry_gate != null and _exit_barrier != null:
			# Full gauntlet-to-boss chamber: start DORMANT until Serenity crosses the Entry Gate!
			_boss_state = BossChamberState.DORMANT
			_boss_ref.set_activated(false)
			_entry_gate.set_sealed(false, false)
			_exit_barrier.set_sealed(true, false)
			var arena_left: float = _entry_gate.global_position.x + 10.0
			var arena_right: float = _exit_barrier.global_position.x - 10.0
			_boss_ref.arena_bounds = Rect2(arena_left, _main_bounds.position.y, maxf(320.0, arena_right - arena_left), _main_bounds.size.y)
			_boss_camera_bounds = Rect2(_entry_gate.global_position.x - 16.0, _main_bounds.position.y, maxf(640.0, _main_bounds.end.x - (_entry_gate.global_position.x - 16.0)), _main_bounds.size.y)
			boss_bar_panel.visible = false
			wolf.wind_enabled = true
			AudioManager.play_music(AudioManager.Track.TRAIL)

			# Ephemeral boss-gate checkpoint respawn (spawns Serenity calmly outside the open gate, prevents trail backtracking!)
			if bool(req.get("from_checkpoint", false)) and GameRouter.has_checkpoint_for(str(req.get("world_id", "")), str(req.get("node_id", ""))):
				var cp: Dictionary = GameRouter.active_checkpoint
				var cp_pos: Vector2 = Vector2(float(cp.get("spawn_x", _entry_gate.global_position.x - 48.0)), float(cp.get("spawn_y", _entry_gate.global_position.y)))
				wolf.global_position = cp_pos
				wolf.velocity = Vector2.ZERO
				wolf.reset_physics_interpolation()
				elapsed_ms = int(cp.get("elapsed_ms", 0))
				_elapsed_sec = float(elapsed_ms) / 1000.0
				var saved_rem: float = float(cp.get("remaining_time_sec", time_limit_sec))
				_checkpoint_max_bonus_sec = saved_rem
				remaining_time_sec = maxf(90.0, saved_rem)
				time_limit_sec = _elapsed_sec + remaining_time_sec
				var vest_left: float = maxf(_main_bounds.position.x, _entry_gate.global_position.x - 96.0)
				_main_bounds = Rect2(vest_left, _main_bounds.position.y, _main_bounds.end.x - vest_left, _main_bounds.size.y)
				_spawn_vestibule_wall(vest_left)
		else:
			# Legacy standalone boss arena fallback
			_boss_state = BossChamberState.LOCKED
			_boss_ref.set_activated(true)
			_boss_ref.arena_bounds = _main_bounds
			boss_bar_panel.visible = true
			_apply_chamber_calm(true)
			AudioManager.play_music(AudioManager.Track.BOSS)
	else:
		wolf.wind_enabled = true
		AudioManager.play_music(AudioManager.Track.TRAIL)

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
	if GameRouter.play_mode != GameRouter.PlayMode.ACTIVE:
		return

	if _restarting_life:
		_step_death_sequence(delta)
		return

	if not is_instance_valid(wolf):
		return

	if sky_backdrop != null and camera_rig != null:
		sky_backdrop.set_camera_x(camera_rig.global_position.x)

	if _warping:
		return

	_warp_cooldown = maxf(0.0, _warp_cooldown - delta)
	_elapsed_sec += delta
	elapsed_ms = int(roundf(_elapsed_sec * 1000.0))
	remaining_time_sec = maxf(0.0, time_limit_sec - _elapsed_sec)
	if hud.has_method("set_remaining_time_sec"):
		hud.call("set_remaining_time_sec", remaining_time_sec)

	# 300-second stage time-up check (classic SMB3 time-out loses a life)
	if remaining_time_sec <= 0.0:
		GameRouter.toast_requested.emit("Time's up! The blizzard closed in.")
		wolf.fall_in_pit("timeout")
		return

	# Pit death check
	if wolf.global_position.y > kill_y:
		wolf.fall_in_pit("pit")
		return

	# Boss chamber entry trigger: once Serenity crosses the open Entry Gate, lock the chamber!
	if _boss_state == BossChamberState.DORMANT and is_instance_valid(_entry_gate) and is_instance_valid(_boss_ref):
		if wolf.global_position.x >= _entry_gate.global_position.x + 36.0:
			_enter_boss_chamber()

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
		elif child is BossBarrier:
			var barrier: BossBarrier = child as BossBarrier
			if barrier.role == BossBarrier.Role.ENTRY_GATE:
				_entry_gate = barrier
			else:
				_exit_barrier = barrier
		elif child is BossPolarBear:
			var boss: BossPolarBear = child as BossPolarBear
			_boss_ref = boss
			_boss_display_name = boss.boss_name
			boss.target_wolf = wolf
			boss.arena_bounds = _main_bounds
			boss_name_label.text = boss.boss_name
			boss_hp_bar.max_value = float(boss.max_hp)
			boss_hp_bar.value = float(boss.hp)
			boss.boss_hp_changed.connect(_on_boss_hp_changed)
			boss.boss_defeated.connect(_on_boss_defeated)
		_wire_level_actors(child)


func _spawn_vestibule_wall(left_x: float) -> void:
	var wall_body: StaticBody2D = StaticBody2D.new()
	wall_body.name = "CheckpointVestibuleWall"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	var cs: CollisionShape2D = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = Vector2(16.0, _main_bounds.size.y + 512.0)
	cs.shape = rect
	cs.position = Vector2(left_x - 8.0, _main_bounds.position.y + _main_bounds.size.y * 0.5)
	wall_body.add_child(cs)
	level_mount.add_child(wall_body)


func _apply_chamber_calm(calm: bool) -> void:
	if is_instance_valid(wolf):
		wolf.wind_enabled = (not _in_cavern) and (not calm)
	if sky_backdrop != null:
		sky_backdrop.set_wind_force_x(0.0 if calm else active_biome.wind_force_x)
	if active_biome != null and active_biome.particle_preset == "blizzard":
		if calm:
			ambient_particles.amount = 36
			ambient_particles.gravity = Vector2(-14.0, 38.0)
		else:
			ambient_particles.amount = 84
			ambient_particles.gravity = Vector2(clampf(active_biome.wind_force_x * 2.8, -220.0, 220.0), 68.0)


func _enter_boss_chamber() -> void:
	if _boss_state != BossChamberState.DORMANT or not is_instance_valid(_boss_ref):
		return
	_boss_state = BossChamberState.LOCKED
	if is_instance_valid(_entry_gate):
		if is_instance_valid(wolf):
			wolf.global_position.x = maxf(wolf.global_position.x, _entry_gate.global_position.x + 26.0)
		_entry_gate.set_sealed(true, true)
		var cp_pos: Vector2 = Vector2(_entry_gate.global_position.x - 48.0, _entry_gate.global_position.y)
		GameRouter.set_boss_checkpoint(cp_pos, elapsed_ms, remaining_time_sec)
	_apply_chamber_calm(true)
	boss_name_label.text = _boss_ref.boss_name
	boss_hp_bar.max_value = float(_boss_ref.max_hp)
	boss_hp_bar.value = float(_boss_ref.hp)
	boss_bar_panel.visible = true
	_boss_ref.set_activated(true)
	if camera_rig != null and _boss_camera_bounds.size.x > 0.0:
		camera_rig.set_bounds(_boss_camera_bounds, false)
	AudioManager.play_music(AudioManager.Track.BOSS)
	GameRouter.toast_requested.emit("%s blocks the Waystation Candle!" % _boss_display_name)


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
	var in_boss_calm: bool = (_boss_state == BossChamberState.LOCKED or _boss_state == BossChamberState.DEFEATED)
	wolf.wind_enabled = (not _in_cavern) and (not in_boss_calm)
	sky_backdrop.set_cavern_mode(_in_cavern)
	if painted_terrain != null:
		painted_terrain.set_cavern_mode(_in_cavern)
	parallax_root.visible = not _in_cavern
	ambient_particles.emitting = (not _in_cavern) and (active_biome.particle_preset != "none")
	AudioManager.play_music(AudioManager.Track.CAVERN if _in_cavern else (AudioManager.Track.BOSS if _boss_state == BossChamberState.LOCKED else AudioManager.Track.TRAIL))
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
	if _restarting_life:
		return
	_boss_state = BossChamberState.DEFEATED
	boss_bar_panel.visible = false
	if is_instance_valid(_entry_gate):
		_entry_gate.set_sealed(false, false)
	if is_instance_valid(_exit_barrier):
		_exit_barrier.set_sealed(false, true)
	for g: GoalCairn in _goal_cairns:
		if is_instance_valid(g):
			g.set_locked(false)
	if camera_rig != null:
		camera_rig.set_bounds(_main_bounds, false)
	AudioManager.play_music(AudioManager.Track.TRAIL)
	var defeat_msg: String = _exit_barrier.get_collapse_toast(_boss_display_name) if is_instance_valid(_exit_barrier) else ("%s defeated! Light the Waystation Candle!" % _boss_display_name)
	GameRouter.toast_requested.emit(defeat_msg)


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
	var bonus_sec: float = remaining_time_sec if _checkpoint_max_bonus_sec < 0.0 else minf(remaining_time_sec, _checkpoint_max_bonus_sec)
	GameRouter.complete_level(elapsed_ms, int(ceilf(bonus_sec)))


func _on_wolf_life_lost(cause: String = "hazard") -> void:
	if _restarting_life:
		return
	_restarting_life = true
	_restart_dispatched = false
	_death_timer = 0.0
	_death_skip_requested = false
	if camera_rig != null:
		camera_rig.target_wolf = null
	# Freeze world actors (enemies, bosses, hazards) on the exact moment of death like classic SMB3
	# so the player clearly sees what hit them while Serenity plays her tumble arc!
	if level_mount != null:
		level_mount.process_mode = Node.PROCESS_MODE_DISABLED
	if actors_root != null:
		for child: Node in actors_root.get_children():
			if child is FrostWave:
				child.queue_free()
	AudioManager.play_music(AudioManager.Track.NONE)

	if _death_banner_panel != null:
		_death_banner_panel.visible = false
		match cause:
			"pit":
				_death_title_label.text = "FELL INTO THE CHASM"
			"timeout":
				_death_title_label.text = "TIME'S UP!"
			_:
				_death_title_label.text = "KNOCKED OFF THE TRAIL"
		_death_lives_label.text = "SERENITY  x%d" % GameRouter.lives
		var req: Dictionary = GameRouter.active_request
		var has_cp: bool = GameRouter.has_checkpoint_for(str(req.get("world_id", "")), str(req.get("node_id", "")))
		_death_sub_label.text = "Returning to Boss Gate..." if has_cp else "Returning to trail start..."
		_death_prompt_label.text = "Get ready...   [Space] to retry now"


func _step_death_sequence(delta: float) -> void:
	if _restart_dispatched:
		return
	_death_timer += delta
	if _death_timer >= DEATH_BANNER_DELAY and _death_banner_panel != null:
		_death_banner_panel.visible = true

	var fade_a: float = 0.0
	if _death_timer >= DEATH_SEQUENCE_DURATION - 0.25:
		var end_t: float = clampf((_death_timer - (DEATH_SEQUENCE_DURATION - 0.25)) / 0.25, 0.0, 1.0)
		fade_a = lerpf(0.54, 0.92, end_t)
	elif _death_timer >= DEATH_BANNER_DELAY:
		var mid_t: float = clampf((_death_timer - DEATH_BANNER_DELAY) / 0.32, 0.0, 1.0)
		fade_a = lerpf(0.0, 0.54, mid_t)
	warp_fade.color = Color(0.03, 0.06, 0.12, fade_a)

	if _death_timer >= DEATH_SEQUENCE_DURATION or _death_skip_requested:
		_restart_dispatched = true
		_restart_after_life_lost.call_deferred()


func finish_death_sequence_immediately() -> void:
	if _restarting_life and not _restart_dispatched:
		_restart_dispatched = true
		_restart_after_life_lost.call_deferred()


func _restart_after_life_lost() -> void:
	if is_inside_tree() and GameRouter.app_state == GameRouter.AppState.PLAYING and GameRouter.play_mode == GameRouter.PlayMode.ACTIVE:
		GameRouter.restart_level(true)
