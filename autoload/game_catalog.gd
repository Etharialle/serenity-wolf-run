extends Node

const OVERWORLD_PATH: String = "res://data/overworld.json"
const VALID_DIRS: Array[String] = ["up", "down", "left", "right"]

var worlds_by_id: Dictionary = {} # Reach ID -> Reach Dict (kept name for compatibility)
var world_order: Array[String] = []
var biomes_by_path: Dictionary = {}
var all_node_ids: Dictionary = {} # global node_id -> reach_id
var boot_errors: Array[String] = []
var is_loaded: bool = false


func _ready() -> void:
	load_catalog(OVERWORLD_PATH, true)


func load_catalog(path: String = OVERWORLD_PATH, check_resources: bool = true) -> bool:
	worlds_by_id.clear()
	world_order.clear()
	biomes_by_path.clear()
	all_node_ids.clear()
	boot_errors.clear()
	is_loaded = false

	if not FileAccess.file_exists(path):
		boot_errors.append("Missing overworld catalog: %s" % path)
		push_error(boot_errors[-1])
		return false

	var raw_text: String = FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw_text)
	if typeof(parsed) != TYPE_DICTIONARY:
		boot_errors.append("Invalid JSON root in overworld catalog: %s" % path)
		push_error(boot_errors[-1])
		return false

	var errors: Array[String] = validate_graph_data(parsed as Dictionary, check_resources)
	if not errors.is_empty():
		boot_errors = errors
		for err: String in errors:
			push_error("GameCatalog validation error: %s" % err)
		return false

	var data: Dictionary = parsed as Dictionary
	var reaches: Array = _extract_reaches_array(data)
	for reach_variant: Variant in reaches:
		var reach_dict: Dictionary = reach_variant as Dictionary
		var reach_id: String = str(reach_dict["id"])
		worlds_by_id[reach_id] = reach_dict
		world_order.append(reach_id)

		for node_variant: Variant in (reach_dict["nodes"] as Array):
			var node_dict: Dictionary = node_variant as Dictionary
			all_node_ids[str(node_dict["id"])] = reach_id

		if check_resources:
			var biome_path: String = str(reach_dict["biome_path"])
			_cache_biome(biome_path)
			for node_variant: Variant in (reach_dict["nodes"] as Array):
				var node_dict: Dictionary = node_variant as Dictionary
				var override_val: Variant = node_dict.get("biome_override", null)
				if typeof(override_val) == TYPE_STRING and not str(override_val).is_empty():
					_cache_biome(str(override_val))

	is_loaded = true
	return true


static func _extract_reaches_array(data: Dictionary) -> Array:
	var r: Variant = data.get("reaches", null)
	if typeof(r) == TYPE_ARRAY:
		return r as Array
	var w: Variant = data.get("worlds", null)
	if typeof(w) == TYPE_ARRAY:
		return w as Array
	return []


