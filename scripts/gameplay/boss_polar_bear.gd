class_name BossPolarBear
extends CharacterBody2D

## Modular Alaskan Boss Controller supporting 8 distinct species via BossArchetype resources.
## Keeps class_name BossPolarBear & State ints 0..3 intact for full backwards compatibility.

enum State {
	PATROL = 0,
	TELEGRAPH = 1,
	CHARGE = 2,
	STUNNED = 3,
	SIGNATURE = 4,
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

@export var archetype: BossArchetype = null
@export var boss_name: String = "FROSTCLAW THE GLACIAL BEAR"
@export var max_hp: int = 5
@export var patrol_speed: float = PATROL_SPEED
@export var charge_speed: float = CHARGE_SPEED
@export var patrol_cycle: float = PATROL_CYCLE
@export var telegraph_duration: float = TELEGRAPH_DURATION
@export var charge_max_duration: float = CHARGE_MAX_DURATION
@export var stunned_duration: float = STUNNED_DURATION
@export var body_tint: Color = Color.WHITE

@onready var body_collider: CollisionShape2D = $CollisionShape2D
@onready var contact_area: Area2D = $ContactArea
@onready var contact_collider: CollisionShape2D = $ContactArea/CollisionShape2D

var hp: int = 5
var state: State = State.PATROL
var move_dir: int = -1
var target_wolf: WolfController = null
var arena_bounds: Rect2 = Rect2(0.0, 96.0, 896.0, 288.0)
var activated: bool = true
var hurt_invuln_timer: float = 0.0
var deflect_flash_timer: float = 0.0
var phase2_active: bool = false
var _phase2_flash_timer: float = 0.0

var _locomotion: int = BossArchetype.Locomotion.GROUNDED
var _sig_module: int = BossArchetype.AttackModule.NONE
var _p2_module: int = BossArchetype.AttackModule.NONE
var _has_phase2: bool = false
var _hazard_count: int = 1
var _hazard_speed: float = 185.0
var _p2_speed_mul: float = 1.15
var _leap_velocity_y: float = -410.0
var _double_bound_p2: bool = false
var _leap_to_charge_p2: bool = false
var _draw_width: float = 88.0
var _anchor_center_y: bool = false
var _attack_anchor_center_y: bool = false
var _accent_color: Color = Color(0.45, 0.92, 1.0, 1.0)
var _armor_hint: String = "Glacial armor deflects Frost Waves! Bait his charge into a wall or stomp him!"
var _stomp_y_offset: float = 24.0
var _body_height: float = 44.0
var _spawn_floor_y: float = 384.0
var _hover_y: float = 192.0
var _stun_drop_y: float = 376.0
var _sprite_path: String = BOSS_TEX_PATH
var _attack_sprite_path: String = ""

var _deflect_dir: int = -1
var _showed_armor_hint: bool = false
var _contact_grace_timer: float = 0.0
var _state_timer: float = PATROL_CYCLE
var _anim_phase: float = 0.0
var _defeated: bool = false
var _boss_tex: Texture2D = null
var _attack_tex: Texture2D = null
var _tex_checked: bool = false

# Modular signature runtime state
var _cycle_count: int = 0
var _next_action_is_signature: bool = false
var _active_sig_module: int = BossArchetype.AttackModule.NONE
var _sig_substep: int = 0
var _sig_subtimer: float = 0.0
var _swoop_phase: int = 0 # 0=dive down, 1=skim across
var _leap_airborne: bool = false
var _active_hazards: Array[BossHazard] = []


func _ready() -> void:
	_spawn_floor_y = global_position.y if global_position.y > 0.0 else 384.0
	_apply_archetype()
	hp = max_hp
	_state_timer = patrol_cycle
	floor_snap_length = 4.0 if _locomotion == BossArchetype.Locomotion.GROUNDED else 0.0
	if _locomotion == BossArchetype.Locomotion.AERIAL:
		collision_mask = 0
		global_position.y = _hover_y
		reset_physics_interpolation()
	contact_area.body_entered.connect(_on_contact_body_entered)


func _exit_tree() -> void:
	_clear_hazards()


func _apply_archetype() -> void:
	if archetype == null:
		return
	boss_name = archetype.display_name
	max_hp = archetype.max_hp
	patrol_speed = archetype.patrol_speed
	charge_speed = archetype.charge_speed
	patrol_cycle = archetype.patrol_cycle
	telegraph_duration = archetype.telegraph_duration
	charge_max_duration = archetype.charge_max_duration
	stunned_duration = archetype.stunned_duration
	body_tint = archetype.body_tint
	_accent_color = archetype.accent_color
	_armor_hint = archetype.armor_hint_text
	_locomotion = archetype.locomotion
	_sig_module = archetype.signature_module
	_p2_module = archetype.phase2_module
	_has_phase2 = archetype.has_phase2
	_hazard_count = archetype.hazard_count
	_hazard_speed = archetype.hazard_speed
	_p2_speed_mul = archetype.phase2_speed_mul
	_leap_velocity_y = archetype.leap_velocity_y
	_double_bound_p2 = archetype.double_bound_phase2
	_leap_to_charge_p2 = archetype.leap_to_charge_phase2
	_draw_width = archetype.draw_width_px
	_anchor_center_y = archetype.anchor_center_y
	_attack_anchor_center_y = archetype.attack_anchor_center_y
	_stomp_y_offset = archetype.stomp_y_offset
	_hover_y = _spawn_floor_y - archetype.hover_height_above_floor
	_stun_drop_y = _spawn_floor_y - archetype.stun_drop_above_floor
	_sprite_path = archetype.sprite_path
	_attack_sprite_path = archetype.attack_sprite_path

