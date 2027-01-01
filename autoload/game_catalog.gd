extends Node

const OVERWORLD_PATH: String = "res://data/overworld.json"
const VALID_DIRS: Array[String] = ["up", "down", "left", "right"]

var worlds_by_id: Dictionary = {}
var world_order: Array[String] = []
var biomes_by_path: Dictionary = {}
var boot_errors: Array[String] = []
var is_loaded: bool = false


func _ready() -> void:
	load_catalog(OVERWORLD_PATH, true)


func load_catalog(path: String = OVERWORLD_PATH, check_resources: bool = true) -> bool:
	worlds_by_id.clear()
	world_order.clear()
	biomes_by_path.clear()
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
	var worlds: Array = data["worlds"] as Array
	for world_variant: Variant in worlds:
		var world_dict: Dictionary = world_variant as Dictionary
		var world_id: String = str(world_dict["id"])
		worlds_by_id[world_id] = world_dict
		world_order.append(world_id)

		if check_resources:
			var biome_path: String = str(world_dict["biome_path"])
			_cache_biome(biome_path)
			var nodes: Array = world_dict["nodes"] as Array
			for node_variant: Variant in nodes:
				var node_dict: Dictionary = node_variant as Dictionary
				var override_val: Variant = node_dict.get("biome_override", null)
				if typeof(override_val) == TYPE_STRING and not str(override_val).is_empty():
					_cache_biome(str(override_val))

	is_loaded = true
	return true


func validate_graph_data(data: Dictionary, check_resources: bool = false) -> Array[String]:
	var errors: Array[String] = []
	var schema_ver: int = int(data.get("schema_version", 0))
	if schema_ver != 1:
		errors.append("Unsupported schema_version: %d" % schema_ver)

	var worlds_variant: Variant = data.get("worlds", null)
	if typeof(worlds_variant) != TYPE_ARRAY or (worlds_variant as Array).is_empty():
		errors.append("Catalog must contain a non-empty 'worlds' array.")
		return errors

	var seen_worlds: Dictionary = {}
	for world_variant: Variant in (worlds_variant as Array):
		if typeof(world_variant) != TYPE_DICTIONARY:
			errors.append("World entry must be a Dictionary.")
			continue
		var world: Dictionary = world_variant as Dictionary
		var world_id: String = str(world.get("id", ""))
		if world_id.is_empty():
			errors.append("World entry missing non-empty 'id'.")
			continue
		if seen_worlds.has(world_id):
			errors.append("Duplicate world id: %s" % world_id)
		seen_worlds[world_id] = true

		var biome_path: String = str(world.get("biome_path", ""))
		if biome_path.is_empty():
			errors.append("World '%s' missing 'biome_path'." % world_id)
		elif check_resources and not ResourceLoader.exists(biome_path):
			errors.append("World '%s' references missing biome resource: %s" % [world_id, biome_path])

		var nodes_variant: Variant = world.get("nodes", null)
		if typeof(nodes_variant) != TYPE_ARRAY or (nodes_variant as Array).is_empty():
			errors.append("World '%s' must contain at least one node." % world_id)
			continue

		var node_ids: Dictionary = {}
		for node_variant: Variant in (nodes_variant as Array):
			if typeof(node_variant) != TYPE_DICTIONARY:
				errors.append("World '%s' has non-Dictionary node." % world_id)
				continue
			var node_dict: Dictionary = node_variant as Dictionary
			var node_id: String = str(node_dict.get("id", ""))
			if node_id.is_empty():
				errors.append("World '%s' has node with empty 'id'." % world_id)
				continue
			if node_ids.has(node_id):
				errors.append("World '%s' has duplicate node id: %s" % [world_id, node_id])
			node_ids[node_id] = true

			var pos_val: Variant = node_dict.get("pos", null)
			if typeof(pos_val) != TYPE_ARRAY or (pos_val as Array).size() != 2:
				errors.append("Node '%s' must have a 2-element 'pos' array." % node_id)

			var level_scene: String = str(node_dict.get("level_scene", ""))
			var node_kind: String = str(node_dict.get("kind", "level"))
			if node_kind == "level" or node_kind == "boss":
				if level_scene.is_empty():
					errors.append("Stage node '%s' missing 'level_scene'." % node_id)
				elif check_resources and not ResourceLoader.exists(level_scene):
					errors.append("Stage node '%s' references missing scene: %s" % [node_id, level_scene])

			var override_val: Variant = node_dict.get("biome_override", null)
			if typeof(override_val) == TYPE_STRING and not str(override_val).is_empty():
				if check_resources and not ResourceLoader.exists(str(override_val)):
					errors.append("Node '%s' references missing biome_override: %s" % [node_id, str(override_val)])

		var edges_variant: Variant = world.get("edges", [])
		if typeof(edges_variant) != TYPE_ARRAY:
			errors.append("World '%s' edges must be an Array." % world_id)
			continue

		var used_dirs: Dictionary = {} # node_id -> Dictionary[dir -> true]
		for edge_variant: Variant in (edges_variant as Array):
			if typeof(edge_variant) != TYPE_DICTIONARY:
				errors.append("World '%s' contains non-Dictionary edge." % world_id)
				continue
			var edge: Dictionary = edge_variant as Dictionary
			var from_id: String = str(edge.get("from", ""))
			var to_id: String = str(edge.get("to", ""))
			var dir_ft: String = str(edge.get("dir_from_to", ""))
			var dir_tf: String = str(edge.get("dir_to_from", ""))

			if not node_ids.has(from_id):
				errors.append("Edge references unknown 'from' node: %s" % from_id)
			if not node_ids.has(to_id):
				errors.append("Edge references unknown 'to' node: %s" % to_id)
			if from_id == to_id and not from_id.is_empty():
				errors.append("Self-loop edge not allowed on node: %s" % from_id)
			if not VALID_DIRS.has(dir_ft):
				errors.append("Invalid dir_from_to '%s' on edge %s->%s" % [dir_ft, from_id, to_id])
			if not VALID_DIRS.has(dir_tf):
				errors.append("Invalid dir_to_from '%s' on edge %s->%s" % [dir_tf, from_id, to_id])

			if node_ids.has(from_id) and VALID_DIRS.has(dir_ft):
				var from_dirs: Dictionary = used_dirs.get(from_id, {}) as Dictionary
				if from_dirs.has(dir_ft):
					errors.append("Duplicate outgoing direction '%s' on node '%s'." % [dir_ft, from_id])
				from_dirs[dir_ft] = true
				used_dirs[from_id] = from_dirs

			if node_ids.has(to_id) and VALID_DIRS.has(dir_tf):
				var to_dirs: Dictionary = used_dirs.get(to_id, {}) as Dictionary
				if to_dirs.has(dir_tf):
					errors.append("Duplicate outgoing direction '%s' on node '%s'." % [dir_tf, to_id])
				to_dirs[dir_tf] = true
				used_dirs[to_id] = to_dirs

			var req_variant: Variant = edge.get("unlock_requires", [])
			if typeof(req_variant) != TYPE_ARRAY:
				errors.append("Edge %s->%s unlock_requires must be an Array." % [from_id, to_id])
			else:
				for req_item: Variant in (req_variant as Array):
					var req_id: String = str(req_item)
					if not node_ids.has(req_id):
						errors.append("Edge %s->%s unlock_requires unknown node '%s'." % [from_id, to_id, req_id])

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
