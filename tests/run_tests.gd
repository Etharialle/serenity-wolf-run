extends Node

var _passed: int = 0
var _failed: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("_run_all")


func _run_all() -> void:
	print("=== serenity-wolf-run V1.1 Modular 8-Boss Headless Test Suite ===")
	_test_input_map_keycodes()
	_test_catalog_validation()
	_test_save_manager_and_unlocks()
	_test_audio_manager_synthesis_and_mute()
	_test_progressive_wolf_forms_and_damage()
	_test_biome_swap_data()
	_test_wolf_symmetric_collider_and_skystep()
	await _test_frost_wave_and_enemies_integration()
	await _test_boss_archetypes_and_hazards()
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
	_assert(_action_has_key("attack", KEY_SHIFT), "InputMap: attack binds KEY_SHIFT")
	_assert(_action_has_key("attack", KEY_J), "InputMap: attack binds KEY_J")
	_assert(_action_has_key("pause", KEY_ESCAPE), "InputMap: pause binds KEY_ESCAPE")
	_assert(_action_has_key("debug_toggle", KEY_F3), "InputMap: debug_toggle binds KEY_F3")
	_assert(_action_has_key("audio_mute", KEY_F4), "InputMap: audio_mute binds KEY_F4")
	_assert(_action_has_key("map_overview", KEY_TAB), "InputMap: map_overview binds KEY_TAB")
	_assert(_action_has_key("map_overview", KEY_M), "InputMap: map_overview binds KEY_M")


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
	_assert(GameCatalog.world_order.size() == 9, "Iditarod Trail catalog loads all 9 Reaches cleanly")
	var r1: Dictionary = GameCatalog.get_reach("r1_susitna")
	var r2: Dictionary = GameCatalog.get_reach("r2_alaska_range")
	var r3: Dictionary = GameCatalog.get_reach("r3_ophir_fork")
	var r4: Dictionary = GameCatalog.get_reach("r4_north_highlands")
	var r5: Dictionary = GameCatalog.get_reach("r5_north_yukon")
	var r6: Dictionary = GameCatalog.get_reach("r6_south_ghost")
	var r7: Dictionary = GameCatalog.get_reach("r7_south_yukon")
	var r8: Dictionary = GameCatalog.get_reach("r8_norton_sound")
	var r9: Dictionary = GameCatalog.get_reach("r9_bering_sprint")

	var empty_cleared: Array[String] = []
	var u0: Dictionary = SaveManager.compute_unlocked_nodes(r1, empty_cleared)
	_assert(u0.has("r1_01_anchorage") and not u0.has("r1_02_eagle_river") and not u0.has("r1_05_frostclaw_den"), "Derived unlocks: only Anchorage Start unlocked initially")
	_assert(not SaveManager.is_reach_unlocked(r2, empty_cleared) and not SaveManager.is_reach_unlocked(r8, empty_cleared), "Reaches 2-9 locked until Reach 1 Boss is cleared")

	var c1: Array[String] = ["r1_01_anchorage"]
	var u1: Dictionary = SaveManager.compute_unlocked_nodes(r1, c1)
	_assert(u1.has("r1_02_eagle_river") and not u1.has("r1_03_knik"), "Derived unlocks: clearing Anchorage unlocks Eagle River only")
	var c1_2: Array[String] = ["r1_01_anchorage", "r1_02_eagle_river"]
	var u1_2: Dictionary = SaveManager.compute_unlocked_nodes(r1, c1_2)
	_assert(u1_2.has("r1_03_knik") and not u1_2.has("r1_04_skwentna"), "Derived unlocks: clearing Eagle River unlocks Knik Glacier only")

	var c_boss: Array[String] = ["r1_01_anchorage", "r1_02_eagle_river", "r1_03_knik", "r1_04_skwentna", "r1_05_frostclaw_den"]
	_assert(SaveManager.is_reach_unlocked(r2, c_boss), "Defeating Frostclaw unlocks Reach 2 (Alaska Range & Rainy Pass)")
	_assert(not SaveManager.is_reach_unlocked(r3, c_boss) and not SaveManager.is_reach_unlocked(r4, c_boss) and not SaveManager.is_reach_unlocked(r6, c_boss), "Reaches 3, 4, and 6 stay locked until Reach 2 and Ophir Fork spurs clear")
	var u_r2_init: Dictionary = SaveManager.compute_unlocked_nodes(r2, c_boss)
	_assert(u_r2_init.has("r2_01_finger_lake") and u_r2_init.has("r2_gate_r1") and not u_r2_init.has("r2_02_rainy_pass"), "Reach 2 sequential unlock: only Finger Lake and back gate open initially")
	var c_r2_1: Array[String] = ["r1_05_frostclaw_den", "r2_01_finger_lake"]
	var u_r2_1: Dictionary = SaveManager.compute_unlocked_nodes(r2, c_r2_1)
	_assert(u_r2_1.has("r2_02_rainy_pass") and not u_r2_1.has("r2_03_rohn"), "Reach 2 sequential unlock: clearing Finger Lake opens Rainy Pass only")
	var c_r2_boss: Array[String] = ["r1_05_frostclaw_den", "r2_01_finger_lake", "r2_02_rainy_pass", "r2_03_rohn", "r2_04_nikolai", "r2_05_mcgrath"]
	_assert(SaveManager.is_reach_unlocked(r3, c_r2_boss), "Defeating Ironhorn at McGrath Iceway unlocks Reach 3 (Ophir Crossroads)")

	# Ophir Fork branching -> Reaches 4/5 (North) & Reaches 6/7 (South) -> Kaltag OR-Convergence (Reach 8 -> Reach 9)
	var c_ophir: Array[String] = ["r2_05_mcgrath", "r3_01_takotna", "r3_02_dishna", "r3_03_ophir"]
	var u_r3_fork: Dictionary = SaveManager.compute_unlocked_nodes(r3, c_ophir)
	_assert(u_r3_fork.has("r3_04_north_spur") and u_r3_fork.has("r3_05_south_spur") and not u_r3_fork.has("r3_gate_north") and not u_r3_fork.has("r3_gate_south"), "Clearing Ophir Fork unlocks BOTH North and South Trailheads")
	_assert(SaveManager.is_reach_unlocked(r4, ["r3_04_north_spur"]) and not SaveManager.is_reach_unlocked(r6, ["r3_04_north_spur"]), "Clearing North Trailhead unlocks Reach 4 (North Route) only")
	_assert(SaveManager.is_reach_unlocked(r6, ["r3_05_south_spur"]) and not SaveManager.is_reach_unlocked(r4, ["r3_05_south_spur"]), "Clearing South Trailhead unlocks Reach 6 (South Route) only")
	_assert(SaveManager.is_reach_unlocked(r5, ["r4_05_bluff_boss"]) and SaveManager.is_reach_unlocked(r7, ["r6_05_innoko_boss"]), "Rimeantler unlocks Reach 5 (Middle Yukon) and Shadowpaw unlocks Reach 7 (Lower Yukon)")
	_assert(not SaveManager.is_reach_unlocked(r8, ["r4_05_bluff_boss"]) and not SaveManager.is_reach_unlocked(r8, ["r6_05_innoko_boss"]), "Reach 8 (Kaltag) stays locked until North Kaltag OR South Kaltag boss clears")

	# OR-unlock convergence at Kaltag: EITHER Glacierwing (r5_05_north_kaltag) OR Timbermaw (r7_05_south_kaltag) unlocks Reach 8!
	_assert(SaveManager.is_reach_unlocked(r8, ["r5_05_north_kaltag"]), "Kaltag OR-unlock: Northern Route Finish (Glacierwing) unlocks Reach 8 (Norton Sound)")
	_assert(SaveManager.is_reach_unlocked(r8, ["r7_05_south_kaltag"]), "Kaltag OR-unlock: Southern Route Finish (Timbermaw) unlocks Reach 8 (Norton Sound)")
	_assert(not SaveManager.is_reach_unlocked(r9, ["r5_05_north_kaltag"]) and SaveManager.is_reach_unlocked(r9, ["r8_05_koyuk"]), "Reach 9 (Bering Sprint — Nome) unlocks after defeating Tuskbreaker at Koyuk Sea Ice")

	# Confirm ALL 45 checkpoints across all 9 Reaches are playable (zero WIP stubs remaining!)
	var playable_stage_count: int = 0
	for rid: String in GameCatalog.world_order:
		var rd: Dictionary = GameCatalog.get_reach(rid)
		for nv: Variant in (rd.get("nodes", []) as Array):
			var nd: Dictionary = nv as Dictionary
			var nk: String = str(nd.get("kind", ""))
			if (nk == "level" or nk == "boss") and not bool(nd.get("wip", false)):
				playable_stage_count += 1
	_assert(playable_stage_count == 45, "All 45 checkpoints across all 9 Iditarod Reaches are 100%% playable (found %d)" % playable_stage_count)

	var test_path: String = "user://test_v02_save.json"
	_cleanup_user_file(test_path)
	_cleanup_user_file(test_path + ".tmp")
	_cleanup_user_file(test_path + ".bak")
	_cleanup_user_file(test_path + ".corrupt")

	var sm: Node = save_script.new()
	sm.call("load_save", test_path)
	_assert(sm.call("record_level_clear", "r1_susitna", "r1_01_anchorage", 42000, 3250, 3250), "SaveManager atomic write succeeds with score")
	_assert(not FileAccess.file_exists(test_path + ".tmp"), "SaveManager leaves no stray .tmp file")
	var saved_dict: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(test_path)) as Dictionary
	_assert(not saved_dict.has("unlocked_nodes"), "SaveManager never persists derived unlocked_nodes")

	sm.call("record_level_clear", "r1_susitna", "r1_01_anchorage", 50000, 1800, 1800)
	_assert(int(sm.call("get_best_time_ms", "r1_01_anchorage")) == 42000, "SaveManager keeps faster best time")
	_assert(int(sm.call("get_best_score", "r1_01_anchorage")) == 3250, "SaveManager keeps higher best score")
	sm.call("record_level_clear", "r1_susitna", "r1_01_anchorage", 31500, 4800, 4800)
	_assert(int(sm.call("get_best_time_ms", "r1_01_anchorage")) == 31500, "SaveManager updates faster best time")
	_assert(int(sm.call("get_best_score", "r1_01_anchorage")) == 4800 and int(sm.get("high_score")) == 4800, "SaveManager updates best score and high_score")

	var sm2: Node = save_script.new()
	_assert(sm2.call("load_save", test_path), "SaveManager reloads persisted save cleanly")
	_assert(sm2.call("is_node_cleared", "r1_01_anchorage"), "Reloaded save remembers r1_01_anchorage cleared")
	_assert(int(sm2.call("get_best_time_ms", "r1_01_anchorage")) == 31500, "Reloaded save remembers best time")
	_assert(int(sm2.call("get_best_score", "r1_01_anchorage")) == 4800 and int(sm2.get("high_score")) == 4800, "Reloaded save remembers best_scores and high_score")

	# Corrupt JSON recovery
	var f: FileAccess = FileAccess.open(test_path, FileAccess.WRITE)
	f.store_string("{corrupt_json:::")
	f.close()
	var sm3: Node = save_script.new()
	var loaded_ok: bool = sm3.call("load_save", test_path)
	_assert(not loaded_ok and bool(sm3.get("recovered_from_corruption")), "SaveManager recovers gracefully from corrupt JSON")
	_assert(FileAccess.file_exists(test_path + ".corrupt"), "SaveManager quarantines corrupt save to .corrupt")

	# Non-numeric best_times_ms ignored
	var bad_time_f: FileAccess = FileAccess.open(test_path, FileAccess.WRITE)
	bad_time_f.store_string("{\"schema_version\":1,\"last_world\":\"r1_susitna\",\"last_node\":\"r1_01_anchorage\",\"cleared_nodes\":[],\"best_times_ms\":{\"r1_01_anchorage\":\"oops\"}}")
	bad_time_f.close()
	var sm4: Node = save_script.new()
	sm4.call("load_save", test_path)
	_assert(int(sm4.call("get_best_time_ms", "r1_01_anchorage")) == -1, "SaveManager ignores non-numeric best_times_ms entries")

	# Backup recovery when primary save is absent
	_cleanup_user_file(test_path)
	var bak_f: FileAccess = FileAccess.open(test_path + ".bak", FileAccess.WRITE)
	bak_f.store_string("{\"schema_version\":1,\"last_world\":\"r1_susitna\",\"last_node\":\"r1_03_knik\",\"cleared_nodes\":[\"r1_01_anchorage\"],\"best_times_ms\":{\"r1_01_anchorage\":25000}}")
	bak_f.close()
	var sm5: Node = save_script.new()
	_assert(sm5.call("load_save", test_path) and sm5.call("is_node_cleared", "r1_01_anchorage"), "SaveManager recovers cleanly from .bak when primary save is absent")

	_cleanup_user_file(test_path)
	_cleanup_user_file(test_path + ".tmp")
	_cleanup_user_file(test_path + ".bak")
	_cleanup_user_file(test_path + ".corrupt")
	sm.free()
	sm2.free()
	sm3.free()
	sm4.free()
	sm5.free()


