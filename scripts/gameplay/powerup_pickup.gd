class_name PowerupPickup
extends Area2D

var _bob: float = 0.0
var _collected: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob += delta * 4.0
	queue_redraw()


func _draw() -> void:
	var y_off: float = sin(_bob) * 3.0
	draw_circle(Vector2(0.0, -14.0 + y_off), 12.0, Color(0.32, 0.86, 1.0, 0.25))
	var gem: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -24.0 + y_off),
		Vector2(8.0, -14.0 + y_off),
		Vector2(0.0, -5.0 + y_off),
		Vector2(-8.0, -14.0 + y_off),
	])
	draw_colored_polygon(gem, Color(0.28, 0.88, 1.0, 1.0))
	draw_circle(Vector2(-2.0, -16.0 + y_off), 2.2, Color(0.95, 1.0, 1.0, 0.9))


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body is WolfController:
		_collected = true
		(body as WolfController).collect_powerup()
		queue_free()