func validate_graph_data(data: Dictionary, check_resources: bool = false) -> Array[String]:
	var errors: Array[String] = []
	var schema_ver: int = int(data.get("schema_version", 0))
	if schema_ver != 1:
		errors.append("Unsupported schema_version: %d" % schema_ver)

	var reaches: Array = _extract_reaches_array(data)
	if reaches.is_empty():
		errors.append("Catalog must contain a non-empty 'reaches' or 'worlds' array.")
		return errors

	# First pass: collect global reach IDs and global node IDs (supports cross-Reach unlocks & gates!)
	var seen_reaches: Dictionary = {}
	var global_nodes: Dictionary = {}
	for reach_variant: Variant in reaches:
		if typeof(reach_variant) != TYPE_DICTIONARY:
			errors.append("Reach entry must be a Dictionary.")
			continue
		var reach: Dictionary = reach_variant as Dictionary
		var reach_id: String = str(reach.get("id", ""))
		if reach_id.is_empty():
			errors.append("Reach entry missing non-empty 'id'.")
			continue
		if seen_reaches.has(reach_id):
			errors.append("Duplicate reach id: %s" % reach_id)
		seen_reaches[reach_id] = true
		var nodes_v: Variant = reach.get("nodes", null)
		if typeof(nodes_v) == TYPE_ARRAY:
			for nv: Variant in (nodes_v as Array):
				if typeof(nv) == TYPE_DICTIONARY:
					var nid: String = str((nv as Dictionary).get("id", ""))
					if not nid.is_empty():
						if global_nodes.has(nid):
							errors.append("Duplicate global node id '%s'." % nid)
						global_nodes[nid] = reach_id

	# Second pass: validate per-reach structure, resources, edges, gates, and unlock refs
	for reach_variant: Variant in reaches:
		if typeof(reach_variant) != TYPE_DICTIONARY:
			continue
		var reach: Dictionary = reach_variant as Dictionary
		var reach_id: String = str(reach.get("id", ""))
		if reach_id.is_empty():
			continue

		var biome_path: String = str(reach.get("biome_path", ""))
		if biome_path.is_empty():
			errors.append("Reach '%s' missing 'biome_path'." % reach_id)
		elif check_resources and not ResourceLoader.exists(biome_path):
			errors.append("Reach '%s' references missing biome resource: %s" % [reach_id, biome_path])

		var nodes_variant: Variant = reach.get("nodes", null)
		if typeof(nodes_variant) != TYPE_ARRAY or (nodes_variant as Array).is_empty():
			errors.append("Reach '%s' must contain at least one node." % reach_id)
			continue

		var local_node_ids: Dictionary = {}
		for node_variant: Variant in (nodes_variant as Array):
			if typeof(node_variant) != TYPE_DICTIONARY:
				errors.append("Reach '%s' has non-Dictionary node." % reach_id)
				continue
			var node_dict: Dictionary = node_variant as Dictionary
			var node_id: String = str(node_dict.get("id", ""))
			if node_id.is_empty():
				errors.append("Reach '%s' has node with empty 'id'." % reach_id)
				continue
			local_node_ids[node_id] = true

			var pos_val: Variant = node_dict.get("pos", null)
			if typeof(pos_val) != TYPE_ARRAY or (pos_val as Array).size() != 2:
				errors.append("Node '%s' must have a 2-element 'pos' array." % node_id)

			var node_kind: String = str(node_dict.get("kind", "level"))
			var is_wip: bool = bool(node_dict.get("wip", false))
			var level_scene_val: Variant = node_dict.get("level_scene", null)
			var level_scene: String = str(level_scene_val) if typeof(level_scene_val) == TYPE_STRING else ""

			if node_kind == "gate":
				var target_reach: String = str(node_dict.get("target_reach", ""))
				var target_node: String = str(node_dict.get("target_node", ""))
				if not seen_reaches.has(target_reach):
					errors.append("Gate node '%s' references unknown target_reach '%s'." % [node_id, target_reach])
				if str(global_nodes.get(target_node, "")) != target_reach:
					errors.append("Gate node '%s' target_node '%s' does not belong to target_reach '%s'." % [node_id, target_node, target_reach])
			elif (node_kind == "level" or node_kind == "boss") and not is_wip:
				if level_scene.is_empty():
					errors.append("Playable stage node '%s' missing 'level_scene'." % node_id)
				elif check_resources and not ResourceLoader.exists(level_scene):
					errors.append("Stage node '%s' references missing scene: %s" % [node_id, level_scene])

			var override_val: Variant = node_dict.get("biome_override", null)
			if typeof(override_val) == TYPE_STRING and not str(override_val).is_empty():
				if check_resources and not ResourceLoader.exists(str(override_val)):
					errors.append("Node '%s' references missing biome_override: %s" % [node_id, str(override_val)])

		var edges_variant: Variant = reach.get("edges", [])
		if typeof(edges_variant) != TYPE_ARRAY:
			errors.append("Reach '%s' edges must be an Array." % reach_id)
			continue

		var used_dirs: Dictionary = {}
		for edge_variant: Variant in (edges_variant as Array):
			if typeof(edge_variant) != TYPE_DICTIONARY:
				errors.append("Reach '%s' contains non-Dictionary edge." % reach_id)
				continue
			var edge: Dictionary = edge_variant as Dictionary
			var from_id: String = str(edge.get("from", ""))
			var to_id: String = str(edge.get("to", ""))
			var dir_ft: String = str(edge.get("dir_from_to", ""))
			var dir_tf: String = str(edge.get("dir_to_from", ""))

			if not local_node_ids.has(from_id):
				errors.append("Edge references unknown 'from' node: %s" % from_id)
			if not local_node_ids.has(to_id):
				errors.append("Edge references unknown 'to' node: %s" % to_id)
			if from_id == to_id and not from_id.is_empty():
				errors.append("Self-loop edge not allowed on node: %s" % from_id)
			if not VALID_DIRS.has(dir_ft):
				errors.append("Invalid dir_from_to '%s' on edge %s->%s" % [dir_ft, from_id, to_id])
			if not VALID_DIRS.has(dir_tf):
				errors.append("Invalid dir_to_from '%s' on edge %s->%s" % [dir_tf, from_id, to_id])

			if local_node_ids.has(from_id) and VALID_DIRS.has(dir_ft):
				var from_dirs: Dictionary = used_dirs.get(from_id, {}) as Dictionary
				if from_dirs.has(dir_ft):
					errors.append("Duplicate outgoing direction '%s' on node '%s'." % [dir_ft, from_id])
				from_dirs[dir_ft] = true
				used_dirs[from_id] = from_dirs

			if local_node_ids.has(to_id) and VALID_DIRS.has(dir_tf):
				var to_dirs: Dictionary = used_dirs.get(to_id, {}) as Dictionary
				if to_dirs.has(dir_tf):
					errors.append("Duplicate outgoing direction '%s' on node '%s'." % [dir_tf, to_id])
				to_dirs[dir_tf] = true
				used_dirs[to_id] = to_dirs

			for req_field: String in ["unlock_requires", "unlock_any_of"]:
				var req_variant: Variant = edge.get(req_field, [])
				if typeof(req_variant) != TYPE_ARRAY:
					errors.append("Edge %s->%s %s must be an Array." % [from_id, to_id, req_field])
				else:
					for req_item: Variant in (req_variant as Array):
						var req_id: String = str(req_item)
						if not global_nodes.has(req_id):
							errors.append("Edge %s->%s %s unknown node '%s'." % [from_id, to_id, req_field, req_id])

		# Validate reach-level unlock requirements if present
		for r_field: String in ["unlock_requires", "unlock_any_of"]:
			var r_req: Variant = reach.get(r_field, [])
			if typeof(r_req) == TYPE_ARRAY:
				for item: Variant in (r_req as Array):
					if not global_nodes.has(str(item)):
						errors.append("Reach '%s' %s references unknown node '%s'." % [reach_id, r_field, str(item)])

	return errors