func _test_progressive_wolf_forms_and_damage() -> void:
	var router_script: Script = ResourceLoader.load("res://autoload/game_router.gd") as Script
	var r: Node = router_script.new()
	r.call("reset_run_stats")
	_assert(int(r.get("wolf_form")) == GameRouter.WolfForm.PUP and int(r.get("lives")) == 3, "Run starts as PUP with 3 lives")
	_assert(str(r.call("get_wolf_form_name", GameRouter.WolfForm.PUP)) == "PUP", "HUD name: PUP")
	_assert(str(r.call("get_wolf_form_name", GameRouter.WolfForm.WOLF)) == "WOLF", "HUD name: WOLF")
	_assert(str(r.call("get_wolf_form_name", GameRouter.WolfForm.FROSTWAVE)) == "FROST WAVE", "HUD name: FROST WAVE")
	_assert(str(r.call("get_wolf_form_name", GameRouter.WolfForm.SKYSTEP)) == "SKYSTEP", "HUD name: SKYSTEP")

	# Progressive PUP rule: any pickup upgrades PUP -> WOLF first
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.GROW) and int(r.get("wolf_form")) == GameRouter.WolfForm.WOLF, "PUP + GROW -> WOLF")
	r.call("reset_run_stats")
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.FROSTWAVE) and int(r.get("wolf_form")) == GameRouter.WolfForm.WOLF, "PUP + FROSTWAVE -> WOLF (never skips Tier 1)")
	r.call("reset_run_stats")
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.SKYSTEP) and int(r.get("wolf_form")) == GameRouter.WolfForm.WOLF, "PUP + SKYSTEP -> WOLF (never skips Tier 1)")

	# Tier 1 -> Tier 2 branching & no-op GROW
	_assert(not r.call("apply_powerup", GameRouter.PowerupKind.GROW) and int(r.get("wolf_form")) == GameRouter.WolfForm.WOLF, "WOLF + GROW -> no-op")
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.FROSTWAVE) and int(r.get("wolf_form")) == GameRouter.WolfForm.FROSTWAVE, "WOLF + FROSTWAVE -> FROSTWAVE")
	_assert(not r.call("apply_powerup", GameRouter.PowerupKind.GROW) and int(r.get("wolf_form")) == GameRouter.WolfForm.FROSTWAVE, "FROSTWAVE + GROW -> no-op")
	_assert(not r.call("apply_powerup", GameRouter.PowerupKind.FROSTWAVE) and int(r.get("wolf_form")) == GameRouter.WolfForm.FROSTWAVE, "FROSTWAVE + FROSTWAVE -> no-op")

	# Clean Tier 2 swaps
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.SKYSTEP) and int(r.get("wolf_form")) == GameRouter.WolfForm.SKYSTEP, "FROSTWAVE + SKYSTEP -> SKYSTEP")
	_assert(not r.call("apply_powerup", GameRouter.PowerupKind.GROW) and int(r.get("wolf_form")) == GameRouter.WolfForm.SKYSTEP, "SKYSTEP + GROW -> no-op")
	_assert(not r.call("apply_powerup", GameRouter.PowerupKind.SKYSTEP) and int(r.get("wolf_form")) == GameRouter.WolfForm.SKYSTEP, "SKYSTEP + SKYSTEP -> no-op")
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.FROSTWAVE) and int(r.get("wolf_form")) == GameRouter.WolfForm.FROSTWAVE, "SKYSTEP + FROSTWAVE -> FROSTWAVE")

	# Damage downgrade from FROSTWAVE -> WOLF -> PUP -> life_lost
	_assert(str(r.call("apply_hazard_hit")) == "downgraded" and int(r.get("wolf_form")) == GameRouter.WolfForm.WOLF and int(r.get("lives")) == 3, "Hazard at FROSTWAVE downgrades to WOLF")
	_assert(r.call("apply_powerup", GameRouter.PowerupKind.SKYSTEP) and int(r.get("wolf_form")) == GameRouter.WolfForm.SKYSTEP, "Re-upgrade WOLF -> SKYSTEP")
	_assert(str(r.call("apply_hazard_hit")) == "downgraded" and int(r.get("wolf_form")) == GameRouter.WolfForm.WOLF and int(r.get("lives")) == 3, "Hazard at SKYSTEP downgrades to WOLF")
	_assert(str(r.call("apply_hazard_hit")) == "downgraded" and int(r.get("wolf_form")) == GameRouter.WolfForm.PUP and int(r.get("lives")) == 3, "Hazard at WOLF downgrades to PUP")
	_assert(str(r.call("apply_hazard_hit")) == "life_lost" and int(r.get("lives")) == 2, "Hazard at PUP costs 1 life (2 left)")
	r.call("apply_powerup", GameRouter.PowerupKind.GROW)
	_assert(str(r.call("apply_pit_fall")) == "life_lost" and int(r.get("lives")) == 1 and int(r.get("wolf_form")) == GameRouter.WolfForm.PUP, "Pit fall costs 1 life and resets form to PUP")
	_assert(str(r.call("apply_hazard_hit")) == "game_over" and int(r.get("lives")) == 0, "Hazard at PUP on last life triggers game_over")
	r.free()


func _test_audio_manager_synthesis_and_mute() -> void:
	var all_sfx_ok: bool = true
	for cue_val: int in AudioManager.Cue.values():
		var wav: AudioStreamWAV = AudioManager.get_sfx_stream(cue_val as AudioManager.Cue)
		if wav == null or wav.data.is_empty() or wav.format != AudioStreamWAV.FORMAT_16_BITS:
			all_sfx_ok = false
			break
	_assert(all_sfx_ok, "AudioManager pre-bakes all 18 SFX cues as non-empty 16-bit PCM WAVs")

	var all_bgm_ok: bool = true
	for tr_val: int in [AudioManager.Track.OVERWORLD, AudioManager.Track.TRAIL, AudioManager.Track.CAVERN, AudioManager.Track.BOSS]:
		var bgm: AudioStreamWAV = AudioManager.get_bgm_stream(tr_val as AudioManager.Track)
		if bgm == null or bgm.data.is_empty() or bgm.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			all_bgm_ok = false
			break
	_assert(all_bgm_ok, "AudioManager synthesizes all 4 looping BGM tracks as non-empty LOOP_FORWARD WAVs")

	# Headless playback calls must never error
	AudioManager.play_sfx(AudioManager.Cue.JUMP)
	AudioManager.play_music(AudioManager.Track.TRAIL)
	_assert(AudioManager.current_track == AudioManager.Track.TRAIL, "AudioManager tracks active BGM safely under Dummy headless driver")

	# Mute persistence uses SaveManager SCHEMA_VERSION = 1 cleanly
	var orig_path: String = SaveManager.save_path
	var orig_muted: bool = AudioManager.is_muted()
	var mute_save_path: String = "user://test_v05_mute_save.json"
	_cleanup_user_file(mute_save_path)
	SaveManager.load_save(mute_save_path)
	AudioManager.set_muted(true, true, false)
	var persisted_dict: Dictionary = SaveManager.to_dict()
	_assert(int(persisted_dict["schema_version"]) == 1 and bool(persisted_dict["muted"]), "Mute toggle persists in SaveManager without bumping SCHEMA_VERSION")
	SaveManager.load_save(mute_save_path)
	_assert(SaveManager.muted and not SaveManager.recovered_from_corruption, "Reloaded save preserves muted=true without corruption quarantine")
	_assert(AudioManager.is_muted(), "AudioManager re-syncs mute state automatically via SaveManager.save_loaded")
	AudioManager.play_music(AudioManager.Track.OVERWORLD)
	AudioManager.play_music(AudioManager.Track.TRAIL)
	AudioManager.play_music(AudioManager.Track.NONE)
	_assert(AudioManager.current_track == AudioManager.Track.NONE, "AudioManager transitions cleanly to Track.NONE mid-crossfade")
	AudioManager.set_muted(orig_muted, false, false)
	_cleanup_user_file(mute_save_path)
	SaveManager.load_save(orig_path)

	# Static + swept-BFS layout validation across ALL 42 handcrafted stages in Reaches 1-9 (including all 8 gauntlet+boss stages!)
	var layout_checks: Array = [
		["r1_02_eagle_river", LevelChunksR9.get_r1_02_eagle_river(), 4],
		["w1_04_frostclaw_boss", LevelChunksR9.get_w1_04_frostclaw_boss(), 4],
		["r2_01_finger_lake", LevelChunksR2.get_r2_01_finger_lake(), 4],
		["r2_02_rainy_pass", LevelChunksR2.get_r2_02_rainy_pass(), 3],
		["r2_03_rohn", LevelChunksR2.get_r2_03_rohn(), 3],
		["r2_04_nikolai", LevelChunksR2.get_r2_04_nikolai(), 4],
		["r2_05_mcgrath", LevelChunksR2.get_r2_05_mcgrath_boss(), 3],
		["r3_01_takotna", LevelChunksR3.get_r3_01_takotna(), 4],
		["r3_02_dishna", LevelChunksR3.get_r3_02_dishna(), 4],
		["r3_03_ophir", LevelChunksR3.get_r3_03_ophir(), 4],
		["r3_04_north_spur", LevelChunksR3.get_r3_04_north_spur(), 3],
		["r3_05_south_spur", LevelChunksR3.get_r3_05_south_spur(), 4],
		["r4_01_cripple", LevelChunksR4.get_r4_01_cripple(), 3],
		["r4_02_sulatna", LevelChunksR4.get_r4_02_sulatna(), 4],
		["r4_03_poorman", LevelChunksR4.get_r4_03_poorman(), 3],
		["r4_04_ruby", LevelChunksR4.get_r4_04_ruby(), 3],
		["r4_05_bluff_boss", LevelChunksR4.get_r4_05_bluff_boss(), 3],
		["r5_01_galena", LevelChunksR5.get_r5_01_galena(), 3],
		["r5_02_bishop", LevelChunksR5.get_r5_02_bishop(), 3],
		["r5_03_nulato", LevelChunksR5.get_r5_03_nulato(), 3],
		["r5_04_koyukuk", LevelChunksR5.get_r5_04_koyukuk(), 4],
		["r5_05_north_kaltag", LevelChunksR5.get_r5_05_north_kaltag_boss(), 3],
		["r6_01_iditarod", LevelChunksR6.get_r6_01_iditarod(), 4],
		["r6_02_flat", LevelChunksR6.get_r6_02_flat(), 4],
		["r6_03_donlin", LevelChunksR6.get_r6_03_donlin(), 3],
		["r6_04_shageluk", LevelChunksR6.get_r6_04_shageluk(), 4],
		["r6_05_innoko_boss", LevelChunksR6.get_r6_05_innoko_boss(), 4],
		["r7_01_anvik", LevelChunksR7.get_r7_01_anvik(), 4],
		["r7_02_bonasila", LevelChunksR7.get_r7_02_bonasila(), 4],
		["r7_03_grayling", LevelChunksR7.get_r7_03_grayling(), 4],
		["r7_04_eagle_island", LevelChunksR7.get_r7_04_eagle_island(), 3],
		["r7_05_south_kaltag", LevelChunksR7.get_r7_05_south_kaltag_boss(), 4],
		["r8_01_kaltag", LevelChunksR8.get_r8_01_kaltag(), 4],
		["r8_02_portage", LevelChunksR8.get_r8_02_portage(), 3],
		["r8_03_unalakleet", LevelChunksR8.get_r8_03_unalakleet(), 3],
		["r8_04_shaktoolik", LevelChunksR8.get_r8_04_shaktoolik(), 3],
		["r8_05_koyuk", LevelChunksR8.get_r8_05_koyuk_boss(), 3],
		["r9_01_elim", LevelChunksR9.get_r9_01_elim(), 3],
		["r9_02_golovin", LevelChunksR9.get_r9_02_golovin(), 3],
		["r9_03_white_mountain", LevelChunksR9.get_r9_03_white_mountain(), 3],
		["r9_04_safety", LevelChunksR9.get_r9_04_safety(), 3],
		["r9_05_nome_depot", LevelChunksR9.get_r9_05_nome_boss(), 3],
	]
	for entry_v: Variant in layout_checks:
		var entry: Array = entry_v as Array
		var sname: String = str(entry[0])
		var errs: Array[String] = LevelValidator.validate_stage(sname, entry[1] as Array[String], int(entry[2]))
		if not errs.is_empty():
			for e: String in errs:
				push_error(e)
		_assert(errs.is_empty(), "Stage layout & BFS reachability valid: %s" % sname)


