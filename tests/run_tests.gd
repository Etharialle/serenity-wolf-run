extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== serenity-wolf-run V0.1 Headless Test Suite ===")
	_test_input_map_keycodes()
	_test_catalog_validation()
	_test_save_manager_and_unlocks()
	_test_smb3_wolf_tiers_and_lives()
	_test_biome_swap_data()
	_test_wolf_symmetric_collider()
	await _test_full_scene_routing_and_pause_teardown()

	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)


func _assert(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		push_error("[FAIL] %s" % label)
		print("[FAIL] %s" % label)


func _test_input_map_keycodes() -> void:
	_assert(_action_has_key("move_left", KEY_LEFT), "InputMap: move_left binds KEY_LEFT")
	_assert(_action_has_key("move_right", KEY_RIGHT), "InputMap: move_right binds KEY_RIGHT")
	_assert(_action_has_key("move_down", KEY_DOWN), "InputMap: move_down binds KEY_DOWN")
	_assert(_action_has_key("jump", KEY_SPACE), "InputMap: jump binds KEY_SPACE")
	_assert(_action_has_key("pounce", KEY_CTRL), "InputMap: pounce binds KEY_CTRL")
	_assert(_action_has_key("pause", KEY_ESCAPE), "InputMap: pause binds KEY_ESCAPE")
	_assert(_action_has_key("debug_toggle", KEY_F3), "InputMap: debug_toggle binds KEY_F3")


func _action_has_key(action: StringName, expected_key: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).keycode == expected_key:
			return true
	return false


func _test_catalog_validation() -> void:
	_assert(GameCatalog.is_loaded, "GameCatalog loaded valid overworld.json on boot")
	var catalog_script: Script = ResourceLoader.load("res://autoload/game_catalog.gd") as Script
	var cat: Node = catalog_script.new()
	var ok: bool = cat.call("load_catalog", "res://data/overworld.json", true)
	_assert(ok, "GameCatalog validates all biome and level scene resources")

	# Reject duplicate outgoing direction
	var bad_dup_dir: Dictionary = {
		"schema_version": 1,
		"worlds": [{
			"id": "w_test",
			"biome_path": "res://data/biomes/tundra.tres",
			"nodes": [
				{"id": "n1", "kind": "level", "pos": [0, 0], "level_scene": "res://scenes/levels/w1_01_drift.tscn"},
				{"id": "n2", "kind": "level", "pos": [10, 0], "level_scene": "res://scenes/levels/w1_02_glacier.tscn"},
				{"id": "n3", "kind": "level", "pos": [20, 0], "level_scene": "res://scenes/levels/w1_03_timber.tscn"},
			],
			"edges": [
				{"from": "n1", "to": "n2", "dir_from_to": "right", "dir_to_from": "left", "unlock_requires": []},
				{"from": "n1", "to": "n3", "dir_from_to": "right", "dir_to_from": "left", "unlock_requires": []},
			],
		}],
	}
	var dup_errs: Array = cat.call("validate_graph_data", bad_dup_dir, false)
	_assert(not dup_errs.is_empty(), "GameCatalog rejects duplicate outgoing direction on same node")

	# Reject dangling node ID in edge
	var bad_edge: Dictionary = {
		"schema_version": 1,
		"worlds": [{
			"id": "w_test",
			"biome_path": "res://data/biomes/tundra.tres",
			"nodes": [{"id": "n1", "kind": "level", "pos": [0, 0], "level_scene": "res://scenes/levels/w1_01_drift.tscn"}],
			"edges": [{"from": "n1", "to": "ghost_node", "dir_from_to": "right", "dir_to_from": "left", "unlock_requires": []}],
		}],
	}
	var edge_errs: Array = cat.call("validate_graph_data", bad_edge, false)
	_assert(not edge_errs.is_empty(), "GameCatalog rejects edge referencing dangling node id")
	cat.free()


func _test_save_manager_and_unlocks() -> void:
	var save_script: Script = ResourceLoader.load("res://autoload/save_manager.gd") as Script
	var world: Dictionary = GameCatalog.get_world("w1_tundra")

	# Pure unlock derivation
	var empty_cleared: Array[String] = []
	var u0: Dictionary = SaveManager.compute_unlocked_nodes(world, empty_cleared)
	_assert(u0.has("w1_01_drift") and not u0.has("w1_02_glacier") and not u0.has("w1_03_timber"), "Derived unlocks: only Node 1 unlocked initially")

	var c1: Array[String] = ["w1_01_drift"]
	var u1: Dictionary = SaveManager.compute_unlocked_nodes(world, c1)
	_assert(u1.has("w1_01_drift") and u1.has("w1_02_glacier") and not u1.has("w1_03_timber"), "Derived unlocks: clearing Node 1 unlocks Node 2 only")

	var c2: Array[String] = ["w1_01_drift", "w1_02_glacier"]
	var u2: Dictionary = SaveManager.compute_unlocked_nodes(world, c2)
	_assert(u2.has("w1_03_timber"), "Derived unlocks: clearing Node 2 unlocks Node 3 (pine_forest_stub)")

	# Atomic write + reload + best time + never persisting unlocked_nodes
	var test_path: String = "user://test_v01_save.json"
	_cleanup_user_file(test_path)
	_cleanup_user_file(test_path + ".tmp")
	_cleanup_user_file(test_path + ".corrupt")

	var sm: Node = save_script.new()
	sm.call("load_save", test_path)
	_assert(sm.call("record_level_clear", "w1_tundra", "w1_01_drift", 42000), "SaveManager atomic write succeeds")
	_assert(not FileAccess.file_exists(test_path + ".tmp"), "SaveManager leaves no stray .tmp file")
	var saved_dict: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(test_path)) as Dictionary
	_assert(not saved_dict.has("unlocked_nodes"), "SaveManager never persists derived unlocked_nodes")

	sm.call("record_level_clear", "w1_tundra", "w1_01_drift", 50000)
	_assert(int(sm.call("get_best_time_ms", "w1_01_drift")) == 42000, "SaveManager keeps faster best time")
	sm.call("record_level_clear", "w1_tundra", "w1_01_drift", 31500)
	_assert(int(sm.call("get_best_time_ms", "w1_01_drift")) == 31500, "SaveManager updates faster best time")

	var sm2: Node = save_script.new()
	_assert(sm2.call("load_save", test_path), "SaveManager reloads persisted save cleanly")
	_assert(sm2.call("is_node_cleared", "w1_01_drift"), "Reloaded save remembers w1_01_drift cleared")
	_assert(int(sm2.call("get_best_time_ms", "w1_01_drift")) == 31500, "Reloaded save remembers best time")

	# Corrupt JSON recovery
	var f: FileAccess = FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{corrupt_json:::")
	f.close()
	var sm3: Node = save_script.new()
	var loaded_ok: bool = sm3.call("load_save", test_path)
	_assert(not loaded_ok and bool(sm3.get("recovered_from_corruption")), "SaveManager recovers gracefully from corrupt JSON")
	_assert(FileAccess.file_exists(test_path + ".corrupt"), "SaveManager quarantines corrupt save to .corrupt")

	# Non-numeric best_times_ms ignored (never poisons best time to 0)
	var bad_time_f: FileAccess = FileAccess.open(test_path, FileAccess.WRITE)
	bad_time_f.store_string("{\"schema_version\":1,\"last_world\":\"w1_tundra\",\"last_node\":\"w1_01_drift\",\"cleared_nodes\":[],\"best_times_ms\":{\"w1_01_drift\":\"oops\"}}")
	bad_time_f.close()
	var sm4: Node = save_script.new()
	sm4.call("load_save", test_path)
	_assert(int(sm4.call("get_best_time_ms", "w1_01_drift")) == -1, "SaveManager ignores non-numeric best_times_ms entries")

	# Backup recovery if primary save disappears mid-write
	_cleanup_user_file(test_path)
	var bak_f: FileAccess = FileAccess.open(test_path + ".bak", FileAccess.WRITE)
	bak_f.store_string("{\"schema_version\":1,\"last_world\":\"w1_tundra\",\"last_node\":\"w1_02_glacier\",\"cleared_nodes\":[\"w1_01_drift\"],\"best_times_ms\":{\"w1_01_drift\":25000}}")
	bak_f.close()
	var sm5: Node = save_script.new()
	_assert(sm5.call("load_save", test_path) and sm5.call("is_node_cleared", "w1_01_drift"), "SaveManager recovers cleanly from .bak when primary save is absent")

	_cleanup_user_file(test_path)
	_cleanup_user_file(test_path + ".tmp")
	_cleanup_user_file(test_path + ".bak")
	_cleanup_user_file(test_path + ".corrupt")
	sm.free()
	sm2.free()
	sm3.free()
	sm4.free()
	sm5.free()


func _test_smb3_wolf_tiers_and_lives() -> void:
	var router_script: Script = ResourceLoader.load("res://autoload/game_router.gd") as Script
	var r: Node = router_script.new()
	r.call("reset_run_stats")
	_assert(int(r.get("wolf_form")) == 0 and int(r.get("lives")) == 3, "Run starts as PUP with 3 lives")
	_assert(r.call("apply_powerup") and int(r.get("wolf_form")) == 1, "Powerup 1: PUP -> ALPHA")
	_assert(r.call("apply_powerup") and int(r.get("wolf_form")) == 2, "Powerup 2: ALPHA -> FROST")
	_assert(not r.call("apply_powerup") and int(r.get("wolf_form")) == 2, "Powerup caps cleanly at FROST")

	_assert(str(r.call("apply_hazard_hit")) == "downgraded" and int(r.get("wolf_form")) == 1 and int(r.get("lives")) == 3, "Hazard at FROST downgrades to ALPHA without losing life")
	_assert(str(r.call("apply_hazard_hit")) == "downgraded" and int(r.get("wolf_form")) == 0 and int(r.get("lives")) == 3, "Hazard at ALPHA downgrades to PUP without losing life")
	_assert(str(r.call("apply_hazard_hit")) == "life_lost" and int(r.get("lives")) == 2, "Hazard at PUP costs 1 life (2 left)")
	r.call("apply_powerup") # back to ALPHA
	_assert(str(r.call("apply_pit_fall")) == "life_lost" and int(r.get("lives")) == 1 and int(r.get("wolf_form")) == 0, "Pit fall costs 1 life and resets form to PUP")
	_assert(str(r.call("apply_hazard_hit")) == "game_over" and int(r.get("lives")) == 0, "Hazard at PUP on last life triggers game_over")
	r.free()


func _test_biome_swap_data() -> void:
	var tundra: BiomeConfig = ResourceLoader.load("res://data/biomes/tundra.tres") as BiomeConfig
	var pine: BiomeConfig = ResourceLoader.load("res://data/biomes/pine_forest_stub.tres") as BiomeConfig
	_assert(tundra != null and pine != null, "Both tundra.tres and pine_forest_stub.tres load as BiomeConfig")
	_assert(tundra.tile_set != null and pine.tile_set != null and tundra.tile_set != pine.tile_set, "Biomes own distinct TileSets")
	_assert(tundra.clear_color != pine.clear_color, "Biomes have distinct sky/ambient clear colors")
	_assert(tundra.ground_friction_mul < 0.5 and pine.ground_friction_mul > 1.0, "Biomes define distinct ground traction physics")
	_assert(tundra.particle_preset == "snow" and pine.particle_preset == "pine_needles", "Biomes configure distinct ambient particle presets")

	# Verify TileSet collision polygons & custom surface_tag data were serialized properly
	var src: TileSetAtlasSource = tundra.tile_set.get_source(0) as TileSetAtlasSource
	_assert(src != null, "Tundra TileSet has atlas source 0")
	var td_ground: TileData = src.get_tile_data(Vector2i(0, 0), 0)
	var td_ice: TileData = src.get_tile_data(Vector2i(2, 0), 0)
	var td_ledge: TileData = src.get_tile_data(Vector2i(4, 0), 0)
	var td_spike: TileData = src.get_tile_data(Vector2i(5, 0), 0)
	_assert(td_ground.get_collision_polygons_count(0) == 1, "Ground tile has solid physics collision polygon")
	_assert(str(td_ice.get_custom_data("surface_tag")) == "slip_ice", "Ice tile carries surface_tag='slip_ice'")
	_assert(td_ledge.get_collision_polygons_count(0) == 1 and td_ledge.is_collision_polygon_one_way(0, 0), "Ledge tile has one-way physics collision")
	_assert(str(td_spike.get_custom_data("surface_tag")) == "hazard" and td_spike.get_collision_polygons_count(0) == 0, "Spike tile carries surface_tag='hazard' and pass-through body")


func _test_wolf_symmetric_collider() -> void:
	var wolf_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/wolf.tscn") as PackedScene
	var wolf: WolfController = wolf_packed.instantiate() as WolfController
	add_child(wolf)
	var rect_before: Rect2 = wolf.get_collider_rect_local()
	_assert(is_equal_approx(wolf.collider.position.x, 0.0), "Wolf collider is centered horizontally at x=0")
	_assert(rect_before.size == Vector2(26.0, 22.0), "Wolf collider matches 26x22 symmetric torso box")

	var apex_px: float = (WolfController.JUMP_VELOCITY * WolfController.JUMP_VELOCITY) / (2.0 * WolfController.GRAVITY)
	_assert(apex_px >= 72.0, "Wolf jump apex (%.1f px) clears 2-tile 64px climbs with margin" % apex_px)

	wolf.facing_dir = -1
	wolf.call("_update_visuals", 0.016)
	_assert(is_equal_approx(wolf.collider.position.x, 0.0) and wolf.get_collider_rect_local() == rect_before, "Facing flip never offsets or resizes wolf physics collider")
	remove_child(wolf)
	wolf.free()


func _test_full_scene_routing_and_pause_teardown() -> void:
	var orig_save_path: String = SaveManager.save_path
	var test_save_path: String = "user://test_integration_save.json"
	_cleanup_user_file(test_save_path)
	SaveManager.load_save(test_save_path)

	var game_root_packed: PackedScene = ResourceLoader.load("res://scenes/game_root.tscn") as PackedScene
	var game_root: Node = game_root_packed.instantiate()
	add_child(game_root)
	await get_tree().process_frame
	await get_tree().process_frame

	var active_container: Node = game_root.get_node("ActiveScene")
	_assert(active_container.get_child_count() == 1, "GameRoot mounts TitleScreen cleanly (1 child)")

	GameRouter.go_to_overworld()
	await get_tree().process_frame
	_assert(active_container.get_child_count() == 1 and not get_tree().paused, "Overworld mounts cleanly with tree unpaused")

	var started_1: bool = GameRouter.start_level("w1_tundra", "w1_01_drift")
	await get_tree().process_frame
	_assert(started_1 and active_container.get_child_count() == 1, "Level 1 mounts cleanly")
	var host1: LevelHost = active_container.get_child(0) as LevelHost
	for _pf: int in range(15):
		await get_tree().physics_frame
	_assert(host1 != null and host1.wolf != null and host1.wolf.is_on_floor(), "Wolf lands solidly on Stage 1 TileMapLayer floor")
	_assert(host1.level_mount.get_node_or_null("StageBoundaryWalls") != null, "LevelHost spawns left/right StageBoundaryWalls")
	host1.hud.call("set_timer_ms", 59960)
	var hud_timer_lbl: Label = host1.hud.get_node("TopBar/HBox/TimerLabel") as Label
	_assert(hud_timer_lbl.text == "00:59.9", "HUD timer formats 59960ms cleanly as 00:59.9 (never 00:60.0)")

	for _i: int in range(5):
		GameRouter.toggle_pause()
		_assert(get_tree().paused, "Pause freezes SceneTree without despawning level")
		_assert(active_container.get_child_count() == 1, "Level stays mounted while paused")
		GameRouter.toggle_pause()
		_assert(not get_tree().paused, "Resume unfreezes SceneTree cleanly")

	GameRouter.set_paused(true)
	GameRouter.restart_level()
	await get_tree().process_frame
	_assert(not get_tree().paused and active_container.get_child_count() == 1, "Restart from Paused unpauses tree and mounts fresh level")

	var started_3: bool = GameRouter.start_level("w1_tundra", "w1_03_timber")
	await get_tree().process_frame
	var host3: LevelHost = active_container.get_child(0) as LevelHost
	_assert(started_3 and host3 != null and host3.active_biome.id == "pine_forest_stub", "Node 3 mounts pine_forest_stub BiomeConfig dynamically")

	GameRouter.start_level("w1_tundra", "w1_01_drift")
	await get_tree().process_frame
	GameRouter.complete_level(19500)
	_assert(get_tree().paused and SaveManager.is_node_cleared("w1_01_drift"), "Completing Level 1 commits clear to SaveManager")
	_assert(SaveManager.is_node_unlocked("w1_tundra", "w1_02_glacier"), "Completing Level 1 unlocks Level 2")

	GameRouter.go_to_overworld()
	await get_tree().process_frame
	_assert(not get_tree().paused and active_container.get_child_count() == 1, "Returning to Overworld unpauses cleanly")
	var bad_start: bool = GameRouter.start_level("w1_tundra", "does_not_exist")
	await get_tree().process_frame
	_assert(not bad_start and GameRouter.app_state == GameRouter.AppState.OVERWORLD, "Invalid level falls back gracefully to Overworld")

	# Clean teardown so zero nodes/RIDs leak at exit
	remove_child(game_root)
	game_root.free()
	await get_tree().process_frame
	_cleanup_user_file(test_save_path)
	SaveManager.load_save(orig_save_path)


func _cleanup_user_file(user_path: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(user_path)
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(abs_p)