func _cache_biome(biome_path: String) -> BiomeConfig:
	if biomes_by_path.has(biome_path):
		return biomes_by_path[biome_path] as BiomeConfig
	if not ResourceLoader.exists(biome_path):
		return null
	var res: Resource = ResourceLoader.load(biome_path)
	if res is BiomeConfig:
		biomes_by_path[biome_path] = res
		return res as BiomeConfig
	return null


func get_default_world_id() -> String:
	if world_order.is_empty():
		return ""
	return world_order[0]


func get_reach(reach_id: String) -> Dictionary:
	return get_world(reach_id)


func get_world(world_id: String) -> Dictionary:
	return worlds_by_id.get(world_id, {}) as Dictionary


func get_first_node_id(world_id: String) -> String:
	var world: Dictionary = get_world(world_id)
	if world.is_empty():
		return ""
	var nodes: Array = world.get("nodes", []) as Array
	if nodes.is_empty():
		return ""
	return str((nodes[0] as Dictionary).get("id", ""))


func get_node_def(world_id: String, node_id: String) -> Dictionary:
	var world: Dictionary = get_world(world_id)
	if world.is_empty():
		return {}
	for node_variant: Variant in (world.get("nodes", []) as Array):
		var node_dict: Dictionary = node_variant as Dictionary
		if str(node_dict.get("id", "")) == node_id:
			return node_dict
	return {}


func get_neighbor_edge_in_dir(world_id: String, node_id: String, direction: String) -> Dictionary:
	var world: Dictionary = get_world(world_id)
	if world.is_empty():
		return {}
	for edge_variant: Variant in (world.get("edges", []) as Array):
		var edge: Dictionary = edge_variant as Dictionary
		if str(edge.get("from", "")) == node_id and str(edge.get("dir_from_to", "")) == direction:
			return {
				"target_id": str(edge.get("to", "")),
				"edge": edge,
			}
		if str(edge.get("to", "")) == node_id and str(edge.get("dir_to_from", "")) == direction:
			return {
				"target_id": str(edge.get("from", "")),
				"edge": edge,
			}
	return {}


func resolve_biome_path(world_id: String, node_id: String) -> String:
	var world: Dictionary = get_world(world_id)
	if world.is_empty():
		return ""
	var node_def: Dictionary = get_node_def(world_id, node_id)
	var override_val: Variant = node_def.get("biome_override", null)
	if typeof(override_val) == TYPE_STRING and not str(override_val).is_empty():
		return str(override_val)
	return str(world.get("biome_path", ""))


func get_biome(biome_path: String) -> BiomeConfig:
	if biome_path.is_empty():
		return null
	return _cache_biome(biome_path)
