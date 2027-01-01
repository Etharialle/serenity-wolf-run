class_name SnowMite
extends CharacterBody2D

const PATROL_SPEED: float = 58.0
const GRAVITY: float = 980.0
const MAX_FALL_SPEED: float = 500.0
const MITE_TEX_PATH: String = "res://assets/sprites/actors_hd/snow_mite_hd.png"

@onready var contact_area: Area2D = $ContactArea

var move_dir: int = -1
var kill_y: float = 1200.0
var _defeated: bool = false
var _anim_phase: float = 0.0
var _mite_tex: Texture2D = null
var _tex_checked: bool = false


func _ready() -> void:
	floor_snap_length = 4.0
	contact_area.body_entered.connect(_on_contact_body_entered)


func is_defeated() -> bool:
	return _defeated


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	velocity.x = float(move_dir) * PATROL_SPEED

	move_and_slide()

	if is_on_wall():
		move_dir = -move_dir
	elif is_on_floor() and not _has_floor_ahead():
		move_dir = -move_dir

	if global_position.y > kill_y:
		_defeat()
		return

	# Overlap guard so landing directly on a patrol enemy never drops a frame
	for body: Node2D in contact_area.get_overlapping_bodies():
		if _defeated:
			return
		_handle_body_contact(body)

	_anim_phase += delta * 10.0
	queue_redraw()


func _has_floor_ahead() -> bool:
	var space: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
	if space == null:
		return true
	var params: PhysicsPointQueryParameters2D = PhysicsPointQueryParameters2D.new()
	params.position = global_position + Vector2(float(move_dir) * 13.0, 4.0)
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
	elif body is SnowMite or (body is RimeShell and (body as RimeShell).state == RimeShell.State.WALKING):
		move_dir = -1 if global_position.x <= body.global_position.x else 1


func handle_wolf_contact(wolf: WolfController) -> void:
	if _defeated or wolf == null or wolf.is_controls_locked():
		return
	var is_stomp: bool = wolf.velocity.y > 0.0 and wolf.global_position.y <= global_position.y - 10.0
	if is_stomp:
		_defeat(true)
		wolf.stomp_bounce()
	else:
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
		AudioManager.play_sfx(AudioManager.Cue.STOMP, -4.0)
		GameRouter.award_score_at(GameRouter.POINTS_SNOW_MITE + bonus, global_position + Vector2(0.0, -18.0), "enemy")
	queue_free()


func _ensure_texture() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(MITE_TEX_PATH):
		_mite_tex = ResourceLoader.load(MITE_TEX_PATH) as Texture2D


func _draw() -> void:
	_ensure_texture()
	var d: float = float(move_dir)
	if _mite_tex != null:
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.15, 0.25))
		draw_circle(Vector2.ZERO, 12.0, Color(0.05, 0.08, 0.14, 0.36))
		var bob: float = -absf(sin(_anim_phase)) * 1.8
		var tilt: float = sin(_anim_phase) * 0.07 * d
		draw_set_transform(Vector2(0.0, bob), tilt, Vector2(d, 1.0))
		var tex_sz: Vector2 = _mite_tex.get_size()
		var asp: float = tex_sz.y / maxf(1.0, tex_sz.x)
		var dw: float = 44.0
		var dh: float = dw * asp
		draw_texture_rect(_mite_tex, Rect2(Vector2(-dw * 0.5, -dh + 1.0), Vector2(dw, dh)), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
	draw_circle(Vector2(0.0, -10.0), 10.0, Color(0.18, 0.21, 0.29, 1.0))
