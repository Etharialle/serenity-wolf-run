class_name CavePortal
extends Area2D

signal warp_requested(source_portal: CavePortal, target_id: String)

@export var portal_id: String = "cave_a_in"
@export var target_portal_id: String = "cave_a_out"
@export var enters_subterranean: bool = true
@export var biome_style: String = "tundra"

var _wolf_inside: WolfController = null
var _pulse: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func apply_biome(biome_id: String) -> void:
	biome_style = biome_id
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta * 3.5
	if _wolf_inside != null:
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if _wolf_inside == null or not is_instance_valid(_wolf_inside):
		return
	if _wolf_inside.is_controls_locked() or not _wolf_inside.is_on_floor():
		return
	if target_portal_id.is_empty():
		return
	if event.is_action_pressed("move_down") or event.is_action_pressed("move_up"):
		get_viewport().set_input_as_handled()
		warp_requested.emit(self, target_portal_id)


func _on_body_entered(body: Node2D) -> void:
	if body is WolfController:
		_wolf_inside = body as WolfController
		queue_redraw()


func _on_body_exited(body: Node2D) -> void:
	if body == _wolf_inside:
		_wolf_inside = null
		queue_redraw()


func _draw() -> void:
	var arch_col: Color = Color(0.36, 0.52, 0.68, 1.0)
	var rim_col: Color = Color(0.84, 0.94, 1.0, 1.0)
	var inner_glow: Color = Color(0.24, 0.78, 0.96, 0.25 + 0.10 * sin(_pulse))
	if biome_style == "pine_forest_stub":
		arch_col = Color(0.38, 0.26, 0.16, 1.0)
		rim_col = Color(0.32, 0.62, 0.30, 1.0)
		inner_glow = Color(0.96, 0.78, 0.32, 0.25 + 0.10 * sin(_pulse))

	# Outer rocky / mossy cave mound arch
	var mound: PackedVector2Array = PackedVector2Array([
		Vector2(-24.0, 0.0),
		Vector2(-22.0, -24.0),
		Vector2(-12.0, -38.0),
		Vector2(12.0, -38.0),
		Vector2(22.0, -24.0),
		Vector2(24.0, 0.0),
	])
	draw_colored_polygon(mound, arch_col)
	draw_polyline(mound, Color(0.12, 0.18, 0.28, 1.0), 2.0, true)

	# Snow / moss cap on arch top
	var cap: PackedVector2Array = PackedVector2Array([
		Vector2(-18.0, -28.0),
		Vector2(-11.0, -38.0),
		Vector2(11.0, -38.0),
		Vector2(18.0, -28.0),
		Vector2(10.0, -31.0),
		Vector2(0.0, -29.0),
		Vector2(-10.0, -31.0),
	])
	draw_colored_polygon(cap, rim_col)

	# Dark cavern doorway opening + inner shimmer
	var opening: PackedVector2Array = PackedVector2Array([
		Vector2(-14.0, 0.0),
		Vector2(-13.0, -20.0),
		Vector2(-7.0, -28.0),
		Vector2(7.0, -28.0),
		Vector2(13.0, -20.0),
		Vector2(14.0, 0.0),
	])
	draw_colored_polygon(opening, Color(0.06, 0.09, 0.16, 1.0))
	draw_circle(Vector2(0.0, -14.0), 10.0, inner_glow)

	# Floating prompt when wolf stands in front of entrance/exit
	if _wolf_inside != null and not target_portal_id.is_empty():
		var font: Font = ThemeDB.fallback_font
		if font != null:
			var prompt: String = "v CAVE" if enters_subterranean else "^ EXIT"
			var y_bob: float = -46.0 + sin(_pulse * 1.6) * 2.0
			draw_rect(Rect2(Vector2(-24.0, y_bob - 11.0), Vector2(48.0, 14.0)), Color(0.08, 0.12, 0.20, 0.88))
			draw_string(font, Vector2(-24.0, y_bob), prompt, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 9, Color(1.0, 0.94, 0.56, 1.0))
