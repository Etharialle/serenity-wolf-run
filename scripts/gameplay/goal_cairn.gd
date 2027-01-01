class_name GoalCairn
extends Area2D

signal goal_reached()

var _pulse: float = 0.0
var _triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_pulse += delta * 3.0
	queue_redraw()


func _draw() -> void:
	var glow_r: float = 16.0 + sin(_pulse) * 3.0
	draw_circle(Vector2(0.0, -26.0), glow_r, Color(0.98, 0.85, 0.35, 0.22))
	# Stacked tundra cairn stones
	draw_rect(Rect2(Vector2(-14.0, -10.0), Vector2(28.0, 10.0)), Color(0.45, 0.50, 0.58, 1.0))
	draw_rect(Rect2(Vector2(-10.0, -20.0), Vector2(20.0, 10.0)), Color(0.56, 0.62, 0.70, 1.0))
	draw_rect(Rect2(Vector2(-6.0, -29.0), Vector2(12.0, 9.0)), Color(0.68, 0.74, 0.82, 1.0))
	# Warm beacon crystal on top
	var diamond: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -44.0),
		Vector2(6.0, -35.0),
		Vector2(0.0, -28.0),
		Vector2(-6.0, -35.0),
	])
	draw_colored_polygon(diamond, Color(1.0, 0.88, 0.32, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return
	if body is WolfController:
		_triggered = true
		goal_reached.emit()