func _test_biome_swap_data() -> void:
	var tundra: BiomeConfig = ResourceLoader.load("res://data/biomes/tundra.tres") as BiomeConfig
	var pine: BiomeConfig = ResourceLoader.load("res://data/biomes/pine_forest_stub.tres") as BiomeConfig
	var alpine: BiomeConfig = ResourceLoader.load("res://data/biomes/alpine_pass.tres") as BiomeConfig
	var yukon: BiomeConfig = ResourceLoader.load("res://data/biomes/yukon_river.tres") as BiomeConfig
	var ghost: BiomeConfig = ResourceLoader.load("res://data/biomes/ghost_timber.tres") as BiomeConfig
	var bering: BiomeConfig = ResourceLoader.load("res://data/biomes/bering_coast.tres") as BiomeConfig
	_assert(tundra != null and pine != null and alpine != null and yukon != null and ghost != null and bering != null, "All 6 BiomeConfig resources (tundra, pine, alpine_pass, yukon_river, ghost_timber, bering_coast) load cleanly")
	_assert(tundra.tile_set != null and pine.tile_set != null and tundra.tile_set != pine.tile_set, "Biomes own distinct TileSets")
	_assert(tundra.clear_color != pine.clear_color and alpine.clear_color != tundra.clear_color and yukon.clear_color != alpine.clear_color and ghost.clear_color != pine.clear_color and bering.clear_color != alpine.clear_color, "All 6 biomes have distinct sky/ambient clear colors")
	_assert(tundra.ground_friction_mul < 0.5 and pine.ground_friction_mul > 1.0, "Biomes define distinct ground traction physics")
	_assert(tundra.particle_preset == "snow" and pine.particle_preset == "pine_needles" and alpine.particle_preset == "blizzard" and yukon.particle_preset == "blizzard" and bering.particle_preset == "blizzard" and ghost.particle_preset == "embers", "Biomes configure distinct ambient particle presets")
	var ice_friction_cap: float = 0.5 * WolfController.BASE_FRICTION * alpine.slip_ice_friction_mul
	_assert(alpine.wind_force_x < 0.0 and absf(alpine.wind_force_x) < ice_friction_cap, "Alpine Pass headwind (%.1f) stays strictly below half slip-ice friction (%.1f) for fairness" % [alpine.wind_force_x, ice_friction_cap])
	var yukon_ice_cap: float = 0.5 * WolfController.BASE_FRICTION * yukon.slip_ice_friction_mul
	_assert(yukon.wind_force_x > 0.0 and yukon.wind_force_x < yukon_ice_cap, "Yukon River tailwind (%.1f) stays strictly below half slip-ice friction (%.1f) for control" % [yukon.wind_force_x, yukon_ice_cap])
	var bering_ice_cap: float = 0.5 * WolfController.BASE_FRICTION * bering.slip_ice_friction_mul
	_assert(bering.wind_force_x < 0.0 and absf(bering.wind_force_x) < bering_ice_cap, "Bering Sea Ice gale (%.1f) stays strictly below half slip-ice friction (%.1f) for fairness" % [bering.wind_force_x, bering_ice_cap])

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


func _test_wolf_symmetric_collider_and_skystep() -> void:
	GameRouter.reset_run_stats()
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

	# SKYSTEP 2-hop cap, apex decay, hop<->pounce mutual exclusion, landing reset, stomp_bounce refill, and downgrade clear
	_assert(not wolf.try_air_hop(), "PUP cannot perform SKYSTEP air-hop")
	wolf.collect_powerup(GameRouter.PowerupKind.GROW)
	wolf.collect_powerup(GameRouter.PowerupKind.SKYSTEP)
	_assert(GameRouter.wolf_form == GameRouter.WolfForm.SKYSTEP and wolf.air_hops_left == 2, "SKYSTEP grants 2 bounded air-hops")

	var hop1_apex: float = (330.0 * 330.0) / (2.0 * WolfController.GRAVITY)
	var hop2_apex: float = (265.0 * 265.0) / (2.0 * WolfController.GRAVITY)
	var total_skystep_climb: float = apex_px + hop1_apex + hop2_apex
	_assert(total_skystep_climb >= 165.0 and total_skystep_climb <= 180.0, "SKYSTEP climb (%.1f px) reaches 160px sky ledges without sky-skipping" % total_skystep_climb)

	_assert(wolf.try_air_hop() and is_equal_approx(wolf.velocity.y, -330.0) and wolf.air_hops_left == 1, "SKYSTEP hop 1 uses -330.0 velocity")
	_assert(not wolf.air_pounce_available, "Using SKYSTEP air-hop consumes air-pounce for that airtime")
	_assert(not wolf.try_air_hop(), "SKYSTEP air-hop respects 0.12s cooldown")
	wolf.air_hop_cooldown_timer = 0.0
	_assert(wolf.try_air_hop() and is_equal_approx(wolf.velocity.y, -265.0) and wolf.air_hops_left == 0, "SKYSTEP hop 2 decays to -265.0 velocity")
	wolf.air_hop_cooldown_timer = 0.0
	_assert(not wolf.try_air_hop(), "SKYSTEP caps strictly at 2 air-hops per ground touch")

	wolf.stomp_bounce()
	_assert(wolf.air_hops_left == 2 and wolf.air_hop_used_count == 0 and wolf.air_pounce_available and not wolf.is_air_hopping, "stomp_bounce refills SKYSTEP air-hops and pounce")

	wolf.try_air_hop()
	wolf.call("_on_landed")
	_assert(wolf.air_hops_left == 2 and not wolf.is_air_hopping, "Landing refills SKYSTEP air-hops and clears is_air_hopping")

	# Coyote-window pounce preserves SKYSTEP hops; true airborne pounce consumes them
	wolf.coyote_timer = 0.08
	wolf.pounce_buffer_timer = 0.10
	wolf.pounce_cooldown_timer = 0.0
	wolf.air_pounce_available = true
	wolf._physics_process(0.016)
	_assert(wolf.is_pouncing and wolf.air_hops_left == 2, "Coyote-window pounce preserves SKYSTEP air-hops")

	wolf.coyote_timer = 0.0
	wolf.pounce_buffer_timer = 0.10
	wolf.pounce_cooldown_timer = 0.0
	wolf.air_pounce_available = true
	wolf._physics_process(0.016)
	_assert(wolf.is_pouncing and wolf.air_hops_left == 0, "Airborne pounce consumes remaining SKYSTEP air-hops")

	# FrostWave firing trims forward sprint and never boosts backward retreat velocity
	wolf.collect_powerup(GameRouter.PowerupKind.FROSTWAVE)
	wolf.facing_dir = 1
	wolf.velocity.x = 200.0
	wolf.attack_cooldown_timer = 0.0
	_assert(wolf.try_fire_frost_wave() and wolf.velocity.x < 120.0, "Forward FrostWave trims wolf sprint momentum")
	wolf.attack_cooldown_timer = 0.0
	wolf.facing_dir = 1
	wolf.velocity.x = -150.0
	_assert(wolf.try_fire_frost_wave() and is_equal_approx(wolf.velocity.x, -150.0), "Backward FrostWave never boosts retreat speed past surface cap")

	wolf.collect_powerup(GameRouter.PowerupKind.SKYSTEP)
	wolf.hit_hazard(wolf.global_position.x + 20.0)
	_assert(GameRouter.wolf_form == GameRouter.WolfForm.WOLF and wolf.air_hops_left == 0 and not wolf.is_air_hopping, "Downgrade from SKYSTEP immediately clears air_hops_left")

	GameRouter.reset_run_stats()
	remove_child(wolf)
	wolf.free()


