class_name BossBarrier
extends StaticBody2D

## Full-height magical crystal/rune gate used to frame Boss Chambers:
## - ENTRY_GATE ('['): starts OPEN, snaps SEALED once Serenity enters the chamber.
## - EXIT_BARRIER (']'): starts SEALED in front of the glowing Waystation Candle,
##   and shatters dramatically when the Reach Boss is defeated.

enum Role {
	ENTRY_GATE = 0,
	EXIT_BARRIER = 1,
}

const BARRIER_WIDTH: float = 20.0
const BARRIER_COLLIDER_HEIGHT: float = 720.0
const BARRIER_DRAW_HEIGHT: float = 520.0

@export var role: int = Role.EXIT_BARRIER

@onready var body_collider: CollisionShape2D = $CollisionShape2D

var is_sealed: bool = true
var accent_color: Color = Color(0.48, 0.92, 1.0, 1.0)
var _pulse: float = 0.0
var _shatter_timer: float = 0.0
var _seal_flash_timer: float = 0.0


func _ready() -> void:
	collision_mask = 0
	is_sealed = (role == Role.EXIT_BARRIER)
	_apply_collision_immediate()
	queue_redraw()


func apply_accent(col: Color) -> void:
	accent_color = col
	queue_redraw()


func set_sealed(sealed: bool, play_fx: bool = false) -> void:
	var changed: bool = (is_sealed != sealed)
	is_sealed = sealed
	if sealed:
		_apply_collision_immediate()
	else:
		_apply_collision_deferred()
	if play_fx and changed:
		if sealed:
			_seal_flash_timer = 0.35
			AudioManager.play_sfx(AudioManager.Cue.ARMOR_DEFLECT, -2.5)
		else:
			_shatter_timer = 0.55
			AudioManager.play_sfx(AudioManager.Cue.BLOCK_BREAK, -1.5)
	queue_redraw()


func _apply_collision_immediate() -> void:
	collision_layer = 1 if is_sealed else 0
	if body_collider != null:
		body_collider.disabled = not is_sealed


func _apply_collision_deferred() -> void:
	collision_layer = 1 if is_sealed else 0
	if body_collider != null:
		body_collider.set_deferred("disabled", not is_sealed)


func _process(delta: float) -> void:
	_pulse += delta * 4.2
	if _shatter_timer > 0.0:
		_shatter_timer = maxf(0.0, _shatter_timer - delta)
	if _seal_flash_timer > 0.0:
		_seal_flash_timer = maxf(0.0, _seal_flash_timer - delta)
	queue_redraw()


func _draw() -> void:
	var p: float = 0.5 + 0.5 * sin(_pulse)
	var base_w: float = 28.0

	# Grounded carved stone & frost threshold plinth (always visible so player reads the gate!)
	var plinth: PackedVector2Array = PackedVector2Array([
		Vector2(-base_w * 0.5, 0.0),
		Vector2(-base_w * 0.42, -12.0),
		Vector2(base_w * 0.42, -12.0),
		Vector2(base_w * 0.5, 0.0),
	])
	draw_colored_polygon(plinth, Color(0.20, 0.27, 0.38, 0.96))
	draw_polyline(plinth, Color(0.70, 0.86, 0.96, 0.85), 1.6, true)

	if is_sealed:
		var flash: float = clampf(_seal_flash_timer / 0.35, 0.0, 1.0)
		var beam_a: float = 0.24 + 0.08 * p + 0.35 * flash
		var edge_a: float = 0.78 + 0.18 * p

		# Soft outer aura veil (translucent so the glowing Waystation Candle stays visible behind it!)
		draw_rect(
			Rect2(Vector2(-15.0, -BARRIER_DRAW_HEIGHT), Vector2(30.0, BARRIER_DRAW_HEIGHT - 10.0)),
			Color(accent_color.r, accent_color.g, accent_color.b, beam_a * 0.45)
		)
		# Crisp inner crystalline barrier column
		draw_rect(
			Rect2(Vector2(-9.0, -BARRIER_DRAW_HEIGHT), Vector2(18.0, BARRIER_DRAW_HEIGHT - 10.0)),
			Color(accent_color.r, accent_color.g, accent_color.b, beam_a)
		)
		# Faceted vertical frost rails
		draw_line(Vector2(-9.0, -10.0), Vector2(-9.0, -BARRIER_DRAW_HEIGHT), Color(0.92, 0.98, 1.0, edge_a), 2.0, true)
		draw_line(Vector2(9.0, -10.0), Vector2(9.0, -BARRIER_DRAW_HEIGHT), Color(0.92, 0.98, 1.0, edge_a), 2.0, true)
		# Repeating rune chevrons climbing up the barrier
		for idx: int in range(12):
			var cy: float = -26.0 - float(idx) * 34.0
			var chevron_a: float = 0.40 + 0.25 * sin(_pulse - float(idx) * 0.55)
			var c_col: Color = Color(1.0, 1.0, 1.0, clampf(chevron_a + flash * 0.3, 0.0, 1.0))
			draw_line(Vector2(-6.0, cy + 5.0), Vector2(0.0, cy - 3.0), c_col, 1.6, true)
			draw_line(Vector2(6.0, cy + 5.0), Vector2(0.0, cy - 3.0), c_col, 1.6, true)

		# Chest-height glowing boss lock sigil (diamond crest)
		var sigil_y: float = -58.0
		var sigil: PackedVector2Array = PackedVector2Array([
			Vector2(0.0, sigil_y - 16.0),
			Vector2(13.0, sigil_y),
			Vector2(0.0, sigil_y + 16.0),
			Vector2(-13.0, sigil_y),
		])
		draw_colored_polygon(sigil, Color(0.10, 0.18, 0.30, 0.90))
		draw_polyline(sigil, Color(1.0, 0.88, 0.46, 0.95), 2.2, true)
		draw_circle(Vector2(0.0, sigil_y), 4.2 + p * 1.2, Color(1.0, 0.72, 0.26, 0.95))
	else:
		# Open threshold: subtle welcoming frost glow at plinth + shatter shard burst if freshly unlocked
		draw_circle(Vector2(0.0, -12.0), 6.0 + p * 1.5, Color(accent_color.r, accent_color.g, accent_color.b, 0.35 + 0.18 * p))
		if role == Role.ENTRY_GATE:
			var arrow_a: float = 0.45 + 0.30 * p
			var ay: float = -34.0 + sin(_pulse * 0.9) * 3.0
			draw_line(Vector2(-5.0, ay - 6.0), Vector2(4.0, ay), Color(1.0, 0.88, 0.46, arrow_a), 2.0, true)
			draw_line(Vector2(-5.0, ay + 6.0), Vector2(4.0, ay), Color(1.0, 0.88, 0.46, arrow_a), 2.0, true)
		if _shatter_timer > 0.0:
			var t: float = 1.0 - (_shatter_timer / 0.55)
			var fade: float = clampf(1.0 - t, 0.0, 1.0)
			for s: int in range(10):
				var sx: float = (float((s % 2) * 2 - 1)) * (12.0 + t * 58.0 + float(s) * 2.5)
				var sy: float = -24.0 - float(s) * 22.0 + t * t * 64.0
				draw_circle(Vector2(sx, sy), 4.0 * fade + 1.0, Color(0.92, 0.98, 1.0, fade * 0.92))
				draw_circle(Vector2(sx * 0.7, sy - 6.0), 3.0 * fade + 0.8, Color(accent_color.r, accent_color.g, accent_color.b, fade * 0.85))
