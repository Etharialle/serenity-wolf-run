extends Control

@onready var map_backdrop: TextureRect = $MapBackdrop
@onready var map_canvas: OverworldMapCanvas = $MapCanvas
@onready var world_label: Label = $TopBar/HBox/WorldLabel
@onready var stats_label: Label = $TopBar/HBox/StatsLabel
@onready var stage_info_label: Label = $BottomBar/HBox/StageInfoLabel
@onready var hint_label: Label = $BottomBar/HBox/HintLabel

var world_id: String = "r1_susitna"
var world_data: Dictionary = {}
var current_node_id: String = ""
var unlocked_nodes: Dictionary = {}
var overview_mode: bool = false
var overview_reach_idx: int = 0

var _is_moving: bool = false
var _move_from: Vector2 = Vector2.ZERO
var _move_to: Vector2 = Vector2.ZERO
var _move_t: float = 1.0
var _input_lockout: float = 0.14
const MOVE_DURATION: float = 0.20


func _ready() -> void:
	_load_reach(SaveManager.last_world, SaveManager.last_node)


func _load_reach(target_reach_id: String, target_node_id: String = "") -> void:
	world_id = target_reach_id
	world_data = GameCatalog.get_world(world_id)
	if world_data.is_empty():
		world_id = GameCatalog.get_default_world_id()
		world_data = GameCatalog.get_world(world_id)

	if world_data.is_empty():
		GameRouter.toast_requested.emit("No Reaches configured in overworld.json")
		return

	var map_tex_path: String = str(world_data.get("map_texture", ""))
	if not map_tex_path.is_empty() and ResourceLoader.exists(map_tex_path):
		map_backdrop.texture = ResourceLoader.load(map_tex_path) as Texture2D

	unlocked_nodes = SaveManager.compute_unlocked_nodes(world_data, SaveManager.cleared_nodes)
	if unlocked_nodes.is_empty():
		# Protect older saves from landing in a Reach whose unlock rules tightened
		var fallback_reach: String = GameCatalog.get_default_world_id()
		if fallback_reach != world_id and not fallback_reach.is_empty():
			world_id = fallback_reach
			world_data = GameCatalog.get_world(world_id)
			unlocked_nodes = SaveManager.compute_unlocked_nodes(world_data, SaveManager.cleared_nodes)
	current_node_id = target_node_id
	if current_node_id.is_empty() or not unlocked_nodes.has(current_node_id):
		current_node_id = GameCatalog.get_first_node_id(world_id)

	SaveManager.set_last_location(world_id, current_node_id)
	overview_reach_idx = maxi(0, GameCatalog.world_order.find(world_id))
	_is_moving = false

	var start_pos: Vector2 = _get_node_pos(current_node_id)
	map_canvas.overview_mode = overview_mode
	map_canvas.world_data = world_data
	map_canvas.unlocked_nodes = unlocked_nodes
	map_canvas.cleared_nodes = SaveManager.cleared_nodes.duplicate()
	map_canvas.selected_node_id = current_node_id
	map_canvas.selected_reach_id = world_id
	map_canvas.cursor_pos = start_pos

	_refresh_banners()


func set_overview_mode(enabled: bool) -> void:
	overview_mode = enabled
	map_canvas.overview_mode = overview_mode
	if overview_mode:
		overview_reach_idx = maxi(0, GameCatalog.world_order.find(world_id))
		map_canvas.selected_reach_id = GameCatalog.world_order[overview_reach_idx]
	_refresh_banners()


func _process(delta: float) -> void:
	map_canvas.pulse_time += delta
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if _is_moving and not overview_mode:
		_move_t = minf(1.0, _move_t + delta / MOVE_DURATION)
		var smooth: float = smoothstep(0.0, 1.0, _move_t)
		map_canvas.cursor_pos = _move_from.lerp(_move_to, smooth)
		if _move_t >= 1.0:
			_is_moving = false
	map_canvas.cursor_is_moving = _is_moving
	map_canvas.cursor_facing = 1 if (_move_to.x >= _move_from.x) else -1
	map_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _is_moving or _input_lockout > 0.0 or world_data.is_empty():
		return

	if event.is_action_pressed("map_overview"):
		get_viewport().set_input_as_handled()
		set_overview_mode(not overview_mode)
		return

	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		if overview_mode:
			set_overview_mode(false)
		else:
			GameRouter.go_to_title()
		return

	if overview_mode:
		_handle_overview_input(event)
		return

	if event.is_action_pressed("ui_confirm"):
		get_viewport().set_input_as_handled()
		var nd: Dictionary = GameCatalog.get_node_def(world_id, current_node_id)
		var kind: String = str(nd.get("kind", "level"))
		if kind == "gate":
			var target_r: String = str(nd.get("target_reach", ""))
			var target_n: String = str(nd.get("target_node", ""))
			var target_reach_dict: Dictionary = GameCatalog.get_reach(target_r)
			if SaveManager.is_reach_unlocked(target_reach_dict, SaveManager.cleared_nodes):
				AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
				_load_reach(target_r, target_n)
			else:
				GameRouter.toast_requested.emit("Clear the active checkpoint to open this Reach!")
		elif kind == "level" or kind == "boss":
			AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
			GameRouter.start_level(world_id, current_node_id)
		return

	var dir: String = ""
	if event.is_action_pressed("move_right"):
		dir = "right"
	elif event.is_action_pressed("move_left"):
		dir = "left"
	elif event.is_action_pressed("move_up"):
		dir = "up"
	elif event.is_action_pressed("move_down"):
		dir = "down"

	if not dir.is_empty():
		_try_step(dir)
		get_viewport().set_input_as_handled()


