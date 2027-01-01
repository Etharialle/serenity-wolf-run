class_name DebugOverlay
extends Node2D

var enabled: bool = false
var wolf: WolfController = null
var tile_layer: TileMapLayer = null
var status_label: Label = null


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("debug_toggle"):
		enabled = not enabled
		if status_label != null:
			status_label.visible = enabled
		queue_redraw()


func _process(_delta: float) -> void:
	if not enabled:
		return
	if status_label != null and is_instance_valid(wolf):
		status_label.text = "[F3 DEBUG] " + wolf.get_debug_state_string()
	queue_redraw()


func _draw() -> void:
	if not enabled:
		return

	# Draw tile surface tags in world space
	if is_instance_valid(tile_layer):
		var used_cells: Array[Vector2i] = tile_layer.get_used_cells()
		for cell: Vector2i in used_cells:
			var tile_data: TileData = tile_layer.get_cell_tile_data(cell)
			if tile_data == null:
				continue
			var tag: String = str(tile_data.get_custom_data("surface_tag"))
			var cell_pos: Vector2 = tile_layer.to_global(tile_layer.map_to_local(cell)) - Vector2(16.0, 16.0)
			var col: Color = Color(0.2, 0.9, 0.2, 0.25)
			if tag == "slip_ice":
				col = Color(0.2, 0.85, 1.0, 0.35)
			elif tag == "deep_snow":
				col = Color(0.9, 0.9, 1.0, 0.35)
			elif tag == "one_way":
				col = Color(1.0, 0.85, 0.2, 0.35)
			elif tag == "hazard":
				col = Color(1.0, 0.2, 0.2, 0.45)
			draw_rect(Rect2(cell_pos, Vector2(32.0, 32.0)), col, false, 1.0)

	# Draw symmetric wolf collider + center foot point
	if is_instance_valid(wolf):
		var local_rect: Rect2 = wolf.get_collider_rect_local()
		var world_rect: Rect2 = Rect2(wolf.global_position + local_rect.position, local_rect.size)
		draw_rect(world_rect, Color(0.0, 1.0, 0.4, 0.95), false, 1.5)
		draw_circle(wolf.global_position, 2.5, Color(1.0, 0.2, 0.8, 1.0))
		# Velocity vector
		draw_line(
			wolf.global_position + Vector2(0.0, -11.0),
			wolf.global_position + Vector2(0.0, -11.0) + wolf.velocity * 0.12,
			Color(1.0, 0.95, 0.2, 0.95),
			1.5
		)
