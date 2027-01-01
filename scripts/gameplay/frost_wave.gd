class_name FrostWave
extends Area2D

const BASE_SPEED: float = 340.0
const MOMENTUM_INHERIT: float = 0.35
const LIFETIME: float = 0.52

var direction: int = 1
var speed_x: float = BASE_SPEED
var _age: float = 0.0
var _spent: bool = false


func _ready() -> void:
	body_shape_entered.connect(_on_body_shape_entered)


func launch(dir: int, forward_vx: float) -> void:
	direction = 1 if dir >= 0 else -1
	var forward_boost: float = maxf(0.0, float(direction) * forward_vx) * MOMENTUM_INHERIT
	speed_x = float(direction) * (BASE_SPEED + forward_boost)
	queue_redraw()


func _physics_process(delta: float) -> void:
	if _spent:
		return
	_age += delta
	if _age >= LIFETIME:
		_spent = true
		queue_free()
		return
	global_position.x += speed_x * delta
	queue_redraw()


func _draw() -> void:
	var alpha: float = clampf(1.0 - (_age / LIFETIME) * 0.45, 0.25, 1.0)
	var d: float = float(direction)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
	# Glowing crescent tail-wave projectile
	draw_arc(Vector2(-4.0, 0.0), 12.0, -1.05, 1.05, 14, Color(0.22, 0.86, 1.0, 0.42 * alpha), 6.0)
	draw_arc(Vector2(-2.0, 0.0), 10.5, -1.0, 1.0, 14, Color(0.68, 0.97, 1.0, 0.95 * alpha), 3.0)
	draw_arc(Vector2(-8.0, 0.0), 8.0, -0.85, 0.85, 10, Color(0.95, 1.0, 1.0, 0.80 * alpha), 2.0)


func _on_body_shape_entered(body_rid: RID, body: Node2D, _body_shape_index: int, _local_shape_index: int) -> void:
	if _spent or body == null:
		return

	if body is TileMapLayer:
		var layer: TileMapLayer = body as TileMapLayer
		if _hits_solid_tile(layer, body_rid):
			_consume()
		return

	if body is BreakableBlock:
		(body as BreakableBlock).shatter()
		_consume()
		return

	if body.has_method("hit_by_frost_wave"):
		body.call("hit_by_frost_wave", direction)
		_consume()
		return

	# Any other solid blocker (e.g. StageBoundaryWalls)
	_consume()


func _hits_solid_tile(layer: TileMapLayer, body_rid: RID) -> bool:
	if layer.has_body_rid(body_rid):
		var rid_coords: Vector2i = layer.get_coords_for_body_rid(body_rid)
		var rid_td: TileData = layer.get_cell_tile_data(rid_coords)
		if rid_td != null:
			var rid_tag: String = str(rid_td.get_custom_data("surface_tag"))
			return rid_tag != "one_way" and rid_tag != "hazard"

	# Fallback for merged quadrant bodies: probe wave's collision footprint against cells
	var d: float = float(direction)
	var probes: Array[Vector2] = [
		Vector2(d * 10.0, 0.0),
		Vector2(d * 10.0, -9.0),
		Vector2(d * 10.0, 9.0),
		Vector2(0.0, 0.0),
		Vector2(-d * 8.0, 0.0),
	]
	var saw_any_tile: bool = false
	for off: Vector2 in probes:
		var cell: Vector2i = layer.local_to_map(layer.to_local(global_position + off))
		var td: TileData = layer.get_cell_tile_data(cell)
		if td == null:
			continue
		saw_any_tile = true
		var tag: String = str(td.get_custom_data("surface_tag"))
		if tag != "one_way" and tag != "hazard":
			return true
	# If we only overlapped one_way / hazard tiles (or empty), keep flying!
	return not saw_any_tile


func _consume() -> void:
	_spent = true
	set_deferred("monitoring", false)
	queue_free()
