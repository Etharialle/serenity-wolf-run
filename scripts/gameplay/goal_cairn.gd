class_name GoalCairn
extends Area2D

signal goal_reached()

const CANDLE_TEX_PATH: String = "res://assets/sprites/actors_hd/goal_candle_hd.png"

var _pulse: float = 0.0
var _triggered: bool = false
var _locked: bool = false
var _candle_tex: Texture2D = null
var _tex_checked: bool = false


func _ensure_texture() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(CANDLE_TEX_PATH):
		_candle_tex = ResourceLoader.load(CANDLE_TEX_PATH) as Texture2D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func set_locked(locked: bool) -> void:
	_locked = locked
	visible = true
	set_deferred("monitoring", not locked)
	queue_redraw()


func is_locked() -> bool:
	return _locked


func _process(delta: float) -> void:
	_pulse += delta * 4.5
	queue_redraw()


func _draw() -> void:
	_ensure_texture()
	var flicker: float = sin(_pulse) * 1.4 + sin(_pulse * 2.7) * 0.7
	var glow_r: float = 25.0 + flicker * 2.2

	# Soft multi-ring radial golden lantern bloom aligned directly to the braided wick tip
	var flame_y: float = -52.0
	for r_i: int in range(8, 0, -1):
		var frac: float = float(r_i) / 8.0
		var rad: float = glow_r * (0.35 + frac * 0.95)
		var alpha: float = (1.0 - frac * 0.85) * 0.085
		draw_circle(Vector2(0.8, flame_y - 2.0), rad, Color(1.0, 0.82, 0.34, alpha))

	if _candle_tex != null:
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.3, 0.22))
		draw_circle(Vector2.ZERO, 14.0, Color(0.05, 0.08, 0.14, 0.40))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var tex_sz: Vector2 = _candle_tex.get_size()
		var dw: float = 34.0
		var dh: float = dw * (tex_sz.y / maxf(1.0, tex_sz.x))
		draw_texture_rect(_candle_tex, Rect2(Vector2(-dw * 0.5, -dh + 1.0), Vector2(dw, dh)), false)
	else:
		draw_rect(Rect2(Vector2(-10.0, -14.0), Vector2(20.0, 14.0)), Color(0.42, 0.47, 0.56, 1.0))
		draw_rect(Rect2(Vector2(-5.0, -32.0), Vector2(10.0, 18.0)), Color(0.97, 0.94, 0.86, 1.0))

	# Live flickering anime candle flame dancing cleanly on the braided wick tip
	var fx: float = 0.9
	var flame_tip_x: float = fx + flicker * 0.7
	var outer_flame: PackedVector2Array = PackedVector2Array([
		Vector2(flame_tip_x, flame_y - 12.0 - flicker * 0.6),
		Vector2(fx + 4.5, flame_y - 4.0),
		Vector2(fx + 3.1, flame_y + 0.5),
		Vector2(fx, flame_y + 1.5),
		Vector2(fx - 3.1, flame_y + 0.5),
		Vector2(fx - 4.5, flame_y - 4.0),
	])
	draw_colored_polygon(outer_flame, Color(1.0, 0.62, 0.14, 0.96))

	var inner_flame: PackedVector2Array = PackedVector2Array([
		Vector2(fx + flicker * 0.4, flame_y - 8.2 - flicker * 0.35),
		Vector2(fx + 2.1, flame_y - 3.0),
		Vector2(fx, flame_y + 0.3),
		Vector2(fx - 2.1, flame_y - 3.0),
	])
	draw_colored_polygon(inner_flame, Color(1.0, 0.97, 0.76, 1.0))


func _on_body_entered(body: Node2D) -> void:
	if _triggered or _locked:
		return
	if body is WolfController:
		_triggered = true
		goal_reached.emit()
