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
const WALK_TEX_PATH: String = "res://assets/sprites/actors_hd/rime_shell_walk_hd.png"
const SHELL_TEX_PATH: String = "res://assets/sprites/actors_hd/rime_shell_shell_hd.png"

@onready var contact_area: Area2D = $ContactArea

var state: State = State.WALKING
var move_dir: int = -1
var kick_grace_timer: float = 0.0
var shell_flash_timer: float = 0.0
var kill_y: float = 1200.0
var _defeated: bool = false
var _anim_phase: float = 0.0
var _walk_tex: Texture2D = null
var _shell_tex: Texture2D = null
var _tex_checked: bool = false


func _ready() -> void:
	floor_snap_length = 4.0
	contact_area.body_entered.connect(_on_contact_body_entered)


func is_defeated() -> bool:
	return _defeated


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	kick_grace_timer = maxf(0.0, kick_grace_timer - delta)
	shell_flash_timer = maxf(0.0, shell_flash_timer - delta)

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
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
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
			AudioManager.play_sfx(AudioManager.Cue.STOMP, -4.0)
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
		AudioManager.play_sfx(AudioManager.Cue.SHELL_KICK, -4.0)
		queue_redraw()
		return

	if state == State.SHELL_SLIDING:
		if is_stomp:
			state = State.SHELL_IDLE
			velocity.x = 0.0
			kick_grace_timer = STOMP_GRACE_DURATION
			wolf.stomp_bounce()
			AudioManager.play_sfx(AudioManager.Cue.STOMP, -4.0)
			queue_redraw()
		elif kick_grace_timer <= 0.0:
			wolf.hit_hazard(global_position.x)


func hit_by_frost_wave(dir: int) -> void:
	if _defeated:
		return
	var wave_dir: int = 1 if dir >= 0 else -1
	shell_flash_timer = 0.16
	if state == State.WALKING:
		# Armored crystal shell resists instant KO: retracts into SHELL_IDLE with frosty knockback
		state = State.SHELL_IDLE
		velocity.x = float(wave_dir) * 110.0
		kick_grace_timer = STOMP_GRACE_DURATION
		AudioManager.play_sfx(AudioManager.Cue.ARMOR_DEFLECT, -5.0)
		queue_redraw()
	elif state == State.SHELL_IDLE:
		# Second Frost Wave kicks the retracted shell into a bowling slide!
		move_dir = wave_dir
		state = State.SHELL_SLIDING
		kick_grace_timer = KICK_GRACE_DURATION
		AudioManager.play_sfx(AudioManager.Cue.SHELL_KICK, -4.0)
		queue_redraw()
	elif state == State.SHELL_SLIDING:
		# Bats/redirects a sliding shell cleanly in the wave's direction
		move_dir = wave_dir
		kick_grace_timer = KICK_GRACE_DURATION
		AudioManager.play_sfx(AudioManager.Cue.SHELL_KICK, -4.0)
		queue_redraw()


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


func _ensure_textures() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(WALK_TEX_PATH):
		_walk_tex = ResourceLoader.load(WALK_TEX_PATH) as Texture2D
	if ResourceLoader.exists(SHELL_TEX_PATH):
		_shell_tex = ResourceLoader.load(SHELL_TEX_PATH) as Texture2D


func _draw() -> void:
	_ensure_textures()
	var d: float = float(move_dir)
	var tex: Texture2D = _walk_tex if state == State.WALKING else _shell_tex
	if tex != null:
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.25, 0.25))
		draw_circle(Vector2.ZERO, 12.5, Color(0.05, 0.08, 0.14, 0.36))
		var bob: float = -absf(sin(_anim_phase)) * 1.6 if state == State.WALKING else 0.0
		var tilt: float = sin(_anim_phase) * 0.06 * d if state == State.WALKING else (sin(_anim_phase * 1.5) * 0.05 if state == State.SHELL_SLIDING else 0.0)
		draw_set_transform(Vector2(0.0, bob), tilt, Vector2(d, 1.0))
		var tex_sz: Vector2 = tex.get_size()
		var asp: float = tex_sz.y / maxf(1.0, tex_sz.x)
		if state == State.WALKING:
			var dw: float = 46.0
			var dh: float = dw * asp
			draw_texture_rect(tex, Rect2(Vector2(-dw * 0.5, -dh + 1.0), Vector2(dw, dh)), false)
		else:
			var tint: Color = Color(1.08, 1.12, 1.15, 1.0) if state == State.SHELL_SLIDING else Color.WHITE
			if shell_flash_timer > 0.0:
				tint = Color(0.75, 1.15, 1.25, 1.0)
			var sw: float = 35.0
			var sh: float = sw * asp
			draw_texture_rect(tex, Rect2(Vector2(-sw * 0.5, -sh + 1.0), Vector2(sw, sh)), false, tint)
			if state == State.SHELL_SLIDING:
				draw_line(Vector2(-24.0, -14.0), Vector2(-13.0, -14.0), Color(0.75, 0.96, 1.0, 0.72), 1.8, true)
				draw_line(Vector2(-21.0, -7.0), Vector2(-12.0, -7.0), Color(0.85, 0.98, 1.0, 0.62), 1.4, true)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
	draw_circle(Vector2(0.0, -10.0), 11.0, Color(0.24, 0.72, 0.94, 1.0))
