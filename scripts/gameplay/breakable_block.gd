class_name BreakableBlock
extends StaticBody2D

@onready var collider: CollisionShape2D = $CollisionShape2D

var biome_style: String = "tundra"
var _shattered: bool = false


func apply_biome(biome_id: String) -> void:
	biome_style = biome_id
	queue_redraw()


func is_shattered() -> bool:
	return _shattered


func shatter() -> void:
	if _shattered:
		return
	_shattered = true
	collision_layer = 0
	if collider != null:
		collider.set_deferred("disabled", true)
	GameRouter.award_score_at(GameRouter.POINTS_BREAKABLE_BLOCK, global_position + Vector2(0.0, -20.0), "block")
	queue_free()


func _draw() -> void:
	var r: Rect2 = Rect2(Vector2(-16.0, -32.0), Vector2(32.0, 32.0))
	if biome_style == "pine_forest_stub":
		# Cracked deadfall timber / bark block
		draw_rect(r, Color(0.46, 0.30, 0.18, 1.0))
		draw_rect(Rect2(Vector2(-14.0, -30.0), Vector2(28.0, 28.0)), Color(0.56, 0.38, 0.22, 1.0))
		draw_rect(r, Color(0.24, 0.15, 0.09, 1.0), false, 2.0)
		# Wood grain & fracture cracks
		draw_line(Vector2(-12.0, -24.0), Vector2(12.0, -24.0), Color(0.34, 0.21, 0.12, 0.9), 1.5)
		draw_line(Vector2(-12.0, -10.0), Vector2(12.0, -10.0), Color(0.34, 0.21, 0.12, 0.9), 1.5)
		draw_line(Vector2(-4.0, -30.0), Vector2(2.0, -18.0), Color(0.18, 0.10, 0.05, 1.0), 2.0)
		draw_line(Vector2(2.0, -18.0), Vector2(-6.0, -4.0), Color(0.18, 0.10, 0.05, 1.0), 2.0)
		draw_line(Vector2(2.0, -18.0), Vector2(11.0, -13.0), Color(0.18, 0.10, 0.05, 1.0), 1.6)
	else:
		# Cracked translucent glacial ice block
		draw_rect(r, Color(0.48, 0.84, 0.98, 0.92))
		draw_rect(Rect2(Vector2(-14.0, -30.0), Vector2(28.0, 10.0)), Color(0.80, 0.96, 1.0, 0.95))
		draw_rect(r, Color(0.22, 0.56, 0.78, 1.0), false, 2.0)
		# Jagged fracture lines so it reads immediately as breakable
		draw_line(Vector2(-6.0, -30.0), Vector2(1.0, -19.0), Color(0.14, 0.36, 0.56, 0.95), 2.0)
		draw_line(Vector2(1.0, -19.0), Vector2(-9.0, -7.0), Color(0.14, 0.36, 0.56, 0.95), 2.0)
		draw_line(Vector2(1.0, -19.0), Vector2(11.0, -11.0), Color(0.14, 0.36, 0.56, 0.95), 1.8)
		draw_line(Vector2(5.0, -15.0), Vector2(8.0, -4.0), Color(0.92, 0.99, 1.0, 0.95), 1.4)