	# Always duplicate shapes per boss instance so resizing never mutates shared resources!
	var bsz: Vector2 = archetype.body_size
	_body_height = bsz.y
	if body_collider != null and body_collider.shape is RectangleShape2D:
		var b_rect: RectangleShape2D = (body_collider.shape as RectangleShape2D).duplicate() as RectangleShape2D
		b_rect.size = bsz
		body_collider.shape = b_rect
		body_collider.position = Vector2(0.0, 0.0 if _anchor_center_y else -bsz.y * 0.5)

	if contact_collider != null and contact_collider.shape is RectangleShape2D:
		var c_rect: RectangleShape2D = (contact_collider.shape as RectangleShape2D).duplicate() as RectangleShape2D
		c_rect.size = Vector2(bsz.x + 12.0, bsz.y + 6.0)
		contact_collider.shape = c_rect
		contact_collider.position = Vector2(0.0, 0.0 if _anchor_center_y else -c_rect.size.y * 0.5)


func is_defeated() -> bool:
	return _defeated


func set_activated(active: bool) -> void:
	if activated == active:
		return
	activated = active
	if activated:
		state = State.PATROL
		_state_timer = patrol_cycle
		_next_action_is_signature = false
		_active_sig_module = BossArchetype.AttackModule.NONE
	queue_redraw()


func get_active_hazard_count() -> int:
	var n: int = 0
	for h: BossHazard in _active_hazards:
		if is_instance_valid(h) and not h.is_queued_for_deletion():
			n += 1
	return n


func _physics_process(delta: float) -> void:
	if _defeated:
		return

	if not activated:
		move_dir = -1
		if _locomotion == BossArchetype.Locomotion.AERIAL:
			global_position.y = move_toward(global_position.y, _hover_y + sin(_anim_phase * 0.6) * 6.0, 180.0 * delta)
		else:
			velocity.x = 0.0
			if not is_on_floor():
				velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
			move_and_slide()
		_anim_phase += delta * 2.5
		queue_redraw()
		return

	hurt_invuln_timer = maxf(0.0, hurt_invuln_timer - delta)
	deflect_flash_timer = maxf(0.0, deflect_flash_timer - delta)
	_phase2_flash_timer = maxf(0.0, _phase2_flash_timer - delta)
	_contact_grace_timer = maxf(0.0, _contact_grace_timer - delta)
	_state_timer = maxf(0.0, _state_timer - delta)

