class_name BossHazard
extends Area2D

## Code-constructed boss attack projectile/hazard (Shockwave, Falling Icicle, Floor Ice Shard).
## Never interferes with FrostWave or terrain; draws clear telegraphs before activating hitbox.

enum Kind {
	SHOCKWAVE = 0,
	ICICLE = 1,
	SHARD = 2,
}

var kind: int = Kind.SHOCKWAVE
var move_velocity: Vector2 = Vector2.ZERO
var telegraph_timer: float = 0.0
var lifetime: float = 4.0
var floor_y: float = 384.0
var arena_bounds: Rect2 = Rect2(0.0, 96.0, 896.0, 288.0)
var accent_color: Color = Color(0.55, 0.94, 1.0, 1.0)

var _active: bool = false
var _spent: bool = false
var _elapsed: float = 0.0
var _collider: CollisionShape2D = null
var _box_size: Vector2 = Vector2(26.0, 16.0)


func setup(
	p_kind: int,
	start_pos: Vector2,
	p_vel: Vector2,
	p_telegraph: float,
	p_floor_y: float,
	p_bounds: Rect2,
	p_accent: Color
) -> void:
	kind = p_kind
	global_position = start_pos
	move_velocity = p_vel
	telegraph_timer = maxf(0.0, p_telegraph)
	floor_y = p_floor_y
	arena_bounds = p_bounds
	accent_color = p_accent
	collision_layer = 0
	collision_mask = 2
	z_index = 6

	match kind:
		Kind.SHOCKWAVE:
			_box_size = Vector2(26.0, 16.0)
			lifetime = 5.5
		Kind.ICICLE:
			_box_size = Vector2(14.0, 24.0)
			lifetime = 4.0
		Kind.SHARD:
			_box_size = Vector2(20.0, 12.0)
			lifetime = 4.0

	_collider = CollisionShape2D.new()
	var rect: RectangleShape2D = RectangleShape2D.new()
	rect.size = _box_size
	_collider.shape = rect
	_collider.position = Vector2(0.0, -_box_size.y * 0.5) if kind == Kind.SHOCKWAVE else Vector2.ZERO
	_collider.disabled = (telegraph_timer > 0.0)
	add_child(_collider)

	_active = (telegraph_timer <= 0.0)
	body_entered.connect(_on_body_entered)
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	_elapsed += delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return

	if telegraph_timer > 0.0:
		telegraph_timer = maxf(0.0, telegraph_timer - delta)
		if telegraph_timer <= 0.0:
			_active = true
			if _collider != null:
				_collider.disabled = false
		queue_redraw()
		return

	global_position += move_velocity * delta

	if kind == Kind.ICICLE:
		if global_position.y >= floor_y - 6.0:
			queue_free()
			return
	else:
		if global_position.x < arena_bounds.position.x - 24.0 or global_position.x > arena_bounds.end.x + 24.0:
			queue_free()
			return

	for body: Node2D in get_overlapping_bodies():
		if body is WolfController:
			_hit_wolf(body as WolfController)
			return

	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if not _active or _spent:
		return
	if body is WolfController:
		_hit_wolf(body as WolfController)


func _hit_wolf(wolf: WolfController) -> void:
	if _spent or not is_instance_valid(wolf) or wolf.is_controls_locked() or wolf.invuln_timer > 0.0:
		return
	wolf.hit_hazard(global_position.x)
	if kind != Kind.SHOCKWAVE:
		_spent = true
		set_deferred("monitoring", false)
		queue_free()


func _draw() -> void:
	var pulse: float = 0.65 + 0.35 * sin(_elapsed * 22.0)
	if kind == Kind.ICICLE:
		# Always draw readable pulsing ground-shadow danger marker on the arena floor below!
		var dy_floor: float = floor_y - global_position.y
		if dy_floor > 4.0:
			var warn_r: float = 12.0 if telegraph_timer > 0.0 else 9.0
			draw_set_transform(Vector2(0.0, dy_floor), 0.0, Vector2(1.4, 0.3))
			draw_circle(Vector2.ZERO, warn_r, Color(1.0, 0.34, 0.24, 0.42 * pulse))
			draw_arc(Vector2.ZERO, warn_r, 0.0, TAU, 16, Color(1.0, 0.85, 0.45, 0.80 * pulse), 2.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			if telegraph_timer > 0.0:
				draw_line(Vector2(0.0, 12.0), Vector2(0.0, dy_floor), Color(accent_color.r, accent_color.g, accent_color.b, 0.24 * pulse), 1.5, true)

		var shake_x: float = sin(_elapsed * 45.0) * 2.0 if telegraph_timer > 0.0 else 0.0
		var poly: PackedVector2Array = PackedVector2Array([
			Vector2(shake_x - 7.0, -12.0),
			Vector2(shake_x + 7.0, -12.0),
			Vector2(shake_x + 3.0, 4.0),
			Vector2(shake_x, 14.0),
			Vector2(shake_x - 3.0, 4.0),
		])
		draw_colored_polygon(poly, Color(0.84, 0.96, 1.0, 0.95))
		draw_polyline(poly, Color(0.14, 0.22, 0.36, 0.92), 1.5, true)
		draw_line(Vector2(shake_x - 2.0, -9.0), Vector2(shake_x, 10.0), accent_color, 2.0, true)
		return

	if kind == Kind.SHOCKWAVE:
		var dir: float = 1.0 if move_velocity.x >= 0.0 else -1.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(dir, 1.0))
		var crest: PackedVector2Array = PackedVector2Array([
			Vector2(-15.0, 0.0),
			Vector2(-6.0, -11.0),
			Vector2(4.0, -17.0),
			Vector2(14.0, -9.0),
			Vector2(12.0, 0.0),
		])
		draw_colored_polygon(crest, Color(0.88, 0.97, 1.0, 0.92))
		draw_polyline(crest, accent_color, 2.2, true)
		draw_arc(Vector2(2.0, -5.0), 11.0, -PI * 0.85, -0.1, 12, Color(1.0, 1.0, 1.0, 0.85 * pulse), 2.0, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# Kind.SHARD (low floor-skimming ice fang/shard)
	var sdir: float = 1.0 if move_velocity.x >= 0.0 else -1.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(sdir, 1.0))
	var shard: PackedVector2Array = PackedVector2Array([
		Vector2(-11.0, 0.0),
		Vector2(-3.0, -6.0),
		Vector2(12.0, 0.0),
		Vector2(-3.0, 6.0),
	])
	draw_colored_polygon(shard, Color(0.90, 0.98, 1.0, 0.96))
	draw_polyline(shard, accent_color, 1.8, true)
	draw_line(Vector2(-16.0, 0.0), Vector2(-9.0, 0.0), Color(accent_color.r, accent_color.g, accent_color.b, 0.72), 2.0, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
