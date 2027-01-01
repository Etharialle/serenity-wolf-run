class_name RimeShell
extends CharacterBody2D

enum State {
	WALKING = 0,
	SHELL_IDLE = 1,
	SHELL_SLIDING = 2,
}

const WALK_SPEED: float = 50.0
const SLIDE_SPEED: float = 290.0
const GRAVITY: float = 980.0
const MAX_FALL_SPEED: float = 520.0
const STOMP_GRACE_DURATION: float = 0.16
const KICK_GRACE_DURATION: float = 0.22

@onready var contact_area: Area2D = $ContactArea

var state: State = State.WALKING
var move_dir: int = -1
var kick_grace_timer: float = 0.0
var kill_y: float = 1200.0
var _defeated: bool = false
var _anim_phase: float = 0.0


func _ready() -> void:
	floor_snap_length = 4.0
	contact_area.body_entered.connect(_on_contact_body_entered)


func is_defeated() -> bool:
	return _defeated


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	kick_grace_timer = maxf(0.0, kick_grace_timer - delta)

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	# Pre-shatter BreakableBlocks overlapping ContactArea while sliding so shell plows cleanly through
	if state == State.SHELL_SLIDING:
		for body: Node2D in contact_area.get_overlapping_bodies():
			if body is BreakableBlock:
				(body as BreakableBlock).shatter()

	match state:
		State.WALKING:
			velocity.x = float(move_dir) * WALK_SPEED
		State.SHELL_IDLE:
			velocity.x = 0.0
		State.SHELL_SLIDING:
			velocity.x = float(move_dir) * SLIDE_SPEED

	move_and_slide()

	if state == State.WALKING:
		if is_on_wall() or (is_on_floor() and not _has_floor_ahead()):
			move_dir = -move_dir
	elif state == State.SHELL_SLIDING:
		var hit_breakable: bool = false
		for i: int in range(get_slide_collision_count()):
			var col: KinematicCollision2D = get_slide_collision(i)
			var collider_obj: Object = col.get_collider()
			if collider_obj is BreakableBlock:
				(collider_obj as BreakableBlock).shatter()
				hit_breakable = true
		if is_on_wall() and not hit_breakable:
			move_dir = -move_dir

	if global_position.y > kill_y:
		_defeat()
		return

	for body: Node2D in contact_area.get_overlapping_bodies():
		if _defeated:
			return
		_handle_body_contact(body)

	var anim_rate: float = 8.0 if state == State.WALKING else (24.0 if state == State.SHELL_SLIDING else 0.0)
	_anim_phase += delta * anim_rate
	queue_redraw()


func _has_floor_ahead() -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space == null:
		return true
	var params: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	params.position = global_position + Vector2(float(move_dir) * 14.0, 4.0)
	params.collision_mask = 1
	var hits: Array[Dictionary] = space.intersect_point(params, 1)
	return not hits.is_empty()


func _on_contact_body_entered(body: Node2D) -> void:
	if _defeated:
		return
	_handle_body_contact(body)


func _handle_body_contact(body: Node2D) -> void:
	if body == self or body == null:
		return
	if body is WolfController:
		handle_wolf_contact(body as WolfController)
		return
	if state == State.SHELL_SLIDING:
		if body is BreakableBlock:
			(body as BreakableBlock).shatter()
		elif body is RimeShell and (body as RimeShell).state == State.SHELL_SLIDING:
			# Symmetric mutual defeat on head-on sliding shell collision (order-independent)
			(body as RimeShell).defeat_by_shell(move_dir)
			_defeat(true)
		elif body.has_method("defeat_by_shell"):
			body.call("defeat_by_shell", move_dir)
	elif state == State.WALKING:
		if body is SnowMite or (body is RimeShell and (body as RimeShell).state == State.WALKING):
			var away_dir: int = -1 if global_position.x <= body.global_position.x else 1
			move_dir = away_dir


