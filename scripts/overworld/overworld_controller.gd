extends Control

@onready var map_backdrop: TextureRect = $MapBackdrop
@onready var map_canvas: OverworldMapCanvas = $MapCanvas
@onready var world_label: Label = $TopBar/HBox/WorldLabel
@onready var stats_label: Label = $TopBar/HBox/StatsLabel
@onready var stage_info_label: Label = $BottomBar/HBox/StageInfoLabel
@onready var hint_label: Label = $BottomBar/HBox/HintLabel

var world_id: String = "w1_tundra"
var world_data: Dictionary = {}
var current_node_id: String = ""
var unlocked_nodes: Dictionary = {}
var _is_moving: bool = false
var _move_from: Vector2 = Vector2.ZERO
var _move_to: Vector2 = Vector2.ZERO
var _move_t: float = 1.0
var _input_lockout: float = 0.14
const MOVE_DURATION: float = 0.22


func _ready() -> void:
	world_id = SaveManager.last_world
	world_data = GameCatalog.get_world(world_id)
	if world_data.is_empty():
		world_id = GameCatalog.get_default_world_id()
		world_data = GameCatalog.get_world(world_id)

	if world_data.is_empty():
		GameRouter.toast_requested.emit("No worlds configured in overworld.json")
		return

	var map_tex_path: String = str(world_data.get("map_texture", ""))
	if not map_tex_path.is_empty() and ResourceLoader.exists(map_tex_path):
		map_backdrop.texture = ResourceLoader.load(map_tex_path) as Texture2D

	unlocked_nodes = SaveManager.compute_unlocked_nodes(world_data, SaveManager.cleared_nodes)
	current_node_id = SaveManager.last_node
	if not unlocked_nodes.has(current_node_id):
		current_node_id = GameCatalog.get_first_node_id(world_id)

	var start_pos: Vector2 = _get_node_pos(current_node_id)
	map_canvas.world_data = world_data
	map_canvas.unlocked_nodes = unlocked_nodes
	map_canvas.cleared_nodes = SaveManager.cleared_nodes.duplicate()
	map_canvas.selected_node_id = current_node_id
	map_canvas.cursor_pos = start_pos

	var world_idx: int = GameCatalog.world_order.find(world_id) + 1
	world_label.text = "WORLD %d: %s" % [maxi(1, world_idx), str(world_data.get("name", "Snowy Tundra")).to_upper()]
	stats_label.text = "%s | x%d | SCORE %06d" % [GameRouter.get_wolf_form_name(), GameRouter.lives, GameRouter.total_score]
	hint_label.text = "Arrows: Move  |  Enter/Space: Enter Stage  |  Esc: Title"
	_refresh_stage_banner()


func _process(delta: float) -> void:
	map_canvas.pulse_time += delta
	if _input_lockout > 0.0:
		_input_lockout = maxf(0.0, _input_lockout - delta)
	if _is_moving:
		_move_t = minf(1.0, _move_t + delta / MOVE_DURATION)
		var smooth: float = smoothstep(0.0, 1.0, _move_t)
		map_canvas.cursor_pos = _move_from.lerp(_move_to, smooth)
		if _move_t >= 1.0:
			_is_moving = false
	map_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _is_moving or _input_lockout > 0.0 or world_data.is_empty():
		return
	if event.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		GameRouter.go_to_title()
		return
	if event.is_action_pressed("ui_confirm"):
		get_viewport().set_input_as_handled()
		var nd: Dictionary = GameCatalog.get_node_def(world_id, current_node_id)
		var kind: String = str(nd.get("kind", "level"))
		if kind == "level" or kind == "boss":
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
	_refresh_stage_banner()


func _get_node_pos(node_id: String) -> Vector2:
	var nd: Dictionary = GameCatalog.get_node_def(world_id, node_id)
	var p: Array = nd.get("pos", [160, 180]) as Array
	return Vector2(float(p[0]), float(p[1]))


func _refresh_stage_banner() -> void:
	var nd: Dictionary = GameCatalog.get_node_def(world_id, current_node_id)
	var label: String = str(nd.get("label", current_node_id))
	var biome_path: String = GameCatalog.resolve_biome_path(world_id, current_node_id)
	var biome_cfg: BiomeConfig = GameCatalog.get_biome(biome_path)
	var biome_name: String = biome_cfg.display_name if biome_cfg != null else "Unknown"
	var cleared_tag: String = " [CLEARED]" if SaveManager.is_node_cleared(current_node_id) else ""
	var kind_tag: String = " [BOSS]" if str(nd.get("kind", "level")) == "boss" else ""
	var best_sc: int = SaveManager.get_best_score(current_node_id)
	var best_str: String = " | Best: %d pts" % best_sc if best_sc > 0 else ""
	stage_info_label.text = "%s (%s)%s%s%s" % [label, biome_name, kind_tag, cleared_tag, best_str]
