class_name ScorePopup
extends Node2D

var text: String = "+100"
var tint: Color = Color(1.0, 0.94, 0.45, 1.0)
var _age: float = 0.0
const LIFETIME: float = 0.68


func setup(label_text: String, color: Color = Color(1.0, 0.94, 0.45, 1.0)) -> void:
	text = label_text
	tint = color
	z_index = 40
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	position.y -= 28.0 * delta
	queue_redraw()


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var alpha: float = clampf(1.0 - (_age / LIFETIME) * 0.85, 0.0, 1.0)
	var shadow_col: Color = Color(0.05, 0.08, 0.14, 0.9 * alpha)
	var col: Color = Color(tint.r, tint.g, tint.b, alpha)
	draw_string(font, Vector2(-24.0, 1.0), text, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 11, shadow_col)
	draw_string(font, Vector2(-25.0, 0.0), text, HORIZONTAL_ALIGNMENT_CENTER, 48.0, 11, col)
