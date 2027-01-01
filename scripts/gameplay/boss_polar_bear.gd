class_name BossPolarBear
extends CharacterBody2D

enum State {
	PATROL = 0,
	TELEGRAPH = 1,
	CHARGE = 2,
	STUNNED = 3,
}

signal boss_hp_changed(current_hp: int, max_hp: int, boss_name: String)
signal boss_defeated()

const PATROL_SPEED: float = 68.0
const CHARGE_SPEED: float = 225.0
const GRAVITY: float = 980.0
const MAX_FALL_SPEED: float = 520.0
const PATROL_CYCLE: float = 2.15
const TELEGRAPH_DURATION: float = 0.65
const CHARGE_MAX_DURATION: float = 1.40
const STUNNED_DURATION: float = 0.85
const HURT_INVULN_DURATION: float = 0.70
const CONTACT_GRACE_DURATION: float = 0.30

@export var boss_name: String = "FROSTCLAW THE GLACIAL BEAR"
@export var max_hp: int = 5

@onready var contact_area: Area2D = $ContactArea

var hp: int = 5
var state: State = State.PATROL
var move_dir: int = -1
var target_wolf: WolfController = null
var hurt_invuln_timer: float = 0.0
var _contact_grace_timer: float = 0.0
var _state_timer: float = PATROL_CYCLE
var _anim_phase: float = 0.0
var _defeated: bool = false


func _ready() -> void:
	hp = max_hp
	floor_snap_length = 4.0
	contact_area.body_entered.connect(_on_contact_body_entered)


func is_defeated() -> bool:
	return _defeated


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	hurt_invuln_timer = maxf(0.0, hurt_invuln_timer - delta)
	_contact_grace_timer = maxf(0.0, _contact_grace_timer - delta)
	_state_timer = maxf(0.0, _state_timer - delta)

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	match state:
		State.PATROL:
			velocity.x = float(move_dir) * PATROL_SPEED
			if _state_timer <= 0.0:
				if is_instance_valid(target_wolf):
					move_dir = 1 if target_wolf.global_position.x >= global_position.x else -1
				state = State.TELEGRAPH
				_state_timer = TELEGRAPH_DURATION
				velocity.x = 0.0
		State.TELEGRAPH:
			velocity.x = 0.0
			if _state_timer <= 0.0:
				state = State.CHARGE
				_state_timer = CHARGE_MAX_DURATION
		State.CHARGE:
			velocity.x = float(move_dir) * CHARGE_SPEED
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = PATROL_CYCLE
		State.STUNNED:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = PATROL_CYCLE

	move_and_slide()

	if is_on_wall():
		if state == State.CHARGE:
			move_dir = -move_dir
			state = State.STUNNED
			_state_timer = STUNNED_DURATION
			velocity.x = float(move_dir) * 75.0
		elif state == State.PATROL:
			move_dir = -move_dir

	for body: Node2D in contact_area.get_overlapping_bodies():
		if _defeated:
			return
		if body is WolfController:
			handle_wolf_contact(body as WolfController)

	var rate: float = 14.0 if state == State.CHARGE else (6.5 if state == State.PATROL else 10.0)
	_anim_phase += delta * rate
	queue_redraw()


func _on_contact_body_entered(body: Node2D) -> void:
	if _defeated:
		return
	if body is WolfController:
		handle_wolf_contact(body as WolfController)


func handle_wolf_contact(wolf: WolfController) -> void:
	if _defeated or wolf == null or wolf.is_controls_locked():
		return
	var is_stomp: bool = wolf.velocity.y > 0.0 and wolf.global_position.y <= global_position.y - 24.0
	if is_stomp:
		_contact_grace_timer = CONTACT_GRACE_DURATION
		wolf.stomp_bounce()
		take_damage(1)
	elif _contact_grace_timer <= 0.0 and hurt_invuln_timer <= 0.0:
		wolf.hit_hazard(global_position.x)


func hit_by_frost_wave(_dir: int) -> void:
	take_damage(1)


func take_damage(amount: int) -> bool:
	if _defeated or hurt_invuln_timer > 0.0 or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	hurt_invuln_timer = HURT_INVULN_DURATION
	boss_hp_changed.emit(hp, max_hp, boss_name)
	if hp <= 0:
		_defeat()
	else:
		GameRouter.award_score_at(150, global_position + Vector2(0.0, -48.0), "hit")
	queue_redraw()
	return true


