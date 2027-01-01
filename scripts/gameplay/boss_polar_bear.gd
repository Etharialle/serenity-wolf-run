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
const CHARGE_SPEED: float = 250.0
const GRAVITY: float = 980.0
const MAX_FALL_SPEED: float = 520.0
const PATROL_CYCLE: float = 2.15
const TELEGRAPH_DURATION: float = 0.65
const CHARGE_MAX_DURATION: float = 3.40
const STUNNED_DURATION: float = 1.65
const HURT_INVULN_DURATION: float = 0.95
const CONTACT_GRACE_DURATION: float = 0.30
const BOSS_TEX_PATH: String = "res://assets/sprites/boss_frostclaw_hd.png"

@export var boss_name: String = "FROSTCLAW THE GLACIAL BEAR"
@export var max_hp: int = 5
@export var patrol_speed: float = PATROL_SPEED
@export var charge_speed: float = CHARGE_SPEED
@export var patrol_cycle: float = PATROL_CYCLE
@export var telegraph_duration: float = TELEGRAPH_DURATION
@export var charge_max_duration: float = CHARGE_MAX_DURATION
@export var stunned_duration: float = STUNNED_DURATION
@export var body_tint: Color = Color.WHITE

@onready var contact_area: Area2D = $ContactArea

var hp: int = 5
var state: State = State.PATROL
var move_dir: int = -1
var target_wolf: WolfController = null
var hurt_invuln_timer: float = 0.0
var deflect_flash_timer: float = 0.0
var _deflect_dir: int = -1
var _showed_armor_hint: bool = false
var _contact_grace_timer: float = 0.0
var _state_timer: float = PATROL_CYCLE
var _anim_phase: float = 0.0
var _defeated: bool = false
var _boss_tex: Texture2D = null
var _tex_checked: bool = false


func _ready() -> void:
	hp = max_hp
	_state_timer = patrol_cycle
	floor_snap_length = 4.0
	contact_area.body_entered.connect(_on_contact_body_entered)


func is_defeated() -> bool:
	return _defeated


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	hurt_invuln_timer = maxf(0.0, hurt_invuln_timer - delta)
	deflect_flash_timer = maxf(0.0, deflect_flash_timer - delta)
	_contact_grace_timer = maxf(0.0, _contact_grace_timer - delta)
	_state_timer = maxf(0.0, _state_timer - delta)

	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	match state:
		State.PATROL:
			velocity.x = float(move_dir) * patrol_speed
			if _state_timer <= 0.0:
				if is_instance_valid(target_wolf):
					move_dir = 1 if target_wolf.global_position.x >= global_position.x else -1
				state = State.TELEGRAPH
				_state_timer = telegraph_duration
				velocity.x = 0.0
		State.TELEGRAPH:
			velocity.x = 0.0
			if _state_timer <= 0.0:
				state = State.CHARGE
				_state_timer = charge_max_duration
		State.CHARGE:
			velocity.x = float(move_dir) * charge_speed
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = patrol_cycle
		State.STUNNED:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = patrol_cycle

	move_and_slide()

	if is_on_wall():
		if state == State.CHARGE:
			move_dir = -move_dir
			state = State.STUNNED
			_state_timer = stunned_duration
			velocity.x = float(move_dir) * 75.0
			AudioManager.play_sfx(AudioManager.Cue.BOSS_STUN, -3.0)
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
	elif state != State.STUNNED and _contact_grace_timer <= 0.0 and hurt_invuln_timer <= 0.0:
		wolf.hit_hazard(global_position.x)


func hit_by_frost_wave(dir: int) -> void:
	if _defeated:
		return
	if state == State.STUNNED:
		take_damage(1)
		return
	# Boss glacial armor deflects Frost Waves until he crashes into a wall and is STUNNED!
	deflect_flash_timer = 0.24
	_deflect_dir = -1 if dir >= 0 else 1
	AudioManager.play_sfx(AudioManager.Cue.ARMOR_DEFLECT, -3.5)
	if not _showed_armor_hint:
		_showed_armor_hint = true
		GameRouter.toast_requested.emit("Glacial armor deflects Frost Waves! Bait his charge into a wall or stomp him!")
	queue_redraw()


func take_damage(amount: int) -> bool:
	if _defeated or hurt_invuln_timer > 0.0 or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	hurt_invuln_timer = HURT_INVULN_DURATION
	boss_hp_changed.emit(hp, max_hp, boss_name)
	if hp <= 0:
		_defeat()
	else:
		if state == State.STUNNED:
			# Clean single-hit punish per wall-crash stun: bear shakes off the stun and resumes patrol
			state = State.PATROL
			_state_timer = patrol_cycle * 0.75
		AudioManager.play_sfx(AudioManager.Cue.STOMP, -3.0)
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
	AudioManager.play_sfx(AudioManager.Cue.BOSS_DEFEAT, -2.5)
	GameRouter.award_score_at(GameRouter.POINTS_BOSS, global_position + Vector2(0.0, -48.0), "boss")
	boss_defeated.emit()
	queue_free()


