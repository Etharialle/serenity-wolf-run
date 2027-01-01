extends Node

enum AppState {
	BOOT,
	TITLE,
	OVERWORLD,
	LEVEL_LOADING,
	PLAYING,
}

enum PlayMode {
	NONE,
	ACTIVE,
	PAUSED,
	LEVEL_COMPLETE,
	GAME_OVER,
}

enum WolfForm {
	PUP = 0,
	ALPHA = 1,
	FROST = 2,
}

const STARTING_LIVES: int = 3
const TITLE_SCENE_PATH: String = "res://scenes/ui/title_screen.tscn"
const OVERWORLD_SCENE_PATH: String = "res://scenes/overworld/overworld.tscn"
const LEVEL_HOST_SCENE_PATH: String = "res://scenes/gameplay/level_host.tscn"

signal state_changed(new_state: AppState)
signal play_mode_changed(new_mode: PlayMode)
signal run_stats_changed(wolf_form: WolfForm, lives: int)
signal toast_requested(message: String)

var app_state: AppState = AppState.BOOT
var play_mode: PlayMode = PlayMode.NONE
var lives: int = STARTING_LIVES
var wolf_form: WolfForm = WolfForm.PUP
var active_request: Dictionary = {}
var last_clear_time_ms: int = 0

var _scene_container: Node = null
var _active_scene: Node = null


func attach_root(container: Node) -> void:
	_scene_container = container


func reset_run_stats() -> void:
	lives = STARTING_LIVES
	wolf_form = WolfForm.PUP
	run_stats_changed.emit(wolf_form, lives)


func get_wolf_form_name(form: WolfForm = wolf_form) -> String:
	match form:
		WolfForm.PUP:
			return "PUP"
		WolfForm.ALPHA:
			return "ALPHA"
		WolfForm.FROST:
			return "FROST"
	return "PUP"


func go_to_title() -> void:
	_set_tree_paused(false)
	_set_play_mode(PlayMode.NONE)
	_set_app_state(AppState.TITLE)
	_swap_scene(TITLE_SCENE_PATH)


func go_to_overworld() -> void:
	_set_tree_paused(false)
	_set_play_mode(PlayMode.NONE)
	_set_app_state(AppState.OVERWORLD)
	_swap_scene(OVERWORLD_SCENE_PATH)


func start_level(world_id: String, node_id: String) -> bool:
	_set_tree_paused(false)
	var node_def: Dictionary = GameCatalog.get_node_def(world_id, node_id)
	if node_def.is_empty():
		_fail_level_load("Unknown map node '%s'." % node_id)
		return false

	var level_scene_path: String = str(node_def.get("level_scene", ""))
	if level_scene_path.is_empty() or not ResourceLoader.exists(level_scene_path):
		_fail_level_load("Missing level scene: %s" % level_scene_path)
		return false

	var biome_path: String = GameCatalog.resolve_biome_path(world_id, node_id)
	if biome_path.is_empty() or GameCatalog.get_biome(biome_path) == null:
		_fail_level_load("Missing biome config: %s" % biome_path)
		return false

	active_request = {
		"world_id": world_id,
		"node_id": node_id,
		"label": str(node_def.get("label", node_id)),
		"level_scene": level_scene_path,
		"biome_path": biome_path,
	}
	SaveManager.set_last_location(world_id, node_id)

	_set_app_state(AppState.LEVEL_LOADING)
	if not _swap_scene(LEVEL_HOST_SCENE_PATH):
		_fail_level_load("Failed to mount level host.")
		return false

	_set_app_state(AppState.PLAYING)
	_set_play_mode(PlayMode.ACTIVE)
	run_stats_changed.emit(wolf_form, lives)
	return true


func restart_level() -> bool:
	if active_request.is_empty():
		go_to_overworld()
		return false
	return start_level(str(active_request["world_id"]), str(active_request["node_id"]))