func _test_frost_wave_and_enemies_integration() -> void:
	GameRouter.reset_run_stats()
	var sandbox: Node2D = Node2D.new()
	add_child(sandbox)

	var fw_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/frost_wave.tscn") as PackedScene
	var bb_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/breakable_block.tscn") as PackedScene
	var sm_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/snow_mite.tscn") as PackedScene
	var rs_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/rime_shell.tscn") as PackedScene
	var wolf_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/wolf.tscn") as PackedScene

	# 1. FrostWave momentum inheritance + ignores one_way tile + shatters BreakableBlock
	var tundra_ts: TileSet = ResourceLoader.load("res://data/biomes/tundra_tileset.tres") as TileSet
	var layer: TileMapLayer = TileMapLayer.new()
	layer.tile_set = tundra_ts
	layer.set_cell(Vector2i(2, 2), 0, Vector2i(4, 0)) # one_way ledge at x=64..96, y=64..96
	sandbox.add_child(layer)

	var block1: BreakableBlock = bb_packed.instantiate() as BreakableBlock
	block1.position = Vector2(144.0, 96.0) # covers x=128..160, y=64..96
	sandbox.add_child(block1)

	var wave1: FrostWave = fw_packed.instantiate() as FrostWave
	wave1.position = Vector2(40.0, 74.0)
	sandbox.add_child(wave1)
	wave1.launch(1, 200.0)
	_assert(wave1.speed_x > FrostWave.BASE_SPEED, "FrostWave inherits forward wolf momentum")

	for _i: int in range(25):
		await get_tree().physics_frame
		if not is_instance_valid(block1) or block1.is_shattered():
			break
	_assert(not is_instance_valid(block1) or block1.is_shattered(), "FrostWave passes through one_way tile and shatters BreakableBlock")

	# 1b. FrostWave DOES stop on solid ground wall tile
	layer.set_cell(Vector2i(5, 4), 0, Vector2i(0, 0)) # solid wall at x=160..192, y=128..160
	var wave_wall: FrostWave = fw_packed.instantiate() as FrostWave
	wave_wall.position = Vector2(120.0, 144.0)
	sandbox.add_child(wave_wall)
	wave_wall.launch(1, 0.0)
	for _i: int in range(15):
		await get_tree().physics_frame
		if not is_instance_valid(wave_wall):
			break
	_assert(not is_instance_valid(wave_wall) or wave_wall.is_queued_for_deletion(), "FrostWave stops cleanly on solid terrain wall")

	# 1c. FrostWave range cap: stationary wave expires under 110px (cannot snipe across screen)
	var wave_range: FrostWave = fw_packed.instantiate() as FrostWave
	wave_range.position = Vector2(300.0, 144.0)
	sandbox.add_child(wave_range)
	wave_range.launch(1, 0.0)
	var furthest_x: float = wave_range.position.x
	for _i: int in range(30):
		await get_tree().physics_frame
		if is_instance_valid(wave_range):
			furthest_x = maxf(furthest_x, wave_range.position.x)
		else:
			break
	_assert(not is_instance_valid(wave_range) and (furthest_x - 300.0) <= 110.0, "FrostWave expires cleanly within mid-close slash range (<= 110px)")

	# 2. FrostWave defeats SnowMite directly, and interacts tactically with armored RimeShell
	var mite1: SnowMite = sm_packed.instantiate() as SnowMite
	mite1.position = Vector2(200.0, 200.0)
	sandbox.add_child(mite1)
	var wave2: FrostWave = fw_packed.instantiate() as FrostWave
	wave2.position = Vector2(150.0, 190.0)
	sandbox.add_child(wave2)
	wave2.launch(1, 0.0)
	for _i: int in range(20):
		await get_tree().physics_frame
		if not is_instance_valid(mite1) or mite1.is_defeated():
			break
	_assert(not is_instance_valid(mite1) or mite1.is_defeated(), "FrostWave defeats SnowMite in 1 hit")

	var score_before_shell_wave: int = GameRouter.total_score
	var shell1: RimeShell = rs_packed.instantiate() as RimeShell
	shell1.position = Vector2(200.0, 260.0)
	sandbox.add_child(shell1)
	var wave3: FrostWave = fw_packed.instantiate() as FrostWave
	wave3.position = Vector2(150.0, 250.0)
	sandbox.add_child(wave3)
	wave3.launch(1, 0.0)
	for _i: int in range(20):
		await get_tree().physics_frame
		if shell1.state == RimeShell.State.SHELL_IDLE:
			break
	_assert(is_instance_valid(shell1) and not shell1.is_defeated() and shell1.state == RimeShell.State.SHELL_IDLE and GameRouter.total_score == score_before_shell_wave, "FrostWave retracts armored WALKING RimeShell into SHELL_IDLE (no 1-shot cheese)")
	shell1.hit_by_frost_wave(1)
	_assert(shell1.state == RimeShell.State.SHELL_SLIDING and shell1.move_dir == 1, "Second FrostWave kicks SHELL_IDLE RimeShell into SHELL_SLIDING")
	shell1.hit_by_frost_wave(-1)
	_assert(shell1.state == RimeShell.State.SHELL_SLIDING and shell1.move_dir == -1, "FrostWave redirects sliding RimeShell cleanly")

	# 2b. FrostOwl aerial patrol, stomp refill, side-hit hazard, and FrostWave defeat
	var owl_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/frost_owl.tscn") as PackedScene
	var owl1: FrostOwl = owl_packed.instantiate() as FrostOwl
	owl1.position = Vector2(420.0, 120.0)
	sandbox.add_child(owl1)
	var owl_max_y: float = -INF
	for _i: int in range(30):
		await get_tree().physics_frame
		owl_max_y = maxf(owl_max_y, owl1.global_position.y)
	_assert(absf(owl1.global_position.x - 420.0) <= FrostOwl.PATROL_RADIUS + 2.0, "FrostOwl patrols smoothly within +/-PATROL_RADIUS")
	_assert(owl_max_y <= 120.0 - 3.5, "FrostOwl bottom-of-bob stays clear above spawn/one_way ledge Y")
	var sky_wolf: WolfController = wolf_packed.instantiate() as WolfController
	sky_wolf.position = owl1.global_position + Vector2(0.0, -14.0)
	sky_wolf.velocity = Vector2(0.0, 140.0)
	sandbox.add_child(sky_wolf)
	sky_wolf.collect_powerup(GameRouter.PowerupKind.GROW)
	sky_wolf.collect_powerup(GameRouter.PowerupKind.SKYSTEP)
	sky_wolf.air_hops_left = 0
	owl1.handle_wolf_contact(sky_wolf)
	_assert(owl1.is_defeated() and sky_wolf.air_hops_left == 2 and sky_wolf.velocity.y < 0.0, "Stomping FrostOwl defeats it and refills SKYSTEP air-hops")

	var owl2: FrostOwl = owl_packed.instantiate() as FrostOwl
	owl2.position = Vector2(480.0, 120.0)
	sandbox.add_child(owl2)
	sky_wolf.position = owl2.global_position + Vector2(-14.0, 0.0)
	sky_wolf.velocity = Vector2(80.0, 0.0)
	owl2.handle_wolf_contact(sky_wolf)
	_assert(GameRouter.wolf_form == GameRouter.WolfForm.WOLF and not owl2.is_defeated(), "Side contact with FrostOwl downgrades SKYSTEP wolf")
	owl2.hit_by_frost_wave(1)
	_assert(owl2.is_defeated(), "FrostWave defeats FrostOwl in 1 hit")
	sky_wolf.queue_free()

	# 3. RimeShell state cycle (WALKING -> SHELL_IDLE -> SHELL_SLIDING), kick grace, and bowling BreakableBlock + SnowMite
	var floor_body: StaticBody2D = StaticBody2D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var floor_cs: CollisionShape2D = CollisionShape2D.new()
	var floor_rect: RectangleShape2D = RectangleShape2D.new()
	floor_rect.size = Vector2(600.0, 32.0)
	floor_cs.shape = floor_rect
	floor_cs.position = Vector2(300.0, 366.0) # top surface at y=350
	floor_body.add_child(floor_cs)
	sandbox.add_child(floor_body)

	var wolf: WolfController = wolf_packed.instantiate() as WolfController
	wolf.position = Vector2(100.0, 330.0)
	wolf.velocity = Vector2(0.0, 120.0)
	sandbox.add_child(wolf)
	wolf.collect_powerup(GameRouter.PowerupKind.GROW) # WOLF so any accidental damage would be obvious

	var shell2: RimeShell = rs_packed.instantiate() as RimeShell
	shell2.position = Vector2(100.0, 350.0)
	sandbox.add_child(shell2)

	# Stomp WALKING -> SHELL_IDLE
	shell2.handle_wolf_contact(wolf)
	_assert(shell2.state == RimeShell.State.SHELL_IDLE and shell2.kick_grace_timer > 0.0 and wolf.velocity.y < 0.0, "Stomping WALKING RimeShell retracts into SHELL_IDLE and bounces wolf")

	# Side contact during kick_grace_timer must NOT kick or damage wolf
	wolf.global_position = Vector2(85.0, 350.0)
	wolf.velocity = Vector2.ZERO
	shell2.handle_wolf_contact(wolf)
	_assert(shell2.state == RimeShell.State.SHELL_IDLE and GameRouter.wolf_form == GameRouter.WolfForm.WOLF, "RimeShell kick_grace_timer prevents immediate kick/self-damage")

	# Clear grace -> kick SHELL_IDLE -> SHELL_SLIDING right (+1), verify no self-damage on immediate contact
	shell2.kick_grace_timer = 0.0
	shell2.handle_wolf_contact(wolf)
	_assert(shell2.state == RimeShell.State.SHELL_SLIDING and shell2.move_dir == 1 and shell2.kick_grace_timer > 0.0, "Kicking SHELL_IDLE launches SHELL_SLIDING away from wolf with kick grace")
	shell2.handle_wolf_contact(wolf)
	_assert(GameRouter.wolf_form == GameRouter.WolfForm.WOLF, "Kick grace prevents self-damage right after kicking shell")

	# Sliding RimeShell bowls through BreakableBlock and SnowMite
	var block2: BreakableBlock = bb_packed.instantiate() as BreakableBlock
	block2.position = Vector2(180.0, 350.0)
	sandbox.add_child(block2)
	var mite2: SnowMite = sm_packed.instantiate() as SnowMite
	mite2.position = Vector2(240.0, 350.0)
	sandbox.add_child(mite2)
	# Move wolf safely out of the way so only shell interacts with block & mite
	wolf.position = Vector2(20.0, 350.0)

	for _i: int in range(45):
		await get_tree().physics_frame
		var b_gone: bool = not is_instance_valid(block2) or block2.is_shattered()
		var m_gone: bool = not is_instance_valid(mite2) or mite2.is_defeated()
		if b_gone and m_gone:
			break
	var block2_shattered: bool = not is_instance_valid(block2) or block2.is_shattered()
	var mite2_defeated: bool = not is_instance_valid(mite2) or mite2.is_defeated()
	_assert(block2_shattered and mite2_defeated, "Sliding RimeShell shatters BreakableBlock and defeats SnowMite")
	_assert(shell2.move_dir == 1 and shell2.state == RimeShell.State.SHELL_SLIDING, "Sliding RimeShell plows cleanly through BreakableBlock without bouncing")

	# Stomping SHELL_SLIDING stops it back to SHELL_IDLE
	wolf.global_position = Vector2(shell2.global_position.x, shell2.global_position.y - 16.0)
	wolf.velocity = Vector2(0.0, 120.0)
	shell2.handle_wolf_contact(wolf)
	_assert(shell2.state == RimeShell.State.SHELL_IDLE and wolf.velocity.y < 0.0, "Stomping SHELL_SLIDING stops shell back to SHELL_IDLE")

	# Head-on SHELL_SLIDING vs SHELL_SLIDING mutually defeats BOTH shells symmetrically
	var shell_a: RimeShell = rs_packed.instantiate() as RimeShell
	var shell_b: RimeShell = rs_packed.instantiate() as RimeShell
	shell_a.position = Vector2(340.0, 350.0)
	shell_b.position = Vector2(400.0, 350.0)
	sandbox.add_child(shell_a)
	sandbox.add_child(shell_b)
	shell_a.state = RimeShell.State.SHELL_SLIDING
	shell_a.move_dir = 1
	shell_b.state = RimeShell.State.SHELL_SLIDING
	shell_b.move_dir = -1
	for _i: int in range(25):
		await get_tree().physics_frame
		if (not is_instance_valid(shell_a) or shell_a.is_defeated()) and (not is_instance_valid(shell_b) or shell_b.is_defeated()):
			break
	var a_dead: bool = not is_instance_valid(shell_a) or shell_a.is_defeated()
	var b_dead: bool = not is_instance_valid(shell_b) or shell_b.is_defeated()
	_assert(a_dead and b_dead, "Head-on sliding RimeShell collision mutually defeats both shells")

	GameRouter.reset_run_stats()
	remove_child(sandbox)
	sandbox.free()
	await get_tree().process_frame