func handle_wolf_contact(wolf: WolfController) -> void:
	if _defeated or wolf == null or wolf.is_controls_locked():
		return

	var is_stomp: bool = wolf.velocity.y > 0.0 and wolf.global_position.y <= global_position.y - 10.0

	if state == State.WALKING:
		if is_stomp:
			state = State.SHELL_IDLE
			velocity.x = 0.0
			kick_grace_timer = STOMP_GRACE_DURATION
			wolf.stomp_bounce()
			queue_redraw()
		else:
			wolf.hit_hazard(global_position.x)
		return

	if state == State.SHELL_IDLE:
		if kick_grace_timer > 0.0:
			return
		move_dir = 1 if wolf.global_position.x <= global_position.x else -1
		state = State.SHELL_SLIDING
		kick_grace_timer = KICK_GRACE_DURATION
		if is_stomp:
			wolf.stomp_bounce()
		queue_redraw()
		return

	if state == State.SHELL_SLIDING:
		if is_stomp:
			state = State.SHELL_IDLE
			velocity.x = 0.0
			kick_grace_timer = STOMP_GRACE_DURATION
			wolf.stomp_bounce()
			queue_redraw()
		elif kick_grace_timer <= 0.0:
			wolf.hit_hazard(global_position.x)


func hit_by_frost_wave(_dir: int) -> void:
	_defeat(true)


func defeat_by_shell(_dir: int) -> void:
	_defeat(true, GameRouter.POINTS_SHELL_CHAIN_BONUS)


func _defeat(award_points: bool = false, bonus: int = 0) -> void:
	if _defeated:
		return
	_defeated = true
	collision_layer = 0
	if contact_area != null:
		contact_area.set_deferred("monitoring", false)
	if award_points:
		GameRouter.award_score_at(GameRouter.POINTS_RIME_SHELL + bonus, global_position + Vector2(0.0, -20.0), "enemy")
	queue_free()


func _draw() -> void:
	var d: float = float(move_dir)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))

	if state == State.WALKING:
		var leg_swing: float = sin(_anim_phase) * 2.5
		# Feet
		draw_rect(Rect2(Vector2(-8.0 - leg_swing, -4.0), Vector2(5.0, 4.0)), Color(0.22, 0.30, 0.42, 1.0))
		draw_rect(Rect2(Vector2(3.0 + leg_swing, -4.0), Vector2(5.0, 4.0)), Color(0.22, 0.30, 0.42, 1.0))
		# Extended tortoise head & glowing eye
		draw_circle(Vector2(11.5, -8.5), 4.5, Color(0.26, 0.36, 0.50, 1.0))
		draw_circle(Vector2(13.0, -9.5), 1.6, Color(1.0, 0.78, 0.20, 1.0))

	# Domed octagonal ice-crystal shell
	var shell_pts: PackedVector2Array = PackedVector2Array([
		Vector2(-12.0, -3.0),
		Vector2(-11.0, -13.0),
		Vector2(-5.0, -19.0),
		Vector2(5.0, -19.0),
		Vector2(11.0, -13.0),
		Vector2(12.0, -3.0),
	])
	var shell_main: Color = Color(0.24, 0.72, 0.94, 1.0) if state != State.SHELL_SLIDING else Color(0.45, 0.92, 1.0, 1.0)
	draw_colored_polygon(shell_pts, shell_main)
	draw_polyline(shell_pts, Color(0.12, 0.34, 0.56, 1.0), 1.8, true)

	# Facet glint (animates horizontally while spinning in SHELL_SLIDING)
	var facet_shift: float = fmod(_anim_phase * 2.0, 12.0) - 6.0 if state == State.SHELL_SLIDING else 0.0
	draw_line(Vector2(-5.0 + facet_shift * 0.4, -17.0), Vector2(-2.0 + facet_shift * 0.4, -5.0), Color(0.86, 0.98, 1.0, 0.9), 2.0)
	draw_line(Vector2(4.0 + facet_shift * 0.4, -17.0), Vector2(6.0 + facet_shift * 0.4, -5.0), Color(0.16, 0.48, 0.72, 0.85), 1.8)
	draw_rect(Rect2(Vector2(-11.0, -5.0), Vector2(22.0, 3.0)), Color(0.88, 0.96, 1.0, 0.95))