func toggle_pause() -> void:
	if app_state != AppState.PLAYING:
		return
	if play_mode == PlayMode.ACTIVE:
		set_paused(true)
	elif play_mode == PlayMode.PAUSED:
		set_paused(false)


func set_paused(paused: bool) -> void:
	if app_state != AppState.PLAYING:
		return
	if paused and play_mode == PlayMode.ACTIVE:
		_set_play_mode(PlayMode.PAUSED)
		_set_tree_paused(true)
	elif not paused and play_mode == PlayMode.PAUSED:
		_set_tree_paused(false)
		_set_play_mode(PlayMode.ACTIVE)


func complete_level(elapsed_ms: int) -> void:
	if app_state != AppState.PLAYING or play_mode != PlayMode.ACTIVE:
		return
	last_clear_time_ms = maxi(0, elapsed_ms)
	if not active_request.is_empty():
		SaveManager.record_level_clear(
			str(active_request["world_id"]),
			str(active_request["node_id"]),
			last_clear_time_ms
		)
	_set_play_mode(PlayMode.LEVEL_COMPLETE)
	_set_tree_paused(true)


func apply_powerup() -> bool:
	var old_form: WolfForm = wolf_form
	if wolf_form == WolfForm.PUP:
		wolf_form = WolfForm.ALPHA
	elif wolf_form == WolfForm.ALPHA:
		wolf_form = WolfForm.FROST
	if wolf_form != old_form:
		run_stats_changed.emit(wolf_form, lives)
		return true
	return false


## Classic SMB3 power-tier damage scaling:
## FROST -> ALPHA -> PUP -> (hazard at PUP loses a life; 0 lives => GAME_OVER).
func apply_hazard_hit() -> String:
	if wolf_form == WolfForm.FROST:
		wolf_form = WolfForm.ALPHA
		run_stats_changed.emit(wolf_form, lives)
		return "downgraded"
	if wolf_form == WolfForm.ALPHA:
		wolf_form = WolfForm.PUP
		run_stats_changed.emit(wolf_form, lives)
		return "downgraded"
	return _lose_life()


func apply_pit_fall() -> String:
	return _lose_life()


func _lose_life() -> String:
	lives = maxi(0, lives - 1)
	wolf_form = WolfForm.PUP
	run_stats_changed.emit(wolf_form, lives)
	if lives <= 0:
		if app_state == AppState.PLAYING:
			_set_play_mode(PlayMode.GAME_OVER)
			_set_tree_paused(true)
		return "game_over"
	return "life_lost"


func return_to_overworld_after_game_over() -> void:
	reset_run_stats()
	go_to_overworld()


func quit_game() -> void:
	SaveManager.write_save()
	get_tree().quit()


func _fail_level_load(reason: String) -> void:
	push_error("GameRouter: %s" % reason)
	toast_requested.emit(reason)
	if app_state != AppState.OVERWORLD:
		go_to_overworld()


func _swap_scene(scene_path: String) -> bool:
	if _scene_container == null:
		return false
	if not ResourceLoader.exists(scene_path):
		push_error("GameRouter: missing scene %s" % scene_path)
		return false
	var packed: PackedScene = ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		push_error("GameRouter: failed to load PackedScene %s" % scene_path)
		return false

	if is_instance_valid(_active_scene):
		_scene_container.remove_child(_active_scene)
		_active_scene.queue_free()
		_active_scene = null

	var instance: Node = packed.instantiate()
	_active_scene = instance
	_scene_container.add_child(instance)
	return true


func _set_app_state(next_state: AppState) -> void:
	if app_state != next_state:
		app_state = next_state
		state_changed.emit(next_state)


func _set_play_mode(next_mode: PlayMode) -> void:
	if play_mode != next_mode:
		play_mode = next_mode
		play_mode_changed.emit(next_mode)


func _set_tree_paused(paused: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree != null:
		tree.paused = paused
