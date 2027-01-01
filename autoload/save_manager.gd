extends Node

signal save_loaded()

const SCHEMA_VERSION: int = 1

var save_path: String = "user://save.json"
var last_world: String = "r1_susitna"
var last_node: String = "r1_01_anchorage"
var cleared_nodes: Array[String] = []
var best_times_ms: Dictionary = {} # node_id -> int
var best_scores: Dictionary = {} # node_id -> int
var high_score: int = 0
var muted: bool = false
var recovered_from_corruption: bool = false


func _ready() -> void:
	load_save()


func reset_to_defaults() -> void:
	last_world = GameCatalog.get_default_world_id()
	if last_world.is_empty():
		last_world = "r1_susitna"
	last_node = GameCatalog.get_first_node_id(last_world)
	if last_node.is_empty():
		last_node = "r1_01_anchorage"
	cleared_nodes.clear()
	best_times_ms.clear()
	best_scores.clear()
	high_score = 0
	muted = false


func load_save(path_override: String = "") -> bool:
	if not path_override.is_empty():
		save_path = path_override
	recovered_from_corruption = false
	reset_to_defaults()

	if not FileAccess.file_exists(save_path):
		# Recover from backup if primary save is missing after an interrupted write
		var bak_path: String = save_path + ".bak"
		if FileAccess.file_exists(bak_path):
			var abs_bak: String = ProjectSettings.globalize_path(bak_path)
			var abs_dst: String = ProjectSettings.globalize_path(save_path)
			if DirAccess.rename_absolute(abs_bak, abs_dst) != OK:
				push_warning("SaveManager: failed to restore backup %s" % bak_path)
				save_loaded.emit()
				return false
		else:
			save_loaded.emit()
			return true

	var raw_text: String = FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		_quarantine_corrupt_save("Corrupt JSON root in %s" % save_path)
		save_loaded.emit()
		return false

	var data: Dictionary = parsed as Dictionary
	if int(data.get("schema_version", 0)) != SCHEMA_VERSION:
		_quarantine_corrupt_save("Unsupported save schema_version in %s" % save_path)
		save_loaded.emit()
		return false

	var loaded_world: String = str(data.get("last_world", last_world))
	var loaded_node: String = str(data.get("last_node", last_node))
	if GameCatalog.is_loaded:
		if not GameCatalog.get_world(loaded_world).is_empty():
			last_world = loaded_world
		if not GameCatalog.get_node_def(last_world, loaded_node).is_empty():
			last_node = loaded_node
		else:
			last_node = GameCatalog.get_first_node_id(last_world)
	else:
		last_world = loaded_world
		last_node = loaded_node

	var cleared_variant: Variant = data.get("cleared_nodes", [])
	if typeof(cleared_variant) == TYPE_ARRAY:
		var seen: Dictionary = {}
		for item: Variant in (cleared_variant as Array):
			var slug: String = str(item)
			if not slug.is_empty() and not seen.has(slug):
				seen[slug] = true
				cleared_nodes.append(slug)

	var times_variant: Variant = data.get("best_times_ms", {})
	if typeof(times_variant) == TYPE_DICTIONARY:
		for key_variant: Variant in (times_variant as Dictionary).keys():
			var slug: String = str(key_variant)
			var raw_ms: Variant = (times_variant as Dictionary)[key_variant]
			if typeof(raw_ms) != TYPE_INT and typeof(raw_ms) != TYPE_FLOAT:
				continue
			var ms: int = int(raw_ms)
			if not slug.is_empty() and ms >= 0:
				best_times_ms[slug] = ms

	var scores_variant: Variant = data.get("best_scores", {})
	if typeof(scores_variant) == TYPE_DICTIONARY:
		for key_variant: Variant in (scores_variant as Dictionary).keys():
			var slug: String = str(key_variant)
			var raw_sc: Variant = (scores_variant as Dictionary)[key_variant]
			if typeof(raw_sc) != TYPE_INT and typeof(raw_sc) != TYPE_FLOAT:
				continue
			var sc: int = int(raw_sc)
			if not slug.is_empty() and sc >= 0:
				best_scores[slug] = sc

	var raw_hi: Variant = data.get("high_score", 0)
	if typeof(raw_hi) == TYPE_INT or typeof(raw_hi) == TYPE_FLOAT:
		high_score = maxi(0, int(raw_hi))

	var raw_muted: Variant = data.get("muted", false)
	if typeof(raw_muted) == TYPE_BOOL:
		muted = raw_muted as bool

	save_loaded.emit()
	return true


func _quarantine_corrupt_save(reason: String) -> void:
	push_warning("SaveManager: %s — resetting to defaults." % reason)
	recovered_from_corruption = true
	var abs_src: String = ProjectSettings.globalize_path(save_path)
	var bak_user_path: String = save_path + ".corrupt"
	if FileAccess.file_exists(bak_user_path):
		bak_user_path = "%s.%d.corrupt" % [save_path, Time.get_unix_time_from_system()]
	var abs_bak: String = ProjectSettings.globalize_path(bak_user_path)
	if FileAccess.file_exists(save_path):
		var err: Error = DirAccess.rename_absolute(abs_src, abs_bak)
		if err != OK:
			push_error("SaveManager: failed to quarantine corrupt save %s -> %s (err=%d)" % [abs_src, abs_bak, err])
	reset_to_defaults()


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"last_world": last_world,
		"last_node": last_node,
		"cleared_nodes": cleared_nodes.duplicate(),
		"best_times_ms": best_times_ms.duplicate(),
		"best_scores": best_scores.duplicate(),
		"high_score": high_score,
		"muted": muted,
	}