func _defeat() -> void:
	if _defeated:
		return
	_defeated = true
	collision_layer = 0
	if contact_area != null:
		contact_area.set_deferred("monitoring", false)
	GameRouter.award_score_at(GameRouter.POINTS_BOSS, global_position + Vector2(0.0, -48.0), "boss")
	boss_defeated.emit()
	queue_free()


func _draw() -> void:
	var d: float = float(move_dir)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))

	if hurt_invuln_timer > 0.0 and (int(floorf(hurt_invuln_timer * 20.0)) % 2) == 0:
		modulate = Color(1.0, 0.55, 0.55, 1.0)
	else:
		modulate = Color.WHITE

	var rear_y: float = -7.0 if state == State.TELEGRAPH else 0.0
	var stride: float = sin(_anim_phase) * 5.0 if (state == State.PATROL or state == State.CHARGE) else 0.0

	# Ground shadow
	draw_rect(Rect2(Vector2(-26.0, -2.0), Vector2(52.0, 4.0)), Color(0.05, 0.08, 0.16, 0.38))

	var fur_main: Color = Color(0.92, 0.96, 0.99, 1.0)
	var fur_shade: Color = Color(0.70, 0.80, 0.89, 1.0)
	var ice_mane: Color = Color(0.42, 0.82, 0.98, 1.0)
	var eye_col: Color = Color(1.0, 0.25, 0.22, 1.0) if (state == State.TELEGRAPH or state == State.CHARGE) else Color(0.18, 0.72, 0.95, 1.0)

	# Heavy clawed legs
	draw_rect(Rect2(Vector2(-22.0 - stride, -14.0), Vector2(12.0, 14.0)), fur_shade)
	draw_rect(Rect2(Vector2(-12.0 + stride, -14.0), Vector2(12.0, 14.0)), fur_main)
	draw_rect(Rect2(Vector2(10.0 - stride, -14.0 + rear_y), Vector2(12.0, 14.0)), fur_shade)
	draw_rect(Rect2(Vector2(16.0 + stride, -14.0 + rear_y), Vector2(11.0, 14.0)), fur_main)

	# Massive hunched bear torso
	var torso: PackedVector2Array = PackedVector2Array([
		Vector2(-27.0, -10.0),
		Vector2(-28.0, -32.0),
		Vector2(-10.0, -44.0 + rear_y * 0.5),
		Vector2(14.0, -42.0 + rear_y),
		Vector2(25.0, -26.0 + rear_y),
		Vector2(24.0, -10.0 + rear_y * 0.5),
	])
	draw_colored_polygon(torso, fur_main)
	draw_polyline(torso, Color(0.24, 0.34, 0.46, 1.0), 2.0, true)

	# Glacial frost shoulder spikes
	for sx: float in [-14.0, -3.0, 8.0]:
		var crystal: PackedVector2Array = PackedVector2Array([
			Vector2(sx - 4.0, -40.0 + rear_y * 0.6),
			Vector2(sx, -50.0 + rear_y * 0.6),
			Vector2(sx + 4.0, -40.0 + rear_y * 0.6),
		])
		draw_colored_polygon(crystal, ice_mane)

	# Broad polar bear head, ears, snout & glowing eyes
	var head: PackedVector2Array = PackedVector2Array([
		Vector2(14.0, -39.0 + rear_y),
		Vector2(28.0, -36.0 + rear_y),
		Vector2(36.0, -27.0 + rear_y),
		Vector2(34.0, -21.0 + rear_y),
		Vector2(16.0, -20.0 + rear_y),
	])
	draw_colored_polygon(head, fur_main)
	draw_polyline(head, Color(0.24, 0.34, 0.46, 1.0), 1.8, true)
	draw_circle(Vector2(18.0, -40.0 + rear_y), 4.0, fur_shade)
	draw_circle(Vector2(35.0, -25.5 + rear_y), 2.6, Color(0.10, 0.12, 0.18, 1.0))
	draw_circle(Vector2(25.5, -31.5 + rear_y), 2.5, eye_col)

	# Telegraph charge aura or Stunned stars
	if state == State.TELEGRAPH:
		draw_arc(Vector2(26.0, -30.0 + rear_y), 14.0, -1.1, 1.1, 12, Color(1.0, 0.36, 0.24, 0.85), 2.5)
	elif state == State.STUNNED:
		for i: int in range(3):
			var ang: float = _anim_phase * 0.4 + float(i) * (TAU / 3.0)
			var star_p: Vector2 = Vector2(20.0 + cos(ang) * 14.0, -48.0 + sin(ang) * 4.5)
			draw_circle(star_p, 2.8, Color(1.0, 0.90, 0.28, 1.0))