	if _locomotion == BossArchetype.Locomotion.AERIAL:
		_step_aerial(delta)
	else:
		_step_grounded(delta)

	for body: Node2D in contact_area.get_overlapping_bodies():
		if _defeated:
			return
		if body is WolfController:
			handle_wolf_contact(body as WolfController)

	var rate: float = 14.0 if (state == State.CHARGE or state == State.SIGNATURE) else (6.5 if state == State.PATROL else 10.0)
	_anim_phase += delta * rate
	queue_redraw()


func _eff_patrol_speed() -> float:
	return patrol_speed * (_p2_speed_mul if phase2_active else 1.0)


func _eff_charge_speed() -> float:
	return charge_speed * (_p2_speed_mul if phase2_active else 1.0)


func _eff_telegraph_dur() -> float:
	return telegraph_duration * (0.82 if phase2_active else 1.0)


func _eff_patrol_cycle() -> float:
	return patrol_cycle * (0.88 if phase2_active else 1.0)


func _face_wolf() -> void:
	if is_instance_valid(target_wolf):
		move_dir = 1 if target_wolf.global_position.x >= global_position.x else -1


func _pick_signature_module_for_cycle() -> int:
	if phase2_active and _p2_module == BossArchetype.AttackModule.ICE_SHARD_BARRAGE and (_cycle_count % 3) == 2:
		return BossArchetype.AttackModule.ICE_SHARD_BARRAGE
	if _sig_module == BossArchetype.AttackModule.PERCH_LEAP and (_cycle_count % 2) == 1:
		return BossArchetype.AttackModule.PERCH_LEAP
	if _sig_module == BossArchetype.AttackModule.ICE_SHARD_BARRAGE and (_cycle_count % 2) == 1:
		return BossArchetype.AttackModule.ICE_SHARD_BARRAGE
	return BossArchetype.AttackModule.NONE


func _step_grounded(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	match state:
		State.PATROL:
			velocity.x = float(move_dir) * _eff_patrol_speed()
			if _state_timer <= 0.0:
				_face_wolf()
				_cycle_count += 1
				_active_sig_module = _pick_signature_module_for_cycle()
				_next_action_is_signature = (_active_sig_module != BossArchetype.AttackModule.NONE)
				state = State.TELEGRAPH
				_state_timer = _eff_telegraph_dur()
				velocity.x = 0.0
		State.TELEGRAPH:
			velocity.x = 0.0
			if _state_timer <= 0.0:
				if _next_action_is_signature:
					_start_grounded_signature()
				else:
					state = State.CHARGE
					_state_timer = charge_max_duration
		State.CHARGE:
			velocity.x = float(move_dir) * _eff_charge_speed()
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = _eff_patrol_cycle()
		State.SIGNATURE:
			_tick_grounded_signature(delta)
		State.STUNNED:
			velocity.x = move_toward(velocity.x, 0.0, 480.0 * delta)
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = _eff_patrol_cycle()

	move_and_slide()

	if is_on_wall():
		if state == State.CHARGE:
			var crash_dir: int = -move_dir
			move_dir = crash_dir
			state = State.STUNNED
			_state_timer = stunned_duration
			velocity.x = float(move_dir) * 75.0
			AudioManager.play_sfx(AudioManager.Cue.BOSS_STUN, -3.0)
			_on_wall_crash_effects(crash_dir)
		elif state == State.PATROL:
			move_dir = -move_dir
		elif state == State.SIGNATURE and _active_sig_module == BossArchetype.AttackModule.PERCH_LEAP:
			move_dir = -move_dir
			velocity.x = float(move_dir) * 60.0


func _start_grounded_signature() -> void:
	state = State.SIGNATURE
	_sig_substep = 0
	_sig_subtimer = 0.0
	_leap_airborne = false

	if _active_sig_module == BossArchetype.AttackModule.PERCH_LEAP:
		_launch_ballistic_leap()
	elif _active_sig_module == BossArchetype.AttackModule.ICE_SHARD_BARRAGE:
		velocity.x = 0.0
		_sig_substep = _hazard_count + (1 if phase2_active else 0)
		_sig_subtimer = 0.05
	else:
		state = State.CHARGE
		_state_timer = charge_max_duration


func _launch_ballistic_leap() -> void:
	_face_wolf()
	var target_x: float = target_wolf.global_position.x if is_instance_valid(target_wolf) else (global_position.x + float(move_dir) * 220.0)
	target_x = clampf(target_x, arena_bounds.position.x + 64.0, arena_bounds.end.x - 64.0)
	var flight_time: float = maxf(0.45, (2.0 * absf(_leap_velocity_y)) / GRAVITY)
	var vx: float = clampf((target_x - global_position.x) / flight_time, -310.0, 310.0)
	if absf(vx) < 110.0:
		vx = float(move_dir) * 145.0
	velocity.x = vx
	velocity.y = _leap_velocity_y
	_leap_airborne = true
	_state_timer = 1.6
	AudioManager.play_sfx(AudioManager.Cue.POUNCE, -3.5)


func _tick_grounded_signature(delta: float) -> void:
	if _active_sig_module == BossArchetype.AttackModule.PERCH_LEAP:
		if not _leap_airborne and _sig_subtimer > 0.0:
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			_sig_subtimer -= delta
			if _sig_subtimer <= 0.0:
				_launch_ballistic_leap()
			return
		if _leap_airborne and is_on_floor() and velocity.y >= 0.0:
			_leap_airborne = false
			if phase2_active and _double_bound_p2 and _sig_substep == 0:
				# Shadowpaw Lynx Phase 2 double-bound: brief 0.35s pause then second non-homing leap!
				_sig_substep = 1
				_sig_subtimer = 0.35
				velocity.x = 0.0
				return
			if phase2_active and _leap_to_charge_p2:
				# Rimeantler Moose Phase 2: vault landing chains cleanly into a telegraphed charge!
				_face_wolf()
				_next_action_is_signature = false
				_active_sig_module = BossArchetype.AttackModule.NONE
				state = State.TELEGRAPH
				_state_timer = 0.45
				velocity.x = 0.0
				return
			# Open fair landing stun window for PUP & FrostWave punish
			state = State.STUNNED
			_state_timer = maxf(1.20, stunned_duration * 0.90)
			velocity.x = float(move_dir) * 45.0
			AudioManager.play_sfx(AudioManager.Cue.BOSS_STUN, -5.0)
			return
		if _state_timer <= 0.0:
			state = State.STUNNED
			_state_timer = maxf(1.20, stunned_duration * 0.90)
		return

	if _active_sig_module == BossArchetype.AttackModule.ICE_SHARD_BARRAGE:
		velocity.x = 0.0
		_sig_subtimer -= delta
		if _sig_subtimer <= 0.0 and _sig_substep > 0:
			_face_wolf()
			var spd: float = _hazard_speed * (1.12 if phase2_active else 1.0)
			var start_p: Vector2 = Vector2(global_position.x + float(move_dir) * 28.0, global_position.y - 14.0)
			_spawn_hazard(BossHazard.Kind.SHARD, start_p, Vector2(float(move_dir) * spd, 0.0), 0.0)
			AudioManager.play_sfx(AudioManager.Cue.FROST_WAVE, -4.5)
			_sig_substep -= 1
			_sig_subtimer = 0.36 if phase2_active else 0.40
		if _sig_substep <= 0 and _sig_subtimer <= -0.15:
			state = State.PATROL
			_state_timer = _eff_patrol_cycle() * 0.75


func _on_wall_crash_effects(out_dir: int) -> void:
	var floor_y: float = _arena_floor_y()
	var wave_spawn: Vector2 = Vector2(global_position.x + float(out_dir) * 22.0, floor_y)
	if _sig_module == BossArchetype.AttackModule.GROUND_SHOCKWAVE:
		var spd: float = _hazard_speed * (1.28 if phase2_active else 1.0)
		_spawn_hazard(BossHazard.Kind.SHOCKWAVE, wave_spawn, Vector2(float(out_dir) * spd, 0.0), 0.0)
	elif phase2_active and _p2_module == BossArchetype.AttackModule.GROUND_SHOCKWAVE:
		_spawn_hazard(BossHazard.Kind.SHOCKWAVE, wave_spawn, Vector2(float(out_dir) * _hazard_speed, 0.0), 0.0)
	elif phase2_active and _sig_module == BossArchetype.AttackModule.PERCH_LEAP and _p2_module == BossArchetype.AttackModule.ICE_SHARD_BARRAGE:
		# Whitefang Titan Phase 2 wall crash also sends 1 aurora shockwave!
		_spawn_hazard(BossHazard.Kind.SHOCKWAVE, wave_spawn, Vector2(float(out_dir) * 195.0, 0.0), 0.0)

	if phase2_active and _p2_module == BossArchetype.AttackModule.FALLING_ICICLES:
		_spawn_icicle_barrage(2)


func _step_aerial(delta: float) -> void:
	var left_lim: float = arena_bounds.position.x + 56.0
	var right_lim: float = arena_bounds.end.x - 56.0
	var floor_y: float = _arena_floor_y()

	match state:
		State.PATROL:
			global_position.x += float(move_dir) * _eff_patrol_speed() * delta
			global_position.y = move_toward(global_position.y, _hover_y + sin(_anim_phase * 0.6) * 8.0, 220.0 * delta)
			if global_position.x <= left_lim:
				global_position.x = left_lim
				move_dir = 1
			elif global_position.x >= right_lim:
				global_position.x = right_lim
				move_dir = -1
			if _state_timer <= 0.0:
				_face_wolf()
				_cycle_count += 1
				state = State.TELEGRAPH
				_state_timer = _eff_telegraph_dur()
				_spawn_icicle_barrage(3 if phase2_active else maxi(2, _hazard_count))
		State.TELEGRAPH:
			global_position.y = move_toward(global_position.y, _hover_y - 12.0, 140.0 * delta)
			if _state_timer <= 0.0:
				_face_wolf()
				state = State.CHARGE
				_swoop_phase = 0
				_state_timer = charge_max_duration
				AudioManager.play_sfx(AudioManager.Cue.POUNCE, -3.5)
		State.CHARGE:
			var swoop_spd: float = _eff_charge_speed()
			if _swoop_phase == 0:
				global_position.x += float(move_dir) * swoop_spd * 0.72 * delta
				global_position.y = move_toward(global_position.y, floor_y - 28.0, 340.0 * delta)
				if global_position.x <= left_lim:
					global_position.x = left_lim
					move_dir = 1
				elif global_position.x >= right_lim:
					global_position.x = right_lim
					move_dir = -1
				if global_position.y >= floor_y - 30.0:
					_swoop_phase = 1
			else:
				global_position.x += float(move_dir) * swoop_spd * delta
				global_position.y = floor_y - 28.0
				if global_position.x <= left_lim or global_position.x >= right_lim or _state_timer <= 0.0:
					global_position.x = clampf(global_position.x, left_lim, right_lim)
					move_dir = -move_dir
					state = State.STUNNED
					_state_timer = stunned_duration
					AudioManager.play_sfx(AudioManager.Cue.BOSS_STUN, -3.5)
			if _state_timer <= 0.0 and state == State.CHARGE:
				state = State.STUNNED
				_state_timer = stunned_duration
				AudioManager.play_sfx(AudioManager.Cue.BOSS_STUN, -3.5)
		State.STUNNED:
			# Tumble down to floor level so PUP can ALWAYS stomp Glacierwing without needing SKYSTEP!
			global_position.y = move_toward(global_position.y, _stun_drop_y, 260.0 * delta)
			if _state_timer <= 0.0:
				state = State.PATROL
				_state_timer = _eff_patrol_cycle()
		State.SIGNATURE:
			state = State.PATROL
			_state_timer = _eff_patrol_cycle()


func _spawn_icicle_barrage(count: int) -> void:
	if count <= 0:
		return
	var min_x: float = arena_bounds.position.x + 64.0
	var max_x: float = arena_bounds.end.x - 64.0
	var spacing: float = 108.0
	var half_span: float = float(count - 1) * spacing * 0.5
	var wolf_x: float = target_wolf.global_position.x if is_instance_valid(target_wolf) else (min_x + max_x) * 0.5
	var center_x: float = clampf(wolf_x, min_x + half_span, max_x - half_span)
	var spawn_y: float = _arena_floor_y() - 272.0
	for i: int in range(count):
		var offset: float = (float(i) - float(count - 1) * 0.5) * spacing
		var x_pos: float = clampf(center_x + offset, min_x, max_x)
		_spawn_hazard(BossHazard.Kind.ICICLE, Vector2(x_pos, spawn_y), Vector2(0.0, 290.0), 0.55 + float(i) * 0.14)


func _spawn_hazard(kind: int, pos: Vector2, vel: Vector2, telegraph: float) -> void:
	var host_parent: Node = get_parent()
	if host_parent == null or not is_inside_tree():
		return
	var pruned: Array[BossHazard] = []
	for existing: BossHazard in _active_hazards:
		if is_instance_valid(existing) and not existing.is_queued_for_deletion():
			pruned.append(existing)
	_active_hazards = pruned
	var hz: BossHazard = BossHazard.new()
	host_parent.add_child(hz)
	hz.setup(kind, pos, vel, telegraph, _arena_floor_y(), arena_bounds, _accent_color)
	_active_hazards.append(hz)


func _clear_hazards() -> void:
	for hz: BossHazard in _active_hazards:
		if is_instance_valid(hz) and not hz.is_queued_for_deletion():
			hz.queue_free()
	_active_hazards.clear()


func _arena_floor_y() -> float:
	return _spawn_floor_y


func _on_contact_body_entered(body: Node2D) -> void:
	if _defeated:
		return
	if body is WolfController:
		handle_wolf_contact(body as WolfController)


func handle_wolf_contact(wolf: WolfController) -> void:
	if _defeated or not activated or not is_instance_valid(wolf) or wolf.is_controls_locked():
		return
	var is_stomp: bool = wolf.velocity.y > 0.0 and wolf.global_position.y <= global_position.y - _stomp_y_offset
	if is_stomp:
		_contact_grace_timer = CONTACT_GRACE_DURATION
		wolf.stomp_bounce()
		take_damage(1)
	elif state != State.STUNNED and _contact_grace_timer <= 0.0 and hurt_invuln_timer <= 0.0:
		wolf.hit_hazard(global_position.x)


func hit_by_frost_wave(dir: int) -> void:
	if _defeated or not activated:
		return
	if state == State.STUNNED:
		take_damage(1)
		return
	# Boss armor deflects Frost Waves until STUNNED!
	deflect_flash_timer = 0.24
	_deflect_dir = -1 if dir >= 0 else 1
	AudioManager.play_sfx(AudioManager.Cue.ARMOR_DEFLECT, -3.5)
	if not _showed_armor_hint:
		_showed_armor_hint = true
		GameRouter.toast_requested.emit(_armor_hint)
	queue_redraw()


func take_damage(amount: int) -> bool:
	if _defeated or not activated or hurt_invuln_timer > 0.0 or amount <= 0:
		return false
	hp = maxi(0, hp - amount)
	hurt_invuln_timer = HURT_INVULN_DURATION
	boss_hp_changed.emit(hp, max_hp, boss_name)
	if hp <= 0:
		_defeat()
	else:
		if state == State.STUNNED or (state == State.SIGNATURE and _active_sig_module == BossArchetype.AttackModule.ICE_SHARD_BARRAGE):
			state = State.PATROL
			_sig_substep = 0
			_state_timer = _eff_patrol_cycle() * 0.75
		if _has_phase2 and not phase2_active and hp <= int(ceilf(float(max_hp) * 0.5)):
			_enter_phase2()
		else:
			AudioManager.play_sfx(AudioManager.Cue.STOMP, -3.0)
		GameRouter.award_score_at(150, global_position + Vector2(0.0, -48.0), "hit")
	queue_redraw()
	return true


func _enter_phase2() -> void:
	phase2_active = true
	_phase2_flash_timer = 0.45
	AudioManager.play_sfx(AudioManager.Cue.BOSS_STUN, -2.5)
	GameRouter.toast_requested.emit("%s is enraged!" % boss_name)


func _defeat() -> void:
	if _defeated:
		return
	_defeated = true
	_clear_hazards()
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
	if not _sprite_path.is_empty() and ResourceLoader.exists(_sprite_path):
		_boss_tex = ResourceLoader.load(_sprite_path) as Texture2D
	elif ResourceLoader.exists(BOSS_TEX_PATH):
		_boss_tex = ResourceLoader.load(BOSS_TEX_PATH) as Texture2D

	if not _attack_sprite_path.is_empty() and ResourceLoader.exists(_attack_sprite_path):
		_attack_tex = ResourceLoader.load(_attack_sprite_path) as Texture2D


func _draw() -> void:
	_ensure_texture()
	var d: float = float(move_dir)

	if hurt_invuln_timer > 0.0 and (int(floorf(hurt_invuln_timer * 20.0)) % 2) == 0:
		modulate = Color(1.0, 0.52, 0.52, 1.0)
	else:
		modulate = Color.WHITE

	var use_attack: bool = (state == State.CHARGE or state == State.SIGNATURE) and _attack_tex != null
	var active_tex: Texture2D = _attack_tex if use_attack else _boss_tex
	var use_center_anchor: bool = _attack_anchor_center_y if use_attack else _anchor_center_y

	if active_tex != null:
		# Soft ground contact shadow for grounded bosses (or faint drop shadow for aerial)
		if _locomotion == BossArchetype.Locomotion.GROUNDED:
			draw_set_transform(Vector2(0.0, 0.0), 0.0, Vector2(1.45, 0.24))
			draw_circle(Vector2.ZERO, 28.0, Color(0.05, 0.08, 0.16, 0.42))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Phase 2 subtle glowing aura ring behind enraged boss
		if phase2_active:
			var p2_a: float = 0.26 if _phase2_flash_timer > 0.0 else (0.12 + 0.05 * sin(_anim_phase * 1.6))
			var aura_y: float = 0.0 if _locomotion == BossArchetype.Locomotion.AERIAL else (-_body_height * 0.55)
			draw_circle(Vector2(0.0, aura_y), _draw_width * 0.44, Color(_accent_color.r, _accent_color.g, _accent_color.b, p2_a))

		var bob_y: float = 0.0
		var tilt: float = 0.0
		var sx: float = d
		var sy: float = 1.0
		var tint: Color = body_tint

		if state == State.TELEGRAPH:
			bob_y = -4.5
			tilt = -0.14 * d
			sx = d * 0.96
			sy = 1.06
			tint = Color(body_tint.r * 1.08, body_tint.g * 0.90, body_tint.b * 0.88, 1.0)
		elif state == State.CHARGE or state == State.SIGNATURE:
			bob_y = -absf(sin(_anim_phase)) * 2.5 if _locomotion == BossArchetype.Locomotion.GROUNDED else 0.0
			tilt = 0.05 * d if not use_attack else 0.0
			sx = d * 1.04
			sy = 0.96
		elif state == State.STUNNED:
			bob_y = 2.0
			tilt = 0.05 * d
			sx = d * 1.03
			sy = 0.92
			tint = Color(body_tint.r * 0.92, body_tint.g * 0.95, body_tint.b * 1.0, 1.0)
		else:
			bob_y = -absf(sin(_anim_phase)) * 2.0
			tilt = sin(_anim_phase) * 0.035 * d

		draw_set_transform(Vector2(0.0, bob_y), tilt, Vector2(sx, sy))
		var tex_size: Vector2 = active_tex.get_size()
		var aspect: float = tex_size.y / maxf(1.0, tex_size.x)
		var draw_w: float = _draw_width
		var draw_h: float = draw_w * aspect
		var top_y: float = -draw_h + 2.5
		if _locomotion == BossArchetype.Locomotion.AERIAL:
			top_y = -draw_h * 0.5
		elif use_center_anchor:
			top_y = -_body_height * 0.5 - draw_h * 0.5
		var dest_rect: Rect2 = Rect2(Vector2(-draw_w * 0.48, top_y), Vector2(draw_w, draw_h))
		draw_texture_rect(active_tex, dest_rect, false, tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		var fx_y: float = 0.0 if _locomotion == BossArchetype.Locomotion.AERIAL else (-_body_height * 0.68)
		if state == State.TELEGRAPH:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
			draw_arc(Vector2(30.0, fx_y), 17.0, -1.05, 1.05, 16, Color(1.0, 0.32, 0.22, 0.88), 2.8, true)
			draw_arc(Vector2(34.0, fx_y), 23.0, -0.85, 0.85, 16, Color(1.0, 0.62, 0.30, 0.55), 2.0, true)
			if _next_action_is_signature and _active_sig_module == BossArchetype.AttackModule.PERCH_LEAP:
				# Upward leap chevron telegraph
				draw_line(Vector2(-8.0, fx_y - 26.0), Vector2(0.0, fx_y - 36.0), Color(1.0, 0.42, 0.22, 0.92), 2.6, true)
				draw_line(Vector2(8.0, fx_y - 26.0), Vector2(0.0, fx_y - 36.0), Color(1.0, 0.42, 0.22, 0.92), 2.6, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif state == State.CHARGE or state == State.SIGNATURE:
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
			draw_line(Vector2(-48.0, fx_y - 6.0), Vector2(-24.0, fx_y - 6.0), Color(_accent_color.r, _accent_color.g, _accent_color.b, 0.68), 2.2, true)
			draw_line(Vector2(-54.0, fx_y + 6.0), Vector2(-28.0, fx_y + 6.0), Color(0.90, 0.98, 1.0, 0.56), 1.6, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		elif state == State.STUNNED:
			var vuln_a: float = 0.22 + 0.12 * sin(_anim_phase * 1.4)
			draw_arc(Vector2(0.0, fx_y + 2.0), 38.0, 0.0, TAU, 24, Color(1.0, 0.86, 0.28, vuln_a), 3.0, true)
			for i: int in range(3):
				var ang: float = _anim_phase * 0.4 + float(i) * (TAU / 3.0)
				var star_p: Vector2 = Vector2(20.0 * d + cos(ang) * 15.0, fx_y - 24.0 + sin(ang) * 4.5)
				draw_circle(star_p, 3.0, Color(1.0, 0.90, 0.28, 1.0))

		if deflect_flash_timer > 0.0:
			var df: float = clampf(deflect_flash_timer / 0.24, 0.0, 1.0)
			var sd: float = float(_deflect_dir)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(sd, 1.0))
			draw_arc(Vector2(28.0, fx_y + 2.0), 26.0, -1.05, 1.05, 16, Color(0.55, 0.96, 1.0, 0.92 * df), 4.0, true)
			draw_arc(Vector2(33.0, fx_y + 2.0), 32.0, -0.80, 0.80, 14, Color(0.95, 1.0, 1.0, 0.85 * df), 2.2, true)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	draw_set_transform(Vector2.ZERO, 0.0, Vector2(d, 1.0))
	draw_rect(Rect2(Vector2(-26.0, -40.0), Vector2(52.0, 40.0)), Color(0.90, 0.95, 0.99, 1.0))
