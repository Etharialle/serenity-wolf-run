class_name GoalCairn
extends Area2D

signal goal_reached()

var _pulse: float = 0.0
var _triggered: bool = false
var _locked: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func set_locked(locked: bool) -> void:
	_locked = locked
	visible = not locked
	set_deferred("monitoring", not locked)
	queue_redraw()


func _process(delta: float) -> void:
	_pulse += delta * 4.5
	queue_redraw()


func _draw() -> void:
	var flicker: float = sin(_pulse) * 1.4 + sin(_pulse * 2.7) * 0.7
	var glow_r: float = 22.0 + flicker * 2.0

	# Warm candle halo guiding the wolf through the snowstorm
	draw_circle(Vector2(0.0, -37.0), glow_r, Color(1.0, 0.76, 0.28, 0.16))
	draw_circle(Vector2(0.0, -37.0), glow_r * 0.58, Color(1.0, 0.88, 0.45, 0.26))

	# Stone trail cairn pedestal
	draw_rect(Rect2(Vector2(-13.0, -8.0), Vector2(26.0, 8.0)), Color(0.42, 0.47, 0.56, 1.0))
	draw_rect(Rect2(Vector2(-10.0, -14.0), Vector2(20.0, 6.0)), Color(0.54, 0.60, 0.68, 1.0))
	# Brass candle holder dish
	draw_rect(Rect2(Vector2(-8.0, -16.0), Vector2(16.0, 3.0)), Color(0.76, 0.58, 0.24, 1.0))

	# Tall ivory waystation candle + melted wax drip
	draw_rect(Rect2(Vector2(-5.0, -32.0), Vector2(10.0, 16.0)), Color(0.97, 0.94, 0.86, 1.0))
	draw_rect(Rect2(Vector2(-5.0, -32.0), Vector2(3.0, 16.0)), Color(0.88, 0.83, 0.72, 1.0))
	draw_rect(Rect2(Vector2(2.0, -31.0), Vector2(2.0, 6.0)), Color(1.0, 0.98, 0.92, 1.0))
	# Wick
	draw_line(Vector2(0.0, -32.0), Vector2(0.0, -34.5), Color(0.18, 0.14, 0.12, 1.0), 1.5)

	# Flickering outer amber flame & bright inner core
	var flame_tip_x: float = flicker * 0.65
	var outer_flame: PackedVector2Array = PackedVector2Array([
		Vector2(flame_tip_x, -46.0 - flicker * 0.5),
		Vector2(4.5, -38.5),
		Vector2(3.2, -34.0),
		Vector2(0.0, -33.0),
		Vector2(-3.2, -34.0),
		Vector2(-4.5, -38.5),
	])
	draw_colored_polygon(outer_flame, Color(1.0, 0.62, 0.14, 0.96))

	var inner_flame: PackedVector2Array = PackedVector2Array([
		Vector2(flame_tip_x * 0.6, -42.5 - flicker * 0.3),
		Vector2(2.2, -37.5),
		Vector2(0.0, -34.2),
		Vector2(-2.2, -37.5),
	])
	draw_colored_polygon(inner_flame, Color(1.0, 0.96, 0.74, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if _triggered or _locked:
		return
	if body is WolfController:
		_triggered = true
		goal_reached.emit()