func _handle_overview_input(event: InputEvent) -> void:
	var count: int = GameCatalog.world_order.size()
	if count == 0:
		return
	if event.is_action_pressed("move_left") or event.is_action_pressed("move_up"):
		overview_reach_idx = (overview_reach_idx + 1) % count
		map_canvas.selected_reach_id = GameCatalog.world_order[overview_reach_idx]
		AudioManager.play_sfx(AudioManager.Cue.MAP_STEP, -5.0)
		_refresh_banners()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_right") or event.is_action_pressed("move_down"):
		overview_reach_idx = (overview_reach_idx - 1 + count) % count
		map_canvas.selected_reach_id = GameCatalog.world_order[overview_reach_idx]
		AudioManager.play_sfx(AudioManager.Cue.MAP_STEP, -5.0)
		_refresh_banners()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_confirm"):
		get_viewport().set_input_as_handled()
		var chosen_id: String = GameCatalog.world_order[overview_reach_idx]
		var chosen_reach: Dictionary = GameCatalog.get_reach(chosen_id)
		if SaveManager.is_reach_unlocked(chosen_reach, SaveManager.cleared_nodes):
			AudioManager.play_sfx(AudioManager.Cue.UI_CONFIRM)
			overview_mode = false
			_load_reach(chosen_id)
		else:
			GameRouter.toast_requested.emit("Reach %d is locked — push farther along the Serum Trail!" % int(chosen_reach.get("number", 1)))


func _try_step(direction: String) -> void:
	var neighbor: Dictionary = GameCatalog.get_neighbor_edge_in_dir(world_id, current_node_id, direction)
	if neighbor.is_empty():
		return
	var edge: Dictionary = neighbor["edge"] as Dictionary
	var target_id: String = str(neighbor["target_id"])
	if not SaveManager.is_edge_unlocked(edge, SaveManager.cleared_nodes):
		return
	if not unlocked_nodes.has(target_id):
		return

	_move_from = map_canvas.cursor_pos
	_move_to = _get_node_pos(target_id)
	_move_t = 0.0
	_is_moving = true
	current_node_id = target_id
	map_canvas.selected_node_id = current_node_id
	SaveManager.set_last_location(world_id, current_node_id)
	AudioManager.play_sfx(AudioManager.Cue.MAP_STEP, -5.0)
	_refresh_banners()


func _get_node_pos(node_id: String) -> Vector2:
	var nd: Dictionary = GameCatalog.get_node_def(world_id, node_id)
	var p: Array = nd.get("pos", [160, 180]) as Array
	return Vector2(float(p[0]), float(p[1]))


func _refresh_banners() -> void:
	stats_label.text = "%s | x%d | SCORE %06d" % [GameRouter.get_wolf_form_name(), GameRouter.lives, GameRouter.total_score]
	if overview_mode:
		var sel_id: String = GameCatalog.world_order[overview_reach_idx]
		var sel_r: Dictionary = GameCatalog.get_reach(sel_id)
		var r_num: int = int(sel_r.get("number", 1))
		var r_open: bool = SaveManager.is_reach_unlocked(sel_r, SaveManager.cleared_nodes)
		var lock_txt: String = " [UNLOCKED]" if r_open else " [LOCKED]"
		world_label.text = "IDITAROD SERUM TRAIL — ALL 9 REACHES"
		stage_info_label.text = "Reach %d: %s%s" % [r_num, str(sel_r.get("name", sel_id)), lock_txt]
		hint_label.text = "Arrows: Inspect Reaches  |  Enter: Travel  |  Tab/Esc: Back"
		return

	var reach_num: int = int(world_data.get("number", 1))
	world_label.text = "REACH %d: %s" % [reach_num, str(world_data.get("name", "Susitna Foothills")).to_upper()]
	var nd: Dictionary = GameCatalog.get_node_def(world_id, current_node_id)
	var label: String = str(nd.get("label", current_node_id))
	var kind: String = str(nd.get("kind", "level"))
	if kind == "gate":
		var tr_dict: Dictionary = GameCatalog.get_reach(str(nd.get("target_reach", "")))
		stage_info_label.text = "Trail Gate -> Reach %d: %s" % [int(tr_dict.get("number", 1)), str(tr_dict.get("name", ""))]
	elif bool(nd.get("wip", false)):
		stage_info_label.text = "%s [SURVEYED TRAIL — COMING SOON]" % label
	else:
		var biome_path: String = GameCatalog.resolve_biome_path(world_id, current_node_id)
		var biome_cfg: BiomeConfig = GameCatalog.get_biome(biome_path)
		var biome_name: String = biome_cfg.display_name if biome_cfg != null else "Unknown"
		var cleared_tag: String = " [CLEARED]" if SaveManager.is_node_cleared(current_node_id) else ""
		var kind_tag: String = " [BOSS]" if kind == "boss" else ""
		var best_sc: int = SaveManager.get_best_score(current_node_id)
		var best_str: String = " | Best: %d pts" % best_sc if best_sc > 0 else ""
		stage_info_label.text = "%s (%s)%s%s%s" % [label, biome_name, kind_tag, cleared_tag, best_str]
	hint_label.text = "Arrows: Move | Enter: Go | Tab: All 9 Reaches | Esc: Title"