func _test_boss_archetypes_and_hazards() -> void:
	var arch_paths: Array[String] = [
		"res://data/bosses/frostclaw.tres",
		"res://data/bosses/musk_ox.tres",
		"res://data/bosses/bull_moose.tres",
		"res://data/bosses/gyrfalcon.tres",
		"res://data/bosses/lynx.tres",
		"res://data/bosses/wolverine.tres",
		"res://data/bosses/walrus.tres",
		"res://data/bosses/dire_wolf.tres",
	]
	var expected_hps: Array[int] = [5, 6, 7, 7, 7, 7, 8, 9]
	var expected_themes: Array[int] = [0, 1, 1, 3, 2, 2, 0, 3]
	var seen_ids: Dictionary = {}
	var all_sprites_ok: bool = true
	var all_heights_fair: bool = true
	var all_themes_ok: bool = true

	for i: int in range(arch_paths.size()):
		var p: String = arch_paths[i]
		var arch: BossArchetype = ResourceLoader.load(p) as BossArchetype
		_assert(arch != null, "BossArchetype loads cleanly: %s" % p)
		if arch == null:
			continue
		seen_ids[arch.id] = true
		_assert(arch.max_hp == expected_hps[i], "BossArchetype %s has expected HP=%d" % [arch.id, expected_hps[i]])
		if arch.barrier_theme != expected_themes[i]:
			all_themes_ok = false
		if not ResourceLoader.exists(arch.sprite_path) or not ResourceLoader.exists(arch.attack_sprite_path):
			all_sprites_ok = false
		if arch.body_size.y > 56.0:
			all_heights_fair = false
	_assert(seen_ids.size() == 8, "All 8 BossArchetype resources have unique species IDs")
	_assert(all_themes_ok, "All 8 BossArchetype resources assign their intended natural barrier_theme across all 4 styles")
	_assert(all_sprites_ok, "All 8 BossArchetype base and attack HD sprites exist in res://")
	_assert(all_heights_fair, "All 8 BossArchetype body heights stay <= 56px for PUP stomp reach")

	# Instantiate two different boss archetypes side-by-side to verify per-instance shape duplication & modular hazards
	var sandbox: Node2D = Node2D.new()
	add_child(sandbox)
	var boss_packed: PackedScene = ResourceLoader.load("res://scenes/gameplay/boss_polar_bear.tscn") as PackedScene
	var ox: BossPolarBear = boss_packed.instantiate() as BossPolarBear
	ox.archetype = ResourceLoader.load("res://data/bosses/musk_ox.tres") as BossArchetype
	ox.position = Vector2(300.0, 384.0)
	sandbox.add_child(ox)

	var falcon: BossPolarBear = boss_packed.instantiate() as BossPolarBear
	falcon.archetype = ResourceLoader.load("res://data/bosses/gyrfalcon.tres") as BossArchetype
	falcon.position = Vector2(520.0, 384.0)
	sandbox.add_child(falcon)

	var ox_rect: RectangleShape2D = ox.body_collider.shape as RectangleShape2D
	var falcon_rect: RectangleShape2D = falcon.body_collider.shape as RectangleShape2D
	_assert(ox_rect != falcon_rect and ox_rect.size == Vector2(58.0, 42.0) and falcon_rect.size == Vector2(52.0, 38.0), "BossPolarBear duplicates CollisionShape2D per instance without mutating shared shapes")
	_assert(is_equal_approx(ox._arena_floor_y(), 384.0) and is_equal_approx(falcon._arena_floor_y(), 384.0), "Both grounded and aerial bosses preserve spawn arena floor Y=384")
	_assert(falcon.global_position.y <= 200.0, "Glacierwing (AERIAL) starts patrolling at hover altitude (y<=200)")

	# Glacierwing STUNNED tumble drops to floor level so PUP can always stomp
	falcon.state = BossPolarBear.State.STUNNED
	falcon._state_timer = 1.5
	for _i: int in range(60):
		await get_tree().physics_frame
	_assert(falcon.global_position.y >= 355.0, "Glacierwing tumbles down to floor level while STUNNED so PUP can stomp")

	# Phase 2 activation at <= ceil(max_hp * 0.5) & hazard cleanup on defeat
	_assert(not ox.phase2_active, "Ironhorn starts in Phase 1 before 50% HP threshold")
	for _h: int in range(3):
		ox.hurt_invuln_timer = 0.0
		ox.take_damage(1)
	_assert(ox.hp == 3 and ox.phase2_active, "Ironhorn (6 HP) activates Phase 2 at 3 HP")
	ox._on_wall_crash_effects(1)
	_assert(ox.get_active_hazard_count() >= 1, "Ironhorn wall-crash spawns active Ground Shockwave BossHazard")
	var spawned_ox_hazard: BossHazard = ox._active_hazards[0] if not ox._active_hazards.is_empty() else null
	ox._defeat()
	await get_tree().process_frame
	_assert(not is_instance_valid(ox) and not is_instance_valid(spawned_ox_hazard), "Defeating a boss frees boss and immediately clears all active BossHazards")

	# Icicle wall-clamp spacing invariant (>= 76px apart even when wolf hugs right wall!)
	var dummy_wolf: WolfController = (ResourceLoader.load("res://scenes/gameplay/wolf.tscn") as PackedScene).instantiate() as WolfController
	dummy_wolf.position = Vector2(860.0, 384.0)
	sandbox.add_child(dummy_wolf)
	falcon.target_wolf = dummy_wolf
	falcon._clear_hazards()
	falcon._spawn_icicle_barrage(3)
	var min_icicle_gap: float = 9999.0
	for a_i: int in range(falcon._active_hazards.size()):
		for b_i: int in range(a_i + 1, falcon._active_hazards.size()):
			var gap: float = absf(falcon._active_hazards[a_i].global_position.x - falcon._active_hazards[b_i].global_position.x)
			min_icicle_gap = minf(min_icicle_gap, gap)
	_assert(falcon._active_hazards.size() == 3 and min_icicle_gap >= 76.0, "Icicle barrage preserves >= 76px safe lane spacing even against right wall (gap=%.1f)" % min_icicle_gap)

	# Whitefang Phase 2 activation + latched signature module + Aurora Shockwave
	var wolf_b: BossPolarBear = boss_packed.instantiate() as BossPolarBear
	wolf_b.archetype = ResourceLoader.load("res://data/bosses/dire_wolf.tres") as BossArchetype
	wolf_b.position = Vector2(440.0, 384.0)
	sandbox.add_child(wolf_b)
	for _h2: int in range(4):
		wolf_b.hurt_invuln_timer = 0.0
		wolf_b.take_damage(1)
	_assert(wolf_b.hp == 5 and wolf_b.phase2_active, "Whitefang Titan (9 HP) activates Phase 2 at 5 HP")
	wolf_b._on_wall_crash_effects(-1)
	var spawned_wf_hazard: BossHazard = wolf_b._active_hazards[0] if not wolf_b._active_hazards.is_empty() else null
	_assert(wolf_b.get_active_hazard_count() >= 1, "Whitefang Phase 2 wall-crash spawns Aurora Shockwave BossHazard")
	wolf_b._defeat()
	falcon._defeat()
	await get_tree().process_frame
	_assert(not is_instance_valid(spawned_wf_hazard), "Defeating Whitefang clears spawned Aurora Shockwave cleanly")

	GameRouter.reset_run_stats()
	remove_child(sandbox)
	sandbox.free()
	await get_tree().process_frame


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

	var started_1: bool = GameRouter.start_level("r1_susitna", "r1_01_anchorage")
	await get_tree().process_frame
	_assert(started_1 and active_container.get_child_count() == 1, "Reach 1 Stage 1 (Anchorage Start) mounts cleanly")
	var host1: LevelHost = active_container.get_child(0) as LevelHost
	for _pf: int in range(15):
		await get_tree().physics_frame
	_assert(host1 != null and host1.wolf != null and host1.wolf.is_on_floor(), "Wolf lands solidly on Stage 1 TileMapLayer floor")
	_assert(is_equal_approx(host1.time_limit_sec, 300.0), "Stage 1 uses 300-second (5-minute) countdown timer")
	_assert(host1._main_bounds.size.x >= 180.0 * 32.0, "Stage 1 main trail spans >= 180 tiles for 1-minute+ clear journey")
	_assert(host1._has_cave_bounds and host1.level_mount.get_node_or_null("CaveBoundaryWalls") != null, "Stage 1 isolates subterranean Cave Vault zone with CaveBoundaryWalls")

	# Mario-style CavePortal warp into subterranean cavern & exit back onto surface trail!
	var cave_in: CavePortal = host1._portals_by_id.get("cave_a_in", null) as CavePortal
	var vault_out: CavePortal = host1._portals_by_id.get("cave_a_vault_out", null) as CavePortal
	_assert(cave_in != null and vault_out != null, "Stage 1 wires CavePortal entrance and vault exit portals")
	host1.call("_on_cave_warp_requested", cave_in, "cave_a_vault_in")
	for _wf: int in range(25):
		await get_tree().physics_frame
	_assert(host1._in_cavern and host1.sky_backdrop.cavern_mode and not host1.parallax_root.visible and host1.wolf.global_position.x >= host1._cave_bounds.position.x, "CavePortal warps wolf into subterranean cavern with cavern backdrop")
	host1._warp_cooldown = 0.0
	host1.call("_on_cave_warp_requested", vault_out, "cave_a_surface_out")
	for _wf: int in range(25):
		await get_tree().physics_frame
	_assert(not host1._in_cavern and not host1.sky_backdrop.cavern_mode and host1.parallax_root.visible and host1.wolf.global_position.x < host1._main_bounds.size.x, "Exit CavePortal returns wolf cleanly to surface trail ahead")
	var walls: Node = host1.level_mount.get_node_or_null("StageBoundaryWalls")
	var ceil_bar: CollisionShape2D = walls.get_node_or_null("CeilingBar") as CollisionShape2D if walls != null else null
	var used_top_y: float = float(host1.active_tile_layer.get_used_rect().position.y) * 32.0
	_assert(ceil_bar != null and (used_top_y - (ceil_bar.position.y + 8.0)) >= 128.0, "CeilingBar gives >= 128px headroom above top sky ledge")

	# MAX_ACTIVE_WAVES = 1 enforcement + attack recoil commitment on FROSTWAVE wolf
	host1.wolf.collect_powerup(GameRouter.PowerupKind.GROW)
	host1.wolf.collect_powerup(GameRouter.PowerupKind.FROSTWAVE)
	host1.wolf.facing_dir = 1
	host1.wolf.velocity.x = 180.0
	var fired_1: bool = host1.wolf.try_fire_frost_wave()
	var recoil_trimmed: bool = host1.wolf.velocity.x < 100.0 and is_equal_approx(host1.wolf.attack_cooldown_timer, WolfController.ATTACK_COOLDOWN)
	host1.wolf.attack_cooldown_timer = 0.0
	var fired_2: bool = host1.wolf.try_fire_frost_wave()
	_assert(fired_1 and not fired_2, "FROSTWAVE enforces MAX_ACTIVE_WAVES = 1 cap")
	_assert(recoil_trimmed, "FROSTWAVE applies tail-whip velocity trim and 0.58s cooldown")
	var stage1_owl: Node = host1.level_mount.get_child(0).get_node_or_null("FrostOwl_1")
	_assert(stage1_owl != null, "Stage 1 mounts high-altitude FrostOwl patrols in sky lanes")
	GameRouter.reset_run_stats()
	host1.hud.call("set_remaining_time_sec", 300.0)
	var hud_timer_lbl: Label = host1.hud.get_node("TopBar/HBox/TimerLabel") as Label
	_assert(hud_timer_lbl.text == "TIME 5:00", "HUD countdown formats 300s as TIME 5:00")
	host1.hud.call("set_timer_ms", 59960)
	_assert(hud_timer_lbl.text == "00:59.9", "HUD timer formats 59960ms cleanly as 00:59.9 (never 00:60.0)")

	for _i: int in range(3):
		GameRouter.toggle_pause()
		_assert(get_tree().paused and active_container.get_child_count() == 1, "Pause freezes SceneTree without despawning level")
		GameRouter.toggle_pause()
		_assert(not get_tree().paused, "Resume unfreezes SceneTree cleanly")

	GameRouter.set_paused(true)
	GameRouter.restart_level()
	await get_tree().process_frame
	_assert(not get_tree().paused and active_container.get_child_count() == 1, "Restart from Paused unpauses tree and mounts fresh level")

	# Reach 1 Stages 2 & 3 + Northern & Southern Route live preview stages
	var started_2: bool = GameRouter.start_level("r1_susitna", "r1_03_knik")
	await get_tree().process_frame
	var host2: LevelHost = active_container.get_child(0) as LevelHost
	_assert(started_2 and host2 != null and host2._main_bounds.size.x >= 180.0 * 32.0, "Stage 2 (Knik Glacier) spans >= 180 tiles")

	var started_3: bool = GameRouter.start_level("r1_susitna", "r1_04_skwentna")
	await get_tree().process_frame
	var host3: LevelHost = active_container.get_child(0) as LevelHost
	var lvl3_node: Node = host3.level_mount.get_child(0) if host3 != null and host3.level_mount.get_child_count() > 0 else null
	var pine_block: BreakableBlock = lvl3_node.get_node_or_null("BreakableBlock_1") as BreakableBlock if lvl3_node != null else null
	_assert(started_3 and host3 != null and host3.active_biome.id == "pine_forest_stub", "Skwentna Pines mounts pine_forest_stub BiomeConfig dynamically")
	_assert(host3._main_bounds.size.x >= 176.0 * 32.0, "Skwentna Pines spans >= 176 tiles for full 1-minute+ Pine Forest journey")
	_assert(pine_block != null and pine_block.biome_style == "pine_forest_stub", "BreakableBlock adopts pine_forest_stub deadfall timber skin automatically")

	var started_north: bool = GameRouter.start_level("r4_north_highlands", "r4_04_ruby")
	await get_tree().process_frame
	_assert(started_north and active_container.get_child_count() == 1, "Northern Route preview (Ruby Yukon Run) mounts cleanly")

	var started_south: bool = GameRouter.start_level("r6_south_ghost", "r6_01_iditarod")
	await get_tree().process_frame
	_assert(started_south and active_container.get_child_count() == 1, "Southern Route preview (Iditarod Ghost Trail) mounts cleanly")

	# Reach 2 (Alaska Range & Rainy Pass): all 5 bespoke stages + Alpine Pass wind/cavern guardrails + Ironjaw boss
	var started_r2_1: bool = GameRouter.start_level("r2_alaska_range", "r2_01_finger_lake")
	await get_tree().process_frame
	var host_r2_1: LevelHost = active_container.get_child(0) as LevelHost
	_assert(started_r2_1 and host_r2_1 != null and host_r2_1.active_biome.id == "tundra" and host_r2_1._has_cave_bounds, "Reach 2 Stage 1 (Finger Lake) mounts Tundra biome with subterranean vault")

	var started_r2_2: bool = GameRouter.start_level("r2_alaska_range", "r2_02_rainy_pass")
	await get_tree().process_frame
	var host_r2_2: LevelHost = active_container.get_child(0) as LevelHost
	_assert(started_r2_2 and host_r2_2 != null and host_r2_2.active_biome.id == "alpine_pass" and host_r2_2.wolf.wind_enabled, "Reach 2 Stage 2 (Rainy Pass) mounts Alpine Pass biome with surface headwind enabled")
	var r2_in_p: CavePortal = host_r2_2._portals_by_id.get("cave_a_in", null) as CavePortal
	if r2_in_p != null:
		r2_in_p.warp_requested.emit(r2_in_p, r2_in_p.target_portal_id)
		await get_tree().create_timer(0.32).timeout
		_assert(host_r2_2._in_cavern and not host_r2_2.wolf.wind_enabled and AudioManager.current_track == AudioManager.Track.CAVERN, "Entering Rainy Pass cave disables headwind and switches BGM to CAVERN")

	var started_r2_3: bool = GameRouter.start_level("r2_alaska_range", "r2_03_rohn")
	await get_tree().process_frame
	var host_r2_3: LevelHost = active_container.get_child(0) as LevelHost
	_assert(started_r2_3 and host_r2_3 != null and host_r2_3.active_biome.id == "alpine_pass", "Reach 2 Stage 3 (Rohn Roadhouse) mounts Alpine Pass biome cleanly")

	var started_r2_4: bool = GameRouter.start_level("r2_alaska_range", "r2_04_nikolai")
	await get_tree().process_frame
	var host_r2_4: LevelHost = active_container.get_child(0) as LevelHost
	_assert(started_r2_4 and host_r2_4 != null and host_r2_4.active_biome.id == "pine_forest_stub", "Reach 2 Stage 4 (Nikolai Woods) mounts Pine Forest biome cleanly")

	var started_r2_boss: bool = GameRouter.start_level("r2_alaska_range", "r2_05_mcgrath")
	await get_tree().process_frame
	var host_r2_boss: LevelHost = active_container.get_child(0) as LevelHost
	var r2_boss_lvl: Node = host_r2_boss.level_mount.get_child(0) if host_r2_boss != null and host_r2_boss.level_mount.get_child_count() > 0 else null
	var ironhorn: BossPolarBear = r2_boss_lvl.get_node_or_null("BossPolarBear_1") as BossPolarBear if r2_boss_lvl != null else null
	_assert(started_r2_boss and ironhorn != null and ironhorn.boss_name == "IRONHORN OF MCGRATH" and ironhorn.max_hp == 6, "Reach 2 Boss (McGrath Iceway) mounts Ironhorn Musk Ox (6 HP)")
	_assert(ironhorn != null and ironhorn.charge_speed * ironhorn.charge_max_duration >= 840.0, "Ironhorn charge reach spans full locked Boss Chamber")
	_assert(host_r2_boss != null and host_r2_boss._boss_state == LevelHost.BossChamberState.DORMANT and host_r2_boss.wolf.wind_enabled and AudioManager.current_track == AudioManager.Track.TRAIL, "McGrath Boss stage starts in DORMANT gauntlet with Alpine wind and TRAIL BGM")
	if host_r2_boss != null and host_r2_boss._entry_gate != null:
		host_r2_boss.wolf.global_position = Vector2(host_r2_boss._entry_gate.global_position.x + 40.0, host_r2_boss._entry_gate.global_position.y)
		await get_tree().physics_frame
		await get_tree().physics_frame
		_assert(host_r2_boss._boss_state == LevelHost.BossChamberState.LOCKED and not host_r2_boss.wolf.wind_enabled and AudioManager.current_track == AudioManager.Track.BOSS, "Crossing McGrath Entry Gate locks chamber, disables Alpine headwind, and starts BOSS BGM")

	# Reach 3 (Ophir Crossroads Fork): all 5 bespoke stages
	for r3_id: String in ["r3_01_takotna", "r3_02_dishna", "r3_03_ophir", "r3_04_north_spur", "r3_05_south_spur"]:
		var ok_r3: bool = GameRouter.start_level("r3_ophir_fork", r3_id)
		await get_tree().process_frame
		_assert(ok_r3 and active_container.get_child_count() == 1, "Reach 3 stage mounts cleanly: %s" % r3_id)

	# Reach 4 (North Route: Ruby Highlands): all 5 bespoke stages + Yukon tailwind + Rimefang (7 HP)
	for r4_id: String in ["r4_01_cripple", "r4_02_sulatna", "r4_03_poorman", "r4_04_ruby"]:
		var ok_r4: bool = GameRouter.start_level("r4_north_highlands", r4_id)
		await get_tree().process_frame
		var h4: LevelHost = active_container.get_child(0) as LevelHost
		if r4_id == "r4_04_ruby":
			_assert(ok_r4 and h4 != null and h4.active_biome.id == "yukon_river" and h4._portals_by_id.has("cave_a_in") and h4._portals_by_id.has("cave_a_vault_in"), "Ruby Yukon Run mounts yukon_river tailwind biome with complete cave portal quartet")
			var r4_in_p: CavePortal = h4._portals_by_id.get("cave_a_in", null) as CavePortal
			if r4_in_p != null:
				r4_in_p.warp_requested.emit(r4_in_p, r4_in_p.target_portal_id)
				await get_tree().create_timer(0.32).timeout
				_assert(h4._in_cavern and not h4.wolf.wind_enabled and AudioManager.current_track == AudioManager.Track.CAVERN, "Ruby Yukon cave warp disables tailwind and switches BGM to CAVERN")
		else:
			_assert(ok_r4 and h4 != null, "Reach 4 stage mounts cleanly: %s" % r4_id)
	var ok_r4_boss: bool = GameRouter.start_level("r4_north_highlands", "r4_05_bluff_boss")
	await get_tree().process_frame
	var h4_boss: LevelHost = active_container.get_child(0) as LevelHost
	var rimeantler: BossPolarBear = h4_boss.level_mount.get_child(0).get_node_or_null("BossPolarBear_1") as BossPolarBear if h4_boss != null else null
	_assert(ok_r4_boss and rimeantler != null and rimeantler.boss_name == "RIMEANTLER OF YUKON BLUFF" and rimeantler.max_hp == 7 and rimeantler.charge_speed * rimeantler.charge_max_duration >= 844.0 and h4_boss._boss_state == LevelHost.BossChamberState.DORMANT, "Reach 4 Boss mounts Rimeantler Bull Moose gauntlet stage (7 HP, DORMANT chamber)")

	# Reach 6 (South Route: Ghost Town Trail): all 5 bespoke stages + Ghost Timber + Shadowpaw (7 HP)
	for r6_id: String in ["r6_01_iditarod", "r6_02_flat", "r6_03_donlin", "r6_04_shageluk"]:
		var ok_r6: bool = GameRouter.start_level("r6_south_ghost", r6_id)
		await get_tree().process_frame
		var h6: LevelHost = active_container.get_child(0) as LevelHost
		if r6_id == "r6_01_iditarod":
			_assert(ok_r6 and h6 != null and h6.active_biome.id == "ghost_timber" and h6._has_cave_bounds and h6.ambient_particles.position.y > 300.0, "Iditarod Ghost mounts ghost_timber biome with upward embers and mine-shaft cave vault")
		else:
			_assert(ok_r6 and h6 != null, "Reach 6 stage mounts cleanly: %s" % r6_id)
	var ok_r6_boss: bool = GameRouter.start_level("r6_south_ghost", "r6_05_innoko_boss")
	await get_tree().process_frame
	var h6_boss: LevelHost = active_container.get_child(0) as LevelHost
	var shadowpaw: BossPolarBear = h6_boss.level_mount.get_child(0).get_node_or_null("BossPolarBear_1") as BossPolarBear if h6_boss != null else null
	_assert(ok_r6_boss and shadowpaw != null and shadowpaw.boss_name == "SHADOWPAW OF INNOKO" and shadowpaw.max_hp == 7 and shadowpaw.charge_speed * shadowpaw.charge_max_duration >= 844.0, "Reach 6 Boss mounts Shadowpaw (7 HP, wall-to-wall charge)")

	# Reach 1 Eagle River + Reaches 5, 7, 8, and 9 (All remaining 21 stages + 4 bosses + Nome Finale!)
	var ok_eagle: bool = GameRouter.start_level("r1_susitna", "r1_02_eagle_river")
	await get_tree().process_frame
	_assert(ok_eagle and active_container.get_child_count() == 1, "Reach 1 Stage 2 (Eagle River) mounts cleanly")

	for r5_id: String in ["r5_01_galena", "r5_02_bishop", "r5_03_nulato", "r5_04_koyukuk"]:
		var ok_r5: bool = GameRouter.start_level("r5_north_yukon", r5_id)
		await get_tree().process_frame
		_assert(ok_r5 and active_container.get_child_count() == 1, "Reach 5 stage mounts cleanly: %s" % r5_id)
	var ok_r5_b: bool = GameRouter.start_level("r5_north_yukon", "r5_05_north_kaltag")
	await get_tree().process_frame
	var h5_b: LevelHost = active_container.get_child(0) as LevelHost
	var glacierwing: BossPolarBear = h5_b.level_mount.get_child(0).get_node_or_null("BossPolarBear_1") as BossPolarBear if h5_b != null else null
	_assert(ok_r5_b and glacierwing != null and glacierwing.boss_name == "GLACIERWING OF NORTH KALTAG" and glacierwing.max_hp == 7 and glacierwing.charge_speed * glacierwing.charge_max_duration >= 844.0, "Reach 5 Boss mounts Glacierwing Gyrfalcon (7 HP, full-arena swoop)")

	for r7_id: String in ["r7_01_anvik", "r7_02_bonasila", "r7_03_grayling", "r7_04_eagle_island"]:
		var ok_r7: bool = GameRouter.start_level("r7_south_yukon", r7_id)
		await get_tree().process_frame
		_assert(ok_r7 and active_container.get_child_count() == 1, "Reach 7 stage mounts cleanly: %s" % r7_id)
	var ok_r7_b: bool = GameRouter.start_level("r7_south_yukon", "r7_05_south_kaltag")
	await get_tree().process_frame
	var h7_b: LevelHost = active_container.get_child(0) as LevelHost
	var timbermaw: BossPolarBear = h7_b.level_mount.get_child(0).get_node_or_null("BossPolarBear_1") as BossPolarBear if h7_b != null else null
	_assert(ok_r7_b and timbermaw != null and timbermaw.boss_name == "TIMBERMAW OF SOUTH KALTAG" and timbermaw.max_hp == 7 and timbermaw.charge_speed * timbermaw.charge_max_duration >= 844.0, "Reach 7 Boss mounts Timbermaw (7 HP, wall-to-wall charge)")

	for r8_id: String in ["r8_01_kaltag", "r8_02_portage", "r8_03_unalakleet", "r8_04_shaktoolik"]:
		var ok_r8: bool = GameRouter.start_level("r8_norton_sound", r8_id)
		await get_tree().process_frame
		var h8: LevelHost = active_container.get_child(0) as LevelHost
		if r8_id == "r8_03_unalakleet":
			_assert(ok_r8 and h8 != null and h8.active_biome.id == "bering_coast" and h8.wolf.wind_enabled, "Unalakleet mounts bering_coast biome with coastal gale active")
		else:
			_assert(ok_r8 and h8 != null, "Reach 8 stage mounts cleanly: %s" % r8_id)
	var ok_r8_b: bool = GameRouter.start_level("r8_norton_sound", "r8_05_koyuk")
	await get_tree().process_frame
	var h8_b: LevelHost = active_container.get_child(0) as LevelHost
	var tuskbreaker: BossPolarBear = h8_b.level_mount.get_child(0).get_node_or_null("BossPolarBear_1") as BossPolarBear if h8_b != null else null
	_assert(ok_r8_b and tuskbreaker != null and tuskbreaker.boss_name == "TUSKBREAKER OF KOYUK" and tuskbreaker.max_hp == 8 and tuskbreaker.charge_speed * tuskbreaker.charge_max_duration >= 844.0 and h8_b._boss_state == LevelHost.BossChamberState.DORMANT, "Reach 8 Boss mounts Tuskbreaker Walrus gauntlet stage (8 HP, DORMANT chamber)")

	for r9_id: String in ["r9_01_elim", "r9_02_golovin", "r9_03_white_mountain", "r9_04_safety"]:
		var ok_r9: bool = GameRouter.start_level("r9_bering_sprint", r9_id)
		await get_tree().process_frame
		_assert(ok_r9 and active_container.get_child_count() == 1, "Reach 9 stage mounts cleanly: %s" % r9_id)
	var ok_nome: bool = GameRouter.start_level("r9_bering_sprint", "r9_05_nome_depot")
	await get_tree().process_frame
	var h_nome: LevelHost = active_container.get_child(0) as LevelHost
	var whitefang: BossPolarBear = h_nome.level_mount.get_child(0).get_node_or_null("BossPolarBear_1") as BossPolarBear if h_nome != null else null
	_assert(ok_nome and whitefang != null and whitefang.boss_name == "WHITEFANG TITAN OF THE BERING" and whitefang.max_hp == 9 and whitefang.charge_speed * whitefang.charge_max_duration >= 844.0 and h_nome._boss_state == LevelHost.BossChamberState.DORMANT, "Reach 9 Finale mounts Whitefang Titan gauntlet stage (9 HP, DORMANT chamber)")
	GameRouter.complete_level(95000, 205)
	var outcome_heading: Label = h_nome.outcome_overlay.get_node("Center/Panel/VBox/HeadingLabel") as Label
	_assert(outcome_heading != null and outcome_heading.text == "SERUM DELIVERED TO NOME!", "Clearing Nome Serum Depot displays campaign finale victory banner")
	GameRouter.go_to_overworld()
	await get_tree().process_frame

	# Boss Gauntlet + Locked Chamber + Barrier + Checkpoint (Frostclaw's Den) full lifecycle verification!
	GameRouter.reset_run_stats()
	var started_boss: bool = GameRouter.start_level("r1_susitna", "r1_05_frostclaw_den")
	await get_tree().process_frame
	var host_boss: LevelHost = active_container.get_child(0) as LevelHost
	var boss_lvl: Node = host_boss.level_mount.get_child(0) if host_boss != null and host_boss.level_mount.get_child_count() > 0 else null
	var bear: BossPolarBear = boss_lvl.get_node_or_null("BossPolarBear_1") as BossPolarBear if boss_lvl != null else null
	var boss_candle: GoalCairn = boss_lvl.get_node_or_null("GoalCairn") as GoalCairn if boss_lvl != null else null
	var entry_gate: BossBarrier = boss_lvl.get_node_or_null("BossEntryGate") as BossBarrier if boss_lvl != null else null
	var exit_barrier: BossBarrier = boss_lvl.get_node_or_null("BossExitBarrier") as BossBarrier if boss_lvl != null else null
	_assert(started_boss and bear != null and entry_gate != null and exit_barrier != null, "Boss stage mounts 160x16 Frostclaw gauntlet with EntryGate and ExitBarrier")
	_assert(host_boss._main_bounds.size.x >= 156.0 * 32.0, "Boss stage spans >= 156 tiles (full approach trail + Boss Chamber + Candle Alcove)")
	_assert(host_boss._boss_state == LevelHost.BossChamberState.DORMANT and not bear.activated and not host_boss.boss_bar_panel.visible, "Boss starts DORMANT with hidden HP bar until Serenity enters Boss Chamber")
	_assert(not entry_gate.is_sealed and exit_barrier.is_sealed and not exit_barrier.bridge_deployed and exit_barrier.bridge_body.collision_layer == 0, "EntryGate starts OPEN and ExitBarrier starts SEALED with bridge undeployed")
	var all_barrier_art_ok: bool = true
	for th: int in [BossBarrier.Style.ICEFALL, BossBarrier.Style.ROCKSLIDE, BossBarrier.Style.PINE_TREE, BossBarrier.Style.PRESSURE_RIDGE]:
		if not ResourceLoader.exists(str(BossBarrier.WALL_TEX_PATHS[th])) or not ResourceLoader.exists(str(BossBarrier.BRIDGE_TEX_PATHS[th])):
			all_barrier_art_ok = false
	_assert(all_barrier_art_ok, "All 4 natural BossBarrier themes (Icefall, Rockslide, Pine Tree, Pressure Ridge) have wall & bridge HD PNGs")
	_assert(boss_candle != null and boss_candle.visible and boss_candle.is_locked(), "Waystation Candle stays VISIBLE behind BossBarrier while locked")

	# Dormant boss ignores FrostWave & contact before EntryGate is crossed
	bear.hit_by_frost_wave(1)
	_assert(bear.hp == 5 and bear.deflect_flash_timer <= 0.0, "Dormant boss ignores FrostWave before chamber entry")

	# Simulate scoring along the gauntlet & low remaining time (12s), then cross EntryGate to lock chamber & capture checkpoint
	GameRouter.award_score_at(GameRouter.POINTS_POWERUP, Vector2.ZERO, "powerup")
	host_boss._elapsed_sec = 288.0
	host_boss.elapsed_ms = 288000
	host_boss.remaining_time_sec = 12.0
	host_boss.wolf.global_position = Vector2(entry_gate.global_position.x + 40.0, entry_gate.global_position.y)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(host_boss._boss_state == LevelHost.BossChamberState.LOCKED and bear.activated and host_boss.boss_bar_panel.visible and entry_gate.is_sealed, "Crossing EntryGate seals rear gate, activates Frostclaw, and reveals Boss HP bar")
	_assert(GameRouter.has_checkpoint_for("r1_susitna", "r1_05_frostclaw_den"), "Entering Boss Chamber captures ephemeral boss-gate checkpoint")
	var cp_expected_ms: int = int(GameRouter.active_checkpoint.get("elapsed_ms", 0))

	# Test checkpoint respawn on life-loss: triggers death sequence cleanly, then rolls back mid-boss hit score & spawns at vestibule!
	GameRouter.award_score_at(150, Vector2.ZERO, "hit")
	_assert(GameRouter.total_score == 650, "Mid-boss hit raises total score to 650 before life loss")
	host_boss.wolf.hit_hazard(bear.global_position.x)
	_assert(host_boss._restarting_life and host_boss.wolf.is_dying and host_boss.wolf.velocity.y < -200.0, "Boss life-loss starts immediate death hop sequence instead of jarring instant snap")
	host_boss.finish_death_sequence_immediately()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().physics_frame
	host_boss = active_container.get_child(0) as LevelHost
	boss_lvl = host_boss.level_mount.get_child(0)
	bear = boss_lvl.get_node_or_null("BossPolarBear_1") as BossPolarBear
	boss_candle = boss_lvl.get_node_or_null("GoalCairn") as GoalCairn
	entry_gate = boss_lvl.get_node_or_null("BossEntryGate") as BossBarrier
	exit_barrier = boss_lvl.get_node_or_null("BossExitBarrier") as BossBarrier
	_assert(GameRouter.lives == 2 and GameRouter.total_score == 500 and host_boss.elapsed_ms >= cp_expected_ms and host_boss.elapsed_ms <= cp_expected_ms + 150, "Boss checkpoint respawn rolls back mid-boss hit score and preserves gauntlet elapsed_ms")
	_assert(host_boss.remaining_time_sec >= 89.0, "Boss checkpoint enforces persistent 90s fight clock floor across physics ticks (no time-up death loop)")
	_assert(host_boss.wolf.global_position.x < entry_gate.global_position.x and host_boss.wolf.global_position.x >= entry_gate.global_position.x - 64.0, "Boss checkpoint spawns Serenity calmly in the staging vestibule outside open EntryGate")
	_assert(host_boss.level_mount.get_node_or_null("CheckpointVestibuleWall") != null, "Boss checkpoint spawns anti-backtrack CheckpointVestibuleWall")

	# Re-enter Boss Chamber cleanly after checkpoint respawn and fight Frostclaw to defeat!
	host_boss.wolf.global_position = Vector2(entry_gate.global_position.x + 40.0, entry_gate.global_position.y)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(host_boss._boss_state == LevelHost.BossChamberState.LOCKED and bear.activated, "Re-entering Boss Chamber after checkpoint respawn locks chamber and activates Frostclaw")

	# Frostclaw wall-to-wall charge reach + glacial armor deflects Frost Waves until STUNNED (single clean punish per stun, no unfair stunned contact)
	_assert(BossPolarBear.CHARGE_SPEED * BossPolarBear.CHARGE_MAX_DURATION >= 812.0, "Frostclaw charge reach (%.0fpx) spans full 812px locked chamber" % (BossPolarBear.CHARGE_SPEED * BossPolarBear.CHARGE_MAX_DURATION))
	bear.state = BossPolarBear.State.PATROL
	bear.hit_by_frost_wave(1)
	_assert(bear.hp == 5 and bear.deflect_flash_timer > 0.0, "Frostclaw deflects Frost Waves during PATROL")
	bear.state = BossPolarBear.State.CHARGE
	bear.deflect_flash_timer = 0.0
	bear.hit_by_frost_wave(1)
	_assert(bear.hp == 5 and bear.deflect_flash_timer > 0.0, "Frostclaw deflects Frost Waves during CHARGE")
	bear.state = BossPolarBear.State.STUNNED
	bear.hurt_invuln_timer = 0.0
	host_boss.wolf.global_position = bear.global_position + Vector2(-24.0, 0.0)
	host_boss.wolf.velocity = Vector2.ZERO
	bear.handle_wolf_contact(host_boss.wolf)
	_assert(GameRouter.lives == 2 and not host_boss.wolf.is_controls_locked(), "Side contact with STUNNED Frostclaw never unfairly damages wolf")
	bear.hit_by_frost_wave(1)
	_assert(bear.hp == 4 and bear.state == BossPolarBear.State.PATROL, "Frostclaw takes 1 HP from Frost Wave while STUNNED and recovers cleanly to PATROL")

	var score_before_boss: int = GameRouter.total_score
	bear.hurt_invuln_timer = 0.0
	host_boss.wolf.global_position = bear.global_position + Vector2(0.0, -34.0)
	host_boss.wolf.velocity = Vector2(0.0, 180.0)
	bear.handle_wolf_contact(host_boss.wolf)
	for _f: int in range(8):
		await get_tree().physics_frame
	_assert(bear.hp == 3 and GameRouter.lives == 2 and not host_boss.wolf.is_controls_locked(), "Stomping Frostclaw deals 1 HP and bounces PUP safely with zero self-damage")

	for _hit: int in range(3):
		bear.hurt_invuln_timer = 0.0
		bear.take_damage(1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(not is_instance_valid(bear) and not exit_barrier.is_sealed and exit_barrier.bridge_deployed and exit_barrier.bridge_body.collision_layer == 1 and not entry_gate.is_sealed and entry_gate.bridge_body.collision_layer == 0 and not boss_candle.is_locked() and not host_boss.boss_bar_panel.visible, "Defeating Frostclaw collapses natural barrier into solid chasm bridge, keeps EntryGate bridge disabled, hides Boss bar, and unlocks Candle")
	# Confirm TileMapLayer beneath bridge center is genuinely open chasm AND Serenity stands solidly on the collapsed bridge!
	var chasm_cell: Vector2i = host_boss.active_tile_layer.local_to_map(host_boss.active_tile_layer.to_local(Vector2(exit_barrier.global_position.x + 112.0, exit_barrier.global_position.y + 16.0)))
	_assert(host_boss.active_tile_layer.get_cell_source_id(chasm_cell) == -1, "TileMapLayer beneath collapsed bridge is genuinely an open 6-tile chasm")
	host_boss.wolf.global_position = Vector2(exit_barrier.global_position.x + 112.0, exit_barrier.global_position.y - 6.0)
	host_boss.wolf.velocity = Vector2.ZERO
	host_boss.wolf.reset_physics_interpolation()
	for _bf: int in range(10):
		await get_tree().physics_frame
	_assert(host_boss.wolf.is_on_floor() and absf(host_boss.wolf.global_position.y - exit_barrier.global_position.y) <= 4.0, "Serenity stands solidly on collapsed natural chasm bridge without falling")
	_assert(GameRouter.total_score >= score_before_boss + GameRouter.POINTS_BOSS, "Defeating Frostclaw awards boss score bonus")

	# Pause-menu full restart clears ephemeral checkpoint
	GameRouter.set_boss_checkpoint(Vector2(100.0, 448.0), 10000, 200.0)
	GameRouter.restart_level(false)
	await get_tree().process_frame
	_assert(GameRouter.active_checkpoint.is_empty(), "Full Pause Restart clears ephemeral boss checkpoint")

	# Instant downgrade flash + expressive 1.65s death hop & ready-banner sequence (zero freeze lag AND zero jarring snap reset!)
	GameRouter.reset_run_stats()
	GameRouter.start_level("r1_susitna", "r1_01_anchorage")
	await get_tree().process_frame
	var hit_host: LevelHost = active_container.get_child(0) as LevelHost
	hit_host.wolf.collect_powerup(GameRouter.PowerupKind.GROW)
	hit_host.wolf.hit_hazard(hit_host.wolf.global_position.x + 20.0)
	_assert(hit_host.wolf.hurt_flash_timer > 0.0 and hit_host.wolf.visual.visible, "Downgrade triggers instant frame-0 impact flash with visible sprite")
	hit_host.wolf.invuln_timer = 0.0
	var host_before_life_loss: Node = active_container.get_child(0)
	hit_host.wolf.hit_hazard(hit_host.wolf.global_position.x + 20.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(GameRouter.lives == 2 and hit_host._restarting_life and hit_host.wolf.is_dying and hit_host.wolf.collision_layer == 0 and active_container.get_child(0) == host_before_life_loss, "Life-loss hit plays frame-0 death hop and holds stage for player beat instead of jarring instant snap")
	hit_host._death_timer = LevelHost.DEATH_BANNER_DELAY + 0.15
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(hit_host._death_banner_panel != null and hit_host._death_banner_panel.visible and hit_host._death_lives_label.text.contains("x2"), "Death sequence displays SERENITY x2 ready banner after initial death hop")
	hit_host._death_timer = LevelHost.DEATH_SEQUENCE_DURATION
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	_assert(active_container.get_child(0) != host_before_life_loss, "Death sequence restarts cleanly into fresh stage once 1.65s ready beat completes")

	# Anti-farming score rollback check on restart_level() & mid-stage abort to Overworld
	GameRouter.reset_run_stats()
	GameRouter.start_level("r1_susitna", "r1_01_anchorage")
	await get_tree().process_frame
	GameRouter.award_score_at(GameRouter.POINTS_POWERUP, Vector2.ZERO, "powerup")
	_assert(GameRouter.total_score == 500, "Stage score adds +500 immediately")
	GameRouter.restart_level()
	await get_tree().process_frame
	_assert(GameRouter.total_score == 0 and GameRouter.stage_score == 0, "restart_level() rolls back uncommitted stage score (prevents score farming)")
	GameRouter.award_score_at(GameRouter.POINTS_POWERUP, Vector2.ZERO, "powerup")
	GameRouter.go_to_overworld()
	await get_tree().process_frame
	_assert(GameRouter.total_score == 0 and GameRouter.stage_score == 0, "Aborting to Overworld rolls back uncommitted stage score")

	# Complete Anchorage & verify scoring + unlock progression + WIP node safety
	GameRouter.reset_run_stats()
	GameRouter.start_level("r1_susitna", "r1_01_anchorage")
	await get_tree().process_frame
	GameRouter.award_score_at(GameRouter.POINTS_POWERUP, Vector2.ZERO, "powerup")
	GameRouter.award_score_at(GameRouter.POINTS_SNOW_MITE, Vector2.ZERO, "enemy")
	GameRouter.complete_level(80000, 220)
	_assert(GameRouter.last_time_bonus == 2200 and GameRouter.last_stage_total_score == 2800, "Stage clear tallies powerups (500) + enemy (100) + 220s time bonus (2200) = 2800")
	_assert(get_tree().paused and SaveManager.is_node_cleared("r1_01_anchorage"), "Completing Anchorage commits clear to SaveManager")
	_assert(SaveManager.get_best_score("r1_01_anchorage") == 2800, "Completing Anchorage persists stage best_score")
	_assert(SaveManager.is_node_unlocked("r1_susitna", "r1_02_eagle_river"), "Completing Anchorage unlocks Eagle River")

	GameRouter.go_to_overworld()
	await get_tree().process_frame
	_assert(not get_tree().paused and active_container.get_child_count() == 1, "Returning to Overworld unpauses cleanly")
	var bad_start: bool = GameRouter.start_level("r1_susitna", "does_not_exist")
	await get_tree().process_frame
	_assert(not bad_start and GameRouter.app_state == GameRouter.AppState.OVERWORLD, "Invalid level falls back gracefully to Overworld")

	remove_child(game_root)
	game_root.free()
	await get_tree().process_frame
	_cleanup_user_file(test_save_path)
	SaveManager.load_save(orig_save_path)


func _cleanup_user_file(user_path: String) -> void:
	var abs_p: String = ProjectSettings.globalize_path(user_path)
	if FileAccess.file_exists(user_path):
		DirAccess.remove_absolute(abs_p)