func write_save() -> bool:
	var tmp_path: String = save_path + ".tmp"
	var bak_path: String = save_path + ".bak"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: failed to open temp save file %s (err=%d)" % [tmp_path, FileAccess.get_open_error()])
		return false

	var payload: String = JSON.stringify(to_dict(), "  ")
	file.store_string(payload)
	var write_err: Error = file.get_error()
	file.flush()
	var flush_err: Error = file.get_error()
	file.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_target: String = ProjectSettings.globalize_path(save_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)

	if write_err != OK or flush_err != OK:
		push_error("SaveManager: write/flush error on %s (write=%d, flush=%d)" % [tmp_path, write_err, flush_err])
		DirAccess.remove_absolute(abs_tmp)
		return false

	# First try direct atomic rename (works on POSIX & modern Windows NTFS when unlocked)
	var rename_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if rename_err != OK and FileAccess.file_exists(save_path):
		# Safe backup-then-swap fallback: never delete save.json without moving it to .bak first!
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		var bak_err: Error = DirAccess.rename_absolute(abs_target, abs_bak)
		if bak_err == OK:
			rename_err = DirAccess.rename_absolute(abs_tmp, abs_target)
			if rename_err == OK:
				DirAccess.remove_absolute(abs_bak)
			else:
				# Restore original save from .bak so no data is ever lost
				DirAccess.rename_absolute(abs_bak, abs_target)

	if rename_err != OK:
		push_error("SaveManager: atomic rename failed from %s to %s (err=%d)" % [abs_tmp, abs_target, rename_err])
		if FileAccess.file_exists(save_path):
			DirAccess.remove_absolute(abs_tmp)
		return false
	return true


func record_level_clear(world_id: String, node_id: String, elapsed_ms: int, stage_total_score: int = 0, run_score: int = 0) -> bool:
	last_world = world_id
	last_node = node_id
	if not cleared_nodes.has(node_id):
		cleared_nodes.append(node_id)
	var clamped_ms: int = maxi(0, elapsed_ms)
	if not best_times_ms.has(node_id) or clamped_ms < int(best_times_ms[node_id]):
		best_times_ms[node_id] = clamped_ms
	var clamped_stage_score: int = maxi(0, stage_total_score)
	if not best_scores.has(node_id) or clamped_stage_score > int(best_scores[node_id]):
		best_scores[node_id] = clamped_stage_score
	var clamped_run: int = maxi(clamped_stage_score, run_score)
	if clamped_run > high_score:
		high_score = clamped_run
	return write_save()


func get_best_score(node_id: String) -> int:
	if not best_scores.has(node_id):
		return 0
	return int(best_scores[node_id])


func set_last_location(world_id: String, node_id: String) -> void:
	last_world = world_id
	last_node = node_id


func is_node_cleared(node_id: String) -> bool:
	return cleared_nodes.has(node_id)


func get_best_time_ms(node_id: String) -> int:
	if not best_times_ms.has(node_id):
		return -1
	return int(best_times_ms[node_id])


## Pure unlock derivation — never persisted!
## Supports BOTH `unlock_requires` (AND: all listed nodes cleared) and
## `unlock_any_of` (OR: at least one listed node cleared — used for Kaltag North/South convergence!).
static func is_requirement_met(entry: Dictionary, cleared_list: Array[String]) -> bool:
	var reqs: Array = entry.get("unlock_requires", []) as Array
	for req_variant: Variant in reqs:
		if not cleared_list.has(str(req_variant)):
			return false
	var any_of: Array = entry.get("unlock_any_of", []) as Array
	if not any_of.is_empty():
		var matched: bool = false
		for opt_variant: Variant in any_of:
			if cleared_list.has(str(opt_variant)):
				matched = true
				break
		if not matched:
			return false
	return true


static func is_edge_unlocked(edge: Dictionary, cleared_list: Array[String]) -> bool:
	return is_requirement_met(edge, cleared_list)


static func is_reach_unlocked(reach: Dictionary, cleared_list: Array[String]) -> bool:
	return is_requirement_met(reach, cleared_list)


static func compute_unlocked_nodes(world: Dictionary, cleared_list: Array[String]) -> Dictionary:
	var unlocked: Dictionary = {}
	var nodes: Array = world.get("nodes", []) as Array
	if nodes.is_empty():
		return unlocked

	if not is_reach_unlocked(world, cleared_list):
		return unlocked

	# First node in an unlocked Reach is always unlocked as the entry point.
	var start_id: String = str((nodes[0] as Dictionary).get("id", ""))
	if not start_id.is_empty():
		unlocked[start_id] = true

	# Any previously cleared node stays unlocked even if graph rules evolve.
	for node_variant: Variant in nodes:
		var nid: String = str((node_variant as Dictionary).get("id", ""))
		if cleared_list.has(nid):
			unlocked[nid] = true

	# BFS across edges whose unlock_requires AND unlock_any_of are satisfied.
	var edges: Array = world.get("edges", []) as Array
	var changed: bool = true
	while changed:
		changed = false
		for edge_variant: Variant in edges:
			var edge: Dictionary = edge_variant as Dictionary
			if not is_edge_unlocked(edge, cleared_list):
				continue
			var from_id: String = str(edge.get("from", ""))
			var to_id: String = str(edge.get("to", ""))
			if unlocked.has(from_id) and not unlocked.has(to_id):
				unlocked[to_id] = true
				changed = true
			elif unlocked.has(to_id) and not unlocked.has(from_id):
				unlocked[from_id] = true
				changed = true

	return unlocked


func is_node_unlocked(world_id: String, node_id: String) -> bool:
	var world: Dictionary = GameCatalog.get_world(world_id)
	if world.is_empty():
		return false
	var unlocked_map: Dictionary = compute_unlocked_nodes(world, cleared_nodes)
	return unlocked_map.has(node_id)
