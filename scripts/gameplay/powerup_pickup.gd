class_name PowerupPickup
extends Area2D

@export var kind: GameRouter.PowerupKind = GameRouter.PowerupKind.GROW

var _bob: float = 0.0
var _collected: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_bob += delta * 4.0
	queue_redraw()


func _draw() -> void:
	var y_off: float = sin(_bob) * 3.0
	var cy: float = -14.0 + y_off

	if kind == GameRouter.PowerupKind.GROW:
		# Warm amber/gold hearth diamond + inner shine
		draw_circle(Vector2(0.0, cy), 12.5, Color(1.0, 0.78, 0.22, 0.24))
		var outer: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, cy - 10.0),
			Vector2(8.5, cy),
			Vector2(0.0, cy + 9.0),
			Vector2(-8.5, cy),
		])
		draw_colored_polygon(outer, Color(0.98, 0.72, 0.16, 1.0))
		var inner: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, cy - 5.5),
			Vector2(4.2, cy),
			Vector2(0.0, cy + 4.8),
			Vector2(-4.2, cy),
		])
		draw_colored_polygon(inner, Color(1.0, 0.94, 0.62, 1.0))
		draw_circle(Vector2(-2.2, cy - 3.0), 1.8, Color(1.0, 1.0, 0.95, 0.95))
	elif kind == GameRouter.PowerupKind.FROSTWAVE:
		# Glacial cyan-teal crystal flanked by twin curved sonic arcs
		draw_circle(Vector2(0.0, cy), 13.0, Color(0.24, 0.88, 1.0, 0.22))
		var crystal: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, cy - 10.5),
			Vector2(6.5, cy - 2.0),
			Vector2(4.5, cy + 8.5),
			Vector2(0.0, cy + 10.5),
			Vector2(-4.5, cy + 8.5),
			Vector2(-6.5, cy - 2.0),
		])
		draw_colored_polygon(crystal, Color(0.20, 0.86, 0.98, 1.0))
		draw_circle(Vector2(-1.5, cy - 3.5), 2.0, Color(0.92, 1.0, 1.0, 0.95))
		draw_arc(Vector2(0.0, cy), 11.5, -0.75, 0.75, 10, Color(0.65, 0.96, 1.0, 0.95), 2.0)
		draw_arc(Vector2(0.0, cy), 11.5, PI - 0.75, PI + 0.75, 10, Color(0.65, 0.96, 1.0, 0.95), 2.0)
	elif kind == GameRouter.PowerupKind.SKYSTEP:
		# Sky-white & gold winged wind-crest
		draw_circle(Vector2(0.0, cy), 13.0, Color(0.98, 0.94, 0.65, 0.24))
		var left_wing: PackedVector2Array = PackedVector2Array([
			Vector2(-2.0, cy + 1.0),
			Vector2(-13.0, cy - 7.0),
			Vector2(-10.5, cy + 1.0),
			Vector2(-12.0, cy + 5.5),
			Vector2(-3.0, cy + 5.0),
		])
		var right_wing: PackedVector2Array = PackedVector2Array([
			Vector2(2.0, cy + 1.0),
			Vector2(13.0, cy - 7.0),
			Vector2(10.5, cy + 1.0),
			Vector2(12.0, cy + 5.5),
			Vector2(3.0, cy + 5.0),
		])
		draw_colored_polygon(left_wing, Color(0.96, 0.98, 1.0, 1.0))
		draw_colored_polygon(right_wing, Color(0.96, 0.98, 1.0, 1.0))
		var crest: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, cy - 9.0),
			Vector2(4.5, cy),
			Vector2(0.0, cy + 8.0),
			Vector2(-4.5, cy),
		])
		draw_colored_polygon(crest, Color(0.98, 0.82, 0.26, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if _collected:
		return
	if body is WolfController:
		var wolf: WolfController = body as WolfController
		if wolf.is_controls_locked():
			return
		_collected = true
		wolf.collect_powerup(kind)
		GameRouter.award_score_at(GameRouter.POINTS_POWERUP, global_position + Vector2(0.0, -24.0), "powerup")
		queue_free()