func _ensure_texture() -> void:
	if _tex_checked:
		return
	_tex_checked = true
	if ResourceLoader.exists(BOSS_TEX_PATH):
		_boss_tex = ResourceLoader.load(BOSS_TEX_PATH) as Texture2D


func _draw() -> void:
	_ensure_texture()
	var d: float = float(move_dir)

	if hurt_invuln_timer > 0.0 and (int(floorf(hurt_invuln_timer * 20.0)) % 2) == 0:
		modulate = Color(1.0, 0.52, 0.52, 1.0)
	else:
		modulate = Color.WHITE

	if _boss_tex != null:
		# Soft elliptical ground contact shadow
		draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.45, 0.24))
		draw_circle(Vector2.ZERO, 28.0, Color(0.05, 0.08, 0.16, 0.42))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var bob_y: float = 0.0
		var tilt: float = 0.0
		var sx: float = d
		var sy: float = 1.0
		var tint: Color = body_tint

		if state == State.TELEGRAPH:
			bob_y = -4.5
			tilt = -0.15 * d
			sx = d * 0.96
			sy = 1.06
			tint = Color(body_tint.r * 1.08, body_tint.g * 0.90, body_tint.b * 0.88, 1.0)
		elif state == State.CHARGE:
			bob_y = -absf(sin(_anim_phase)) * 3.0
			tilt = 0.08 * d
			sx = d * 1.06
			sy = 0.94
		elif state == State.STUNNED:
			bob_y = 2.0
			tilt = 0.05 * d
			sx = d * 1.03
			sy = 0.92
			tint = Color(body_tint.r * 0.92, body_tint.g * 0.95, body_tint.b * 1.0, 1.0)
		else:
			bob_y = -absf(sin(_anim_phase)) * 2.0
			tilt = sin(_anim_phase) * 0.04 * d

		draw_set_transform(Vector2(0.0, bob_y), tilt, Vector2(sx, sy))
		var tex_size: Vector2 = _boss_tex.get_size()
		var aspect: float = tex_size.y / maxf(1.0, tex_size.x)
		var draw_w: float = 88.0
		var draw_h: float = draw_w * aspect
		var dest_rect: Rect2 = Rect2(Vector2(-draw_w * 0.48, -draw_h + 2.5), Vector2(draw_w, draw_h))
		draw_texture_rect(_boss_tex, dest_rect, false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Telegraph crimson warning arc & Charge wind streaks / Stunned stars
		if state == State.TELEGRAPH:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
			draw_arc(Vector2(30.0, -34.0), 17.0, -1.05, 1.05, 16, Color(1.0, 0.32, 0.22, 0.88), 2.8, true)
			draw_arc(Vector2(34.0, -34.0), 23.0, -0.85, 0.85, 16, Color(1.0, 0.62, 0.30, 0.55), 2.0, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif state == State.CHARGE:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
			draw_line(Vector2(-46.0, -36.0), Vector2(-24.0, -36.0), Color(0.75, 0.96, 1.0, 0.65), 2.0, true)
			draw_line(Vector2(-52.0, -24.0), Vector2(-28.0, -24.0), Color(0.85, 0.98, 1.0, 0.55), 1.6, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif state == State.STUNNED:
			# Pulsing warm golden vulnerability halo + orbiting stun stars
			var vuln_a: float = 0.22 + 0.12 * sin(_anim_phase * 1.4)
			draw_arc(Vector2(0.0, -30.0), 38.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.28, vuln_a), 3.0, true)
			for i: int in range(3):
				var ang: float = _anim_phase * 0.4 + float(i) * (TAU / 3.0)
				var star_p: Vector2 = Vector2(22.0 * d + cos(ang) * 15.0, -56.0 + sin(ang) * 4.5)
				draw_circle(star_p, 3.0, Color(1.0, 0.90, 0.28, 1.0))

		# Unflipped glacial armor deflect shield flash facing the incoming Frost Wave
		if deflect_flash_timer > 0.0:
			var df: float = clampf(deflect_flash_timer / 0.24, 0.0, 1.0)
			var sd: float = float(_deflect_dir)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(sd, 1.0))
			draw_arc(Vector2(28.0, -30.0), 26.0, -1.05, 1.05, 16, Color(0.55, 0.96, 1.0, 0.92 * df), 4.0, true)
			draw_arc(Vector2(33.0, -30.0), 32.0, -0.80, 0.80, 14, Color(0.95, 1.0, 1.0, 0.85 * df), 2.2, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# Fallback procedural bear if texture unavailable
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
	draw_rect(Rect2(Vector2(-26.0, -40.0), Vector2(52.0, 40.0)), Color(0.90, 0.95, 0.99, 1.0))
